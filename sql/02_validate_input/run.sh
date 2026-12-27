#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
. "$SCRIPT_DIR/../_lib/run_sql.sh"

if [ "$#" -ne 4 ]; then
    printf 'Error: expected 4 arguments: <first_name> <last_name> <zip_code> <employee_id>\n' >&2
    exit 1
fi

run_sql_file ":memory:" "$SCRIPT_DIR/solution.sql" \
    "first_name" "$(hex_encode_str "$1")" \
    "last_name" "$(hex_encode_str "$2")" \
    "zip_code" "$(hex_encode_str "$3")" \
    "employee_id" "$(hex_encode_str "$4")"
