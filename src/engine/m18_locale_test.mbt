///|
test "TEXT locale tables cover sixteen additional languages" {
  assert_text(ev("=TEXT(46340,\"[$-40A]mmmm ddd\")"), "noviembre sá.")
  assert_text(ev("=TEXT(46340,\"[$-416]mmmm ddd\")"), "novembro sáb")
  assert_text(ev("=TEXT(46340,\"[$-413]mmmm ddd\")"), "november za")
  assert_text(ev("=TEXT(46340,\"[$-415]mmmm ddd\")"), "listopad sob.")
  assert_text(ev("=TEXT(46340,\"[$-41D]mmmm ddd\")"), "november lör")
  assert_text(ev("=TEXT(46340,\"[$-406]mmmm ddd\")"), "november lø")
  assert_text(ev("=TEXT(46340,\"[$-414]mmmm ddd\")"), "november lør")
  assert_text(ev("=TEXT(46340,\"[$-40B]mmmm ddd\")"), "marraskuu la")
  assert_text(ev("=TEXT(46340,\"[$-405]mmmm ddd\")"), "listopad so")
  assert_text(ev("=TEXT(46340,\"[$-408]mmmm ddd\")"), "Νοέμβριος Σαβ")
  assert_text(ev("=TEXT(46340,\"[$-41F]mmmm ddd\")"), "Kasım Cmt")
  assert_text(ev("=TEXT(46340,\"[$-401]mmmm ddd\")"), "نوفمبر السبت")
  assert_text(ev("=TEXT(46340,\"[$-40D]mmmm ddd\")"), "נובמבר שבת")
  assert_text(ev("=TEXT(46340,\"[$-41E]mmmm ddd\")"), "พฤศจิกายน ส.")
  assert_text(ev("=TEXT(46340,\"[$-421]mmmm ddd\")"), "November Sab")
  assert_text(ev("=TEXT(46340,\"[$-422]mmmm ddd\")"), "листопад Сб")
}
