///|
test "TEXT fraction formats use bounded rational approximations" {
  assert_text(ev("=TEXT(1.125,\"# ?/?\")"), "1 1/8")
  assert_text(ev("=TEXT(1.125,\"?/?\")"), "9/8")
  assert_text(ev("=TEXT(1.2345,\"# ??/??\")"), "1 19/81")
  assert_text(ev("=TEXT(1.2345,\"# ???/???\")"), "1  87/371")
  assert_text(ev("=TEXT(0.125,\"??/??\")"), " 1/8 ")
  assert_text(ev("=TEXT(0,\"# ?/?\")"), "0    ")
  assert_text(ev("=TEXT(1,\"# ??/??\")"), "1      ")
  assert_text(ev("=TEXT(0,\"0/0\")"), "0/1")
  assert_text(ev("=TEXT(0.5,\"?/00\")"), "1/02")
  assert_text(ev("=TEXT(1.125,\"# ?/?*s\")"), "1 1/8")
  assert_text(ev("=TEXT(0.5,\"?/##\")"), "1/2")
  assert_text(ev("=TEXT(-1.125,\"# ?/?\")"), "-1 1/8")
  assert_text(ev("=TEXT(1.125,\"# ?/? \"\"units\"\"\")"), "1 1/8 units")
  assert_err(ev("=TEXT(1.125,\"0.0 ?/?\")"), @value.XlError::Value)
  assert_err(ev("=TEXT(1.125,\"# ?/? units\")"), @value.XlError::Value)
}

///|
test "TEXT cell formulas reject colors while locale and currency prefixes format" {
  assert_err(ev("=TEXT(1234.5,\"[Red]#,##0.00\")"), @value.XlError::Value)
  assert_err(ev("=TEXT(1234.5,\"[Color56]0\")"), @value.XlError::Value)
  assert_err(ev("=TEXT(1234.5,\"[green]0\")"), @value.XlError::Value)
  assert_text(ev("=TEXT(1234.5,\"\"\"[Red]\"\"0\")"), "[Red]1235")
  assert_err(ev("=TEXT(1,\"[Dark Green]0\")"), @value.XlError::Value)
  assert_err(ev("=TEXT(1,\"[Color0]0\")"), @value.XlError::Value)
  assert_err(ev("=TEXT(1,\"[Black][Blue]0\")"), @value.XlError::Value)
  assert_text(ev("=TEXT(1234.5,\"[$-409]#,##0.00\")"), "1,234.50")
  assert_text(ev("=TEXT(1234.5,\"[$€-407]#,##0.00\")"), "€1,234.50")
  assert_text(ev("=TEXT(1234.5,\"[$USD-409]#,##0.00\")"), "USD1,234.50")
  assert_text(ev("=TEXT(1,\"[$USD-409]0;yyyy\")"), "USD1")
  assert_err(ev("=TEXT(1,\"[$-804][$-409]0\")"), @value.XlError::Value)
}

///|
test "TEXT locale date names and system formats follow Excel" {
  assert_text(ev("=TEXT(46340,\"aaa\")"), "六")
  assert_text(ev("=TEXT(46340,\"aaaa\")"), "星期六")
  assert_text(ev("=TEXT(46340,\"ddd\")"), "Sat")
  assert_text(ev("=TEXT(46340,\"dddd\")"), "Saturday")
  assert_text(ev("=TEXT(46340,\"[$-804]mmm aaa dddd\")"), "11月 周六 星期六")
  assert_text(ev("=TEXT(46340,\"[$-409]mmm aaa dddd\")"), "Nov Sat Saturday")
  assert_text(ev("=TEXT(46340,\"[$-411]mmm aaa dddd\")"), "11 土 土曜日")
  assert_text(ev("=TEXT(46340,\"[$-412]aaaa\")"), "토요일")
  assert_text(ev("=TEXT(46340,\"[$-F800]yyyy-mm-dd\")"), "2026年11月14日")
  assert_text(ev("=TEXT(0.75,\"[$-F400]h:mm:ss AM/PM\")"), "18:00:00")
  assert_text(ev("=TEXT(46340,\"[$-F400]yyyy\")"), "0:00:00")
  assert_text(ev("=TEXT(46340,\"yyyy* x\")"), "2026x")
  assert_text(ev("=TEXT(0.75,\"aaa AM/PM\")"), "六 PM")
  assert_text(ev("=TEXT(0.75,\"[$-804]aaa AM/PM\")"), "周六 下午")
}

///|
test "TEXT conditional General fallback matches Excel representation" {
  assert_text(ev("=TEXT(1.23456789012345,\"[>999999999999]0\")"), "1.23456789")
  assert_text(ev("=TEXT(1234567890123,\"[>999999999999]0\")"), "1234567890123")
  assert_text(ev("=TEXT(1E+20,\"[>999999999999]0\")"), "100000000000000000000")
  assert_text(ev("=TEXT(1E+20,\"[>1E+21]0\")"), "1E+20")
  assert_text(ev("=TEXT(123456789012,\"[>999999999999]0\")"), "1.23457E+11")
  assert_text(ev("=TEXT(-1234567890123,\"[>999999999999]0\")"), "-1.23457E+12")
  assert_text(ev("=TEXT(0.000000123456789012345,\"[>999999999999]0\")"), "1.23457E-07")
  assert_text(ev("=TEXT(2E-9,\"[>999999999999]0\")"), "0.000000002")
  assert_text(ev("=TEXT(1.1E-9,\"[>999999999999]0\")"), "1.1E-09")
}
