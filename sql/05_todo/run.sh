#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
. "$SCRIPT_DIR/../_lib/run_sql.sh"

if [ "$#" -lt 3 ] || [ "$1" != "--store" ]; then
    printf 'Error: usage: 05-todo --store <path> <add|list|done|rm> [arg]\n' >&2
    exit 1
fi

store="$2"
cmd="$3"
shift 3

case "$cmd" in
    list)
        if [ "$#" -ne 0 ]; then
            printf 'Error: list takes no additional arguments\n' >&2
            exit 1
        fi
        arg=""
        ;;
    add|done|rm)
        if [ "$#" -ne 1 ]; then
            printf 'Error: %s requires exactly 1 argument\n' "$cmd" >&2
            exit 1
        fi
        arg="$1"
        ;;
    *)
        printf 'Error: unknown todo command: %s\n' "$cmd" >&2
        exit 1
        ;;
esac

SQL_ERROR_OVERRIDE="Error: cannot access store: $store"
run_sql_file "$store" "$SCRIPT_DIR/solution.sql" \
    "cmd" "$(hex_encode_str "$cmd")" \
    "arg" "$(hex_encode_str "$arg")"
