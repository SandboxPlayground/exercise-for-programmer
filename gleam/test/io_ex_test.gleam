import efp/io_ex

pub fn analyze_ascii_and_whitespace_test() {
  let assert Ok(s) = io_ex.analyze("  Ada   Lovelace\n\t ")
  assert s.trimmed == "Ada   Lovelace"
  assert s.char_count == 14
  assert s.word_count == 2
}

pub fn analyze_unicode_codepoints_test() {
  let assert Ok(s) = io_ex.analyze("  café 🌍\n")
  assert s.trimmed == "café 🌍"
  assert s.char_count == 6
  assert s.word_count == 2
}

pub fn analyze_rejects_empty_test() {
  assert io_ex.analyze("") == Error(io_ex.EmptyInput)
  assert io_ex.analyze(" \t\r\n ") == Error(io_ex.EmptyInput)
}
