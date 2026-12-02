# Apply one live directory.
# Usage: make apply DIR=infra/live/clusters/aws-usw2-lab-01/cluster

.PHONY: apply

DIR ?=

apply:
	@test -n "$(DIR)" || (echo "DIR is required" && exit 1)
	@echo "apply is not implemented yet: DIR=$(DIR)"
	@exit 1
