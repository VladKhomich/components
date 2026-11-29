# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
# kickside/work: lint, typecheck and test the module through its harness on SQLite and PostgreSQL.
WIPPY ?= wippy
PLATFORM_SOURCE ?= ../../kickside
STRUCTURE_MODULE ?= work
STRUCTURE_PEERS := work work-planning work-time work-search work-kanban work-admin work-templates work-agent-queue
STRUCTURE_PLATFORM_ARGS ?= $(foreach dir,$(wildcard $(PLATFORM_SOURCE)/core $(PLATFORM_SOURCE)/platform),--platform "$(dir)")
BARE_SUITES := bare_work_test concurrency_test field_titles_test hierarchy_test history_test idempotency_test items_test \
	ports_test prefix_test query_test rank_test read_surface_test realtime_test trim_test values_test
TEST_ARGS ?=
SHELL := bash
.SHELLFLAGS := -o pipefail -ec

.PHONY: setup lockrefresh lint typecheck check-plugin-docs check-plugin-ids check-conformance check-module test test-pg test-bare structure verify
setup:
	cd test && $(WIPPY) install
lockrefresh:
	cd test && $(WIPPY) update
lint:
	cd test && $(WIPPY) lint
typecheck:
	cd test && $(WIPPY) lint --strict-any --level warning --ns 'kickside.work.*' --ns kickside.work \
		--ns 'example.shelf.*' --ns example.shelf --ns 'example.dispatch.*' --ns example.dispatch
test:
	cd test && WIPPY="$(WIPPY)" ./run.sh
test-pg:
	cd test && WIPPY="$(WIPPY)" PGPORT="$(or $(WORK_PG_PORT),$(PGPORT))" bash ../../test-support/postgres.sh kickside_test_work \
		bash -ec './run.sh --profile postgres --set "vars.pg_host=$$PGHOST" --set "vars.pg_port=$$PGPORT" --set "vars.pg_database=$$PGDATABASE"'
test-bare:
	cd test && WIPPY="$(WIPPY)" ./run.sh --profile bare $(TEST_ARGS) $(addprefix app:,$(BARE_SUITES))

structure:
	python3 -B ../scripts/check_structure.py "../$(STRUCTURE_MODULE)" --greenfield "$(STRUCTURE_MODULE)" \
		$(foreach peer,$(STRUCTURE_PEERS),--peer "../$(peer)") $(STRUCTURE_PLATFORM_ARGS)

check-plugin-docs:
	node test/src/check-plugin-docs.test.mjs
	node scripts/check-plugin-docs.mjs

check-plugin-ids:
	if grep -REn 'kickside[./]work[-._](planning|time|search|templates|agent[-_]queue)|example[./](shelf|dispatch)' \
		src ../work-kanban/src ../work-admin/src ../work-kanban/ui/src ../work-admin/ui/src; then exit 1; else test "$$?" = 1; fi

check-conformance:
	node scripts/check-module.test.mjs
	node scripts/check-module.mjs --conformance

check-module: structure check-plugin-docs check-plugin-ids
	node scripts/generate-contracts.mjs --check
	node scripts/check-module.test.mjs
	node test/src/check-module.test.mjs
	node test/src/storage-migrations.test.mjs
	node test/src/published-harness.test.mjs
	WIPPY="$(WIPPY)" node scripts/check-module.mjs
verify: setup
	$(MAKE) lint typecheck check-module test
