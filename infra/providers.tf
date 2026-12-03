provider "aws" {
  # The only region the guardrail SCP allows (see org/guardrail-scp.json).
  region = "eu-central-1"

  # The Identity Center profile for the member account. Log in first with
  # `aws sso login --sso-session spotify-export`; no access keys on disk.
  profile = "spotify-export-admin"

  # Refuse to run against any other account, e.g. the management account by
  # a wrong profile. The real ID lives in the gitignored terraform.tfvars.
  allowed_account_ids = [var.member_account_id]

  # 11c: added to every resource this provider creates, so Cost Explorer and
  # the bill can be filtered on project = spotify-export.
  default_tags {
    tags = {
      project = "spotify-export"
    }
  }
}
