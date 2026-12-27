import efp/files

pub fn count_words_sorts_deterministically_test() {
  let counts =
    files.count_words(<<"Badger, badger! Mushroom... badger's 2nd 2nd\n":utf8>>)
  assert counts == [#("badger", 3), #("2nd", 2), #("mushroom", 1), #("s", 1)]
}

pub fn count_words_empty_and_punctuation_test() {
  assert files.count_words(<<>>) == []
  assert files.count_words(<<"!!! --- \n\t ...":utf8>>) == []
}
