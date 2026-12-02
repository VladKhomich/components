# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
WIPPY ?= wippy
WORK_SEARCH_PG_PORT ?= 5434
SHELL := bash
.SHELLFLAGS := -o pipefail -ec

.PHONY: setup ui-kit ui-setup ui-lock ui-test test-ui typecheck build check lint test test-pg structure verify
setup:
	cd test && $(WIPPY) install
ui-kit:
	cd build-inputs && if [[ -f wippy.lock ]]; then $(WIPPY) install; else $(WIPPY) update; fi
	@version="$$(awk '$$1 == "version:" {print $$2; exit}' build-inputs/wippy.lock)"; \
	$(WIPPY) artifacts materialize "build-inputs/.wippy/vendor/kickside/ui-kit-$$version.wapp" kickside.ui_kit:package_fs --root ui/.wippy
ui-setup: ui-kit
	npm --prefix ui ci --cache "$(CURDIR)/.wippy/npm-cache"
ui-lock: ui-kit
	npm --prefix ui install --package-lock-only --cache "$(CURDIR)/.wippy/npm-cache"
ui-test test-ui:
	npm --prefix ui test -- $(UI_TEST_ARGS)
typecheck:
	npm --prefix ui run type-check
build: ui-kit
	@test -L ui/node_modules/@kickside/ui-kit || npm --prefix ui ci --cache "$(CURDIR)/.wippy/npm-cache"
	npm --prefix ui run build
check:
	WIPPY="$(WIPPY)" node scripts/check-module.mjs
lint:
	cd test && $(WIPPY) lint --ns kickside.work.search --ns 'kickside.work.search.*' --ns app --level warning
test:
	WIPPY="$(WIPPY)" bash test/run.sh
test-pg:
	WIPPY="$(WIPPY)" bash test/run.sh --profile postgres --set vars.pg_port=$(WORK_SEARCH_PG_PORT)

structure:
	$(MAKE) -C ../work structure STRUCTURE_MODULE=work-search

verify: setup
	$(MAKE) lint test structure
