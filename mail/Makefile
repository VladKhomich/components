# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
WIPPY ?= wippy
SHELL := bash
.SHELLFLAGS := -o pipefail -ec
ENCRYPTION_KEY ?= 0000000000000000000000000000000000000000000000000000000000000000
export ENCRYPTION_KEY

.PHONY: lockrefresh lint typecheck check-module structure test-docs test test-pg test-faults test-faults-pg verify publish
lockrefresh:
	cd test && $(WIPPY) update

lint:
	cd test && $(WIPPY) lint --ns 'kickside.mail' --ns 'kickside.mail.*' $(WIPPY_ARGS)

typecheck:
	cd test && $(WIPPY) lint --strict-any --level warning --ns 'kickside.mail' --ns 'kickside.mail.*' $(WIPPY_ARGS)

test:
	WIPPY="$(WIPPY)" ./test/run.sh $(WIPPY_ARGS)

test-pg:
	WIPPY="$(WIPPY)" ./test/run.sh --profile postgres $(WIPPY_ARGS)

test-faults:
	WIPPY="$(WIPPY)" ./test/run.sh $(WIPPY_ARGS) --profile upload-race -- app.mail_library_harness:asset_race_test

test-faults-pg:
	WIPPY="$(WIPPY)" ./test/run.sh --profile postgres $(WIPPY_ARGS) --profile upload-race -- app.mail_library_harness:asset_race_test

check-module:
	WIPPY="$(WIPPY)" node scripts/check-module.mjs

structure:
	node scripts/check-module.mjs --structure-only

test-docs:
	python3 -B scripts/check-error-codes.py

verify: structure test-docs lockrefresh
	$(MAKE) lint typecheck check-module test test-faults

publish:
	@echo "Releases use GitHub Release Please (.github/workflows/release.yml)." >&2
	@exit 1
