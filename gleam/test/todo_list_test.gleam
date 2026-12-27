import efp/todo_list as todo_ex

pub fn todo_crud_monotonic_ids_and_roundtrip_test() {
  let s0 = todo_ex.empty_store()
  let assert Ok(#(s1, a)) = todo_ex.add(s0, "  Buy milk\t& 'eggs' \\ now  ")
  assert a.id == 1
  assert a.text == "Buy milk\t& 'eggs' \\ now"

  let assert Ok(#(s2, b)) = todo_ex.add(s1, "Walk dog")
  assert b.id == 2

  let assert Ok(s3) = todo_ex.mark_done(s2, 1)
  let assert Ok(s4) = todo_ex.remove(s3, 2)
  let assert Ok(#(s5, c)) = todo_ex.add(s4, "Read book")
  assert c.id == 3

  let encoded = todo_ex.serialize(s5)
  let assert Ok(reloaded) = todo_ex.parse(encoded)
  assert reloaded == s5
}

pub fn todo_id_validation_and_errors_test() {
  assert todo_ex.parse_id("1") == Ok(1)
  assert todo_ex.parse_id("0042") == Ok(42)
  assert todo_ex.parse_id("") == Error(todo_ex.InvalidId)
  assert todo_ex.parse_id("0") == Error(todo_ex.InvalidId)
  assert todo_ex.parse_id("-1") == Error(todo_ex.InvalidId)
  assert todo_ex.parse_id("abc") == Error(todo_ex.InvalidId)
  assert todo_ex.parse_id("1000000000000000000") == Error(todo_ex.InvalidId)

  let s = todo_ex.empty_store()
  assert todo_ex.add(s, "  \n ") == Error(todo_ex.EmptyText)
  assert todo_ex.mark_done(s, 99) == Error(todo_ex.NotFound)
  assert todo_ex.remove(s, 99) == Error(todo_ex.NotFound)
}
