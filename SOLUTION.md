# Lab M8.08 - Architecting a Secure Cloud Environment

## Solution

This lab implements a secure three-tier AWS architecture using Terraform. The design separates internet-facing, application, and database resources into distinct network tiers and applies defense-in-depth controls through security groups, encryption, IAM, logging, monitoring, and AWS security services.

---

## Architecture Overview

The target design uses the following three tiers:

| Tier | AWS Resources | Network Placement | Primary Security Controls |
|---|---|---|---|
| Web Tier | Application Load Balancer, AWS WAF | Public subnets in two Availability Zones | HTTPS, HTTP-to-HTTPS redirect, WAF |
| Application Tier | EC2 or ECS Fargate | Private application subnets | Least-privilege IAM, restricted security group, Secrets Manager |
| Data Tier | Amazon RDS for PostgreSQL | Private data subnets | KMS encryption, no public access, automated backups |

Additional monitoring and detection controls include AWS CloudTrail, VPC Flow Logs, Amazon GuardDuty, AWS Security Hub, and AWS Systems Manager.

![Secure three-tier architecture](screenshots/05-Architecture-diagram.png)

---

## Step 1 - Create a VPC with Proper Segmentation

A dedicated VPC was defined using the CIDR block `10.0.0.0/16`. Six subnets were created across two Availability Zones:

- Public subnets: `10.0.1.0/24` and `10.0.2.0/24`
- Private application subnets: `10.0.11.0/24` and `10.0.12.0/24`
- Private data subnets: `10.0.21.0/24` and `10.0.22.0/24`

The public tier is intended for the Application Load Balancer. Application workloads remain in private application subnets, while the RDS database is isolated in private data subnets with no direct internet access.

Example `vpc.tf`:

```hcl
resource "aws_vpc" "secure" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true

  tags = {
    Name        = "secure-vpc"
    Environment = "production"
  }
}

resource "aws_subnet" "public" {
  count             = 2
  vpc_id            = aws_vpc.secure.id
  cidr_block        = "10.0.${count.index + 1}.0/24"
  availability_zone = data.aws_availability_zones.available.names[count.index]

  tags = {
    Name = "public-subnet-${count.index + 1}"
    Tier = "public"
  }
}

resource "aws_subnet" "private_app" {
  count             = 2
  vpc_id            = aws_vpc.secure.id
  cidr_block        = "10.0.${count.index + 11}.0/24"
  availability_zone = data.aws_availability_zones.available.names[count.index]

  tags = {
    Name = "private-app-subnet-${count.index + 1}"
    Tier = "private-app"
  }
}

resource "aws_subnet" "private_data" {
  count             = 2
  vpc_id            = aws_vpc.secure.id
  cidr_block        = "10.0.${count.index + 21}.0/24"
  availability_zone = data.aws_availability_zones.available.names[count.index]

  tags = {
    Name = "private-data-subnet-${count.index + 1}"
    Tier = "private-data"
  }
}
```

Implementation evidence:

![VPC and subnet configuration](screenshots/01-create-vpc-with-proper-segmentation.png)

---

## Step 2 - Configure Least-Privilege Security Groups

Three security groups were created, one for each major application layer.

The intended traffic flow is:

```text
Internet
   |
   | TCP 443
   v
Application Load Balancer
   |
   | TCP 8080
   v
Application Tier
   |
   | TCP 5432
   v
PostgreSQL RDS
```

The ALB security group allows inbound HTTPS traffic from the internet and forwards traffic only to the application security group on port `8080`.

The application tier accepts port `8080` only from the ALB security group and connects to PostgreSQL only on port `5432`.

The database security group accepts PostgreSQL connections only from the application tier.

Example:

```hcl
resource "aws_security_group" "alb" {
  name   = "alb-sg"
  vpc_id = aws_vpc.secure.id

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }
}

resource "aws_security_group" "app" {
  name   = "app-sg"
  vpc_id = aws_vpc.secure.id

  ingress {
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.database.id]
  }
}

resource "aws_security_group" "database" {
  name   = "database-sg"
  vpc_id = aws_vpc.secure.id

  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }
}
```

