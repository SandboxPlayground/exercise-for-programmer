import efp/calc
import gleam/string

pub fn arithmetic_precedence_and_formatting_test() {
  assert calc.evaluate_formatted("2 + 3 * 4") == Ok("14")
  assert calc.evaluate_formatted("(2 + 3) * 4") == Ok("20")
  assert calc.evaluate_formatted("10 - 3 - 2") == Ok("5")
  assert calc.evaluate_formatted("24 / 6 / 2") == Ok("2")
  assert calc.evaluate_formatted("10 / 4") == Ok("2.5")
  assert calc.evaluate_formatted("0.1 + 0.2") == Ok("0.3")
  assert calc.evaluate_formatted("1 / 3") == Ok("0.3333333333")
  assert calc.evaluate_formatted("-3") == Ok("-3")
  assert calc.evaluate_formatted("--3") == Ok("3")
  assert calc.evaluate_formatted("-(2 + 3) * 4") == Ok("-20")
  assert calc.evaluate_formatted("2 * -3") == Ok("-6")
  assert calc.evaluate_formatted("10 - -3") == Ok("13")
  assert calc.evaluate_formatted(".5 + .5") == Ok("1")
  assert calc.evaluate_formatted("0 * -5") == Ok("0")
}

pub fn errors_and_overflow_test() {
  assert calc.evaluate_formatted("   ") == Error(calc.EmptyExpression)
  assert calc.evaluate_formatted("1 / 0") == Error(calc.DivisionByZero)
  assert calc.evaluate_formatted("1 / (2 - 2)") == Error(calc.DivisionByZero)
  assert calc.evaluate_formatted("(1 + 2") == Error(calc.InvalidExpression)
  assert calc.evaluate_formatted("1 + 2)") == Error(calc.InvalidExpression)
  assert calc.evaluate_formatted("()") == Error(calc.InvalidExpression)
  assert calc.evaluate_formatted("1 2") == Error(calc.InvalidExpression)
  assert calc.evaluate_formatted("1.2.3") == Error(calc.InvalidExpression)
  assert calc.evaluate_formatted("5.") == Error(calc.InvalidExpression)
  assert calc.evaluate_formatted("1 +") == Error(calc.InvalidExpression)
  assert calc.evaluate_formatted("2 + a") == Error(calc.InvalidExpression)

  let big = "1" <> string.repeat("0", 200)
  assert calc.evaluate_formatted(big <> " * " <> big)
    == Error(calc.NumericOverflow)
}
