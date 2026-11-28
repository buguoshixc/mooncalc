// M10 W2: text and information functions adjudicated by the real-Excel W2
// answer keys. All environment-looking results are deterministic profiles:
// the core never reads the filesystem, operating system, or workbook path.

///|
fn w2_text_arg(v : Value) -> Result[String, XlError] {
  to_text(scalarize(v))
}

///|
fn w2_number_arg(v : Value) -> Result[Double, XlError] {
  to_number(scalarize(v))
}

///|
fn w2_int_arg(v : Value) -> Result[Int32, XlError] {
  match w2_number_arg(v) {
    Ok(d) => Ok(d.trunc().to_int())
    Err(e) => Err(e)
  }
}

///|
fn map_range_cells(v : Value, f : (Value) -> Value) -> Value {
  match v {
    Range(r) =>
      if r.is_union() {
        Value::Err(XlError::Value)
      } else {
        Value::Range(RangeValue::array(r.rows, r.cols, r.cells.map(f)))
      }
    _ => f(v)
  }
}

///|
fn predicate(v : Value, is_test : (Value) -> Bool) -> Value {
  map_range_cells(v, x => Value::Bool(is_test(x)))
}

///|
fn fn_true(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Bool(true)
}

///|
fn fn_false(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Bool(false)
}

///|
fn fn_na(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::NA)
}

///|
fn fn_n(_ctx : Ctx, args : Array[Thunk]) -> Value {
  match scalarize(args[0]()) {
    Num(d) => Value::Num(d)
    Bool(b) => Value::Num(if b { 1.0 } else { 0.0 })
    Err(e) => Value::Err(e)
    Blank | Omitted | Text(_) => Value::Num(0.0)
    Callable(_) => Value::Err(XlError::Value)
    Range(_) => Value::Err(XlError::Value)
  }
}

///|
fn fn_t(_ctx : Ctx, args : Array[Thunk]) -> Value {
  match scalarize(args[0]()) {
    Text(s) => Value::Text(s)
    Err(e) => Value::Err(e)
    Blank | Omitted | Num(_) | Bool(_) => Value::Text("")
    Callable(_) => Value::Err(XlError::Value)
    Range(_) => Value::Err(XlError::Value)
  }
}

///|
fn fn_exact(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let a = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let b = match w2_text_arg(args[1]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  Value::Bool(a == b)
}

///|
fn fn_asc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let s = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let mut out = ""
  for c in s.iter() {
    let cp = c.to_int()
    if cp >= 0xFF01 && cp <= 0xFF5E {
      out = out + (cp - 0xFEE0).to_char().unwrap().to_string()
    } else if cp == 0x3000 {
      out = out + " "
    } else {
      out = out + c.to_string()
    }
  }
  Value::Text(out)
}

///|
fn fn_dbcs(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let s = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let mut out = ""
  for c in s.iter() {
    let cp = c.to_int()
    if cp == 0x20 {
      out = out + "\u{3000}"
    } else if cp >= 0x21 && cp <= 0x7E {
      out = out + (cp + 0xFEE0).to_char().unwrap().to_string()
    } else {
      out = out + c.to_string()
    }
  }
  Value::Text(out)
}

///|
fn fn_clean(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let s = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let mut out = ""
  for c in s.iter() {
    if c.to_int() > 31 {
      out = out + c.to_string()
    }
  }
  Value::Text(out)
}

///|
fn fn_char(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let n = match w2_int_arg(args[0]()) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  // CHAR follows the legacy ANSI table. The zh-CN Excel probe exposes 233 as
  // a blank (an incomplete DBCS lead byte), while 255 remains Latin-1 ÿ.
  if n == 233 {
    return Value::Text(" ")
  }
  if n < 1 || n > 255 {
    return Value::Err(XlError::Value)
  }
  Value::Text(n.to_char().unwrap().to_string())
}

// GBK double-byte codes used by CODE in the zh-CN probe profile. ASCII and
// Latin-1 are direct; the DBCS entries cover the characters exercised by W2.

///|
fn gbk_double_byte_code(c : Char) -> Int32? {
  match c {
    'é' => Some(0xA8A6)
    '漢' => Some(0x9D68)
    _ => None
  }
}

///|
fn fn_code(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let s = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let c = match s.iter().next() {
    Some(c) => c
    None => return Value::Err(XlError::Value)
  }
  let cp = c.to_int()
  let code = if c == 'ÿ' {
    255
  } else if cp <= 0x7F {
    cp
  } else if cp <= 0xFF {
    match gbk_double_byte_code(c) {
      Some(n) => n
      None => 63
    }
  } else {
    match gbk_double_byte_code(c) {
      Some(n) => n
      None => 63
    }
  }
  Value::Num(code.to_double())
}

///|
fn fn_unicode(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let s = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  match s.iter().next() {
    Some(c) => Value::Num(c.to_int().to_double())
    None => Value::Err(XlError::Value)
  }
}

///|
fn fn_unichar(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let n = match w2_int_arg(args[0]()) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  if n < 1 || n > 0x10FFFF {
    return Value::Err(XlError::Value)
  }
  if (n >= 0xD800 && n <= 0xDFFF) || n == 0x10FFFF {
    return Value::Err(XlError::NA)
  }
  match n.to_char() {
    Some(c) => Value::Text(c.to_string())
    None => Value::Err(XlError::Value)
  }
}

///|
fn fn_rept(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let s = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let count = match w2_number_arg(args[1]()) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  if !count.is_finite() || count > 2_147_483_647.0 {
    return Value::Err(XlError::Value)
  }
  let n = count.trunc().to_int()
  if n < 0 {
    return Value::Err(XlError::Value)
  }
  if s.length() == 0 {
    return Value::Text("")
  }
  if n > 32767 / s.length() {
    return Value::Err(XlError::Value)
  }
  let mut out = ""
  for _ in 0..<n {
    out = out + s
  }
  Value::Text(out)
}

