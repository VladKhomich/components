#!/usr/bin/env bash
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
mkdir -p .wippy
export TEST_POSTGRES_LOG="$PWD/.wippy/snapshot-postgres.log"
bash ../../test-support/postgres.sh kickside_test_pim_snapshot bash -ec '
    psql -X -v ON_ERROR_STOP=1 -c "ALTER ROLE CURRENT_USER SET log_statement = '\''all'\''"
    ./run.sh --profile postgres --set "vars.pg_host=$PGHOST" --set "vars.pg_port=$PGPORT" \
        --set "vars.pg_database=$PGDATABASE" app:portable_snapshot_test
'

# The pinned server prefixes each statement with its backend PID.
awk '
    $4 !~ /^\[[0-9]+\]$/ || $5 != "LOG:" { next }
    { pid = $4; line = tolower($0) }
    line ~ /statement: begin/ {
        snapshot[pid] = line ~ /begin isolation level repeatable read read only/
        delete declaration[pid]
    }
    line ~ /statement: (commit|rollback)/ {
        delete snapshot[pid]
        delete declaration[pid]
    }
    snapshot[pid] && line ~ /select declaration, compiled from kickside_pim_generation/ {
        declaration[pid] = 1
    }
    declaration[pid] && line ~ /select p.product_id, p.sku, p.family, p.level, p.status, p.document/ {
        print "Export reads its declaration and products in one PostgreSQL read-only repeatable-read transaction"
        found = 1
        exit
    }
    END { exit !found }
' "$TEST_POSTGRES_LOG"
