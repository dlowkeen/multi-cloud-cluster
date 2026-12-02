# Failover runbook

Record each drill result here. The drills are listed in [multi-cloud-k8s-cluster-plan.md](multi-cloud-k8s-cluster-plan.md#experiments-and-game-days).

| Date | Drill | Routing | Result | Notes |
| --- | --- | --- | --- | --- |
| | Cluster loss | Weighted DNS | | Time until traffic reaches the surviving cluster |
| | Cluster loss | Proxy load balancer | | Time until failover; compare with DNS |
| | Headroom | | | Whether the survivor absorbs 2x traffic |
| | Bad rollout | | | Whether the other rings and clusters stay untouched |
| | Phase gating | | | Dependents should not start in the broken cluster |
| | Git unreachable | | | Cluster keeps serving its last applied state |
