# =============================================================================
# DATABASE: private for two independent reasons
#   1. no path        its subnets have no route to the internet gateway
#   2. no permission  its security group accepts only the app's group
#
# From a laptop, `nc` to port 5432 times out, and `dig` shows a 10.0.x.x address
# that only means something inside the VPC.
#
# COST: charged by the hour, even when idle.
# =============================================================================

# Which subnets RDS may use. It needs at least two availability zones.
resource "aws_db_subnet_group" "main" {
  name       = "${local.prefix}-db"
  subnet_ids = [for s in aws_subnet.demo_private_subnets : s.id]
}

resource "aws_db_instance" "main" {
  identifier        = "${local.prefix}-db"
  engine            = "postgres"
  engine_version    = "17"           # major version; AWS picks the minor one
  instance_class    = "db.t4g.micro" # "g" = Graviton, AWS's ARM processor
  allocated_storage = 20             # GB
  storage_encrypted = true

  db_name  = "app"
  username = "app"

  # AWS creates the password and keeps it in Secrets Manager.
  # Code and state hold only the secret's ARN, never the password.
  #
  # A variable with `sensitive = true` is NOT the same: it only hides the value
  # in terminal output. The password would still be in state, in plain text.
  manage_master_user_password = true

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.db.id]

  # Learning only: lets `destroy` work without making a last backup.
  # In production:
  #   deletion_protection       = true
  #   skip_final_snapshot       = false
  #   final_snapshot_identifier = "..."
  skip_final_snapshot = true
}

output "db_address" {
  description = "Database hostname. Works only from inside the VPC."
  value       = aws_db_instance.main.address
}