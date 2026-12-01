# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
WIPPY ?= wippy
WIPPY_ARGS ?=
WORK_KANBAN_PG_PORT ?= 5434
VERSION ?= $(shell node -p "require('../.release-please-manifest.json')['work-kanban'] || '0.1.0'")
SHELL := bash
.SHELLFLAGS := -o pipefail -ec

.PHONY: setup ui-kit ui-setup ui-lock build typecheck ui-test test-ui test-browser lint test test-pg structure pack pack-public check verify
setup: ui-setup
	cd test && $(WIPPY) install

ui-kit:
	cd build-inputs && if [[ -f wippy.lock ]]; then $(WIPPY) install; else $(WIPPY) update; fi
	@version="$$(awk '$$1 == "version:" {print $$2; exit}' build-inputs/wippy.lock)"; \
	$(WIPPY) artifacts materialize "build-inputs/.wippy/vendor/kickside/ui-kit-$$version.wapp" kickside.ui_kit:package_fs --root ui/.wippy

ui-setup: ui-kit
	npm --prefix ui ci --cache "$(CURDIR)/.wippy/npm-cache"

ui-lock: ui-kit
	npm --prefix ui install --package-lock-only --cache "$(CURDIR)/.wippy/npm-cache"

build: ui-kit
	@test -L ui/node_modules/@kickside/ui-kit || npm --prefix ui ci --cache "$(CURDIR)/.wippy/npm-cache"
	npm --prefix ui run build

typecheck:
	npm --prefix ui run typecheck

ui-test test-ui:
	npm --prefix ui test -- $(UI_TEST_ARGS)

test-browser:
	@test -r "$$KANBAN_BROWSER_VISUAL" && test -r "$$KANBAN_BROWSER_FIXTURE" || \
		{ echo 'Set KANBAN_BROWSER_VISUAL and KANBAN_BROWSER_FIXTURE to the seeded shell fixture files.' >&2; exit 2; }
	@test -d "$$KANBAN_BROWSER_EVIDENCE" || { echo 'Set KANBAN_BROWSER_EVIDENCE to an existing output directory.' >&2; exit 2; }
	npm --prefix ui test -- --dir ../browser --maxWorkers 1

lint:
	cd test && $(WIPPY) lint --ns kickside.work.kanban $(WIPPY_ARGS)

test:
	cd test && WIPPY="$(WIPPY)" ./run.sh $(WIPPY_ARGS)

test-pg:
	$(MAKE) test WIPPY_ARGS="--profile postgres --set vars.pg_port=$(WORK_KANBAN_PG_PORT) $(WIPPY_ARGS)"

structure:
	$(MAKE) -C ../work structure STRUCTURE_MODULE=work-kanban

check:
	node --test test/package.test.mjs

pack: build
	cd test && $(WIPPY) pack --module kickside/work-kanban --embed kickside.work.kanban:ui_fs .wippy/work-kanban.wapp

pack-public: build
	mkdir -p .wippy/pack
	TMPDIR="$(CURDIR)/.wippy/pack" $(WIPPY) publish --config . --version $(VERSION) --dry-run --create --module-visibility public --module-type plugin --embed kickside.work.kanban:ui_fs

verify: setup build typecheck ui-test lint test check pack
