///|
test "TEXT negative values rounded to zero suppress the sign" {
  assert_text(ev("=TEXT(-0.005,\"0\")"), "0")
  assert_text(ev("=TEXT(-0.005,\"0.0\")"), "0.0")
  assert_text(ev("=TEXT(-0.005,\"?/??\")"), "0/1 ")
  assert_text(ev("=TEXT(-0.005,\"??/??\")"), " 0/1 ")
  assert_text(ev("=TEXT(-0.005,\"# ?/?\")"), "-0    ")
}
