///|
test "TEXT integer placeholders preserve zero hash and question order" {
  assert_text(ev("=TEXT(1,\"0#\")"), "01")
  assert_text(ev("=TEXT(-1,\"0#\")"), "-01")
  assert_text(ev("=TEXT(0,\"0#\")"), "0")
  assert_text(ev("=TEXT(1,\"#0\")"), "1")
  assert_text(ev("=TEXT(0,\"0?\")"), "0 ")
  assert_text(ev("=TEXT(1,\"0?\")"), "01")
  assert_text(ev("=TEXT(0,\"?0\")"), " 0")
  assert_text(ev("=TEXT(1,\"?0\")"), " 1")
  assert_text(ev("=TEXT(0,\"??\")"), "  ")
}
