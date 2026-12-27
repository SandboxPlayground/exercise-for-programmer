import gleam/bit_array
import gleam/dict.{type Dict}
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/order
import gleam/string

pub fn count_words(data: BitArray) -> List(#(String, Int)) {
  let counts = scan_bytes(data, <<>>, dict.new())
  counts
  |> dict.to_list
  |> list.sort(fn(a, b) {
    case int.compare(b.1, a.1) {
      order.Eq -> string.compare(a.0, b.0)
      other -> other
    }
  })
}

fn scan_bytes(
  data: BitArray,
  cur: BitArray,
  counts: Dict(String, Int),
) -> Dict(String, Int) {
  case data {
    <<byte:8, rest:bits>> ->
      case lower_alnum(byte) {
        Some(low) -> scan_bytes(rest, <<cur:bits, low:8>>, counts)
        None -> scan_bytes(rest, <<>>, flush_word(cur, counts))
      }
    _ -> flush_word(cur, counts)
  }
}

fn lower_alnum(byte: Int) -> option.Option(Int) {
  case byte {
    b if b >= 97 && b <= 122 -> Some(b)
    b if b >= 48 && b <= 57 -> Some(b)
    b if b >= 65 && b <= 90 -> Some(b + 32)
    _ -> None
  }
}

fn flush_word(cur: BitArray, counts: Dict(String, Int)) -> Dict(String, Int) {
  case cur {
    <<>> -> counts
    _ ->
      case bit_array.to_string(cur) {
        Ok(word) ->
          dict.upsert(counts, word, fn(prev) {
            case prev {
              Some(n) -> n + 1
              None -> 1
            }
          })
        Error(_) -> counts
      }
  }
}

pub fn format_counts(items: List(#(String, Int))) -> String {
  items
  |> list.map(fn(pair) { pair.0 <> ": " <> int.to_string(pair.1) })
  |> string.join("\n")
}