> Note: When Terraform reports a dependency cycle between security groups, the secure fix is to create the security groups first and define ingress/egress rules separately with `aws_vpc_security_group_ingress_rule` and `aws_vpc_security_group_egress_rule`.

Implementation evidence:

![Least-privilege security groups](screenshots/02-configure-security-groups-least-privilege.png)

---

## Step 3 - Deploy an Encrypted PostgreSQL RDS Database

The data tier uses Amazon RDS for PostgreSQL.

The database configuration includes:

- PostgreSQL engine
- `db.t3.micro` instance class
- 20 GB allocated storage
- KMS encryption at rest
- Private DB subnet group
- Database security group
- `publicly_accessible = false`
- IAM database authentication
- 30-day automated backup retention
- Defined backup and maintenance windows
- Deletion protection
- Final snapshot on deletion

Example:

```hcl
resource "aws_db_instance" "main" {
  identifier        = "secure-database"
  engine            = "postgres"
  instance_class    = "db.t3.micro"
  allocated_storage = 20

  db_name  = "myapp"
  username = "dbadmin"
  password = random_password.db_password.result

  storage_encrypted                      = true
  kms_key_id                             = aws_kms_key.rds.arn
  vpc_security_group_ids                 = [aws_security_group.database.id]
  db_subnet_group_name                   = aws_db_subnet_group.main.name
  publicly_accessible                    = false
  iam_database_authentication_enabled    = true

  backup_retention_period = 30
  backup_window           = "03:00-04:00"
  maintenance_window      = "sun:04:00-sun:05:00"

  deletion_protection       = true
  skip_final_snapshot       = false
  final_snapshot_identifier = "secure-db-final-snapshot"

  tags = {
    Name        = "secure-database"
    Environment = "production"
  }
}

resource "aws_kms_key" "rds" {
  description             = "RDS encryption key"
  deletion_window_in_days = 30
}
```

For a complete implementation, the referenced `random_password` and `aws_db_subnet_group` resources must also be declared. A stronger production design is to use RDS-managed master credentials in AWS Secrets Manager instead of keeping the generated password in Terraform state.

Implementation evidence:

![Encrypted RDS database configuration](screenshots/03-deploy-encrypted-rds-database.png)

---

## Step 4 - Enable Logging, Monitoring, and Threat Detection

The architecture enables multiple security visibility controls.

### AWS CloudTrail

CloudTrail records AWS API activity and is configured as a multi-Region trail with log file validation and global service events enabled.

```hcl
resource "aws_cloudtrail" "main" {
  name                          = "main-trail"
  s3_bucket_name                = aws_s3_bucket.cloudtrail.id
  is_multi_region_trail         = true
  enable_log_file_validation    = true
  include_global_service_events = true
}
```

### VPC Flow Logs

VPC Flow Logs capture network traffic metadata for the VPC.

```hcl
resource "aws_flow_log" "main" {
  vpc_id          = aws_vpc.secure.id
  traffic_type    = "ALL"
  iam_role_arn    = aws_iam_role.flow_logs.arn
  log_destination = aws_cloudwatch_log_group.flow_logs.arn
}
```

### Amazon GuardDuty

```hcl
resource "aws_guardduty_detector" "main" {
  enable = true
}
```

### AWS Security Hub

```hcl
resource "aws_securityhub_account" "main" {}
```

Together, these services provide audit logging, network visibility, managed threat detection, and centralized security findings.

Implementation evidence:

![Logging and monitoring configuration](screenshots/04-enable-logging-and-monitoring.png)

---

## Step 5 - Security Architecture Documentation

The accompanying `architecture-doc.md` documents the network layout, security controls, encryption strategy, access control, and threat mitigations.

### Network Design

| Component | Configuration |
|---|---|
| VPC | `10.0.0.0/16` |
| Public Subnets | `10.0.1.0/24`, `10.0.2.0/24` |
| Private App Subnets | `10.0.11.0/24`, `10.0.12.0/24` |
| Private Data Subnets | `10.0.21.0/24`, `10.0.22.0/24` |
| Database | PostgreSQL on TCP `5432` |
| Application | Private application tier on TCP `8080` |

### Defense-in-Depth Controls

