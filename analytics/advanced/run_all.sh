#!/usr/bin/env bash
# Runs every advanced SQL file against the marts schema and saves the result
# of each query as a CSV in analytics/advanced/results/.
#
# Usage (Postgres from docker compose, or any local Postgres with the marts built):
#   PGHOST=localhost PGUSER=ecommerce PGPASSWORD=ecommerce PGDATABASE=ecommerce \
#     ./analytics/advanced/run_all.sh
set -euo pipefail

cd "$(dirname "$0")"
mkdir -p results

for f in [0-9]*.sql; do
    name="${f%.sql}"
    echo "running ${f}"
    # strip the trailing semicolon so the query can be wrapped by COPY
    query="$(sed -e 's/;[[:space:]]*$//' "$f")"
    psql -v ON_ERROR_STOP=1 -q -c "copy (${query}
) to stdout with csv header" > "results/${name}.csv"
    echo "  -> results/${name}.csv ($(($(wc -l < "results/${name}.csv") - 1)) rows)"
done
