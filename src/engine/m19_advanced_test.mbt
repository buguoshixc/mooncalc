///|
test "TEXT Japanese era and long month tokens" {
  assert_text(ev("=TEXT(46340,\"[$-411]ggge\")"), "令和8")
  assert_text(ev("=TEXT(46340,\"[$-411]e\")"), "8")
  assert_text(ev("=TEXT(43585,\"[$-411]ggge\")"), "平成31")
  assert_text(ev("=TEXT(9855,\"[$-411]ggge\")"), "大正15")
  assert_text(ev("=TEXT(4594,\"[$-411]ggge\")"), "明治45")
  assert_text(ev("=TEXT(1,\"[$-411]ggge\")"), "明治33")
  assert_text(ev("=TEXT(46340,\"mmmmmm\")"), "November")
  assert_text(ev("=TEXT(46340,\"[$-804]mmmmmm\")"), "十一月")
}

///|
test "TEXT DBNum formats render numeric and Chinese date glyphs" {
  assert_text(ev("=TEXT(1234.56,\"[DBNum1]0.00\")"), "一二三四.五六")
  assert_text(ev("=TEXT(1234.56,\"[DBNum2]0.00\")"), "壹贰叁肆.伍陆")
  assert_text(ev("=TEXT(1234.56,\"[DBNum3]0.00\")"), "１２３４.５６")
  assert_text(ev("=TEXT(1234.56,\"[DBNum4]0.00\")"), "1234.56")
  assert_text(ev("=TEXT(0,\"[DBNum1]0\")"), "○")
  assert_text(ev("=TEXT(10,\"[DBNum2]0\")"), "壹零")
  assert_text(ev("=TEXT(1234,\"[DBNum1]0\"\"00\"\"\")"), "一二三四00")
  assert_err(ev("=TEXT(0.125,\"[DBNum1]0.0%\")"), @value.XlError::Value)
  assert_err(ev("=TEXT(1.125,\"[DBNum1]# ?/?\")"), @value.XlError::Value)
  assert_text(ev("=TEXT(46340,\"[$-804][DBNum1]yyyy年m月d日\")"), "二○二六年十一月十四日")
  assert_text(ev("=TEXT(46340,\"[$-804][DBNum2]yyyy年m月d日\")"), "贰零贰陆年壹拾壹月壹拾肆日")
  assert_text(ev("=TEXT(0.75,\"[DBNum1]h时m分s秒\")"), "十八时○分○秒")
  assert_text(ev("=TEXT(1.5,\"[DBNum2][h]:mm:ss\")"), "叁拾陆:零零:零零")
  assert_text(ev("=TEXT(-1234,\"yyyy;[DBNum1]0\")"), "一二三四")
  assert_err(ev("=TEXT(-1234,\"yyyy;[DBNum1]0.0E+00\")"), @value.XlError::Value)
}
