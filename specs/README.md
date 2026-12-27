# Exercise Specifications (v1)

Canonical black-box CLI contracts shared across all implementations (**Pure SQL / SQLite3**, **Zig**, and **Gleam**). Every implementation MUST produce byte-for-byte identical `stdout`, `stderr`, and process exit codes for all 5 exercises.

## Common Conventions

- **Invocation**: `<runner> <exercise> [args...]`
  - SQL: `./sql/run.sh <exercise> [args...]` (or individual `./sql/<dir>/run.sh [args...]`)
  - Zig: `./zig/zig-out/bin/efp <exercise> [args...]`
  - Gleam: `./gleam/efp <exercise> [args...]` (or `cd gleam && gleam run -- <exercise> [args...]`)
- **Exercises**: `01-io`, `02-validate-input`, `03-calculator`, `04-files`, `05-todo`
- **Exit Codes**:
  - `0` — success (results on `stdout`, empty `stderr`).
  - `1` — invalid input, usage error, domain error, or I/O error (descriptive error lines on `stderr`, empty `stdout`).
- **Line Endings**: LF (`\n`).
- **ASCII Whitespace**: Space (`0x20`), horizontal tab (`0x09`), line feed (`0x0A`), carriage return (`0x0D`).

---

## `01-io` — I/O and Processing

Reads a text value, trims surrounding ASCII whitespace, rejects empty input, and reports a greeting alongside character and word counts.

### Invocation
- `<runner> 01-io [<text>]`
- If 1 positional argument is given, process `<text>`.
- If 0 arguments are given, read all bytes from `stdin`.
- If more than 1 argument is given: exit `1`, stderr `Error: expected at most 1 argument`.

### Processing & Output
1. Trim leading and trailing ASCII whitespace (` `, `\t`, `\n`, `\r`).
2. If empty after trimming:
   - Exit `1`
   - Stderr: `Error: input must not be empty`
3. Otherwise exit `0` with 3 lines on `stdout`:
   ```text
   Hello, <trimmed>, nice to meet you!
   Characters: <codepoint_count>
   Words: <word_count>
   ```
   - `<codepoint_count>`: number of Unicode scalar values (codepoints) in `<trimmed>` (internal whitespace included).
   - `<word_count>`: number of maximal contiguous runs of non-ASCII-whitespace characters in `<trimmed>`.

---

## `02-validate-input` — Validate Input

Validates 4 employee record fields without short-circuiting so all validation errors are reported in a single pass.

### Invocation
- `<runner> 02-validate-input <first_name> <last_name> <zip_code> <employee_id>`
- If argument count is not 4: exit `1`, stderr `Error: expected 4 arguments: <first_name> <last_name> <zip_code> <employee_id>`.

### Validation Rules (evaluated in fixed order)
1. `first_name` (ASCII-trimmed):
   - Empty -> `first_name: must not be empty`
   - Fewer than 2 Unicode codepoints -> `first_name: must be at least 2 characters`
2. `last_name` (ASCII-trimmed):
   - Empty -> `last_name: must not be empty`
   - Fewer than 2 Unicode codepoints -> `last_name: must be at least 2 characters`
3. `zip_code` (exact, not trimmed):
   - Must be exactly 5 ASCII digits (`0-9`).
   - Otherwise -> `zip_code: must be exactly 5 digits`
4. `employee_id` (exact, not trimmed):
   - Must match `AA-1234` (2 ASCII uppercase letters `A-Z`, literal `-`, 4 ASCII digits `0-9`).
   - Otherwise -> `employee_id: must match AA-1234`

### Output
- 0 errors -> exit `0`, stdout: `OK`
- ≥1 errors -> exit `1`, stderr: one error line per failing field in the fixed order above.

---

## `03-calculator` — Simple Calculator

Evaluates an arithmetic expression with full operator precedence, grouping, unary signs, and normalized decimal output.

### Invocation
- `<runner> 03-calculator <expression>`
- If argument count is not 1: exit `1`, stderr `Error: expected 1 argument: <expression>`.

