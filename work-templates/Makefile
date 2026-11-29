# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
WIPPY ?= wippy
TEST_DIR ?= test
WORK_TEMPLATES_PG_DATABASE ?= kickside_test_work_templates
SHELL := bash
.SHELLFLAGS := -o pipefail -ec

.PHONY: verify setup lint test test-pg structure
setup:
	cd "$(TEST_DIR)" && "$(WIPPY)" install

lint:
	cd "$(TEST_DIR)" && "$(WIPPY)" lint --ns kickside.work.templates --ns 'kickside.work.templates.*' --level warning --strict-any

test:
	cd "$(TEST_DIR)" && WIPPY="$(WIPPY)" ./run.sh $(TEST_ARGS)

test-pg:
	bash ../test-support/postgres.sh "$(WORK_TEMPLATES_PG_DATABASE)" bash -ec \
		'$(MAKE) test TEST_ARGS="--profile postgres --set vars.pg_host=$$PGHOST --set vars.pg_port=$$PGPORT --set vars.pg_database=$$PGDATABASE $(TEST_ARGS)"'

structure:
	$(MAKE) -C ../work structure STRUCTURE_MODULE=work-templates

verify: setup
	$(MAKE) lint test
