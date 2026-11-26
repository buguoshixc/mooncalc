///|
test "TEXT mixed integer placeholders right-align across the full pattern" {
  assert_text(ev("=TEXT(1,\"0?#\")"), "0 1")
  assert_text(ev("=TEXT(0,\"0?#\")"), "0 ")
  assert_text(ev("=TEXT(1,\"#?0\")"), " 1")
  assert_text(ev("=TEXT(1,\"00#\")"), "001")
  assert_text(ev("=TEXT(12,\"00#\")"), "012")
  assert_text(ev("=TEXT(1,\"0##0\")"), "01")
  assert_text(ev("=TEXT(12,\"0##0\")"), "012")
  assert_text(ev("=TEXT(1,\"??0\")"), "  1")
  assert_text(ev("=TEXT(12,\"??0\")"), " 12")
  assert_text(ev("=TEXT(1,\"#0?\")"), "01")
  assert_text(ev("=TEXT(0,\"#0?\")"), "0 ")
  assert_text(ev("=TEXT(1,\"0#,##0\")"), "01")
  assert_text(ev("=TEXT(1235,\"0#,##0\")"), "01,235")
}
