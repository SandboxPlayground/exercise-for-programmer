# AGENTS.md — Contributor & Agent Engineering Guide

Repository handbook for maintaining and extending `exercise-for-programmer`.

## Directory Map

```text
.
├── specs/README.md                 # Canonical CLI, stdout, stderr, and exit-code contracts (source of truth)
├── sql/                            # Pure SQLite3 implementations
│   ├── _lib/run_sql.sh             # Thin POSIX sh FFI marshaler (hex-binds _params, routes O:/E: lines)
│   ├── run.sh                      # Thin CLI dispatcher (`./sql/run.sh <exercise> [args...]`)
│   ├── 01_io/{solution.sql,run.sh}
│   ├── 02_validate_input/{solution.sql,run.sh}
│   ├── 03_calculator/{solution.sql,run.sh}
│   ├── 04_files/{solution.sql,run.sh}
│   └── 05_todo/{solution.sql,run.sh}
├── zig/                            # Zig 0.17.1 package (zero third-party deps)
│   ├── build.zig / build.zig.zon
│   └── src/{root.zig,main.zig,io.zig,validate.zig,calc.zig,files.zig,todo.zig}
├── gleam/                          # Gleam 1.19.2 package (gleam_stdlib + gleeunit + minimal sys_ffi.erl)
│   ├── gleam.toml / manifest.toml
│   ├── src/{efp.gleam,sys_ffi.erl,efp/{sys,io_ex,validate,calc,files,todo_list}.gleam}
│   └── test/{efp,io_ex,validate,calc,files,todo_list}_test.gleam
├── tests/
│   └── test_contract_matrix.py     # Shared 5x3 black-box parity suite (Python 3 stdlib unittest)
├── Makefile                        # Build & verification targets
└── .github/workflows/ci.yml        # CI running `make verify`
```

## Non-Negotiable Invariants

1. **Specs are the single source of truth**: Every implementation MUST match [`specs/README.md`](specs/README.md) byte-for-byte on `stdout`, `stderr`, and exit codes (`0` or `1`).
2. **Zero business logic in SQL shell wrappers**:
   - `sql/_lib/run_sql.sh` and `sql/*/run.sh` may ONLY validate CLI argument arity, hex-marshal raw arguments/stdin (`od -v -An -tx1` — always include `-v` so repeated 16-byte blocks are not collapsed into `*`!), invoke `sqlite3`, and route `O:`/`E:` prefixed lines to `stdout`/`stderr`.
   - All trimming, validation, tokenization, parsing, arithmetic, sorting, formatting, and persistence MUST live inside `solution.sql`.
   - Never shell out to Python/awk/bc/eval from SQL wrappers.
   - Multi-line SQL outputs MUST escape embedded `\n` (`replace(line, char(10), char(10) || 'O:')`) so line-routing remains injection-proof.
   - In `sql/04_files/solution.sql`, keep `loaded` / `content` marked `AS MATERIALIZED` and index into `raw_blob` (`substr(blob, pos, 1)` is `O(1)` vs `O(N)` UTF-8 text indexing).
3. **Output & Type Normalization Rules**:
   - **Whitespace**: ASCII whitespace only (` `, `\t`, `\n`, `\r`) — never locale- or Unicode-dependent trimming.
   - **Character counts (`01-io`, `02-validate-input`)**: Unicode scalar values (codepoints), NOT UTF-8 byte length and NOT grapheme clusters.
   - **Calculator formatting (`03-calculator`)**: IEEE-754 `f64`, formatted to 10 decimal places, stripping trailing `0`s and trailing `.`, normalizing `-0` to `0`. Overflow (`NaN`/`±Inf`, or Erlang `badarith`) MUST exit `1` with `Error: numeric overflow`.
   - **Word tokenization (`04-files`)**: ASCII uppercase `A-Z` lowercased to `a-z`; maximal `[a-z0-9]` byte runs; sorted by `count DESC, word ASC`.
   - **Todo IDs (`05-todo`)**: Positive base-10 integers (`1..999_999_999_999_999_999`, digits only), monotonically increasing and never reused after `rm`.
4. **Zig 0.17.1 conventions**:
   - Use modern `std.process.Init`, `std.Io`, `std.Io.Dir`, `std.Io.File.{Reader,Writer}`, and unmanaged `std.ArrayList(T) = .empty`.
   - Every allocation tested under `std.testing.allocator` must pass with zero leaks.
5. **Gleam 1.19.2 conventions**:
   - Keep pure domain logic in `gleam/src/efp/*.gleam`; keep `gleam/src/sys_ffi.erl` strictly minimal (OS/VM I/O + safe float arithmetic catching `badarith`).
   - Note that `todo` is a reserved keyword in Gleam, hence module name `efp/todo_list`.

## Adding a New Exercise (e.g., `06-<slug>`)

1. Define the exact CLI contract, stdout/stderr, and exit codes in `specs/README.md`.
2. Add Pure SQL solution in `sql/06_<slug>/{solution.sql,run.sh}` and register `06-<slug>` in `sql/run.sh`.
3. Add Zig module `zig/src/<slug>.zig` with unit tests, re-export in `zig/src/root.zig`, and wire subcommand in `zig/src/main.zig`.
4. Add Gleam module `gleam/src/efp/<slug>.gleam`, unit tests in `gleam/test/<slug>_test.gleam`, and wire subcommand in `gleam/src/efp.gleam`.
5. Add comprehensive black-box contract & edge-case tests in `tests/test_contract_matrix.py`.
6. Run `make verify` and confirm 100% pass with 0 warnings and 0 skipped tests.

## Adding a 4th Language (e.g., Rust / OCaml / Forth)

1. Create `<lang>/` exposing a single CLI entrypoint accepting `<exercise> [args...]` per `specs/README.md`.
2. Add build/test targets (`build-<lang>`, `test-<lang>`) to `Makefile` and wire them into `build` and `verify`.
3. Add `"<lang>"` to `ALL_LANGS` and `runner_cmd()` in `tests/test_contract_matrix.py`.
4. Install the toolchain in `.github/workflows/ci.yml` and run `make verify`.

## Verification Commands

```sh
make verify       # Full check: fmt-check + Zig unit tests + Gleam unit tests + 5x3 contract matrix
make fmt-check    # Formatting & shell syntax check (`zig fmt`, `gleam format`, `sh -n`)
make test-zig     # Native Zig unit tests (`zig build test`)
make test-gleam   # Native Gleam unit tests (`gleam test`)
make test-sql     # Black-box contract suite for Pure SQL only
make test-matrix  # Build Zig & Gleam binaries and run full 5x3 parity matrix
```
