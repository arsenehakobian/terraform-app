# =============================================================================
# EXECUTION ROLE: what ECS may do to get the container started
#   - fetch the database password
#   - write logs
#
# A role has two sides:
#   assume_role_policy   WHO may use it
#   attached policies    WHAT it may do
#
# (A separate "task role" is for AWS calls made by your own code, such as
# reading from S3. This app makes none, so it doesn't have one.)
# =============================================================================

resource "aws_iam_role" "execution" {
  name = "${local.prefix}-execution"

  # WHO: only ECS tasks.
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
    }]
  })
}

# WHAT, part 1: AWS's ready-made policy (private images from ECR, and logs).
resource "aws_iam_role_policy_attachment" "execution" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# WHAT, part 2: read this ONE secret. "*" would allow every secret in the
# account. Giving only what's needed is called least privilege.
resource "aws_iam_role_policy" "read_db_secret" {
  name = "read-db-secret"
  role = aws_iam_role.execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "secretsmanager:GetSecretValue"
      Resource = aws_db_instance.main.master_user_secret[0].secret_arn
    }]
  })
}