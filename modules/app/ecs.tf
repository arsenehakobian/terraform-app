# =============================================================================
# ECS ON FARGATE: running the container
#   cluster          a named group for services
#   task definition  the recipe: image, CPU, memory, command, settings
#   service          keeps N copies of the recipe running
#
# ECS replaces a stopped container by itself, all the time.
# Terraform fixes differences only when you run it. If someone deletes the whole
# service, it stays deleted until the next apply.
#
# WHICH ATTRIBUTE? Read the argument's name:
#   ..._arn -> .arn     ..._id(s) -> .id     ..._name / a "group" name -> .name
# =============================================================================

resource "aws_ecs_cluster" "main" {
  name = "${local.prefix}-main"
}

# Whatever the container prints. Read it with:
#   aws logs tail /arsen-dev/app --since 15m
# Empty logs? The container probably never started: check the stopped task's
# reason in the ECS console.
resource "aws_cloudwatch_log_group" "app" {
  name              = "/${local.prefix}/app"
  retention_in_days = 7
}

resource "aws_ecs_task_definition" "app" {
  family                   = "${local.prefix}-app"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc" # every task gets its own IP
  cpu                      = 256      # 0.25 vCPU
  memory                   = 512      # MB

  # For the whole task: used before any container starts.
  execution_role_arn = aws_iam_role.execution.arn

  # For each container. AWS expects JSON here, so jsonencode converts it.
  container_definitions = jsonencode([{
    name         = "app"
    image        = "public.ecr.aws/docker/library/python:3.13-slim"
    portMappings = [{ containerPort = 8000 }]

    # Shortcut for this lesson: install the driver, then run app.py from a
    # variable. A real project builds its own image.
    command = ["sh", "-c", "pip install -q 'psycopg[binary]' && python -c \"$APP_CODE\""]

    # Plain settings: visible to anyone who can view the task definition.
    environment = [
      { name = "APP_CODE", value = file("${path.module}/app.py") },
      { name = "DB_HOST", value = aws_db_instance.main.address },
    ]

    # Secrets: only the secret's ARN is stored here. ECS fetches the value at
    # startup. ":password::" picks the "password" key from the secret's JSON.
    secrets = [
      { name = "DB_PASSWORD", valueFrom = "${aws_db_instance.main.master_user_secret[0].secret_arn}:password::" },
    ]

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.app.name # name, not ARN
        awslogs-region        = "eu-north-1"
        awslogs-stream-prefix = "app"
      }
    }
  }])
}

resource "aws_ecs_service" "app" {
  name    = "${local.prefix}-app"
  cluster = aws_ecs_cluster.main.id

  # .arn includes the revision number, so a new recipe gets deployed.
  # .id is only the family name: it never changes, so nothing would happen.
  task_definition = aws_ecs_task_definition.app.arn

  desired_count = var.desired_count # ECS keeps exactly this many running
  launch_type   = "FARGATE"

  network_configuration {
    subnets         = [for s in aws_subnet.demo_public_subnets : s.id]
    security_groups = [aws_security_group.app.id]

    # Needed to download the image and packages through the internet gateway.
    # Visitors still can't connect directly: the app group accepts only the
    # load balancer. Alternative: private subnets + a NAT gateway (hourly cost).
    assign_public_ip = true
  }

  # Registers each container in the target group.
  load_balancer {
    target_group_arn = aws_lb_target_group.app.arn # not the load balancer's ARN
    container_name   = "app"                       # must match the recipe
    container_port   = 8000                        # container's port, not 80
  }

  # An order Terraform can't work out from references:
  #   - the target group must be connected to a load balancer first
  #   - the role needs its permissions before the first task starts
  depends_on = [
    aws_lb_listener.http,
    aws_iam_role_policy_attachment.execution,
    aws_iam_role_policy.read_db_secret,
  ]
}