import efp/validate

pub fn valid_employee_test() {
  assert validate.validate_employee("Ada", "Lovelace", "94107", "AL-1843")
    == Ok(Nil)
}

pub fn collects_all_errors_without_short_circuit_test() {
  assert validate.validate_employee("A", "   ", "1234", "aa-1234")
    == Error([
      "first_name: must be at least 2 characters",
      "last_name: must not be empty",
      "zip_code: must be exactly 5 digits",
      "employee_id: must match AA-1234",
    ])
}

pub fn unicode_name_and_exact_zip_id_test() {
  assert validate.validate_employee("é", "Li", "94107", "AB-1234")
    == Error(["first_name: must be at least 2 characters"])
  assert validate.validate_employee("Éa", "Li", "94107", "AB-1234") == Ok(Nil)
  assert validate.validate_employee("Ada", "Li", " 94107", "AB-1234")
    == Error(["zip_code: must be exactly 5 digits"])
  assert validate.validate_employee("Ada", "Li", "94107", " AB-1234")
    == Error(["employee_id: must match AA-1234"])
}
