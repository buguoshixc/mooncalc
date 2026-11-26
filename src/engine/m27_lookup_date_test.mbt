///|
test "INDEX negative axes and blank exact lookup follow Excel" {
  let g = grid([
    ("A1", @engine.Cell::Literal(@value.Value::Blank)),
    ("A2", lit(1.0)),
    ("B1", lit(10.0)),
    ("B2", lit(20.0)),
  ])
  assert_err(evg("=INDEX(A1:B2,-1,1)", g), @value.XlError::Value)
  assert_err(evg("=INDEX(A1:B2,1,-1)", g), @value.XlError::Value)
  assert_err(evg("=VLOOKUP(A1,A1:B2,2,FALSE)", g), @value.XlError::NA)
}
