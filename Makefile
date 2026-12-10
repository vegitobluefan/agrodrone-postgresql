
SHELL := bash
export DB_MODE ?= docker
export limit ?= 10
export threshold ?= 0.3
export field_code ?= П-08
export zone_code ?= 1А
export as_of ?= 2026-08-31
export days ?= 14
export min_samples ?= 10
export drop ?= 0.15

.DEFAULT_GOAL := all
.PHONY: up reset all schema load ops queries test er check-er profile dist query op
up reset all schema load ops queries test er check-er profile dist:
	bash scripts/run_all.sh $@
query:
	bash scripts/run_all.sh query $(Q)
op:
	bash scripts/run_all.sh op $(OP) -v keep=$(or $(KEEP),0)
