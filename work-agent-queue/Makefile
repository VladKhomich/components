# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
WIPPY ?= wippy
TEST_DIR ?= test
WORK_AGENT_QUEUE_PG_DATABASE ?= kickside_test_work_agent_queue
SHELL := bash
.SHELLFLAGS := -o pipefail -ec

.PHONY: verify setup lint test test-pg structure
setup:
	cd "$(TEST_DIR)" && "$(WIPPY)" install

lint:
	cd "$(TEST_DIR)" && "$(WIPPY)" lint --ns kickside.work.agent_queue --ns 'kickside.work.agent_queue.*' --level warning --strict-any

test:
	cd "$(TEST_DIR)" && WIPPY="$(WIPPY)" ./run.sh $(TEST_ARGS)

test-pg:
	bash ../test-support/postgres.sh "$(WORK_AGENT_QUEUE_PG_DATABASE)" bash -ec \
		'$(MAKE) test TEST_ARGS="--profile postgres --set vars.pg_host=$$PGHOST --set vars.pg_port=$$PGPORT --set vars.pg_database=$$PGDATABASE $(TEST_ARGS)"'

structure:
	$(MAKE) -C ../work structure STRUCTURE_MODULE=work-agent-queue

verify: setup
	$(MAKE) lint test
