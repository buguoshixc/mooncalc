///|
test "TEXT additional locale names and AM/PM strings" {
  assert_text(ev("=TEXT(46340,\"[$-418]mmmm ddd\")"), "noiembrie sâm.")
  assert_text(ev("=TEXT(46340,\"[$-40E]mmmm ddd\")"), "november Szo")
  assert_text(ev("=TEXT(46340,\"[$-426]mmmm ddd\")"), "novembris Sestd.")
  assert_text(ev("=TEXT(46340,\"[$-42A]mmmm ddd\")"), "Tháng Mười Một T7")
  assert_text(ev("=TEXT(46340,\"[$-43E]mmmm ddd\")"), "November Sab")
  assert_text(ev("=TEXT(46340,\"[$-404]mmmm ddd\")"), "十一月 週六")
  assert_text(ev("=TEXT(46340,\"[$-80A]mmmm ddd\")"), "noviembre sáb.")
  assert_text(ev("=TEXT(46340,\"[$-437]mmmm ddd\")"), "ნოემბერი შაბ.")
  assert_text(ev("=TEXT(0.75,\"[$-40E]AM/PM\")"), "du.")
  assert_text(ev("=TEXT(0.25,\"[$-40E]AM/PM\")"), "de.")
  assert_text(ev("=TEXT(0.75,\"[$-42A]AM/PM\")"), "CH")
  assert_text(ev("=TEXT(0.25,\"[$-42A]AM/PM\")"), "SA")
  assert_text(ev("=TEXT(0.75,\"[$-43E]AM/PM\")"), "PTG")
  assert_text(ev("=TEXT(0.25,\"[$-43E]AM/PM\")"), "PG")
}
