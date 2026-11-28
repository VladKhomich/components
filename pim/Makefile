# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
# kickside/pim: backend module and isolated published-platform harness.
WIPPY ?= wippy
VERSION ?= 0.1.0
SHELL := bash
.SHELLFLAGS := -o pipefail -ec
WIPPY_ARGS ?=
PLUGIN_PLATFORM = $(if $(STRUCTURE_PLATFORM),--platform "$(STRUCTURE_PLATFORM)")

.PHONY: setup lockrefresh lint typecheck strict check check-module structure plugin-structure test test-bare test-pg test-pg-snapshot pack verify release-check
setup:
	$(WIPPY) install
	cd test && $(WIPPY) install
lockrefresh:
	$(WIPPY) update
	cd test && $(WIPPY) update
lint:
	cd test && $(WIPPY) lint --ns kickside.pim --ns 'kickside.pim.*' --ns 'example.*' $(WIPPY_ARGS)
strict: typecheck
typecheck:
	cd test && $(WIPPY) lint --strict-any --level warning --ns 'kickside.pim.*' --ns kickside.pim
check: check-module
check-module:
	node scripts/generate-contracts.mjs --check
	node scripts/check-plugin-docs.mjs
	python3 -B scripts/test-pim-plans.py
	WIPPY="$(WIPPY)" node scripts/check-module.mjs
structure:
	node scripts/check-module.mjs --structure-only
plugin-structure:
	python3 -B ../scripts/check_structure.py test/plugins/example-shelf --peer . --greenfield example-shelf $(PLUGIN_PLATFORM)
	python3 -B ../scripts/check_structure.py test/plugins/third-plugin --peer . --greenfield third-plugin $(PLUGIN_PLATFORM)
	python3 -B ../scripts/check_structure.py test/plugins/cap-consumer --peer . --peer test/plugins/cap-provider $(PLUGIN_PLATFORM)
	python3 -B ../scripts/check_structure.py test/plugins/cap-provider --peer . --peer test/plugins/cap-consumer $(PLUGIN_PLATFORM)
	if grep -ERn 'example(\.(shelf|third|cap)[:.]|/(shelf|third-plugin|cap-consumer|cap-provider))|app\.compliance[:.]' src; then exit 1; else test $$? -eq 1; fi
test:
	cd test && WIPPY="$(WIPPY)" ./run.sh $(WIPPY_ARGS)
test-bare:
	cd test && WIPPY="$(WIPPY)" ./run.sh --profile bare $(WIPPY_ARGS) \
		app:pim_bare_test app:catalog_test app:schema_test app:product_http_test app:access_test \
		app:query_test app:projection_test app:release_test app:history_test app:trash_test \
		app:lifecycle_test app:terms_test app:version_test app:idempotency_test
test-pg:
	cd test && WIPPY="$(WIPPY)" PGPORT="$(or $(PIM_PG_PORT),$(PGPORT))" bash ../../test-support/postgres.sh kickside_test_pim \
		bash -ec './run.sh --profile postgres --set "vars.pg_host=$$PGHOST" --set "vars.pg_port=$$PGPORT" --set "vars.pg_database=$$PGDATABASE" "$$@"' bash $(WIPPY_ARGS)
test-pg-snapshot:
	cd test && WIPPY="$(WIPPY)" bash postgres-snapshot.sh
pack:
	mkdir -p .wippy
	cd test && $(WIPPY) pack --module kickside/pim ../.wippy/pim.wapp
verify: setup
	$(MAKE) lint strict check pack test-bare test
release-check:
	mkdir -p .wippy/tmp
	TMPDIR="$(CURDIR)/.wippy/tmp" $(WIPPY) publish --version "$(VERSION)" --dry-run --create --module-visibility private --module-type plugin
