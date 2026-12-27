import efp/calc
import efp/files
import efp/io_ex
import efp/sys
import efp/todo_list as todo_ex
import efp/validate
import gleam/bit_array
import gleam/int
import gleam/io
import gleam/list
import gleam/option.{None, Some}

pub fn main() -> Nil {
  let code = dispatch(sys.get_args())
  case code {
    0 -> Nil
    n -> sys.halt_code(n)
  }
}

fn dispatch(args: List(String)) -> Int {
  case args {
    [] -> {
      sys.eprintln(
        "Error: expected exercise name (01-io, 02-validate-input, 03-calculator, 04-files, 05-todo)",
      )
      1
    }
    ["01-io", ..rest] -> run_io(rest)
    ["02-validate-input", ..rest] -> run_validate(rest)
    ["03-calculator", ..rest] -> run_calc(rest)
    ["04-files", ..rest] -> run_files(rest)
    ["05-todo", ..rest] -> run_todo(rest)
    [other, ..] -> {
      sys.eprintln("Error: unknown exercise: " <> other)
      1
    }
  }
}

fn run_io(args: List(String)) -> Int {
  let raw_res = case args {
    [] -> Ok(sys.read_stdin())
    [text] -> Ok(text)
    _ -> Error("Error: expected at most 1 argument")
  }
  case raw_res {
    Error(msg) -> {
      sys.eprintln(msg)
      1
    }
    Ok(raw) ->
      case io_ex.analyze(raw) {
        Ok(summary) -> {
          io.println(io_ex.format_summary(summary))
          0
        }
        Error(io_ex.EmptyInput) -> {
          sys.eprintln("Error: input must not be empty")
          1
        }
      }
  }
}

fn run_validate(args: List(String)) -> Int {
  case args {
    [first, last, zip, emp_id] ->
      case validate.validate_employee(first, last, zip, emp_id) {
        Ok(Nil) -> {
          io.println("OK")
          0
        }
        Error(errs) -> {
          list.each(errs, sys.eprintln)
          1
        }
      }
    _ -> {
      sys.eprintln(
        "Error: expected 4 arguments: <first_name> <last_name> <zip_code> <employee_id>",
      )
      1
    }
  }
}

fn run_calc(args: List(String)) -> Int {
  case args {
    [expr] ->
      case calc.evaluate_formatted(expr) {
        Ok(formatted) -> {
          io.println(formatted)
          0
        }
        Error(calc.EmptyExpression) -> {
          sys.eprintln("Error: empty expression")
          1
        }
        Error(calc.DivisionByZero) -> {
          sys.eprintln("Error: division by zero")
          1
        }
        Error(calc.NumericOverflow) -> {
          sys.eprintln("Error: numeric overflow")
          1
        }
        Error(calc.InvalidExpression) -> {
          sys.eprintln("Error: invalid expression")
          1
        }
      }
    _ -> {
      sys.eprintln("Error: expected 1 argument: <expression>")
      1
    }
  }
}

fn run_files(args: List(String)) -> Int {
  case args {
    [path] ->
      case sys.read_file_bytes(path) {
        Error(_) -> {
          sys.eprintln("Error: cannot read file: " <> path)
          1
        }
        Ok(bytes) -> {
          let counts = files.count_words(bytes)
          case counts {
            [] -> 0
            _ -> {
              io.println(files.format_counts(counts))
              0
            }
          }
        }
      }
    _ -> {
      sys.eprintln("Error: expected 1 argument: <file_path>")
      1
    }
  }
}

fn run_todo(args: List(String)) -> Int {
  case args {
    ["--store", store_path, cmd, ..cmd_args] ->
      case load_store(store_path) {
        Error(_) -> {
          sys.eprintln("Error: cannot access store: " <> store_path)
          1
        }
        Ok(store) -> execute_todo(store_path, store, cmd, cmd_args)
      }
    _ -> {
      sys.eprintln(
        "Error: usage: 05-todo --store <path> <add|list|done|rm> [arg]",
      )
      1
    }
  }
}

fn load_store(path: String) -> Result(todo_ex.Store, Nil) {
  case sys.read_file_optional(path) {
    Error(_) -> Error(Nil)
    Ok(None) -> Ok(todo_ex.empty_store())
    Ok(Some(bytes)) ->
      case bit_array.to_string(bytes) {
        Error(Nil) -> Error(Nil)
        Ok(text) ->
          case todo_ex.parse(text) {
            Ok(store) -> Ok(store)
            Error(_) -> Error(Nil)
          }
      }
  }
}

fn execute_todo(
  store_path: String,
  store: todo_ex.Store,
  cmd: String,
  cmd_args: List(String),
) -> Int {
  case cmd, cmd_args {
    "list", [] -> {
      io.println(todo_ex.format_list(store))
      0
    }
    "list", _ -> {
      sys.eprintln("Error: list takes no additional arguments")
      1
    }
    "add", [raw_text] ->
      case todo_ex.add(store, raw_text) {
        Error(todo_ex.EmptyText) -> {
          sys.eprintln("Error: todo text must not be empty")
          1
        }
        Error(_) -> {
          sys.eprintln("Error: failed to add todo")
          1
        }
        Ok(#(next_store, item)) ->
          case sys.write_file(store_path, todo_ex.serialize(next_store)) {
            Error(_) -> {
              sys.eprintln("Error: cannot access store: " <> store_path)
              1
            }
            Ok(Nil) -> {
              io.println(
                "Added #" <> int.to_string(item.id) <> ": " <> item.text,
              )
              0
            }
          }
      }
    "add", _ -> {
      sys.eprintln("Error: add requires exactly 1 argument")
      1
    }
    "done", [raw_id] -> mutate_by_id(store_path, store, raw_id, True)
    "done", _ -> {
      sys.eprintln("Error: done requires exactly 1 argument")
      1
    }
    "rm", [raw_id] -> mutate_by_id(store_path, store, raw_id, False)
    "rm", _ -> {
      sys.eprintln("Error: rm requires exactly 1 argument")
      1
    }
    _, _ -> {
      sys.eprintln("Error: unknown todo command: " <> cmd)
      1
    }
  }
}

fn mutate_by_id(
  store_path: String,
  store: todo_ex.Store,
  raw_id: String,
  is_done: Bool,
) -> Int {
  case todo_ex.parse_id(raw_id) {
    Error(_) -> {
      sys.eprintln("Error: invalid todo id: " <> raw_id)
      1
    }
    Ok(id) -> {
      let res = case is_done {
        True -> todo_ex.mark_done(store, id)
        False -> todo_ex.remove(store, id)
      }
      case res {
        Error(todo_ex.NotFound) -> {
          sys.eprintln("Error: todo #" <> int.to_string(id) <> " not found")
          1
        }
        Error(_) -> 1
        Ok(next_store) ->
          case sys.write_file(store_path, todo_ex.serialize(next_store)) {
            Error(_) -> {
              sys.eprintln("Error: cannot access store: " <> store_path)
              1
            }
            Ok(Nil) -> {
              let prefix = case is_done {
                True -> "Completed #"
                False -> "Removed #"
              }
              io.println(prefix <> int.to_string(id))
              0
            }
          }
      }
    }
  }
}
