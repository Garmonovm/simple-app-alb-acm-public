# ALB
module "alb" {
  source  = "terraform-aws-modules/alb/aws"
  version = "10.5.0"

  name                       = "${local.name_prefix}-alb"
  vpc_id                     = data.aws_vpc.default.id
  subnets                    = slice(data.aws_subnets.default.ids, 0, 3)
  enable_deletion_protection = false # For prod - true

  security_groups = [aws_security_group.alb_sg.id]

  # Egress rule - ALB to app instances
  security_group_egress_rules = {
    to_app = {
      from_port                    = var.app_port
      to_port                      = var.app_port
      ip_protocol                  = "tcp"
      referenced_security_group_id = aws_security_group.app.id
      description                  = "Only to app instances on app port"
    }
  }

  listeners = {
    # HTTPS listener with ACM cert
    https = {
      port            = 443
      protocol        = "HTTPS"
      ssl_policy      = "ELBSecurityPolicy-TLS13-1-2-2021-06"
      certificate_arn = data.aws_acm_certificate.wildcard.arn

      forward = {
        target_group_key = "app"
      }
    }

    # Redirect HTTP → HTTPS
    http_redirect = {
      port     = 80
      protocol = "HTTP"

      redirect = {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }
  }

  target_groups = {
    app = {
      name        = "${local.name_prefix}-app-tg"
      protocol    = "HTTP"
      port        = var.app_port
      target_type = "instance"
      target_id   = aws_instance.app.id

      deregistration_delay = 30

      health_check = {
        enabled             = true
        path                = "/"
        port                = tostring(var.app_port)
        protocol            = "HTTP"
        interval            = 30
        timeout             = 5
        healthy_threshold   = 2
        unhealthy_threshold = 3
        matcher             = "200"
      }
    }
  }
}

# ALB Security Group
resource "aws_security_group" "alb_sg" {
  name        = "${local.name_prefix}-alb-sg"
  description = "ALB security group with IP whitelist"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "Allow HTTP from allowed IPs"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = var.allowed_ips
  }

  ingress {
    description = "Allow HTTPS from allowed IPs"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = var.allowed_ips
  }

  egress {
    description     = "Allow traffic to app security group"
    from_port       = var.app_port
    to_port         = var.app_port
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }
}

# Route53 ALIAS for ALB
resource "aws_route53_record" "app" {
  zone_id = data.aws_route53_zone.main.zone_id
  name    = local.app_name
  type    = "A"

  alias {
    name                   = module.alb.dns_name
    zone_id                = module.alb.zone_id
    evaluate_target_health = false
  }
}

# App EC2 (nginx)
resource "aws_security_group" "app" {
  name        = "${local.name_prefix}-app-sg"
  description = "App EC2 - inbound from ALB, outbound restricted"
  vpc_id      = data.aws_vpc.default.id
}

resource "aws_security_group_rule" "app_ingress_from_alb" {
  type                     = "ingress"
  from_port                = var.app_port
  to_port                  = var.app_port
  protocol                 = "tcp"
  source_security_group_id = module.alb.security_group_id
  security_group_id        = aws_security_group.app.id
  description              = "Allow traffic from ALB only"
}

# App egress: DNS for package resolution, HTTPS for downloads, MySQL for DB access
resource "aws_security_group_rule" "app_egress_dns" {
  type              = "egress"
  from_port         = 53
  to_port           = 53
  protocol          = "udp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.app.id
  description       = "DNS resolution for package installation"
}

resource "aws_security_group_rule" "app_egress_https" {
  type              = "egress"
  from_port         = 443
  to_port           = 443
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.app.id
  description       = "HTTPS for package downloads"
}

resource "aws_security_group_rule" "app_egress_to_mysql" {
  type                     = "egress"
  from_port                = var.db_port
  to_port                  = var.db_port
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.mysql.id
  security_group_id        = aws_security_group.app.id
  description              = "MySQL database access"
}

resource "aws_instance" "app" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.instance_type
  subnet_id                   = data.aws_subnets.default.ids[0]
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.app.id]
  iam_instance_profile        = aws_iam_instance_profile.ec2_ssm.name

  tags = {
    Name = "${local.name_prefix}-payment-app"
  }

  user_data_replace_on_change = true
  user_data                   = file("${path.module}/user-data/nginx/install.sh")

}

# MySQL EC2 — MariaDB
# SG: Only app on db port in, allow all outbound for simplicity
resource "aws_security_group" "mysql" {
  name        = "${local.name_prefix}-mysql-sg"
  description = "MySQL EC2 - inbound from app only, outbound open"
  vpc_id      = data.aws_vpc.default.id
}

resource "aws_security_group_rule" "mysql_ingress_from_app" {
  type                     = "ingress"
  from_port                = var.db_port
  to_port                  = var.db_port
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.app.id
  security_group_id        = aws_security_group.mysql.id
  description              = "MySQL from app instances only"
}

# MySQL egress: DNS for package resolution, HTTPS for downloads
resource "aws_security_group_rule" "mysql_egress_dns" {
  type              = "egress"
  from_port         = 53
  to_port           = 53
  protocol          = "udp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.mysql.id
  description       = "DNS resolution for package installation"
}

resource "aws_security_group_rule" "mysql_egress_https" {
  type              = "egress"
  from_port         = 443
  to_port           = 443
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.mysql.id
  description       = "HTTPS for package downloads"
}

resource "aws_instance" "mysql" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.instance_type
  subnet_id                   = data.aws_subnets.default.ids[1]
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.mysql.id]
  iam_instance_profile        = aws_iam_instance_profile.ec2_ssm.name

  tags = {
    Name = "${local.name_prefix}-mysql"
  }

  user_data_replace_on_change = true
  user_data                   = file("${path.module}/user-data/mariadb/install.sh")
}
