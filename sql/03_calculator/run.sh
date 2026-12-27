#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
. "$SCRIPT_DIR/../_lib/run_sql.sh"

if [ "$#" -ne 1 ]; then
    printf 'Error: expected 1 argument: <expression>\n' >&2
    exit 1
fi

run_sql_file ":memory:" "$SCRIPT_DIR/solution.sql" "expr" "$(hex_encode_str "$1")"
