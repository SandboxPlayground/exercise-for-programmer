#!/bin/sh
# Thin CLI dispatcher for the Pure SQL (SQLite3) implementations.
set -eu

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)

if [ "$#" -lt 1 ]; then
    printf 'Error: expected exercise name (01-io, 02-validate-input, 03-calculator, 04-files, 05-todo)\n' >&2
    exit 1
fi

exercise="$1"
shift

case "$exercise" in
    01-io)             exec "$SCRIPT_DIR/01_io/run.sh" "$@" ;;
    02-validate-input) exec "$SCRIPT_DIR/02_validate_input/run.sh" "$@" ;;
    03-calculator)     exec "$SCRIPT_DIR/03_calculator/run.sh" "$@" ;;
    04-files)          exec "$SCRIPT_DIR/04_files/run.sh" "$@" ;;
    05-todo)           exec "$SCRIPT_DIR/05_todo/run.sh" "$@" ;;
    *)
        printf 'Error: unknown exercise: %s\n' "$exercise" >&2
        exit 1
        ;;
esac