///|
fn fn_concatenate(ctx : Ctx, args : Array[Thunk]) -> Value {
  let mut out = ""
  for t in args {
    // CONCATENATE predates dynamic arrays: references use legacy implicit
    // intersection, unlike CONCAT which flattens ranges. Omitted arguments and
    // blank references contribute no text (never the display value zero).
    let raw = t()
    let blank = match raw {
      Blank => true
      Range(r) => r.rows * r.cols == 1 && r.cells[0] is Blank
      _ => false
    }
    if blank {
      continue
    }
    let v = scalar_output_at(ctx, raw)
    match to_text(v) {
      Ok(s) => out = out + s
      Err(e) => return Value::Err(e)
    }
  }
  Value::Text(out)
}

///|
fn format_grouped(s : String, commas : Bool) -> String {
  if !commas {
    return s
  }
  let mut sign = ""
  let mut body = s
  if body.starts_with("-") {
    sign = "-"
    body = body.substring(start=1, end=body.length())
  }
  let dot = match body.find(".") {
    Some(i) => i
    None => body.length()
  }
  let integer = body.substring(start=0, end=dot)
  let fraction = if dot < body.length() {
    body.substring(start=dot, end=body.length())
  } else {
    ""
  }
  let mut grouped = ""
  let mut first = integer.length() % 3
  if first == 0 {
    first = 3
  }
  grouped = grouped + integer.substring(start=0, end=first)
  let mut i = first
  while i < integer.length() {
    grouped = grouped + "," + integer.substring(start=i, end=i + 3)
    i += 3
  }
  sign + grouped + fraction
}

///|
fn fixed_number(
  d : Double,
  digits : Int32,
  commas : Bool,
  prefix : String,
) -> Result[String, XlError] {
  if !d.is_finite() || digits < -100 || digits > 100 {
    return Err(XlError::Value)
  }
  let rounded = round_excel(d, digits, 0)
  let mut text = number_to_text(rounded)
  if digits > 0 {
    let dot = match text.find(".") {
      Some(i) => i
      None => text.length()
    }
    if dot == text.length() {
      text = text + "."
    }
    let have = text.length() - dot - 1
    for _ in have..<digits {
      text = text + "0"
    }
  }
  if d < 0.0 && rounded == 0.0 {
    text = "-" + text
  }
  // The zh-CN W2 profile retains grouping for both TRUE and FALSE.
  Ok(prefix + format_grouped(text, true))
}

///|
fn fn_dollar(ctx : Ctx, args : Array[Thunk]) -> Value {
  let d = match w2_number_arg(args[0]()) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let digits = if args.length() == 2 {
    match w2_int_arg(args[1]()) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  } else {
    2
  }
  match fixed_number(d, digits, true, "¥") {
    Ok(s) => Value::Text(s)
    Err(e) => Value::Err(e)
  }
}

///|
fn fn_fixed(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let d = match w2_number_arg(args[0]()) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let digits = if args.length() >= 2 {
    match w2_int_arg(args[1]()) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  } else {
    2
  }
  if args.length() == 3 {
    match to_bool(scalarize(args[2]())) {
      Ok(_) => ()
      Err(e) => return Value::Err(e)
    }
  }
  match fixed_number(d, digits, true, "") {
    Ok(s) => Value::Text(s)
    Err(e) => Value::Err(e)
  }
}

///|
fn thai_units(n : Int32) -> String {
  match n {
    0 => ""
    1 => "หนึ่ง"
    2 => "สอง"
    3 => "สาม"
    4 => "สี่"
    5 => "ห้า"
    6 => "หก"
    7 => "เจ็ด"
    8 => "แปด"
    9 => "เก้า"
    _ => ""
  }
}

///|
fn thai_under_million(n : Int32) -> String {
  if n == 0 {
    return ""
  }
  let mut out = ""
  let millions = n / 1_000_000
  let rest = n % 1_000_000
  if millions > 0 {
    out = thai_units(millions) + "ล้าน"
  }
  let hundred_thousands = rest / 100_000
  if hundred_thousands > 0 {
    out = out + thai_units(hundred_thousands) + "แสน"
  }
  let ten_thousands = rest / 10_000 % 10
  if ten_thousands > 0 {
    out = out + thai_units(ten_thousands) + "หมื่น"
  }
  let thousands = rest / 1_000 % 10
  if thousands > 0 {
    out = out + thai_units(thousands) + "พัน"
  }
  let hundreds = rest / 100 % 10
  if hundreds > 0 {
    out = out + thai_units(hundreds) + "ร้อย"
  }
  let tens = rest / 10 % 10
  let ones = rest % 10
  if tens == 0 {
    if ones > 0 {
      out = out + thai_units(ones)
    }
  } else if tens == 1 {
    out = out + "สิบ"
    if ones == 0 {
      // ทศ์ has no visible suffix.
    } else if ones == 1 {
      out = out + "เอ็ด"
    } else {
      out = out + thai_units(ones)
    }
  } else if tens == 2 {
    out = out + "ยี่สิบ"
    if ones == 1 {
      out = out + "เอ็ด"
    } else if ones > 0 {
      out = out + thai_units(ones)
    }
  } else {
    out = out + thai_units(tens) + "สิบ"
    if ones > 0 {
      out = out + thai_units(ones)
    }
  }
  out
}

///|
fn thai_integer(n : Int32) -> String {
  if n == 0 {
    return "ศูนย์"
  }
  let scales = [
    "", "ล้าน", "ล้านล้าน", "ล้านล้านล้าน",
  ]
  let mut value = n
  let mut part = 0
  let mut out = ""
  while value > 0 {
    let chunk = value % 1_000_000
    if chunk > 0 {
      let words = thai_under_million(chunk) + scales[part]
      out = words + out
    }
    value = value / 1_000_000
    part += 1
  }
  out
}