### Grammar
```ebnf
expr    := term ( ('+' | '-') term )*
term    := unary ( ('*' | '/') unary )*
unary   := ('-' | '+') unary | primary
primary := NUMBER | '(' expr ')'
```
- ASCII whitespace is skipped between tokens (not inside numbers).
- `NUMBER`: `[0-9]+(\.[0-9]+)?` or `\.[0-9]+`. Bare `.`, trailing dot (`5.`), or multiple dots (`1.2.3`) are invalid.
- Binary operators `+`, `-`, `*`, `/` are left-associative; `*`/`/` bind tighter than `+`/`-`.
- Unary `-` and `+` bind tighter than `*`/`/` and are right-associative (`--3` -> `3`, `2 * -3` -> `-6`, `-(2 + 3)` -> `-5`).
- Evaluation uses IEEE-754 double-precision (`f64`).

### Output Normalization & Errors
- Format finite results to 10 fractional decimal places, strip trailing `0`s and any trailing `.`, and normalize `-0` to `0` (e.g. `14`, `2.5`, `0.3`, `0.3333333333`, `-7`, `0`).
- Errors (exit `1`, stderr):
  - Whitespace-only / empty expression -> `Error: empty expression`
  - Division by `0` -> `Error: division by zero`
  - Non-finite result (`NaN`, `±Inf`) -> `Error: numeric overflow`
  - Syntax error, invalid character, unbalanced parentheses, empty `()`, missing operand -> `Error: invalid expression`

---

## `04-files` — Work with Files

Counts word frequencies in a text file and emits a deterministically sorted histogram.

### Invocation
- `<runner> 04-files <file_path>`
- If argument count is not 1: exit `1`, stderr `Error: expected 1 argument: <file_path>`.

### Processing & Output
1. Read all bytes from `<file_path>`. If the file is missing, unreadable, or a directory:
   - Exit `1`
   - Stderr: `Error: cannot read file: <file_path>`
2. Lowercase ASCII uppercase letters (`A-Z` -> `a-z`).
3. Extract all maximal contiguous runs of ASCII alphanumeric bytes (`a-z`, `0-9`); every other byte acts as a separator.
4. Aggregate occurrence counts per word and sort by `count DESC`, then `word ASC` (lexicographical ASCII order).
5. Exit `0` with one line per unique word on `stdout`:
   ```text
   <word>: <count>
   ```
   (An empty file or file with no alphanumeric characters produces empty `stdout` and exit `0`.)

---

## `05-todo` — Todo List

Persistent command-line todo manager backed by an implementation-managed store path.

### Invocation
- `<runner> 05-todo --store <path> add <text>`
- `<runner> 05-todo --store <path> list`
- `<runner> 05-todo --store <path> done <id>`
- `<runner> 05-todo --store <path> rm <id>`

### Persistence & IDs
- State persists across process invocations at `<path>`.
- IDs are positive integers starting at `1`, monotonically increasing, and never reused after `rm`.
- Calling `list` on a nonexistent store path (in an existing parent directory) succeeds and outputs `(empty)`.

### Commands & Output
1. `add <text>`:
   - Trim leading/trailing ASCII whitespace from `<text>`.
   - If empty -> exit `1`, stderr `Error: todo text must not be empty` (store unchanged).
   - Otherwise append item as incomplete, exit `0`, stdout: `Added #<id>: <trimmed_text>`
2. `list`:
   - If 0 items -> exit `0`, stdout: `(empty)`
   - Otherwise sort by `id ASC`, exit `0`, one line per item:
     - Incomplete: `[ ] #<id> <text>`
     - Completed: `[x] #<id> <text>`
3. `done <id>`:
   - `<id>` must be a base-10 positive integer (`^[0-9]+$` and `>= 1`). Otherwise exit `1`, stderr `Error: invalid todo id: <id>`.
   - If `<id>` does not exist -> exit `1`, stderr `Error: todo #<id> not found`.
   - Mark complete (idempotent), exit `0`, stdout: `Completed #<id>`.
4. `rm <id>`:
   - `<id>` must be a base-10 positive integer (`^[0-9]+$` and `>= 1`). Otherwise exit `1`, stderr `Error: invalid todo id: <id>`.
   - If `<id>` does not exist -> exit `1`, stderr `Error: todo #<id> not found`.
   - Remove item, exit `0`, stdout: `Removed #<id>`.
5. Usage / storage errors -> exit `1`, stderr starting with `Error: `.
