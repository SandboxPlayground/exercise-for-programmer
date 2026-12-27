#!/bin/sh
# Thin POSIX FFI marshaler between CLI/stdin arguments and Pure SQLite SQL.
# Zero business logic lives here: it only hex-marshals raw parameters into a
# TEMP _params table, executes the target .sql file, and routes O:/E: lines.
set -eu

hex_encode_str() {
    printf '%s' "$1" | od -v -An -tx1 | tr -d ' \t\n\r'
}

hex_encode_stdin() {
    od -v -An -tx1 | tr -d ' \t\n\r'
}

# Usage: run_sql_file <db_path> <sql_file> [key1 hex1 key2 hex2 ...]
run_sql_file() {
    db_path="$1"
    sql_file="$2"
    shift 2

    tmp_dir=$(mktemp -d "${TMPDIR:-/tmp}/efp-sql.XXXXXX")
    trap 'rm -rf "$tmp_dir"' EXIT HUP INT TERM

    driver_sql="$tmp_dir/driver.sql"
    out_file="$tmp_dir/out.txt"
    err_file="$tmp_dir/err.txt"

    printf 'CREATE TEMP TABLE _params(k TEXT PRIMARY KEY, v TEXT);\n' > "$driver_sql"
    while [ "$#" -ge 2 ]; do
        key="$1"
        hex="$2"
        shift 2
        printf "INSERT INTO _params(k, v) VALUES ('%s', CAST(X'%s' AS TEXT));\n" "$key" "$hex" >> "$driver_sql"
    done
    cat "$sql_file" >> "$driver_sql"

    sql_rc=0
    sqlite3 -bail -batch "$db_path" < "$driver_sql" > "$out_file" 2> "$err_file" || sql_rc=$?

    if [ "$sql_rc" -ne 0 ]; then
        if [ -n "${SQL_ERROR_OVERRIDE:-}" ]; then
            printf '%s\n' "$SQL_ERROR_OVERRIDE" >&2
        elif [ -s "$err_file" ]; then
            cat "$err_file" >&2
        else
            printf 'Error: sqlite3 failed with exit code %d\n' "$sql_rc" >&2
        fi
        exit 1
    fi

    rc=0
    while IFS= read -r line; do
        case "$line" in
            O:*) printf '%s\n' "${line#O:}" ;;
            E:*) printf '%s\n' "${line#E:}" >&2; rc=1 ;;
            *)   printf '%s\n' "$line" ;;
        esac
    done < "$out_file"

    exit "$rc"
}
