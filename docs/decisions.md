# Decisions

Choices for this lab are recorded in [multi-cloud-k8s-cluster-plan.md](multi-cloud-k8s-cluster-plan.md#decisions-made).

Add an entry here when a decision changes.

| Date | Area | Decision | Why |
| --- | --- | --- | --- |
| 2026-12-01 | Live stacks | One directory per state, with the module source `ref` pinned in that directory | A partial Terraform rollout is visible in git. The registry keeps identity and sizing, not a version per module |
| 2026-12-01 | CI credentials | GitHub OIDC to a tooling account, which assumes `terraform-apply` in the account named by the registry | One login covers every account. Billing stays per account, and a new cluster adds no GitHub secret |
| 2026-12-01 | Provisioning | Terraform | The lab uses the same modules and docs as the common CLI. The layout does not depend on which binary runs it |