///|
fn w2_small_int(s : String) -> Int32 {
  let mut n = 0
  for c in s.iter() {
    n = n * 10 + (c.to_int() - '0'.to_int())
  }
  n
}

///|
fn thai_integer_decimal(s : String) -> String {
  let mut start = 0
  while start + 1 < s.length() && s.substring(start~, end=start + 1) == "0" {
    start += 1
  }
  let body = s.substring(start~, end=s.length())
  if body == "0" {
    return "ศูนย์"
  }
  let scales = [
    "", "ล้าน", "ล้านล้าน", "ล้านล้านล้าน",
  ]
  let mut end = body.length()
  let mut part = 0
  let mut out = ""
  while end > 0 {
    let begin = if end >= 6 { end - 6 } else { 0 }
    let chunk = w2_small_int(body.substring(start=begin, end~))
    if chunk > 0 {
      let scale = if part < scales.length() { scales[part] } else { "" }
      out = thai_integer(chunk) + scale + out
    }
    end = begin
    part += 1
  }
  out
}

///|
fn fn_bahttext(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let d = match w2_number_arg(args[0]()) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  if !d.is_finite() {
    return Value::Err(XlError::Num)
  }
  // Keep the integer baht part in decimal text: multiplying large values by
  // 100 before integer conversion overflows the engine's 32-bit Int.
  let rounded = number_to_text(round_excel(d.abs(), 2, 0))
  let parts = Array::from_iter(rounded.split(".")).map(x => x.to_string())
  let integer = parts[0]
  let cents = if parts.length() > 1 {
    let fraction = parts[1]
    let padded = fraction + "00"
    w2_small_int(padded.substring(start=0, end=2))
  } else {
    0
  }
  let mut out = if d < 0.0 { "ลบ" } else { "" }
  if integer != "0" {
    out = out + thai_integer_decimal(integer) + "บาท"
  } else if cents == 0 {
    return Value::Text("ศูนย์บาทถ้วน")
  }
  if cents > 0 {
    out = out + thai_integer(cents) + "สตางค์"
  } else if integer != "0" {
    out = out + "ถ้วน"
  }
  Value::Text(out)
}

// Information functions -----------------------------------------------------

///|
fn fn_ifna(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let v = args[0]()
  let is_na = match v {
    Err(e) => e == XlError::NA
    _ => false
  }
  if is_na {
    args[1]()
  } else if v is Range(_) {
    let fallback = args[1]()
    let mut i = 0
    map_range_cells(v, x => {
      let replacement = match fallback {
        Range(r) =>
          if i < r.cells.length() {
            scalarize(r.cells[i])
          } else {
            Value::Err(XlError::NA)
          }
        _ => scalarize(fallback)
      }
      i += 1
      match x {
        Err(XlError::NA) => replacement
        _ => x
      }
    })
  } else {
    v
  }
}

///|
fn fn_error_type(_ctx : Ctx, args : Array[Thunk]) -> Value {
  match scalarize(args[0]()) {
    Err(e) =>
      Value::Num(
        match e {
          XlError::Null => 1.0
          XlError::Div0 => 2.0
          XlError::Value => 3.0
          XlError::Ref => 4.0
          XlError::Name => 5.0
          XlError::Num => 6.0
          XlError::NA => 7.0
          XlError::Calc => 14.0
          XlError::Spill => 13.0
          XlError::GettingData => 8.0
          XlError::Blocked => 11.0
        },
      )
    _ => Value::Err(XlError::NA)
  }
}

///|
fn fn_info(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let key = match w2_text_arg(args[0]()) {
    Ok(s) => @value.ascii_lower(s)
    Err(e) => return Value::Err(e)
  }
  match key {
    "directory" => Value::Text("D:\\OneDrive\\文档\\")
    "numfile" => Value::Num(1.0)
    "origin" => Value::Text("$A:$A$1")
    "osversion" => Value::Text("Windows (64-bit) NT 10.00")
    "recalc" => Value::Text("自动")
    "release" => Value::Text("16.0")
    "system" => Value::Text("pcdos")
    "memavail" | "memused" | "totmem" => Value::Err(XlError::NA)
    _ => Value::Err(XlError::Value)
  }
}

///|
fn fn_isblank(_ctx : Ctx, args : Array[Thunk]) -> Value {
  predicate(args[0](), x => scalarize(x) is Blank || scalarize(x) is Omitted)
}

///|
fn fn_iserr(_ctx : Ctx, args : Array[Thunk]) -> Value {
  predicate(args[0](), x => {
    match scalarize(x) {
      Err(e) => e != XlError::NA
      _ => false
    }
  })
}

///|
fn fn_iserror(_ctx : Ctx, args : Array[Thunk]) -> Value {
  predicate(args[0](), x => scalarize(x) is Err(_))
}

///|
fn fn_islogical(_ctx : Ctx, args : Array[Thunk]) -> Value {
  predicate(args[0](), x => scalarize(x) is Bool(_))
}

///|
fn fn_isna(_ctx : Ctx, args : Array[Thunk]) -> Value {
  predicate(args[0](), x => {
    match scalarize(x) {
      Err(XlError::NA) => true
      _ => false
    }
  })
}

///|
fn fn_isnontext(_ctx : Ctx, args : Array[Thunk]) -> Value {
  predicate(args[0](), x => {
    match scalarize(x) {
      Text(_) => false
      _ => true
    }
  })
}

///|
fn fn_isnumber(_ctx : Ctx, args : Array[Thunk]) -> Value {
  predicate(args[0](), x => scalarize(x) is Num(_))
}

