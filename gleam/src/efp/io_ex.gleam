import gleam/int
import gleam/list
import gleam/string

pub type Summary {
  Summary(trimmed: String, char_count: Int, word_count: Int)
}

pub type IoError {
  EmptyInput
}

pub fn is_ascii_ws(cp: UtfCodepoint) -> Bool {
  case string.utf_codepoint_to_int(cp) {
    32 | 9 | 10 | 13 -> True
    _ -> False
  }
}

pub fn trim_ascii_ws(input: String) -> String {
  input
  |> string.to_utf_codepoints
  |> list.drop_while(is_ascii_ws)
  |> list.reverse
  |> list.drop_while(is_ascii_ws)
  |> list.reverse
  |> string.from_utf_codepoints
}

pub fn count_codepoints(input: String) -> Int {
  input
  |> string.to_utf_codepoints
  |> list.length
}

pub fn analyze(raw: String) -> Result(Summary, IoError) {
  let trimmed = trim_ascii_ws(raw)
  case trimmed {
    "" -> Error(EmptyInput)
    _ -> {
      let cps = string.to_utf_codepoints(trimmed)
      let char_count = list.length(cps)
      let word_count = count_words_loop(cps, False, 0)
      Ok(Summary(
        trimmed: trimmed,
        char_count: char_count,
        word_count: word_count,
      ))
    }
  }
}

fn count_words_loop(cps: List(UtfCodepoint), in_word: Bool, acc: Int) -> Int {
  case cps {
    [] -> acc
    [cp, ..rest] ->
      case is_ascii_ws(cp) {
        True -> count_words_loop(rest, False, acc)
        False ->
          case in_word {
            True -> count_words_loop(rest, True, acc)
            False -> count_words_loop(rest, True, acc + 1)
          }
      }
  }
}

pub fn format_summary(summary: Summary) -> String {
  "Hello, "
  <> summary.trimmed
  <> ", nice to meet you!\nCharacters: "
  <> int.to_string(summary.char_count)
  <> "\nWords: "
  <> int.to_string(summary.word_count)
}
