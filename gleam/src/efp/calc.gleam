import efp/io_ex
import efp/sys
import gleam/list
import gleam/result
import gleam/string

pub type CalcError {
  EmptyExpression
  InvalidExpression
  DivisionByZero
  NumericOverflow
}

type Token {
  Num(Float)
  Plus
  Minus
  Star
  Slash
  LParen
  RParen
}

pub fn evaluate(expr: String) -> Result(Float, CalcError) {
  case io_ex.trim_ascii_ws(expr) {
    "" -> Error(EmptyExpression)
    _ -> {
      use tokens <- result.try(tokenize(string.to_utf_codepoints(expr), []))
      use #(value, remaining) <- result.try(parse_expr(tokens))
      case remaining {
        [] -> Ok(value)
        _ -> Error(InvalidExpression)
      }
    }
  }
}

pub fn evaluate_formatted(expr: String) -> Result(String, CalcError) {
  use value <- result.try(evaluate(expr))
  sys.format_float_10(value)
  |> result.replace_error(NumericOverflow)
}

fn tokenize(
  cps: List(UtfCodepoint),
  acc: List(Token),
) -> Result(List(Token), CalcError) {
  case cps {
    [] -> Ok(list.reverse(acc))
    [cp, ..rest] -> {
      let code = string.utf_codepoint_to_int(cp)
      case code {
        32 | 9 | 10 | 13 -> tokenize(rest, acc)
        43 -> tokenize(rest, [Plus, ..acc])
        45 -> tokenize(rest, [Minus, ..acc])
        42 -> tokenize(rest, [Star, ..acc])
        47 -> tokenize(rest, [Slash, ..acc])
        40 -> tokenize(rest, [LParen, ..acc])
        41 -> tokenize(rest, [RParen, ..acc])
        n if { n >= 48 && n <= 57 } || n == 46 -> {
          use #(num, tail) <- result.try(scan_number(cps))
          tokenize(tail, [Num(num), ..acc])
        }
        _ -> Error(InvalidExpression)
      }
    }
  }
}

fn scan_number(
  cps: List(UtfCodepoint),
) -> Result(#(Float, List(UtfCodepoint)), CalcError) {
  let #(num_cps, tail) = take_number_cps(cps, [])
  let #(digits, dots, ends_with_dot) = inspect_num_cps(num_cps, 0, 0, False)
  case digits == 0 || dots > 1 || ends_with_dot {
    True -> Error(InvalidExpression)
    False -> {
      let text = string.from_utf_codepoints(num_cps)
      case sys.parse_float_safe(text) {
        Ok(val) -> Ok(#(val, tail))
        Error(Nil) -> Error(NumericOverflow)
      }
    }
  }
}

fn take_number_cps(
  cps: List(UtfCodepoint),
  acc: List(UtfCodepoint),
) -> #(List(UtfCodepoint), List(UtfCodepoint)) {
  case cps {
    [cp, ..rest] -> {
      let n = string.utf_codepoint_to_int(cp)
      case { n >= 48 && n <= 57 } || n == 46 {
        True -> take_number_cps(rest, [cp, ..acc])
        False -> #(list.reverse(acc), cps)
      }
    }
    [] -> #(list.reverse(acc), [])
  }
}

fn inspect_num_cps(
  cps: List(UtfCodepoint),
  digits: Int,
  dots: Int,
  last_dot: Bool,
) -> #(Int, Int, Bool) {
  case cps {
    [] -> #(digits, dots, last_dot)
    [cp, ..rest] ->
      case string.utf_codepoint_to_int(cp) {
        46 -> inspect_num_cps(rest, digits, dots + 1, True)
        _ -> inspect_num_cps(rest, digits + 1, dots, False)
      }
  }
}

fn parse_expr(tokens: List(Token)) -> Result(#(Float, List(Token)), CalcError) {
  use #(lhs, rest) <- result.try(parse_term(tokens))
  parse_expr_tail(lhs, rest)
}

fn parse_expr_tail(
  acc: Float,
  tokens: List(Token),
) -> Result(#(Float, List(Token)), CalcError) {
  case tokens {
    [Plus, ..rest] -> {
      use #(rhs, tail) <- result.try(parse_term(rest))
      use next <- result.try(
        sys.safe_add(acc, rhs) |> result.replace_error(NumericOverflow),
      )
      parse_expr_tail(next, tail)
    }
    [Minus, ..rest] -> {
      use #(rhs, tail) <- result.try(parse_term(rest))
      use next <- result.try(
        sys.safe_sub(acc, rhs) |> result.replace_error(NumericOverflow),
      )
      parse_expr_tail(next, tail)
    }
    _ -> Ok(#(acc, tokens))
  }
}

fn parse_term(tokens: List(Token)) -> Result(#(Float, List(Token)), CalcError) {
  use #(lhs, rest) <- result.try(parse_unary(tokens))
  parse_term_tail(lhs, rest)
}

fn parse_term_tail(
  acc: Float,
  tokens: List(Token),
) -> Result(#(Float, List(Token)), CalcError) {
  case tokens {
    [Star, ..rest] -> {
      use #(rhs, tail) <- result.try(parse_unary(rest))
      use next <- result.try(
        sys.safe_mul(acc, rhs) |> result.replace_error(NumericOverflow),
      )
      parse_term_tail(next, tail)
    }
    [Slash, ..rest] -> {
      use #(rhs, tail) <- result.try(parse_unary(rest))
      case rhs == 0.0 {
        True -> Error(DivisionByZero)
        False -> {
          use next <- result.try(
            sys.safe_div(acc, rhs) |> result.replace_error(NumericOverflow),
          )
          parse_term_tail(next, tail)
        }
      }
    }
    _ -> Ok(#(acc, tokens))
  }
}

fn parse_unary(
  tokens: List(Token),
) -> Result(#(Float, List(Token)), CalcError) {
  case tokens {
    [Minus, ..rest] -> {
      use #(val, tail) <- result.try(parse_unary(rest))
      Ok(#(0.0 -. val, tail))
    }
    [Plus, ..rest] -> parse_unary(rest)
    _ -> parse_primary(tokens)
  }
}

fn parse_primary(
  tokens: List(Token),
) -> Result(#(Float, List(Token)), CalcError) {
  case tokens {
    [Num(n), ..rest] -> Ok(#(n, rest))
    [LParen, ..rest] -> {
      use #(inner, after_inner) <- result.try(parse_expr(rest))
      case after_inner {
        [RParen, ..tail] -> Ok(#(inner, tail))
        _ -> Error(InvalidExpression)
      }
    }
    _ -> Error(InvalidExpression)
  }
}
