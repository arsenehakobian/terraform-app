# =============================================================================
# GITHUB -> AWS WITHOUT STORED KEYS (OIDC)
# Location: bootstrap/github.tf, because it's set up once per account.
#
#   1. GitHub gives the job a signed token: "I'm repo X, on a pull request".
#   2. AWS checks the signature and compares the token with the role below.
#   3. AWS returns temporary credentials.
#
# An access key saved as a GitHub secret would never expire, and anyone able to
# change a workflow could copy it.
# =============================================================================

# "I accept identity tokens signed by GitHub." This alone grants nothing.
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

resource "aws_iam_role" "github_plan" {
  name = "github-terraform-plan"

  # WHO may use the role.
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Condition = {
        StringEquals = {
          # aud: who the token is meant for. Every repo can ask for this value,
          # so it doesn't protect you from strangers.
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"

          # sub: WHICH repo, doing WHAT. This is the line that keeps every other
          # repo on GitHub out. A wildcard such as "repo:*" (with StringLike)
          # would let all of them in.
          #
          # The numbers are permanent IDs, used by repos created since July 2026.
          # Find yours with:
          #   gh api repos/{owner}/{repo}/actions/oidc/customization/sub
          "token.actions.githubusercontent.com:sub" = "repo:arsenehakobian@85190907/uptime-monitor@1517777856:pull_request"
        }
      }
    }]
  })
}

# WHAT it may do: look, but not change. Enough for plan, not for apply.
# It can still read a lot, including the state files, so WHO matters here too.
resource "aws_iam_role_policy_attachment" "github_plan" {
  role       = aws_iam_role.github_plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

output "plan_role_arn" {
  description = "Used as role-to-assume in .github/workflows/terraform.yml."
  value       = aws_iam_role.github_plan.arn
}