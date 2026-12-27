import efp/io_ex
import gleam/int
import gleam/list
import gleam/result
import gleam/string

pub type Item {
  Item(id: Int, done: Bool, text: String)
}

pub type Store {
  Store(next_id: Int, items: List(Item))
}

pub type TodoError {
  EmptyText
  InvalidId
  NotFound
  CorruptStore
}

pub fn empty_store() -> Store {
  Store(next_id: 1, items: [])
}

pub fn parse_id(raw: String) -> Result(Int, TodoError) {
  let cps = string.to_utf_codepoints(raw)
  let all_digits =
    !list.is_empty(cps)
    && list.all(cps, fn(cp) {
      let n = string.utf_codepoint_to_int(cp)
      n >= 48 && n <= 57
    })
  case all_digits {
    False -> Error(InvalidId)
    True -> {
      let sig =
        list.drop_while(cps, fn(cp) { string.utf_codepoint_to_int(cp) == 48 })
      let sig_len = list.length(sig)
      case sig_len >= 1 && sig_len <= 18 {
        False -> Error(InvalidId)
        True ->
          sig
          |> string.from_utf_codepoints
          |> int.parse
          |> result.replace_error(InvalidId)
      }
    }
  }
}

pub fn add(
  store: Store,
  raw_text: String,
) -> Result(#(Store, Item), TodoError) {
  let trimmed = io_ex.trim_ascii_ws(raw_text)
  case trimmed {
    "" -> Error(EmptyText)
    _ -> {
      let item = Item(id: store.next_id, done: False, text: trimmed)
      let next_store =
        Store(
          next_id: store.next_id + 1,
          items: list.append(store.items, [item]),
        )
      Ok(#(next_store, item))
    }
  }
}

pub fn mark_done(store: Store, target_id: Int) -> Result(Store, TodoError) {
  case list.any(store.items, fn(item) { item.id == target_id }) {
    False -> Error(NotFound)
    True -> {
      let updated =
        list.map(store.items, fn(item) {
          case item.id == target_id {
            True -> Item(..item, done: True)
            False -> item
          }
        })
      Ok(Store(..store, items: updated))
    }
  }
}

pub fn remove(store: Store, target_id: Int) -> Result(Store, TodoError) {
  case list.any(store.items, fn(item) { item.id == target_id }) {
    False -> Error(NotFound)
    True -> {
      let remaining =
        list.filter(store.items, fn(item) { item.id != target_id })
      Ok(Store(..store, items: remaining))
    }
  }
}

pub fn format_list(store: Store) -> String {
  case store.items {
    [] -> "(empty)"
    items ->
      items
      |> list.map(fn(item) {
        let mark = case item.done {
          True -> "x"
          False -> " "
        }
        "[" <> mark <> "] #" <> int.to_string(item.id) <> " " <> item.text
      })
      |> string.join("\n")
  }
}

pub fn serialize(store: Store) -> String {
  let header = "next_id=" <> int.to_string(store.next_id)
  let rows =
    list.map(store.items, fn(item) {
      let done_str = case item.done {
        True -> "1"
        False -> "0"
      }
      int.to_string(item.id)
      <> "\t"
      <> done_str
      <> "\t"
      <> escape_text(item.text)
    })
  string.join([header, ..rows], "\n") <> "\n"
}

pub fn parse(data: String) -> Result(Store, TodoError) {
  case data {
    "" -> Ok(empty_store())
    _ -> {
      let lines = string.split(data, "\n")
      case lines {
        [header, ..rest] -> {
          use next_id <- result.try(parse_header(header))
          use items <- result.try(parse_rows(rest, []))
          Ok(Store(next_id: next_id, items: items))
        }
        [] -> Ok(empty_store())
      }
    }
  }
}

fn parse_header(header: String) -> Result(Int, TodoError) {
  case string.starts_with(header, "next_id=") {
    False -> Error(CorruptStore)
    True -> {
      let num_str = string.drop_start(header, 8)
      case int.parse(num_str) {
        Ok(n) if n >= 1 -> Ok(n)
        _ -> Error(CorruptStore)
      }
    }
  }
}

fn parse_rows(
  lines: List(String),
  acc: List(Item),
) -> Result(List(Item), TodoError) {
  case lines {
    [] -> Ok(list.reverse(acc))
    ["", ..rest] -> parse_rows(rest, acc)
    [line, ..rest] -> {
      use item <- result.try(parse_row(line))
      parse_rows(rest, [item, ..acc])
    }
  }
}

fn parse_row(line: String) -> Result(Item, TodoError) {
  case string.split_once(line, "\t") {
    Error(Nil) -> Error(CorruptStore)
    Ok(#(id_str, after_id)) ->
      case string.split_once(after_id, "\t") {
        Error(Nil) -> Error(CorruptStore)
        Ok(#(done_str, escaped_text)) -> {
          use id <- result.try(
            int.parse(id_str) |> result.replace_error(CorruptStore),
          )
          use done <- result.try(case done_str {
            "1" -> Ok(True)
            "0" -> Ok(False)
            _ -> Error(CorruptStore)
          })
          use text <- result.try(unescape_text(escaped_text))
          Ok(Item(id: id, done: done, text: text))
        }
      }
  }
}

fn escape_text(text: String) -> String {
  text
  |> string.replace("\\", "\\\\")
  |> string.replace("\t", "\\t")
  |> string.replace("\n", "\\n")
  |> string.replace("\r", "\\r")
}

fn unescape_text(escaped: String) -> Result(String, TodoError) {
  unescape_loop(string.to_utf_codepoints(escaped), [])
}

fn unescape_loop(
  cps: List(UtfCodepoint),
  acc: List(String),
) -> Result(String, TodoError) {
  case cps {
    [] -> Ok(string.concat(list.reverse(acc)))
    [cp, ..rest] ->
      case string.utf_codepoint_to_int(cp) {
        92 ->
          case rest {
            [next, ..tail] ->
              case string.utf_codepoint_to_int(next) {
                92 -> unescape_loop(tail, ["\\", ..acc])
                116 -> unescape_loop(tail, ["\t", ..acc])
                110 -> unescape_loop(tail, ["\n", ..acc])
                114 -> unescape_loop(tail, ["\r", ..acc])
                _ -> Error(CorruptStore)
              }
            [] -> Error(CorruptStore)
          }
        _ -> unescape_loop(rest, [string.from_utf_codepoints([cp]), ..acc])
      }
  }
}
