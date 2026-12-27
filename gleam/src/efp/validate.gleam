import efp/io_ex
import gleam/list
import gleam/string

fn is_ascii_digit(cp: UtfCodepoint) -> Bool {
  let n = string.utf_codepoint_to_int(cp)
  n >= 48 && n <= 57
}

fn is_ascii_upper(cp: UtfCodepoint) -> Bool {
  let n = string.utf_codepoint_to_int(cp)
  n >= 65 && n <= 90
}

fn is_valid_zip(zip_code: String) -> Bool {
  let cps = string.to_utf_codepoints(zip_code)
  list.length(cps) == 5 && list.all(cps, is_ascii_digit)
}

fn is_valid_employee_id(employee_id: String) -> Bool {
  case string.to_utf_codepoints(employee_id) {
    [a, b, dash, d1, d2, d3, d4] ->
      is_ascii_upper(a)
      && is_ascii_upper(b)
      && string.utf_codepoint_to_int(dash) == 45
      && is_ascii_digit(d1)
      && is_ascii_digit(d2)
      && is_ascii_digit(d3)
      && is_ascii_digit(d4)
    _ -> False
  }
}

pub fn validate_employee(
  first_name: String,
  last_name: String,
  zip_code: String,
  employee_id: String,
) -> Result(Nil, List(String)) {
  let fn_trimmed = io_ex.trim_ascii_ws(first_name)
  let fn_errs = case fn_trimmed {
    "" -> ["first_name: must not be empty"]
    _ ->
      case io_ex.count_codepoints(fn_trimmed) < 2 {
        True -> ["first_name: must be at least 2 characters"]
        False -> []
      }
  }

  let ln_trimmed = io_ex.trim_ascii_ws(last_name)
  let ln_errs = case ln_trimmed {
    "" -> ["last_name: must not be empty"]
    _ ->
      case io_ex.count_codepoints(ln_trimmed) < 2 {
        True -> ["last_name: must be at least 2 characters"]
        False -> []
      }
  }

  let zip_errs = case is_valid_zip(zip_code) {
    True -> []
    False -> ["zip_code: must be exactly 5 digits"]
  }

  let id_errs = case is_valid_employee_id(employee_id) {
    True -> []
    False -> ["employee_id: must match AA-1234"]
  }

  let all_errs = list.flatten([fn_errs, ln_errs, zip_errs, id_errs])
  case all_errs {
    [] -> Ok(Nil)
    errs -> Error(errs)
  }
}
