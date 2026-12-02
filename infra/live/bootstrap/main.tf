# Applied once in the tooling account, with local state.
# Creates the S3 state bucket, the GitHub OIDC provider, and the tooling role
# that Actions assumes. Member accounts get their own terraform-apply role,
# stamped before the first apply there. This stack must not store its state
# in the bucket it creates.
