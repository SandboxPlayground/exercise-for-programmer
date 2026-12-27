#!/usr/bin/env python3
"""Shared black-box contract test matrix for exercise-for-programmer.

Verifies all 5 exercises across Pure SQL (SQLite3), Zig, and Gleam produce
byte-for-byte identical stdout, stderr, and exit codes. Zero third-party deps.
"""

from __future__ import annotations

import os
import subprocess
import tempfile
import unittest
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

ALL_LANGS = ("sql", "zig", "gleam")


@dataclass(frozen=True)
class RunResult:
    returncode: int
    stdout: str
    stderr: str


def selected_langs() -> tuple[str, ...]:
    raw = os.environ.get("EFP_LANGS", "").strip()
    if not raw:
        return ALL_LANGS
    langs = tuple(item.strip() for item in raw.split(",") if item.strip())
    invalid = [lang for lang in langs if lang not in ALL_LANGS]
    if invalid:
        raise ValueError(f"Unsupported EFP_LANGS entries: {invalid}")
    return langs


def runner_cmd(lang: str) -> list[str]:
    if lang == "sql":
        path = ROOT / "sql" / "run.sh"
    elif lang == "zig":
        path = ROOT / "zig" / "zig-out" / "bin" / "efp"
    elif lang == "gleam":
        path = ROOT / "gleam" / "efp"
    else:
        raise ValueError(f"Unknown language: {lang}")

    if not path.exists():
        raise AssertionError(
            f"Runner for '{lang}' not found at {path}. Build it before running tests."
        )
    return [str(path)]


def invoke(
    lang: str,
    args: list[str],
    *,
    stdin: str | None = None,
) -> RunResult:
    proc = subprocess.run(
        runner_cmd(lang) + args,
        input=stdin,
        text=True,
        capture_output=True,
        check=False,
        timeout=15,
    )
    return RunResult(
        returncode=proc.returncode,
        stdout=proc.stdout,
        stderr=proc.stderr,
    )


