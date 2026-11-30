# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
WIPPY ?= wippy
TEST_ARGS ?=
TEST_FILTER ?=
WORK_PLANNING_PG_PORT ?= 5438
SHELL := bash
.SHELLFLAGS := -o pipefail -ec

.PHONY: setup lint test test-pg structure
setup:
	cd test && "$(WIPPY)" install

lint:
	cd test && "$(WIPPY)" lint --strict-any --level warning --ns kickside.work.planning --ns 'kickside.work.planning.*' $(TEST_ARGS)

test: setup
	ifeq ($(strip $(TEST_FILTER)),)
	cd test && WIPPY="$(WIPPY)" ./run.sh $(TEST_ARGS) app:
	cd test && WIPPY="$(WIPPY)" ./run.sh $(TEST_ARGS) test.planning_snapshot:
else
	cd test && WIPPY="$(WIPPY)" ./run.sh $(TEST_ARGS) $(TEST_FILTER)
endif

test-pg:
	$(MAKE) test TEST_ARGS="--profile postgres --set vars.pg_port=$(WORK_PLANNING_PG_PORT) $(TEST_ARGS)"

structure:
	$(MAKE) -C ../work structure STRUCTURE_MODULE=work-planning
