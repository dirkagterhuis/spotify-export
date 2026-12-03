variable "member_account_id" {
  description = "ID of the spotify-export member account. Set in terraform.tfvars (gitignored)."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.member_account_id))
    error_message = "member_account_id must be a 12-digit AWS account ID."
  }
}
