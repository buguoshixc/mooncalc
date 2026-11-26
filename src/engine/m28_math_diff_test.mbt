///|
test "MROUND zero and non-equal text criteria include blanks" {
  assert_num(ev("=MROUND(0,-1)"), 0.0)
  let g = grid([
    ("A1", lit(1.0)),
    ("A2", lit(2.0)),
    ("A3", lit(3.0)),
    ("A4", lit(4.0)),
    ("B1", txt("apple")),
    ("B2", txt("APPLE")),
    ("B3", txt("banana")),
    ("B4", @engine.Cell::Literal(@value.Value::Blank)),
  ])
  assert_num(evg("=SUMIFS(A1:A4,A1:A4,\">=2\",B1:B4,\"<>banana\")", g), 6.0)
  assert_num(evg("=COUNTIF(B1:B4,\"<>banana\")", g), 3.0)
}
