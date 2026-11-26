///|
test "TEXT month initials era years and fractional seconds" {
  assert_text(ev("=TEXT(46340,\"mmmmm\")"), "N")
  assert_text(ev("=TEXT(46340,\"[$-804]mmmmm\")"), "十")
  assert_text(ev("=TEXT(46340,\"ggge\")"), "2026")
  assert_text(ev("=TEXT(46340,\"e\")"), "2026")
  assert_text(ev("=TEXT(0.123456789,\"mm:ss.000\")"), "57:46.667")
  assert_text(ev("=TEXT(0.123456789,\"ss.0\")"), "46.7")
  assert_text(ev("=TEXT(0.123456789,\"ss.00\")"), "46.67")
  assert_text(ev("=TEXT(0.9999999999,\"hh:mm:ss.0\")"), "00:00:00.0")
  assert_err(ev("=TEXT(0.123456789,\"ss.0000\")"), @value.XlError::Value)
  assert_text(ev("=TEXT(46340,\"[$-409]ggge\")"), "2026")
  assert_text(ev("=TEXT(46340.123456789,\"yyyy-mm-dd hh:mm:ss.000\")"), "2026-11-14 02:57:46.667")
  assert_err(ev("=TEXT(1,\"0.0E\")"), @value.XlError::Value)
}

///|
test "TEXT accounting sections preserve spacing and zero dash" {
  let fmt = "_(* #,##0.00_);_(* (#,##0.00);_(* \"-\"??_);_(@_)"
  let escaped = fmt.replace_all(old="\"", new="\"\"")
  assert_text(ev("=TEXT(1234.5,\"" + escaped + "\")"), " 1,234.50 ")
  assert_text(ev("=TEXT(0,\"" + escaped + "\")"), " -   ")
  assert_text(ev("=TEXT(-1234.5,\"" + escaped + "\")"), " (1,234.50)")
  assert_text(ev("=TEXT(-1234.5,\"[<0]_(* #,##0.00_)\")"), " 1,234.50 ")
  assert_text(ev("=TEXT(1234.5,\"[$€-407]_(* #,##0.00_)\")"), "€ 1,234.50 ")
  assert_text(ev("=TEXT(-1234.5,\"[$€-407]_(* #,##0.00_)\")"), "-€ 1,234.50 ")
  assert_err(ev("=TEXT(5,\"0;0;0;0\")"), @value.XlError::Value)
}

///|
test "TEXT locale names cover German Italian French and Russian" {
  assert_text(ev("=TEXT(46340,\"[$-407]aaaa mmmm\")"), "Samstag November")
  assert_text(ev("=TEXT(46340,\"[$-410]aaaa mmmm\")"), "sabato novembre")
  assert_text(ev("=TEXT(46340,\"[$-40c]aaaa mmmm\")"), "samedi novembre")
  assert_text(ev("=TEXT(46340,\"[$-419]aaaa mmmm\")"), "суббота Ноябрь")
  assert_text(ev("=TEXT(0.75,\"[$-407]AM/PM\")"), "PM")
}

///|
test "TEXT currency tags can suffix numeric sections" {
  assert_text(ev("=TEXT(1234.5,\"#,##0.00 [$USD-409]\")"), "1,234.50 USD")
  assert_text(ev("=TEXT(1234.5,\"#,##0.00 \"\"USD\"\"\")"), "1,234.50 USD")
  assert_text(ev("=TEXT(1234.5,\"0.00 \"\"%\"\"\")"), "1234.50 %")
}