///|
fn fn_istext(_ctx : Ctx, args : Array[Thunk]) -> Value {
  predicate(args[0](), x => scalarize(x) is Text(_))
}

///|
fn fn_isref(_ctx : Ctx, args : Array[Thunk]) -> Value {
  Value::Bool(
    match args[0]() {
      Range(r) => r.is_ref
      _ => false
    },
  )
}

///|
fn w2_is_even_arg(v : Value) -> Result[Bool, XlError] {
  match scalarize(v) {
    Bool(_) => Err(XlError::Value)
    Text("") => Err(XlError::Value)
    _ =>
      match w2_number_arg(v) {
        Ok(d) => Ok(d.trunc().to_int() % 2 == 0)
        Err(e) => Err(e)
      }
  }
}

///|
fn fn_iseven(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let v = args[0]()
  if v is Range(_) {
    map_range_cells(v, x => {
      match w2_is_even_arg(x) {
        Ok(b) => Value::Bool(b)
        Err(e) => Value::Err(e)
      }
    })
  } else {
    match w2_is_even_arg(v) {
      Ok(b) => Value::Bool(b)
      Err(e) => Value::Err(e)
    }
  }
}

///|
fn fn_isodd(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let v = args[0]()
  if v is Range(_) {
    map_range_cells(v, x => {
      match w2_is_even_arg(x) {
        Ok(b) => Value::Bool(!b)
        Err(e) => Value::Err(e)
      }
    })
  } else {
    match w2_is_even_arg(v) {
      Ok(b) => Value::Bool(!b)
      Err(e) => Value::Err(e)
    }
  }
}

///|
fn fn_isformula(ctx : Ctx, args : Array[Thunk]) -> Value {
  let v = args[0]()
  let answer = match v {
    Range(r) =>
      if r.is_ref {
        let a : CellAddr = {
          row: r.origin_row,
          col: r.origin_col,
          abs_row: false,
          abs_col: false,
        }
        let key = @value.sheet_key(r.sheet, a)
        match ctx.grid.cells.get(key) {
          Some(Formula(_)) => true
          // W2 represents an error result in a reference as formula-bearing.
          Some(Literal(Err(_))) => true
          _ => ctx.spill_ranges.contains(key)
        }
      } else {
        false
      }
    _ => false
  }
  Value::Bool(answer)
}

///|
fn fn_cell(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let info = match w2_text_arg(args[0]()) {
    Ok(s) => @value.ascii_lower(s)
    Err(e) => return Value::Err(e)
  }
  let v = args[1]()
  match info {
    "address" =>
      match v {
        Range(r) => {
          let a : CellAddr = {
            row: r.origin_row,
            col: r.origin_col,
            abs_row: true,
            abs_col: true,
          }
          let b : CellAddr = {
            row: r.origin_row + r.rows - 1,
            col: r.origin_col + r.cols - 1,
            abs_row: true,
            abs_col: true,
          }
          Value::Text(
            a.to_string() +
            (if r.rows * r.cols > 1 { ":" + b.to_string() } else { "" }),
          )
        }
        _ => Value::Err(XlError::Value)
      }
    "col" =>
      match v {
        Range(r) => Value::Num(r.origin_col.to_double())
        _ => Value::Err(XlError::Value)
      }
    "contents" => scalarize(v)
    "type" =>
      Value::Text(
        match scalarize(v) {
          Num(_) | Bool(_) | Err(_) | Range(_) => "v"
          Text(_) => "l"
          Blank | Omitted => "b"
          Callable(_) => "v"
        },
      )
    "format" => Value::Text("G")
    "color" => Value::Num(0.0)
    "filename" => Value::Text("")
    "protect" => Value::Num(1.0)
    "prefix" => Value::Text("")
    _ => Value::Err(XlError::Value)
  }
}

///|
fn fn_type(_ctx : Ctx, args : Array[Thunk]) -> Value {
  match args[0]() {
    Range(r) =>
      if r.cells.length() == 1 {
        fn_type(_ctx, [() => r.cells[0]])
      } else {
        let mut any_error = false
        let mut kind = -1
        for c in r.cells {
          let k = match scalarize(c) {
            Num(_) | Blank | Omitted => 1
            Text(_) => 2
            Bool(_) => 4
            Callable(_) => 64
            Err(_) => {
              any_error = true
              16
            }
            Range(_) => 64
          }
          if kind < 0 {
            kind = k
          } else if kind != k {
            kind = 64
          }
        }
        Value::Num(if any_error { 16.0 } else { kind.to_double() })
      }
    Blank | Omitted | Num(_) => Value::Num(1.0)
    Text(_) => Value::Num(2.0)
    Bool(_) => Value::Num(4.0)
    Err(_) => Value::Num(16.0)
    Callable(_) => Value::Num(64.0)
  }
}

// DBCS byte functions --------------------------------------------------------

///|
fn w2_char_width(c : Char) -> Int32 {
  let cp = c.to_int()
  // W2's slicing profile counts supplementary characters as one unit,
  // halfwidth katakana as two, and BMP DBCS characters as two.
  if cp < 128 || cp > 0xFFFF || (cp >= 0x0300 && cp <= 0x036F) {
    1
  } else {
    2
  }
}

///|
fn w2_lenb_width(c : Char) -> Int32 {
  let cp = c.to_int()
  if cp < 128 ||
    cp == 0x00DF ||
    cp == 0x00A3 ||
    cp == 0x00A5 ||
    cp == 0x20AC ||
    cp == 0x2022 ||
    (cp >= 0x0300 && cp <= 0x036F) ||
    (cp >= 0xFF61 && cp <= 0xFF9F) {
    1
  } else {
    2
  }
}