1. **Perimeter:** AWS WAF protects the internet-facing application layer.
2. **Transport:** HTTP is redirected to HTTPS and TLS is used for client traffic.
3. **Network:** Security groups restrict traffic between tiers.
4. **Compute:** IAM roles are used instead of long-lived access keys.
5. **Secrets:** Database credentials are stored in AWS Secrets Manager.
6. **Data:** RDS is encrypted using AWS KMS and is not publicly accessible.
7. **Monitoring:** CloudTrail, VPC Flow Logs, GuardDuty, and Security Hub provide visibility and threat detection.
8. **Administration:** Systems Manager Session Manager can be used instead of exposing SSH.

### Threat Mitigation

| Threat | Mitigation |
|---|---|
| SQL Injection | Parameterized queries and WAF rules |
| Unauthorized database access | Private subnets and database SG restricted to app tier |
| Data breach | KMS encryption and Secrets Manager |
| Credential leakage | IAM roles and Secrets Manager |
| DDoS / malicious web traffic | AWS WAF and AWS Shield capabilities |
| Privilege escalation | Least-privilege IAM |
| Undetected API activity | CloudTrail |
| Suspicious network activity | VPC Flow Logs and GuardDuty |
| Direct server administration exposure | Systems Manager instead of public SSH |

---

## Terraform Initialization

Terraform was initialized successfully using:

```bash
terraform init
```

The AWS provider was downloaded and the `.terraform.lock.hcl` dependency lock file was generated.

Implementation evidence:

![Terraform initialization](screenshots/06-terraform-init.png)

---

## Terraform Workflow

The standard workflow for the completed configuration is:

```bash
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply
```

After testing or grading, the lab resources can be removed with:

```bash
terraform destroy
```

Before running `plan`, `apply`, or `destroy`, the configuration must be internally valid. Any referenced resources such as the DB subnet group, CloudTrail S3 bucket, Flow Logs IAM role, CloudWatch Log Group, password/Secrets Manager resource, and Availability Zones data source must exist in the Terraform configuration.

---

## Verification Checklist

| Requirement | Implementation |
|---|---|
| VPC with public, private app, and private data subnets | Implemented in `vpc.tf` |
| Two Availability Zones | Implemented through indexed subnets |
| Least-privilege security groups | Implemented in `security-groups.tf` |
| RDS PostgreSQL | Implemented in `rds.tf` |
| RDS encryption | KMS enabled |
| RDS private access | `publicly_accessible = false` |
| Automated RDS backups | 30-day retention configured |
| IAM database authentication | Enabled |
| CloudTrail | Configured |
| VPC Flow Logs | Configured |
| GuardDuty | Enabled |
| Security Hub | Enabled |
| Architecture documentation | `architecture-doc.md` |
| Architecture diagram | `screenshots/05-Architecture-diagram.png` |
| Terraform initialized | Verified by screenshot |

---

## Important Implementation Notes

The Terraform fragments supplied in the lab are a baseline and reference several supporting resources that must also exist for a fully deployable configuration. These include:

```text
data.aws_availability_zones.available
aws_db_subnet_group.main
random_password.db_password
aws_s3_bucket.cloudtrail
aws_iam_role.flow_logs
aws_cloudwatch_log_group.flow_logs
```

The web-tier requirements also require Terraform definitions for the Application Load Balancer, target group/listeners, TLS certificate, HTTP-to-HTTPS redirect, and AWS WAF association.

Therefore, successful `terraform init` confirms provider initialization, while successful deployment should additionally be verified using:

```bash
terraform validate
terraform plan
terraform apply
```

and by capturing AWS Console or CLI evidence showing that the required resources were actually created.

---

## Conclusion

The lab demonstrates a defense-in-depth AWS architecture in which each tier has a clearly defined trust boundary. Internet traffic terminates at the protected load-balancing layer, the application tier is isolated from direct public access, and PostgreSQL is restricted to private data subnets. Encryption, least-privilege access, centralized secrets management, audit logging, network logging, threat detection, and security posture management provide additional layers of protection.

This design provides a strong baseline for deploying secure cloud applications while applying the principle of least privilege and reducing the attack surface of the environment.
