# exercise-for-programmer

[![CI](https://github.com/SandboxPlayground/exercise-for-programmer/actions/workflows/ci.yml/badge.svg)](https://github.com/SandboxPlayground/exercise-for-programmer/actions/workflows/ci.yml)

Inspired by Pragmatic Bookshelf's [*Exercises for Programmers*](https://pragprog.com/titles/bhwb/exercises-for-programmers/) — five classic programming themes implemented side-by-side in **three contrasting, unfamiliar/noteworthy languages** under one strict rule from 2016:

> *Do not use any language you already master — pick something new and noteworthy to try, or even use SQL to implement it.*

Every implementation conforms to the canonical black-box CLI specifications in [`specs/README.md`](specs/README.md) and is verified for **byte-for-byte identical `stdout`, `stderr`, and exit codes** across all 15 `(exercise, language)` pairs by a zero-dependency shared contract test harness.

## 5×3 Implementation Matrix

| Exercise | Theme | Pure SQL (SQLite3) | Zig (`0.17.1`) | Gleam (`1.19.2`) |
| --- | --- | --- | --- | --- |
| `01-io` | I/O & Processing | [`sql/01_io/`](sql/01_io/solution.sql) | [`zig/src/io.zig`](zig/src/io.zig) | [`gleam/src/efp/io_ex.gleam`](gleam/src/efp/io_ex.gleam) |
| `02-validate-input` | Multi-Error Validation | [`sql/02_validate_input/`](sql/02_validate_input/solution.sql) | [`zig/src/validate.zig`](zig/src/validate.zig) | [`gleam/src/efp/validate.gleam`](gleam/src/efp/validate.gleam) |
| `03-calculator` | Arithmetic Parser & Evaluator | [`sql/03_calculator/`](sql/03_calculator/solution.sql) | [`zig/src/calc.zig`](zig/src/calc.zig) | [`gleam/src/efp/calc.gleam`](gleam/src/efp/calc.gleam) |
| `04-files` | Word Frequency Counter | [`sql/04_files/`](sql/04_files/solution.sql) | [`zig/src/files.zig`](zig/src/files.zig) | [`gleam/src/efp/files.gleam`](gleam/src/efp/files.gleam) |
| `05-todo` | Persistent Todo CLI | [`sql/05_todo/`](sql/05_todo/solution.sql) | [`zig/src/todo.zig`](zig/src/todo.zig) | [`gleam/src/efp/todo_list.gleam`](gleam/src/efp/todo_list.gleam) |

## Quick Start

### Prerequisites
- `sqlite3` (3.35+ with CLI `readfile()` support)
- `zig` `0.17.1`
- `gleam` `1.19.2` + Erlang/OTP
- `python3` (stdlib only, for the shared black-box contract matrix)

### Build & Verify Everything
```sh
make verify
```

Individual targets:
- `make test-sql` — run the shared black-box contract suite against Pure SQL
- `make test-zig` — run native Zig unit tests (`zig build test`)
- `make test-gleam` — run native Gleam unit tests (`gleam test`)
- `make test-matrix` — build Zig + Gleam binaries and run the full 5×3 parity suite

### Running Each Language

```sh
# Build native binaries first (SQL needs no build step)
make build

# Pure SQL (SQLite3)
./sql/run.sh 01-io "  Ada Lovelace  "
./sql/run.sh 02-validate-input "Ada" "Lovelace" "94107" "AL-1843"
./sql/run.sh 03-calculator "-(2 + 3) * 4 + 10 / 4"
./sql/run.sh 04-files README.md
./sql/run.sh 05-todo --store /tmp/sql.db add "Ship v1"

# Zig 0.17.1
./zig/zig-out/bin/efp 03-calculator "-(2 + 3) * 4 + 10 / 4"

# Gleam 1.19.2 (compiled Erlang escript)
./gleam/efp 03-calculator "-(2 + 3) * 4 + 10 / 4"
```

## Paradigm Comparison: Pure SQL vs Zig vs Gleam

Implementing the exact same five problems across a relational query engine, a manual-memory systems language, and a strict ML-family BEAM language surfaces sharp, concrete engineering trade-offs:

1. **Where each paradigm shines effortlessly**:
   - **Pure SQL (SQLite3)** turns `02-validate-input` (set-based non-short-circuiting `UNION ALL` error collection) and `05-todo` (ACID transactions, `AUTOINCREMENT`, `CHECK` constraints, `ORDER BY`) into declarative statements with zero storage serialization code.
   - **Zig** gives zero-allocation stack structs (`ValidationResult` in `02-validate-input`), direct byte-slice scanning (`04-files`), explicit `std.Io` + `Allocator` injection, and compile-time leak detection in `std.testing.allocator` with sub-millisecond startup.
   - **Gleam** makes parsers (`03-calculator`) and state transitions (`05-todo`) read like algebra: exhaustive `case` matching on `Result` and custom sum types (`CalcError`, `TodoError`), immutable transformations, and bit-array pattern matching (`<<byte:8, rest:bits>>`) for `04-files`.
2. **Where each paradigm pushes back**:
   - **Pure SQL** requires encoding stateful algorithms (`03-calculator`'s lexer, Shunting-Yard, and RPN evaluator) as `WITH RECURSIVE` state machines. Query planner details matter directly: in `04-files`, switching from UTF-8 `substr(TEXT, pos, 1)` to `O(1)` BLOB indexing plus `AS MATERIALIZED` on `readfile()` dropped runtime on an 11.5 KB input from `3.09s` to `0.039s` (**79× faster**).
   - **Zig** demands explicit memory lifecycle discipline (`defer` / `errdefer` for hash map keys and owned slices) and explicit `std.Io` wiring (`Io.File.Reader`/`Writer` buffers and flushing) even for small CLI tools.
   - **Gleam** keeps its standard library minimal and pure: OS primitives (`argv`, `stdin`, `stderr`, exit codes, raw file I/O) live in a tiny explicit Erlang FFI boundary (`sys_ffi.erl`), and BEAM's lack of IEEE-754 `Inf`/`NaN` means float overflow raises `badarith` unless explicitly caught at the FFI boundary.
3. **Why the shared black-box contract matrix matters**:
   - Subtle cross-language divergences surfaced immediately and were eliminated by contract: Unicode grapheme vs codepoint counts (`01-io` & `02-validate-input`), floating-point decimal rounding and `-0` normalization (`03-calculator`), ASCII-only vs Unicode lowercasing (`04-files`), and monotonic ID preservation across deletes (`05-todo`).

## License

MIT — see [`LICENSE`](LICENSE).