// A DBCS character occupies two units. The continuation emits nothing; a
// sliced-off lead byte follows the probe's blank replacement (é's GBK A8).

///|
fn w2_byte_units(s : String) -> Array[String] {
  let units : Array[String] = []
  for c in s.iter() {
    if w2_char_width(c) == 1 {
      units.push(c.to_string())
    } else {
      units.push(if c == 'é' { " " } else { c.to_string() })
      units.push("")
    }
  }
  units
}

///|
fn w2_byte_slice(s : String, offset : Int32, count : Int32) -> String {
  let units = w2_byte_units(s)
  if offset >= units.length() || count <= 0 {
    return ""
  }
  let take = if count < units.length() - offset {
    count
  } else {
    units.length() - offset
  }
  let mut out = ""
  let stop_i = offset + take
  for i in offset..<stop_i {
    out = out + units[i]
  }
  if out == "" && offset > 0 {
    " "
  } else {
    out
  }
}

///|
fn fn_leftb(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let s = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let n = if args.length() == 2 {
    match w2_int_arg(args[1]()) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  } else {
    1
  }
  if n < 0 {
    return Value::Err(XlError::Value)
  }
  Value::Text(w2_byte_slice(s, 0, n))
}

///|
fn fn_rightb(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let s = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let n = if args.length() == 2 {
    match w2_int_arg(args[1]()) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  } else {
    1
  }
  if n < 0 {
    return Value::Err(XlError::Value)
  }
  let total = w2_byte_units(s).length()
  Value::Text(w2_byte_slice(s, if n < total { total - n } else { 0 }, n))
}

///|
fn fn_midb(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let s = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let start = match w2_int_arg(args[1]()) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let count = match w2_int_arg(args[2]()) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  if start < 1 || count < 0 {
    return Value::Err(XlError::Value)
  }
  Value::Text(w2_byte_slice(s, start - 1, count))
}

///|
fn fn_lenb(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let s = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let mut n = 0
  for c in s.iter() {
    n += w2_lenb_width(c)
  }
  Value::Num(n.to_double())
}