class ContractMatrixTest(unittest.TestCase):
    langs: tuple[str, ...] = ALL_LANGS

    @classmethod
    def setUpClass(cls) -> None:
        cls.langs = selected_langs()
        # Fail fast if any selected runner binary/script is missing.
        for lang in cls.langs:
            runner_cmd(lang)

    def assert_all_langs(
        self,
        args: list[str],
        *,
        expected_rc: int,
        expected_stdout: str = "",
        expected_stderr: str = "",
        stdin: str | None = None,
    ) -> None:
        results: dict[str, RunResult] = {}
        for lang in self.langs:
            with self.subTest(lang=lang, args=args):
                res = invoke(lang, args, stdin=stdin)
                results[lang] = res
                self.assertEqual(
                    res.returncode,
                    expected_rc,
                    f"[{lang}] exit code mismatch for {args!r}\n"
                    f"stdout={res.stdout!r}\nstderr={res.stderr!r}",
                )
                self.assertEqual(
                    res.stdout,
                    expected_stdout,
                    f"[{lang}] stdout mismatch for {args!r}",
                )
                self.assertEqual(
                    res.stderr,
                    expected_stderr,
                    f"[{lang}] stderr mismatch for {args!r}",
                )

        # Cross-language byte-for-byte parity check when running >1 language.
        if len(results) > 1:
            baseline_lang = self.langs[0]
            baseline = results[baseline_lang]
            for lang in self.langs[1:]:
                self.assertEqual(
                    results[lang],
                    baseline,
                    f"Parity mismatch between {baseline_lang} and {lang} for {args!r}",
                )

    # ------------------------------------------------------------------
    # Exercise 01: 01-io
    # ------------------------------------------------------------------
    def test_01_io_arg_and_whitespace(self) -> None:
        self.assert_all_langs(
            ["01-io", "  Ada   Lovelace\t\n "],
            expected_rc=0,
            expected_stdout=(
                "Hello, Ada   Lovelace, nice to meet you!\n"
                "Characters: 14\n"
                "Words: 2\n"
            ),
        )

    def test_01_io_stdin_and_unicode(self) -> None:
        self.assert_all_langs(
            ["01-io"],
            stdin="  café 🌍\n",
            expected_rc=0,
            expected_stdout=(
                "Hello, café 🌍, nice to meet you!\n"
                "Characters: 6\n"
                "Words: 2\n"
            ),
        )

    def test_01_io_multiline_and_special_chars(self) -> None:
        self.assert_all_langs(
            ["01-io", "  O'Brien\nE:not-err\t\"Co\"  "],
            expected_rc=0,
            expected_stdout=(
                "Hello, O'Brien\nE:not-err\t\"Co\", nice to meet you!\n"
                "Characters: 22\n"
                "Words: 3\n"
            ),
        )

    def test_01_io_errors(self) -> None:
        self.assert_all_langs(
            ["01-io", ""],
            expected_rc=1,
            expected_stderr="Error: input must not be empty\n",
        )
        self.assert_all_langs(
            ["01-io"],
            stdin=" \t\r\n ",
            expected_rc=1,
            expected_stderr="Error: input must not be empty\n",
        )
        self.assert_all_langs(
            ["01-io", "one", "two"],
            expected_rc=1,
            expected_stderr="Error: expected at most 1 argument\n",
        )

    # ------------------------------------------------------------------
    # Exercise 02: 02-validate-input
    # ------------------------------------------------------------------
    def test_02_validate_valid_records(self) -> None:
        self.assert_all_langs(
            ["02-validate-input", "Ada", "Lovelace", "94107", "AL-1843"],
            expected_rc=0,
            expected_stdout="OK\n",
        )
        self.assert_all_langs(
            ["02-validate-input", " Éa ", " Li ", "00000", "ZZ-0000"],
            expected_rc=0,
            expected_stdout="OK\n",
        )

    def test_02_validate_collects_all_errors(self) -> None:
        self.assert_all_langs(
            ["02-validate-input", "A", "   ", "1234", "aa-1234"],
            expected_rc=1,
            expected_stderr=(
                "first_name: must be at least 2 characters\n"
                "last_name: must not be empty\n"
                "zip_code: must be exactly 5 digits\n"
                "employee_id: must match AA-1234\n"
            ),
        )
        self.assert_all_langs(
            ["02-validate-input", "", "B", "1234a", "A1-1234"],
            expected_rc=1,
            expected_stderr=(
                "first_name: must not be empty\n"
                "last_name: must be at least 2 characters\n"
                "zip_code: must be exactly 5 digits\n"
                "employee_id: must match AA-1234\n"
            ),
        )

    def test_02_validate_edge_cases(self) -> None:
        # 1 Unicode codepoint (2 UTF-8 bytes) must still fail min length 2.
        self.assert_all_langs(
            ["02-validate-input", "é", "Li", "94107", "AB-1234"],
            expected_rc=1,
            expected_stderr="first_name: must be at least 2 characters\n",
        )
        # Leading/trailing whitespace must NOT be trimmed on zip or employee_id.
        self.assert_all_langs(
            ["02-validate-input", "Ada", "Li", " 94107", "AB-1234 "],
            expected_rc=1,
            expected_stderr=(
                "zip_code: must be exactly 5 digits\n"
                "employee_id: must match AA-1234\n"
            ),
        )
        # Arity check.
        self.assert_all_langs(
            ["02-validate-input", "Ada", "Lovelace", "94107"],
            expected_rc=1,
            expected_stderr=(
                "Error: expected 4 arguments: "
                "<first_name> <last_name> <zip_code> <employee_id>\n"
            ),
        )

    # ------------------------------------------------------------------
    # Exercise 03: 03-calculator
    # ------------------------------------------------------------------
    def test_03_calculator_valid_expressions(self) -> None:
        cases = [
            ("2 + 3 * 4", "14"),
            ("(2 + 3) * 4", "20"),
            ("10 - 3 - 2", "5"),
            ("24 / 6 / 2", "2"),
            ("((1 + 2) * (3 + 4)) / 3", "7"),
            ("10 / 4", "2.5"),
            ("0.1 + 0.2", "0.3"),
            ("1 / 3", "0.3333333333"),
            ("2 / 3", "0.6666666667"),
            (".5 + .5", "1"),
            ("100 / 1", "100"),
            ("-3", "-3"),
            ("--3", "3"),
            ("+5", "5"),
            ("-(2 + 3) * 4", "-20"),
            ("2 * -3", "-6"),
            ("10 - -3", "13"),
            ("- ( - 5 )", "5"),
            ("2 + + 3", "5"),
            ("0 * -5", "0"),
            ("-0", "0"),
        ]
        for expr, expected in cases:
            self.assert_all_langs(
                ["03-calculator", expr],
                expected_rc=0,
                expected_stdout=f"{expected}\n",
            )

    def test_03_calculator_errors(self) -> None:
        for empty in ("", "   \t\n "):
            self.assert_all_langs(
                ["03-calculator", empty],
                expected_rc=1,
                expected_stderr="Error: empty expression\n",
            )

        for div_zero in ("1 / 0", "10 / (3 - 3)", "5 / 0.0"):
            self.assert_all_langs(
                ["03-calculator", div_zero],
                expected_rc=1,
                expected_stderr="Error: division by zero\n",
            )

        syntax_errors = [
            "(1 + 2",
            "1 + 2)",
            "()",
            "1 2",
            "2(3)",
            "(1)(2)",
            "1 + * 2",
            "* 2",
            "1 +",
            "-",
            "1.2.3",
            "5.",
            ".",
            "2 + a",
        ]
        for bad in syntax_errors:
            self.assert_all_langs(
                ["03-calculator", bad],
                expected_rc=1,
                expected_stderr="Error: invalid expression\n",
            )

        big = "1" + ("0" * 200)
        for overflow_expr in (f"{big} * {big}", f"{big} * {big} + 1"):
            self.assert_all_langs(
                ["03-calculator", overflow_expr],
                expected_rc=1,
                expected_stderr="Error: numeric overflow\n",
            )

        self.assert_all_langs(
            ["03-calculator"],
            expected_rc=1,
            expected_stderr="Error: expected 1 argument: <expression>\n",
        )

    # ------------------------------------------------------------------
    # Exercise 04: 04-files
    # ------------------------------------------------------------------
    def test_04_files_word_frequencies(self) -> None:
        with tempfile.TemporaryDirectory(prefix="efp-files-") as tmpdir:
            tmp = Path(tmpdir)

            sample = tmp / "sample.txt"
            sample.write_text(
                "Badger, badger! Mushroom... badger's 2nd 2nd\n",
                encoding="utf-8",
            )
            self.assert_all_langs(
                ["04-files", str(sample)],
                expected_rc=0,
                expected_stdout="badger: 3\n2nd: 2\nmushroom: 1\ns: 1\n",
            )

            ties = tmp / "ties.txt"
            ties.write_text("zeta alpha beta ALPHA beta ZETA\n", encoding="utf-8")
            self.assert_all_langs(
                ["04-files", str(ties)],
                expected_rc=0,
                expected_stdout="alpha: 2\nbeta: 2\nzeta: 2\n",
            )

            utf8_sep = tmp / "utf8.txt"
            utf8_sep.write_text("Café café NAÏVE", encoding="utf-8")
            self.assert_all_langs(
                ["04-files", str(utf8_sep)],
                expected_rc=0,
                expected_stdout="caf: 2\nna: 1\nve: 1\n",
            )

            empty = tmp / "empty.txt"
            empty.write_text("", encoding="utf-8")
            self.assert_all_langs(
                ["04-files", str(empty)],
                expected_rc=0,
                expected_stdout="",
            )

            punct = tmp / "punct.txt"
            punct.write_text("!!! --- \n\t ...", encoding="utf-8")
            self.assert_all_langs(
                ["04-files", str(punct)],
                expected_rc=0,
                expected_stdout="",
            )

            missing = tmp / "does-not-exist.txt"
            self.assert_all_langs(
                ["04-files", str(missing)],
                expected_rc=1,
                expected_stderr=f"Error: cannot read file: {missing}\n",
            )

            self.assert_all_langs(
                ["04-files", str(tmp)],
                expected_rc=1,
                expected_stderr=f"Error: cannot read file: {tmp}\n",
            )

        self.assert_all_langs(
            ["04-files"],
            expected_rc=1,
            expected_stderr="Error: expected 1 argument: <file_path>\n",
        )

    # ------------------------------------------------------------------
    # Exercise 05: 05-todo
    # ------------------------------------------------------------------
    def test_05_todo_persistent_lifecycle_and_errors(self) -> None:
        with tempfile.TemporaryDirectory(prefix="efp-todo-") as tmpdir:
            tmp = Path(tmpdir)
            stores = {lang: str(tmp / f"{lang}.store") for lang in self.langs}

            def step(
                cmd_args: list[str],
                *,
                expected_rc: int,
                expected_stdout: str = "",
                expected_stderr: str = "",
            ) -> None:
                results: dict[str, RunResult] = {}
                for lang in self.langs:
                    full_args = ["05-todo", "--store", stores[lang]] + cmd_args
                    with self.subTest(lang=lang, cmd=cmd_args):
                        res = invoke(lang, full_args)
                        results[lang] = res
                        self.assertEqual(res.returncode, expected_rc)
                        self.assertEqual(res.stdout, expected_stdout)
                        self.assertEqual(res.stderr, expected_stderr)
                if len(results) > 1:
                    base = results[self.langs[0]]
                    for lang in self.langs[1:]:
                        self.assertEqual(results[lang], base)

            # Empty initial list
            step(["list"], expected_rc=0, expected_stdout="(empty)\n")

            # Empty text rejected without mutating store or ID counter
            step(
                ["add", "   \t\n "],
                expected_rc=1,
                expected_stderr="Error: todo text must not be empty\n",
            )
            step(["list"], expected_rc=0, expected_stdout="(empty)\n")

            # Add items including quotes, tabs, and backslashes
            step(
                ["add", "  Buy milk & 'eggs'  "],
                expected_rc=0,
                expected_stdout="Added #1: Buy milk & 'eggs'\n",
            )
            step(
                ["add", "Walk\tdog \\ fast"],
                expected_rc=0,
                expected_stdout="Added #2: Walk\tdog \\ fast\n",
            )
            step(
                ["list"],
                expected_rc=0,
                expected_stdout="[ ] #1 Buy milk & 'eggs'\n[ ] #2 Walk\tdog \\ fast\n",
            )

            # Done (and idempotency)
            step(["done", "1"], expected_rc=0, expected_stdout="Completed #1\n")
            step(["done", "1"], expected_rc=0, expected_stdout="Completed #1\n")

            # Remove #2, then add another item -> ID must be #3 (monotonic, never reused)
            step(["rm", "2"], expected_rc=0, expected_stdout="Removed #2\n")
            step(
                ["add", "Read book"],
                expected_rc=0,
                expected_stdout="Added #3: Read book\n",
            )
            step(
                ["list"],
                expected_rc=0,
                expected_stdout="[x] #1 Buy milk & 'eggs'\n[ ] #3 Read book\n",
            )

            # Nonexistent & invalid IDs
            step(
                ["done", "99"],
                expected_rc=1,
                expected_stderr="Error: todo #99 not found\n",
            )
            step(
                ["rm", "2"],
                expected_rc=1,
                expected_stderr="Error: todo #2 not found\n",
            )
            for bad_id in ("", "0", "-1", "abc", "1000000000000000000"):
                step(
                    ["done", bad_id],
                    expected_rc=1,
                    expected_stderr=f"Error: invalid todo id: {bad_id}\n",
                )
                step(
                    ["rm", bad_id],
                    expected_rc=1,
                    expected_stderr=f"Error: invalid todo id: {bad_id}\n",
                )

            # Delete remaining items -> back to (empty)
            step(["rm", "1"], expected_rc=0, expected_stdout="Removed #1\n")
            step(["rm", "3"], expected_rc=0, expected_stdout="Removed #3\n")
            step(["list"], expected_rc=0, expected_stdout="(empty)\n")

            # Unwritable parent directory
            bad_store = str(tmp / "no_such_dir" / "store.db")
            self.assert_all_langs(
                ["05-todo", "--store", bad_store, "add", "Test"],
                expected_rc=1,
                expected_stderr=f"Error: cannot access store: {bad_store}\n",
            )

            # Usage errors
            self.assert_all_langs(
                ["05-todo", "list"],
                expected_rc=1,
                expected_stderr="Error: usage: 05-todo --store <path> <add|list|done|rm> [arg]\n",
            )
            step(
                ["bogus"],
                expected_rc=1,
                expected_stderr="Error: unknown todo command: bogus\n",
            )

    # ------------------------------------------------------------------
    # Top-level dispatcher + direct SQL runner sanity
    # ------------------------------------------------------------------
    def test_dispatcher_errors(self) -> None:
        self.assert_all_langs(
            [],
            expected_rc=1,
            expected_stderr=(
                "Error: expected exercise name "
                "(01-io, 02-validate-input, 03-calculator, 04-files, 05-todo)\n"
            ),
        )
        self.assert_all_langs(
            ["99-unknown"],
            expected_rc=1,
            expected_stderr="Error: unknown exercise: 99-unknown\n",
        )

    def test_sql_direct_exercise_runners(self) -> None:
        if "sql" not in self.langs:
            return
        with tempfile.TemporaryDirectory(prefix="efp-sql-direct-") as tmpdir:
            tmp = Path(tmpdir)
            sample = tmp / "words.txt"
            sample.write_text("Go zig gleam zig\n", encoding="utf-8")
            db = tmp / "todo.db"

            direct_cases = [
                (
                    ROOT / "sql" / "01_io" / "run.sh",
                    ["Ada"],
                    "Hello, Ada, nice to meet you!\nCharacters: 3\nWords: 1\n",
                ),
                (
                    ROOT / "sql" / "02_validate_input" / "run.sh",
                    ["Ada", "Lovelace", "94107", "AL-1843"],
                    "OK\n",
                ),
                (
                    ROOT / "sql" / "03_calculator" / "run.sh",
                    ["2 + 3 * 4"],
                    "14\n",
                ),
                (
                    ROOT / "sql" / "04_files" / "run.sh",
                    [str(sample)],
                    "zig: 2\ngleam: 1\ngo: 1\n",
                ),
                (
                    ROOT / "sql" / "05_todo" / "run.sh",
                    ["--store", str(db), "add", "Direct check"],
                    "Added #1: Direct check\n",
                ),
                (
                    ROOT / "sql" / "05_todo" / "run.sh",
                    ["--store", str(db), "list"],
                    "[ ] #1 Direct check\n",
                ),
            ]
            for script, args, expected_out in direct_cases:
                proc = subprocess.run(
                    [str(script)] + args,
                    text=True,
                    capture_output=True,
                    check=False,
                    timeout=15,
                )
                self.assertEqual(proc.returncode, 0, f"{script} failed: {proc.stderr}")
                self.assertEqual(proc.stdout, expected_out)
                self.assertEqual(proc.stderr, "")


if __name__ == "__main__":
    unittest.main()
