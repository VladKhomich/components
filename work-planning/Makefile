# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
WIPPY ?= wippy
TEST_ARGS ?=
WORK_PLANNING_PG_PORT ?= 5438
SHELL := bash
.SHELLFLAGS := -o pipefail -ec

.PHONY: setup ui-kit ui-setup ui-lock ui-test test-ui typecheck build check lint test test-pg structure verify
setup:
	cd test && "$(WIPPY)" install

ui-kit:
	cd build-inputs && if [[ -f wippy.lock ]]; then "$(WIPPY)" install; else "$(WIPPY)" update; fi
	@version="$$(awk '$$1 == "version:" {print $$2; exit}' build-inputs/wippy.lock)"; \
	"$(WIPPY)" artifacts materialize "build-inputs/.wippy/vendor/kickside/ui-kit-$$version.wapp" kickside.ui_kit:package_fs --root ui/.wippy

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
	node scripts/generate-contracts.mjs --check
	WIPPY="$(WIPPY)" node scripts/check-module.mjs

lint:
	cd test && "$(WIPPY)" lint --strict-any --level warning --ns kickside.work.planning --ns 'kickside.work.planning.*' $(TEST_ARGS)

test: setup
	cd test && WIPPY="$(WIPPY)" ./run.sh $(TEST_ARGS)

test-pg:
	$(MAKE) test TEST_ARGS="--profile postgres --set vars.pg_port=$(WORK_PLANNING_PG_PORT) $(TEST_ARGS)"

structure:
	$(MAKE) -C ../work structure STRUCTURE_MODULE=work-planning

verify: setup
	$(MAKE) lint test structure