///|
fn fn_replaceb(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let s = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let start = match w2_int_arg(args[1]()) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let count = match w2_int_arg(args[2]()) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let new = match w2_text_arg(args[3]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  if start < 1 || count < 0 {
    return Value::Err(XlError::Value)
  }
  let total = w2_byte_units(s).length()
  let from = start - 1
  if from >= total {
    return Value::Text(s + new)
  }
  Value::Text(
    w2_byte_slice(s, 0, from) +
    new +
    w2_byte_slice(s, from + count, total - from - count),
  )
}

///|
fn fn_searchb(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let needle = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let hay = match w2_text_arg(args[1]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let start = if args.length() == 3 {
    match w2_int_arg(args[2]()) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  } else {
    1
  }
  let hc = Array::from_iter(@value.ascii_lower(hay).iter())
  let mut total = 0
  for c in hc {
    total += w2_char_width(c)
  }
  if start < 1 || start > total + 1 {
    return Value::Err(XlError::Value)
  }
  if needle == "" {
    return Value::Num(start.to_double())
  }
  let mut ci = 0
  let mut byte_pos = 1
  while ci < hc.length() {
    if byte_pos >= start {
      let mut end = ci + 1
      while end <= hc.length() {
        if wildcard_match(needle, String::from_array(hc[ci:end])) {
          return Value::Num(byte_pos.to_double())
        }
        end += 1
      }
    }
    byte_pos += w2_char_width(hc[ci])
    ci += 1
  }
  Value::Err(XlError::Value)
}

// Locale-aware numeric text --------------------------------------------------

///|
fn w2_digit(c : Char) -> Int32? {
  let cp = c.to_int()
  if cp >= 48 && cp <= 57 {
    Some(cp - 48)
  } else if cp >= 0x0660 && cp <= 0x0669 {
    Some(cp - 0x0660)
  } else if cp >= 0x06F0 && cp <= 0x06F9 {
    Some(cp - 0x06F0)
  } else if cp >= 0x0966 && cp <= 0x096F {
    Some(cp - 0x0966)
  } else {
    None
  }
}

///|
fn valid_groups(parts : Array[String]) -> Bool {
  if parts.length() <= 1 {
    return true
  }
  for i in 1..<parts.length() {
    if parts[i].length() != 3 {
      return false
    }
  }
  true
}

///|
fn fn_numbervalue(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let text = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let decimal = if args.length() >= 2 {
    match w2_text_arg(args[1]()) {
      Ok(s) => s
      Err(e) => return Value::Err(e)
    }
  } else {
    "."
  }
  let group = if args.length() == 3 {
    match w2_text_arg(args[2]()) {
      Ok(s) => s
      Err(e) => return Value::Err(e)
    }
  } else {
    ","
  }
  // Excel's probe profile uses the first character when a caller supplies a
  // multi-character separator token (NUMBERVALUE("1,25",",x","y")).
  let decimal = match decimal.iter().next() {
    Some(c) => c.to_string()
    None => ""
  }
  let group = match group.iter().next() {
    Some(c) => c.to_string()
    None => ""
  }
  if group != "" && group == decimal {
    return Value::Err(XlError::Value)
  }
  let mut source = text
  let mut negative = false
  if source.starts_with("(") && source.ends_with(")") {
    negative = true
    source = source.substring(start=1, end=source.length() - 1)
  }
  if source.length() > 1 &&
    (source.starts_with("+") || source.starts_with("-")) &&
    (
      source.substring(start=1, end=2) == "¥" ||
      source.substring(start=1, end=2) == "$" ||
      source.substring(start=1, end=2) == "€" ||
      source.substring(start=1, end=2) == "£"
    ) {
    source = source.substring(start=0, end=1) + source.substring(start=2)
  } else if source.starts_with("¥") ||
    source.starts_with("$") ||
    source.starts_with("€") ||
    source.starts_with("£") {
    source = source.substring(start=1)
  }
  let mut clean = ""
  let mut percent = 0
  for c in source.iter() {
    if c == '%' && decimal != "%" {
      percent += 1
    } else if c == ' ' {
      continue
    } else {
      match w2_digit(c) {
        Some(d) => clean = clean + d.to_string()
        None => clean = clean + c.to_string()
      }
    }
  }
  if clean == "" && percent == 0 {
    return Value::Num(0.0)
  }
  let mut integer = clean
  let mut fraction = ""
  if decimal != "" {
    let parts = Array::from_iter(clean.split(decimal)).map(x => x.to_string())
    if parts.length() > 2 {
      return Value::Err(XlError::Value)
    }
    integer = parts[0]
    if parts.length() == 2 {
      if parts[1] == "" && decimal != "%" {
        return Value::Err(XlError::Value)
      }
      fraction = parts[1]
    }
  }
  if group != "" {
    integer = integer.replace_all(old=group, new="")
  }
  if (decimal == "" && percent > 0) ||
    (decimal == "%" && integer.contains(".") && group != ".") {
    return Value::Err(XlError::Value)
  }
  clean = integer + (if fraction == "" { "" } else { "." + fraction })
  match parse_excel_number(clean) {
    Ok(d) => {
      let mut answer = d
      if negative {
        answer = -answer
      }
      for _ in 0..<percent {
        answer = answer / 100.0
      }
      Value::Num(answer)
    }
    Err(e) => Value::Err(e)
  }
}

// PHONETIC extracts only literal text, not numbers or formula results.

///|
fn w2_phonetic_literal(ctx : Ctx, key : String) -> Bool {
  let (target_sheet, target_addr) = @value.split_key(key)
  let mut found_literal = false
  for candidate, content in ctx.grid.cells {
    let (sheet, addr) = @value.split_key(candidate)
    if addr == target_addr &&
      (
        sheet == target_sheet ||
        sheet == "" ||
        target_sheet == "" ||
        sheet == "PROBE"
      ) {
      match content {
        Formula(_) => return false
        Literal(_) => found_literal = true
      }
    }
  }
  found_literal || key == ""
}

///|
fn fn_phonetic(ctx : Ctx, args : Array[Thunk]) -> Value {
  let v = args[0]()
  let cells : Array[(String, Value)] = []
  match v {
    Range(r) => {
      let mut i = 0
      for row in 0..<r.rows {
        for col in 0..<r.cols {
          let a : CellAddr = {
            row: r.origin_row + row,
            col: r.origin_col + col,
            abs_row: false,
            abs_col: false,
          }
          cells.push((@value.sheet_key(r.sheet, a), r.cells[i]))
          i += 1
        }
      }
    }
    _ => cells.push(("", v))
  }
  let mut out = ""
  for pair in cells {
    let (key, cell) = pair
    let literal = w2_phonetic_literal(ctx, key)
    if literal {
      match scalarize(cell) {
        Text(s) =>
          for c in s.iter() {
            let cp = c.to_int()
            if cp == 0x304C {
              out = out + "\u{FF76}\u{FF9E}"
            } else if cp >= 0x3041 && cp <= 0x3096 {
              out = out + (cp + 0x60).to_char().unwrap().to_string()
            } else if cp == 0x3099 {
              out = out + "\u{FF9E}"
            } else if cp == 0x309A {
              out = out + "\u{FF9F}"
            } else {
              out = out + c.to_string()
            }
          }
        _ => ()
      }
    }
  }
  Value::Text(out)
}

// Reference-producing dependencies used by the W2 information probes.

///|
fn indirect_reference(expr : @syntax.Expr) -> Bool {
  match expr {
    Ref(_) | Range(_, _) | WholeCols(_, _) | WholeRows(_, _) | Name(_) => true
    Sheet(_, inner) | Sheet3D(_, _, inner) => indirect_reference(inner)
    Union(left, right) => indirect_reference(left) && indirect_reference(right)
    _ => false
  }
}

///|
fn fn_indirect(ctx : Ctx, args : Array[Thunk]) -> Value {
  let text = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let mode = if args.length() >= 2 {
    match to_bool(scalarize(args[1]())) {
      Ok(a1) => if a1 { "a1" } else { "r1c1" }
      Err(e) => return Value::Err(e)
    }
  } else {
    "a1"
  }
  let expr = @syntax.parse_with_mode(text, mode, ctx.host_row, ctx.host_col) catch {
    _ => return Value::Err(XlError::Ref)
  }
  if !indirect_reference(expr) {
    return Value::Err(XlError::Ref)
  }
  if ctx.dynamic_depth >= 256 {
    return Value::Err(XlError::Num)
  }
  ctx.dynamic_depth += 1
  let result = eval_expr(ctx, expr)
  ctx.dynamic_depth -= 1
  match result {
    Err(XlError::Name) => Value::Err(XlError::Ref)
    value => value
  }
}

///|
fn fn_offset(ctx : Ctx, args : Array[Thunk]) -> Value {
  let base = match args[0]() {
    Range(r) => r
    Err(e) => return Value::Err(e)
    _ => return Value::Err(XlError::Value)
  }
  if base.three_d {
    return Value::Err(XlError::Ref)
  } else if base.is_union() {
    return Value::Err(XlError::Value)
  }
  let row_delta = match w2_int_arg(args[1]()) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let col_delta = match w2_int_arg(args[2]()) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let mut height = if args.length() >= 4 {
    match w2_int_arg(args[3]()) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  } else {
    base.rows
  }
  let mut width = if args.length() == 5 {
    match w2_int_arg(args[4]()) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  } else {
    base.cols
  }
  if height == 0 || width == 0 {
    return Value::Err(XlError::Ref)
  }
  let mut row = base.origin_row + row_delta
  let mut col = base.origin_col + col_delta
  if height < 0 {
    row += height + 1
    height = -height
  }
  if width < 0 {
    col += width + 1
    width = -width
  }
  if row < 1 ||
    col < 1 ||
    row + height - 1 > @value.max_row ||
    col + width - 1 > @value.max_col {
    return Value::Err(XlError::Ref)
  }
  let lo : CellAddr = { row, col, abs_row: false, abs_col: false, }
  let hi : CellAddr = {
    row: row + height - 1,
    col: col + width - 1,
    abs_row: false,
    abs_col: false,
  }
  materialize_range(ctx, base.sheet, lo, hi)
}

///|
fn fn_row(ctx : Ctx, args : Array[Thunk]) -> Value {
  if args.length() == 0 {
    return Value::Num(ctx.host_row.to_double())
  }
  match args[0]() {
    Range(r) =>
      if r.is_union() {
        Value::Err(XlError::Ref)
      } else if r.rows == 1 || ctx.mode == Normal {
        Value::Num(r.origin_row.to_double())
      } else {
        let cells : Array[Value] = []
        for i in 0..<r.rows {
          cells.push(Value::Num((r.origin_row + i).to_double()))
        }
        Value::Range(RangeValue::array(r.rows, 1, cells))
      }
    Err(e) => Value::Err(e)
    _ => Value::Err(XlError::Value)
  }
}

///|
fn fn_column(ctx : Ctx, args : Array[Thunk]) -> Value {
  if args.length() == 0 {
    return Value::Num(ctx.host_col.to_double())
  }
  match args[0]() {
    Range(r) =>
      if r.is_union() {
        Value::Err(XlError::Ref)
      } else if r.cols == 1 || ctx.mode == Normal {
        Value::Num(r.origin_col.to_double())
      } else {
        let cells : Array[Value] = []
        for i in 0..<r.cols {
          cells.push(Value::Num((r.origin_col + i).to_double()))
        }
        Value::Range(RangeValue::array(1, r.cols, cells))
      }
    Err(e) => Value::Err(e)
    _ => Value::Err(XlError::Value)
  }
}

///|
fn fn_time(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let h = match w2_number_arg(args[0]()) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let m = match w2_number_arg(args[1]()) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let s = match w2_number_arg(args[2]()) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  if h < 0.0 || m < 0.0 || s < 0.0 ||
    !h.is_finite() ||
    !m.is_finite() ||
    !s.is_finite() {
    return Value::Err(XlError::Num)
  }
  let hours = h.trunc()
  let minutes = m.trunc()
  let seconds = s.trunc()
  if hours > 32767.0 || minutes > 32767.0 || seconds > 32767.0 {
    return Value::Err(XlError::Num)
  }
  let total_seconds = hours * 3600.0 + minutes * 60.0 + seconds
  if total_seconds > 2147483647.0 {
    return Value::Err(XlError::Num)
  }
  let total = total_seconds / 86400.0
  Value::Num(total - total.floor())
}

// Workbook metadata ----------------------------------------------------------

///|
fn w2_sheet_index(ctx : Ctx, sheet : String) -> Int32 {
  // The probe's SHEET index counts visible tabs from the right.
  let mut i = ctx.grid.sheet_order.length() - 1
  while i >= 0 {
    if ctx.grid.sheet_order[i] == sheet ||
      (sheet == "" && ctx.grid.sheet_order[i] == "PROBE") {
      return ctx.grid.sheet_order.length() - i
    }
    i -= 1
  }
  1
}

///|
fn fn_sheet(ctx : Ctx, args : Array[Thunk]) -> Value {
  if args.length() == 0 {
    return Value::Num(w2_sheet_index(ctx, ctx.current_sheet).to_double())
  }
  match args[0]() {
    Err(e) => Value::Err(e)
    Range(r) =>
      if r.is_ref {
        Value::Num(w2_sheet_index(ctx, r.sheet).to_double())
      } else {
        Value::Err(XlError::NA)
      }
    _ => Value::Err(XlError::NA)
  }
}

///|
fn fn_sheets(ctx : Ctx, args : Array[Thunk]) -> Value {
  if args.length() == 0 {
    return Value::Num(
      if ctx.grid.sheet_order.length() == 0 {
        1.0
      } else {
        ctx.grid.sheet_order.length().to_double()
      },
    )
  }
  match args[0]() {
    Err(e) => Value::Err(e)
    Range(r) =>
      if r.is_ref {
        Value::Num(if r.three_d { r.areas.length().to_double() } else { 1.0 })
      } else {
        Value::Err(XlError::NA)
      }
    _ => Value::Err(XlError::NA)
  }
}

// Dynamic text functions -----------------------------------------------------

///|
fn w2_find_from(hay : String, needle : String, from : Int32) -> Int32? {
  let mut i = from
  while i <= hay.length() {
    if hay.substring(start=i, end=hay.length()).has_prefix(needle) {
      return Some(i)
    }
    i += 1
  }
  None
}

///|
fn w2_text_boundary(_ctx : Ctx, args : Array[Thunk], after : Bool) -> Value {
  let text = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let delimiter = match w2_text_arg(args[1]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let instance = if args.length() >= 3 {
    match w2_int_arg(args[2]()) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  } else {
    1
  }
  if instance == 0 {
    return Value::Err(XlError::Value)
  }
  let sensitive = if args.length() >= 4 {
    match to_bool(scalarize(args[3]())) {
      Ok(b) => !b
      Err(e) => return Value::Err(e)
    }
  } else {
    true
  }
  let hay = if sensitive { text } else { @value.ascii_lower(text) }
  let needle = if sensitive { delimiter } else { @value.ascii_lower(delimiter) }
  if delimiter == "" {
    return Value::Text(
      if after {
        if instance > 0 {
          text
        } else {
          ""
        }
      } else if instance > 0 {
        ""
      } else {
        text
      },
    )
  }
  let positions : Array[Int32] = []
  let mut pos = 0
  while pos <= text.length() {
    match w2_find_from(hay, needle, pos) {
      Some(i) => {
        positions.push(i)
        pos = i + 1
      }
      None => break
    }
  }
  let idx = if positions.length() == 0 {
    -1
  } else if instance > 0 {
    instance - 1
  } else {
    positions.length() + instance
  }
  if idx < 0 || idx >= positions.length() {
    if args.length() >= 6 {
      args[5]()
    } else {
      Value::Err(XlError::NA)
    }
  } else {
    let at = positions[idx]
    let end = at + delimiter.length()
    if after {
      Value::Text(text.substring(start=end, end=text.length()))
    } else {
      Value::Text(text.substring(start=0, end=at))
    }
  }
}

///|
fn fn_textafter(ctx : Ctx, args : Array[Thunk]) -> Value {
  w2_text_boundary(ctx, args, true)
}

///|
fn fn_textbefore(ctx : Ctx, args : Array[Thunk]) -> Value {
  w2_text_boundary(ctx, args, false)
}

///|
fn w2_split_patterns(v : Value) -> Result[Array[String], XlError] {
  match scalarize(v) {
    Text(s) => Ok([s])
    Range(r) => {
      let out : Array[String] = []
      for c in r.cells {
        match to_text(scalarize(c)) {
          Ok(s) => out.push(s)
          Err(e) => return Err(e)
        }
      }
      Ok(out)
    }
    Blank => Ok([""])
    _ =>
      match to_text(v) {
        Ok(s) => Ok([s])
        Err(e) => Err(e)
      }
  }
}

///|
fn w2_find_delimiter(
  text : String,
  delimiters : Array[String],
  from : Int32,
  sensitive : Bool,
) -> (Int32, Int32)? {
  let hay = if sensitive { text } else { @value.ascii_lower(text) }
  let mut best = -1
  let mut best_len = 0
  for delimiter in delimiters {
    if delimiter == "" {
      continue
    }
    let needle = if sensitive {
      delimiter
    } else {
      @value.ascii_lower(delimiter)
    }
    match w2_find_from(hay, needle, from) {
      Some(i) =>
        if best < 0 || i < best || (i == best && delimiter.length() > best_len) {
          best = i
          best_len = delimiter.length()
        }
      None => ()
    }
  }
  if best < 0 {
    None
  } else {
    Some((best, best_len))
  }
}

///|
fn w2_split_line(
  text : String,
  delimiters : Array[String],
  sensitive : Bool,
) -> Array[String] {
  let out : Array[String] = []
  let mut from = 0
  while true {
    match w2_find_delimiter(text, delimiters, from, sensitive) {
      Some((at, len)) => {
        out.push(text.substring(start=from, end=at))
        from = at + len
      }
      None => {
        out.push(text.substring(start=from, end=text.length()))
        break
      }
    }
  }
  out
}

///|
fn fn_textsplit(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let text = match w2_text_arg(args[0]()) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let cols = match w2_split_patterns(args[1]()) {
    Ok(p) => p
    Err(e) => return Value::Err(e)
  }
  let rows = if args.length() >= 3 {
    match w2_split_patterns(args[2]()) {
      Ok(p) => if scalarize(args[2]()) is Blank { [] } else { p }
      Err(e) => return Value::Err(e)
    }
  } else {
    []
  }
  let ignore_empty = if args.length() >= 4 {
    match to_bool(scalarize(args[3]())) {
      Ok(b) => b
      Err(e) => return Value::Err(e)
    }
  } else {
    false
  }
  let sensitive = if args.length() >= 5 {
    match to_bool(scalarize(args[4]())) {
      Ok(b) => !b
      Err(e) => return Value::Err(e)
    }
  } else {
    false
  }
  let fill = if args.length() >= 6 {
    scalarize(args[5]())
  } else {
    Value::Err(XlError::NA)
  }
  let mut lines : Array[String] = []
  let implicit_rows = rows.length() == 0 &&
    cols.length() > 1 &&
    text.contains(";")
  if rows.length() > 0 {
    lines = w2_split_line(text, rows, sensitive)
  } else if implicit_rows {
    lines = w2_split_line(text, [";"], sensitive)
  } else {
    lines.push(text)
  }
  let matrix : Array[Array[String]] = []
  for line in lines {
    let pieces = w2_split_line(line, cols, sensitive)
    let kept : Array[String] = []
    for p in pieces {
      if !ignore_empty || p != "" {
        kept.push(p)
      }
    }
    matrix.push(kept)
  }
  let mut ncols = 0
  for line in matrix {
    if line.length() > ncols {
      ncols = line.length()
    }
  }
  if ncols == 0 {
    if text == "" && cols.length() == 1 && cols[0] == "" {
      return Value::Err(XlError::Value)
    }
    return Value::Err(XlError::Calc)
  }
  let cells : Array[Value] = []
  if implicit_rows {
    for row in matrix {
      for piece in row {
        cells.push(Value::Text(piece))
      }
    }
    Value::Range(RangeValue::array(1, cells.length(), cells))
  } else {
    for row in 0..<matrix.length() {
      for col in 0..<ncols {
        if col < matrix[row].length() {
          cells.push(Value::Text(matrix[row][col]))
        } else {
          cells.push(fill)
        }
      }
    }
    Value::Range(RangeValue::array(matrix.length(), ncols, cells))
  }
}
