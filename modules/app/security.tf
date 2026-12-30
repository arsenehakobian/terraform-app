# =============================================================================
# SECURITY GROUPS: a firewall around a resource.
#
#   - Incoming traffic is blocked unless a rule allows it.
#   - Replies are always allowed. The database can answer the app without any
#     egress rule.
#   - Outgoing connections need an egress rule, because Terraform removes the
#     "allow all" rule that AWS adds by default.
#
# A group doesn't block the internet just by existing. What matters is who the
# rules let in: 0.0.0.0/0 means EVERYONE.
#
# These groups exist on their own. Lesson 5 attaches them to real resources.
#
# DEBUGGING
#   Connection times out  -> usually a security group or a missing route
#   Connection refused    -> you got there, but nothing listens on that port
# `plan` can't spot a wrong port (6379 instead of 5432): it's still valid code.
# =============================================================================

resource "aws_security_group" "alb" {
  name   = "${local.prefix}-alb"
  vpc_id = aws_vpc.demo_vpc.id
}

resource "aws_security_group" "app" {
  name   = "${local.prefix}-app"
  vpc_id = aws_vpc.demo_vpc.id
}

resource "aws_security_group" "db" {
  name   = "${local.prefix}-db"
  vpc_id = aws_vpc.demo_vpc.id
}

# --- Incoming ----------------------------------------------------------------
# security_group_id             the group being protected
# referenced_security_group_id  the group allowed in
# from_port / to_port           a RANGE of ports on the receiving side

# Internet -> load balancer. The only rule open to everyone. It uses an IP
# range, because visitors have no security group to reference.
resource "aws_vpc_security_group_ingress_rule" "alb_from_internet" {
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

# Load balancer -> app. Opening port 8000 directly from a browser is blocked.
resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  security_group_id            = aws_security_group.app.id
  referenced_security_group_id = aws_security_group.alb.id
  from_port                    = 8000
  to_port                      = 8000
  ip_protocol                  = "tcp"
}

# App -> database (5432 = Postgres). We allow the app's GROUP, not its IP:
# Fargate tasks get new IPs whenever they're replaced, and there can be many.
resource "aws_vpc_security_group_ingress_rule" "db_from_app" {
  security_group_id            = aws_security_group.db.id
  referenced_security_group_id = aws_security_group.app.id
  from_port                    = 6379
  to_port                      = 6379
  ip_protocol                  = "tcp"
}

# --- Outgoing ----------------------------------------------------------------
# "-1" = every protocol, so no ports are given.
# There is no rule for db: it never needs to start a connection.

resource "aws_vpc_security_group_egress_rule" "from_alb" {
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_vpc_security_group_egress_rule" "from_app" {
  security_group_id = aws_security_group.app.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}