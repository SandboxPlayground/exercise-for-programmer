#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
. "$SCRIPT_DIR/../_lib/run_sql.sh"

if [ "$#" -ne 1 ]; then
    printf 'Error: expected 1 argument: <file_path>\n' >&2
    exit 1
fi

SQL_ERROR_OVERRIDE="Error: cannot read file: $1"
run_sql_file ":memory:" "$SCRIPT_DIR/solution.sql" "path" "$(hex_encode_str "$1")"
