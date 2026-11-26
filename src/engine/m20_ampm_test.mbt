///|
test "TEXT locale AM/PM strings follow Excel" {
  assert_text(ev("=TEXT(0.75,\"[$-414]AM/PM\")"), "p.m.")
  assert_text(ev("=TEXT(0.25,\"[$-414]AM/PM\")"), "a.m.")
  assert_text(ev("=TEXT(0.75,\"[$-40B]AM/PM\")"), "ip.")
  assert_text(ev("=TEXT(0.25,\"[$-40B]AM/PM\")"), "ap.")
  assert_text(ev("=TEXT(0.75,\"[$-405]AM/PM\")"), "odp.")
  assert_text(ev("=TEXT(0.25,\"[$-405]AM/PM\")"), "dop.")
  assert_text(ev("=TEXT(0.75,\"[$-408]AM/PM\")"), "μμ")
  assert_text(ev("=TEXT(0.25,\"[$-408]AM/PM\")"), "πμ")
  assert_text(ev("=TEXT(0.75,\"[$-41F]AM/PM\")"), "ÖS")
  assert_text(ev("=TEXT(0.25,\"[$-41F]AM/PM\")"), "ÖÖ")
  assert_text(ev("=TEXT(0.75,\"[$-401]AM/PM\")"), "م")
  assert_text(ev("=TEXT(0.25,\"[$-401]AM/PM\")"), "ص")
  assert_text(ev("=TEXT(0.75,\"[$-409]am/pm\")"), "PM")
  assert_text(ev("=TEXT(0.75,\"am/pm\")"), "pm")
}
