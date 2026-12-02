# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
WIPPY ?= wippy
WIPPY_ARGS ?=
VERSION ?= $(shell node -p "require('../.release-please-manifest.json')['work-admin'] || '0.1.0'")
WORK_ADMIN_PG_PORT ?= 5434
SHELL := bash
.SHELLFLAGS := -o pipefail -ec

.PHONY: setup lockrefresh ui-kit ui-widgets ui-setup ui-lock ui-test test-ui test-browser test-browser-shell typecheck build lint strict check test test-pg structure test-published test-scope pack verify publish
setup: ui-setup
	cd test && $(WIPPY) install
	$(MAKE) ui-widgets
lockrefresh:
	cd test && $(WIPPY) update
ui-kit:
	cd build-inputs && if [[ -f wippy.lock ]]; then $(WIPPY) install; else $(WIPPY) update; fi
	@version="$$(awk '$$1 == "version:" {print $$2; exit}' build-inputs/wippy.lock)"; \
	$(WIPPY) artifacts materialize "build-inputs/.wippy/vendor/kickside/ui-kit-$$version.wapp" kickside.ui_kit:package_fs --root ui/.wippy
ui-widgets:
	cd test && $(WIPPY) run widgets-fixture
ui-setup: ui-kit
	npm --prefix ui ci --cache "$(CURDIR)/.wippy/npm-cache"
	./ui/node_modules/.bin/playwright install chromium
ui-lock: ui-kit
	npm --prefix ui install --package-lock-only --cache "$(CURDIR)/.wippy/npm-cache"
ui-test test-ui:
	npm --prefix ui test -- $(UI_TEST_ARGS)
test-browser:
	npm --prefix ui test -- .browser.test.ts
test-browser-shell:
	@test -n "$$WORK_ADMIN_BROWSER_PORT" || { echo 'Set WORK_ADMIN_BROWSER_PORT to the test shell tunnel port.' >&2; exit 2; }
	@read -r session && read -r board && read -r fixture || \
		{ echo 'Pipe a fresh session, scratch board ID and unique fixture ID on separate lines.' >&2; exit 2; }; \
	read -r workflow || :; \
	printf '%s\n' "$$session" | node ui/test/admin-shell.browser.mjs; \
	printf '%s\n' "$$session" "$$board" | node ui/test/board-definition-flow.shell.browser.mjs; \
	printf '%s\n' "$$session" "$$fixture" | node ui/test/setup-and-share.browser.mjs; \
	printf '%s\n' "$$session" | node ui/test/system-navigation.browser.mjs; \
	printf '%s\n' "$$session" "$$workflow" | node ui/test/workflow-information.browser.mjs
typecheck:
	npm --prefix ui run type-check
build: ui-kit
	@test -L ui/node_modules/@kickside/ui-kit || npm --prefix ui ci --cache "$(CURDIR)/.wippy/npm-cache"
	npm --prefix ui run build
lint:
	cd test && $(WIPPY) lint --ns kickside.work.admin --ns 'kickside.work.admin.*' $(WIPPY_ARGS)
strict:
	cd test && $(WIPPY) lint --strict-any --level warning --ns kickside.work.admin --ns 'kickside.work.admin.*' $(WIPPY_ARGS)
check:
	WIPPY="$(WIPPY)" node scripts/check-module.mjs
test:
	cd test && WIPPY="$(WIPPY)" ./run.sh $(WIPPY_ARGS)
test-pg:
	$(MAKE) test WIPPY_ARGS="--profile postgres --set vars.pg_port=$(WORK_ADMIN_PG_PORT) $(WIPPY_ARGS)"
structure:
	$(MAKE) -C ../work structure STRUCTURE_MODULE=work-admin
test-published:
	WIPPY="$(WIPPY)" node scripts/test-variant.mjs published $(WIPPY_ARGS)
test-scope:
	WIPPY="$(WIPPY)" node scripts/test-variant.mjs custom-scope $(WIPPY_ARGS)
pack:
	cd test && $(WIPPY) pack --module kickside/work-admin --embed kickside.work.admin:ui_fs .wippy/work-admin.wapp
	mkdir -p .wippy/pack
	TMPDIR="$(CURDIR)/.wippy/pack" $(WIPPY) publish --config . --version $(VERSION) --dry-run --create --module-visibility private --module-type plugin --embed kickside.work.admin:ui_fs
verify: setup build typecheck ui-test lint strict check test test-published test-scope pack
publish:
	@echo "Releases use the repository's Release Please workflow." >&2
	@exit 1
