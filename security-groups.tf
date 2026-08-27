# ============================================================
# SECURITY GROUPS
# Create the security groups first WITHOUT inline rules.
# Rules are defined separately below to avoid dependency cycles.
# ============================================================


# ------------------------------------------------------------
# ALB Security Group
# ------------------------------------------------------------

resource "aws_security_group" "alb" {
  name        = "alb-sg"
  description = "Security group for Application Load Balancer"
  vpc_id      = aws_vpc.secure.id

  tags = {
    Name = "alb-sg"
  }
}


# ------------------------------------------------------------
# Application Security Group
# ------------------------------------------------------------

resource "aws_security_group" "app" {
  name        = "app-sg"
  description = "Security group for application tier"
  vpc_id      = aws_vpc.secure.id

  tags = {
    Name = "app-sg"
  }
}


# ------------------------------------------------------------
# Database Security Group
# ------------------------------------------------------------

resource "aws_security_group" "database" {
  name        = "database-sg"
  description = "Security group for PostgreSQL database"
  vpc_id      = aws_vpc.secure.id

  tags = {
    Name = "database-sg"
  }
}


# ============================================================
# ALB RULES
# ============================================================

# Allow HTTP from internet.
# This will later redirect users to HTTPS.
resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id

  cidr_ipv4   = "0.0.0.0/0"
  from_port   = 80
  to_port     = 80
  ip_protocol = "tcp"

  description = "Allow HTTP for HTTPS redirect"
}


# Allow HTTPS from internet
resource "aws_vpc_security_group_ingress_rule" "alb_https" {
  security_group_id = aws_security_group.alb.id

  cidr_ipv4   = "0.0.0.0/0"
  from_port   = 443
  to_port     = 443
  ip_protocol = "tcp"

  description = "Allow HTTPS from internet"
}


# ALB can communicate with app tier only on port 8080
resource "aws_vpc_security_group_egress_rule" "alb_to_app" {
  security_group_id = aws_security_group.alb.id

  referenced_security_group_id = aws_security_group.app.id

  from_port   = 8080
  to_port     = 8080
  ip_protocol = "tcp"

  description = "Allow ALB to application tier on port 8080"
}


# ============================================================
# APPLICATION RULES
# ============================================================

# App accepts traffic only from ALB
resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  security_group_id = aws_security_group.app.id

  referenced_security_group_id = aws_security_group.alb.id

  from_port   = 8080
  to_port     = 8080
  ip_protocol = "tcp"

  description = "Allow application traffic from ALB"
}


# App can communicate with PostgreSQL only
resource "aws_vpc_security_group_egress_rule" "app_to_database" {
  security_group_id = aws_security_group.app.id

  referenced_security_group_id = aws_security_group.database.id

  from_port   = 5432
  to_port     = 5432
  ip_protocol = "tcp"

  description = "Allow application to PostgreSQL database"
}


# ============================================================
# DATABASE RULES
# ============================================================

# PostgreSQL accepts connections ONLY from app tier
resource "aws_vpc_security_group_ingress_rule" "database_from_app" {
  security_group_id = aws_security_group.database.id

  referenced_security_group_id = aws_security_group.app.id

  from_port   = 5432
  to_port     = 5432
  ip_protocol = "tcp"

  description = "Allow PostgreSQL from application tier"
}


# No database egress rule.
# Database does not require outbound internet access.
