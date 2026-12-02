# Decisions

Choices for this lab are recorded in [multi-cloud-k8s-cluster-plan.md](multi-cloud-k8s-cluster-plan.md#decisions-made).

Add an entry here when a decision changes.

| Date | Area | Decision | Why |
| --- | --- | --- | --- |
| 2026-12-01 | Live stacks | One directory per state, with the module source `ref` pinned in that directory | A partial OpenTofu rollout is visible in git. The registry keeps identity and sizing, not a version per module |
| 2026-12-01 | CI credentials | GitHub OIDC to a tooling account, which assumes `opentofu-apply` in the account named by the registry | One login covers every account. Billing stays per account, and a new cluster adds no GitHub secret |
