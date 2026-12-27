#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
. "$SCRIPT_DIR/../_lib/run_sql.sh"

if [ "$#" -gt 1 ]; then
    printf 'Error: expected at most 1 argument\n' >&2
    exit 1
fi

if [ "$#" -eq 1 ]; then
    input_hex=$(hex_encode_str "$1")
else
    input_hex=$(hex_encode_stdin)
fi

run_sql_file ":memory:" "$SCRIPT_DIR/solution.sql" "input" "$input_hex"
