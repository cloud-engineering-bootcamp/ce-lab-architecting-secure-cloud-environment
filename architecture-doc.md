
# Secure Architecture Documentation

## Network Design

- **VPC:** 10.0.0.0/16
- **Public Subnets:** 10.0.1.0/24, 10.0.2.0/24 (ALB only)
- **Private App Subnets:** 10.0.11.0/24, 10.0.12.0/24 (ECS/EC2)
- **Private Data Subnets:** 10.0.21.0/24, 10.0.22.0/24 (RDS, NO internet)

## Security Controls

### Defense in Depth Layers

1. **Perimeter:** WAF (OWASP rules)
2. **Network:** Security groups (least privilege)
3. **Compute:** IAM roles (no access keys)
4. **Data:** Encryption at rest (KMS), in transit (TLS)
5. **Monitoring:** CloudTrail, Flow Logs, GuardDuty

### Encryption

- **RDS:** Encrypted with KMS
- **S3:** Default encryption enabled
- **ALB:** HTTPS only, TLS 1.2+

### Access Control

- **App Tier:** No SSH access (use Systems Manager Session Manager)
- **Database:** No public access, security group restricted to app tier only
- **Secrets:** Stored in Secrets Manager, retrieved at runtime

## Threat Mitigation

| Threat               | Mitigation                  |
| -------------------- | --------------------------- |
| SQL Injection        | Parameterized queries, WAF  |
| Data Breach          | Encryption, private subnets |
| DDoS                 | AWS Shield, CloudFront      |
| Privilege Escalation | Least privilege IAM         |


# Architecture



                         INTERNET
                            |
                         AWS WAF
                            |
                   Application Load Balancer
                    HTTP 80 -> HTTPS 443
                       /           
              Public Subnet 1   Public Subnet 2
                   AZ-1             AZ-2
                      \             /
                       \           /
                    EC2 Application Tier
                    Port 8080 only
                     /           
            Private App 1     Private App 2
                 AZ-1             AZ-2
                       \         /
                        \       /
                      PostgreSQL
                        :5432
                           |
                 Private Data Subnets
                    AZ-1 + AZ-2
                           |
                     NO INTERNET

Security/Monitoring:
 ├── IAM role
 ├── Secrets Manager
 ├── KMS
 ├── CloudTrail
 ├── VPC Flow Logs
 ├── GuardDuty
 ├── Security Hub
 └── Systems Manager
