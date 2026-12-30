# =============================================================================
# LOAD BALANCER: one fixed address in front of containers that come and go.
#
#   browser -> aws_lb -> listener (port 80) -> target group -> container (8000)
#
#   listener --sends traffic to--> target group <--adds containers to-- service
#
# It chooses between healthy containers. It can't start new ones: ECS does that.
#
# WHAT THE BROWSER SHOWS
#   503        the load balancer works, but has no healthy container
#   502 / 504  it can't get a proper answer from the container
#   timeout    you never reached it (security group, or https instead of http)
#
# COST: charged by the hour, even with no visitors.
# =============================================================================

resource "aws_lb" "main" {
  name               = "${local.prefix}-main" # changing this replaces it (new address)
  load_balancer_type = "application"          # understands HTTP
  security_groups    = [aws_security_group.alb.id]

  # Public subnets, in at least two availability zones.
  # [for ...] builds a list. {for ... => ...} builds a map.
  subnets = [for s in aws_subnet.demo_public_subnets : s.id]
}

# The list of containers that can receive traffic right now.
resource "aws_lb_target_group" "app" {
  name        = "${local.prefix}-app"
  port        = 8000 # where the container listens
  protocol    = "HTTP"
  target_type = "ip" # required for Fargate: every task has its own IP
  vpc_id      = aws_vpc.demo_vpcc.id

  # Must answer 200. Doesn't touch the database (see app.py for why).
  health_check {
    path = "/health"
  }
}

# "Whatever arrives on port 80 goes to this target group."
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP" # HTTPS needs a certificate and a domain

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

output "dns_name" {
  description = "Open http://<this> in a browser. Changes after a destroy."
  value       = aws_lb.main.dns_name
}