// M10 W4: date/time, business-day, coupon, annuity, depreciation, cash-flow,
// bond and yield functions.  Expectations are pinned by corpus/cases/w4.json.
// No clock, locale, filesystem or host state is read here.

///|
fn w4_args(args : Array[Thunk]) -> Result[Array[Value], XlError] {
  let vals = eager(args)
  match first_error(vals) {
    Some(e) => Err(e)
    None => Ok(vals)
  }
}

///|
fn w4_number(v : Value) -> Result[Double, XlError] {
  match scalarize(v) {
    Bool(_) => Err(XlError::Value)
    _ => to_number(scalarize(v))
  }
}

///|
fn w4_number_any(v : Value) -> Result[Double, XlError] {
  to_number(scalarize(v))
}

///|
fn w4_int(v : Value) -> Result[Int32, XlError] {
  match w4_number(v) {
    Ok(d) =>
      if d.is_finite() && d.abs() < 1.0e15 {
        Ok(d.trunc().to_int())
      } else {
        Err(XlError::Num)
      }
    Err(e) => Err(e)
  }
}

///|
fn w4_date(v : Value) -> Result[Int32, XlError] {
  w4_date_system(v, false)
}

///|
fn w4_date_system(v : Value, date1904 : Bool) -> Result[Int32, XlError] {
  match w4_number_any(v) {
    Ok(d) =>
      if !d.is_finite() || d < 0.0 {
        Err(XlError::Num)
      } else {
        match serial_to_ymd_system(d, date1904) {
          Ok(_) => Ok(d.trunc().to_int())
          Err(e) => Err(e)
        }
      }
    Err(e) => Err(e)
  }
}

///|
fn w4_opt_number(
  vals : Array[Value],
  i : Int32,
  default : Double,
  strict : Bool,
) -> Result[Double, XlError] {
  if i >= vals.length() {
    Ok(default)
  } else if strict {
    w4_number(vals[i])
  } else {
    w4_number_any(vals[i])
  }
}

///|
fn w4_basis(v : Value) -> Result[Int32, XlError] {
  match w4_int(v) {
    Ok(b) => if b >= 0 && b <= 4 { Ok(b) } else { Err(XlError::Num) }
    Err(e) => Err(e)
  }
}

///|
fn w4_frequency(v : Value) -> Result[Int32, XlError] {
  match w4_int(v) {
    Ok(f) => if f == 1 || f == 2 || f == 4 { Ok(f) } else { Err(XlError::Num) }
    Err(e) => Err(e)
  }
}

///|
fn w4_out(d : Double) -> Value {
  if d.is_finite() {
    Value::Num(d)
  } else {
    Value::Err(XlError::Num)
  }
}

///|
fn w4_err(e : XlError) -> Value {
  Value::Err(e)
}

///|
fn w4_is_leap(y : Int32) -> Bool {
  (y % 4 == 0 && y % 100 != 0) || y % 400 == 0
}

///|
fn w4_year_days(y : Int32) -> Int32 {
  if w4_is_leap(y) {
    366
  } else {
    365
  }
}

///|
fn w4_mod(a : Int32, b : Int32) -> Int32 {
  let r = a % b
  if r < 0 {
    r + b
  } else {
    r
  }
}

///|
fn w4_weekday_mon0(serial : Int32) -> Int32 {
  w4_weekday_mon0_system(serial, false)
}

///|
fn w4_weekday_mon0_system(serial : Int32, date1904 : Bool) -> Int32 {
  if date1904 {
    return w4_mod(serial + 4, 7)
  }
  // Serial 60 is Excel's phantom leap day. From serial 61 onward the
  // proleptic weekday must be shifted back one day to match Excel.
  if serial == 1 {
    // Excel's WEEKDAY/business-day functions retain the Lotus epoch Sunday.
    6
  } else if serial == 60 {
    3
  } else if serial >= 61 {
    w4_mod(serial - 2, 7)
  } else {
    w4_mod(serial - 1, 7)
  }
}

///|
fn w4_add_months(serial : Int32, months : Int32) -> Result[Int32, XlError] {
  w4_add_months_system(serial, months, false)
}

///|
fn w4_add_months_system(
  serial : Int32,
  months : Int32,
  date1904 : Bool,
) -> Result[Int32, XlError] {
  let (y, m, d) = match serial_to_ymd_system(serial.to_double(), date1904) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let total = y * 12 + (m - 1) + months
  let yy = fdiv(total, 12)
  let mm = total - yy * 12 + 1
  let lower = if date1904 { 1904 } else { 1900 }
  if yy < lower || yy > 9999 {
    return Err(XlError::Num)
  }
  let dd = if d < days_in_month(yy, mm) { d } else { days_in_month(yy, mm) }
  date_serial_system(yy, mm, dd, date1904)
}

// Excel's two 30/360 variants.  The US variant preserves the Lotus-era
// last-day-of-February adjustment used by DAYS360 (including 29-Feb -> -1).

///|
fn w4_days360(a : Int32, b : Int32, european : Bool) -> Int32 {
  w4_days360_system(a, b, european, false)
}

///|
fn w4_days360_system(
  a : Int32,
  b : Int32,
  european : Bool,
  date1904 : Bool,
) -> Int32 {
  let (y1, m1, day1) = match serial_to_ymd_system(a.to_double(), date1904) {
    Ok(v) => v
    Err(_) => return 0
  }
  let (y2, m2, day2) = match serial_to_ymd_system(b.to_double(), date1904) {
    Ok(v) => v
    Err(_) => return 0
  }
  let mut d1 = day1
  let mut d2 = day2
  // Excel's pre-March-1900 keys retain the real February length. Only the
  // start date receives the NASD February adjustment; leaving the end date
  // intact preserves both 29-Feb -> -1 and 1-Jan -> 58.
  let start_feb_end = y1 == 1900 && m1 == 2 && day1 == 28
  if !start_feb_end && m1 == 2 && day1 == days_in_month(y1, 2) {
    d1 = 30
  } else if d1 == 31 {
    d1 = 30
  }
  if european {
    if d2 == 31 {
      d2 = 30
    }
  } else if d2 == 31 && d1 == 30 {
    d2 = 30
  }
  360 * (y2 - y1) + 30 * (m2 - m1) + (d2 - d1)
}

///|
fn w4_day_count(a : Int32, b : Int32, basis : Int32) -> Double {
  w4_day_count_system(a, b, basis, false)
}

///|
fn w4_day_count_system(
  a : Int32,
  b : Int32,
  basis : Int32,
  date1904 : Bool,
) -> Double {
  match basis {
    0 => w4_days360_system(a, b, false, date1904).to_double()
    4 => w4_days360_system(a, b, true, date1904).to_double()
    _ => (b - a).to_double()
  }
}

///|
fn w4_basis_year_days(a : Int32, b : Int32, basis : Int32) -> Double {
  w4_basis_year_days_system(a, b, basis, false)
}

///|
fn w4_basis_year_days_system(
  a : Int32,
  b : Int32,
  basis : Int32,
  date1904 : Bool,
) -> Double {
  match basis {
    0 | 2 | 4 => 360.0
    3 => 365.0
    _ => {
      let (y1, _, _) = match serial_to_ymd_system(a.to_double(), date1904) {
        Ok(v) => v
        Err(_) => return 365.0
      }
      let (y2, _, _) = match serial_to_ymd_system(b.to_double(), date1904) {
        Ok(v) => v
        Err(_) => return 365.0
      }
      if y1 == y2 {
        365.0
      } else {
        let lo = if y1 < y2 { y1 } else { y2 }
        let hi = if y1 > y2 { y1 } else { y2 }
        let mut leap = 0
        for y in lo..<(hi + 2) {
          if w4_is_leap(y) {
            leap += 1
          }
        }
        365.0 + leap.to_double() / (hi - lo + 1).to_double()
      }
    }
  }
}

///|
fn w4_yearfrac(a : Int32, b : Int32, basis : Int32) -> Double {
  w4_yearfrac_system(a, b, basis, false)
}

///|
fn w4_yearfrac_system(
  a : Int32,
  b : Int32,
  basis : Int32,
  date1904 : Bool,
) -> Double {
  let lo = if a <= b { a } else { b }
  let hi = if a >= b { a } else { b }
  if basis == 1 {
    let (y1, m1, d1) = serial_to_ymd_system(lo.to_double(), date1904).unwrap()
    let (y2, m2, d2) = serial_to_ymd_system(hi.to_double(), date1904).unwrap()
    if y1 == y2 {
      return (hi - lo).to_double() / w4_year_days(y1).to_double()
    }
    if y2 == y1 + 1 && (m2 < m1 || (m2 == m1 && d2 <= d1)) {
      let feb29_start = w4_is_leap(y1) &&
        (match date_serial_system(y1, 2, 29, date1904) {
          Ok(v) => lo <= v
          Err(_) => false
        })
      let feb29_end = w4_is_leap(y2) &&
        (match date_serial_system(y2, 2, 29, date1904) {
          Ok(v) => hi >= v
          Err(_) => false
        })
      let denominator = if feb29_start || feb29_end { 366.0 } else { 365.0 }
      return (hi - lo).to_double() / denominator
    }
    let mut days = 0
    for y in y1..<=y2 {
      days += w4_year_days(y)
    }
    return (hi - lo).to_double() * (y2 - y1 + 1).to_double() / days.to_double()
  }
  // Excel's YEARFRAC basis 4 follows the NASD February adjustment in the
  // adjudicated cases, unlike the strictly European DAYS360 basis 4.
  if basis == 0 || basis == 4 {
    let (y1, m1, day1) = serial_to_ymd_system(lo.to_double(), date1904).unwrap()
    let (y2, m2, day2) = serial_to_ymd_system(hi.to_double(), date1904).unwrap()
    let start_feb_end = y1 == 1900 && m1 == 2 && day1 == 28
    let mut d1 = day1
    let mut d2 = day2
    if !start_feb_end && m1 == 2 && day1 == days_in_month(y1, 2) {
      d1 = 30
    } else if d1 == 31 {
      d1 = 30
    }
    if d2 == 31 && day1 >= 30 {
      d2 = 30
    }
    let count = 360 * (y2 - y1) + 30 * (m2 - m1) + (d2 - d1)
    return count.to_double() / 360.0
  }
  w4_day_count_system(lo, hi, basis, date1904) /
  w4_basis_year_days_system(lo, hi, basis, date1904)
}

///|
fn w4_parse_uint(s : String) -> Int32? {
  let chars = Array::from_iter(s.iter())
  if chars.length() == 0 {
    return None
  }
  let mut n = 0
  for c in chars {
    if c < '0' || c > '9' {
      return None
    }
    n = n * 10 + (c.to_int() - 48)
    if n > 100000000 {
      return None
    }
  }
  Some(n)
}

///|
fn w4_month_number(s : String) -> Int32? {
  let t = @value.unicode_lower(s.trim().to_string())
  let names = [
    "jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov",
    "dec",
  ]
  let mut i = 0
  while i < 12 {
    if t.starts_with(names[i]) && t.length() <= 9 {
      return Some(i + 1)
    }
    i += 1
  }
  w4_parse_uint(t)
}

///|
fn w4_valid_date(y : Int32, m : Int32, d : Int32) -> Int32? {
  w4_valid_date_system(y, m, d, false)
}

///|
fn w4_valid_date_system(
  y : Int32,
  m : Int32,
  d : Int32,
  date1904 : Bool,
) -> Int32? {
  let lower = if date1904 { 1904 } else { 1900 }
  if y < lower || y > 9999 || m < 1 || m > 12 || d < 1 || d > days_in_month(y, m) {
    return None
  }
  match date_serial_system(y, m, d, date1904) {
    Ok(s) =>
      match serial_to_ymd_system(s.to_double(), date1904) {
        Ok((yy, mm, dd)) =>
          if yy == y && mm == m && dd == d {
            Some(s)
          } else {
            None
          }
        Err(_) => None
      }
    Err(_) => None
  }
}

///|
fn w4_parse_named_date(s : String) -> Int32? {
  w4_parse_named_date_system(s, false)
}

///|
fn w4_parse_named_date_system(s : String, date1904 : Bool) -> Int32? {
  let clean = s.trim().to_string().replace_all(old=",", new=" ")
  let parts = Array::from_iter(clean.split(" ")).filter(x => x.length() > 0)
  if parts.length() == 3 {
    let a = parts[0].trim().to_string()
    let b = parts[1].trim().to_string()
    let c = parts[2].trim().to_string()
    if a.length() == 4 {
      let y = w4_parse_uint(a)
      let m = w4_month_number(b)
      let d = w4_parse_uint(c)
      match (y, m, d) {
        (Some(y), Some(m), Some(d)) => return w4_valid_date_system(y, m, d, date1904)
        _ => return None
      }
    }
    if c.length() == 4 {
      let y = w4_parse_uint(c)
      let d = w4_parse_uint(a)
      let m = w4_month_number(b)
      match (y, m, d) {
        (Some(y), Some(m), Some(d)) => return w4_valid_date_system(y, m, d, date1904)
        _ => ()
      }
      let d = w4_parse_uint(b)
      let m = w4_month_number(a)
      match (y, m, d) {
        (Some(y), Some(m), Some(d)) => return w4_valid_date_system(y, m, d, date1904)
        _ => return None
      }
    }
  }
  if clean.contains("年") && clean.contains("月") && clean.contains("日") {
    let normalized = clean.replace_all(old="年", new="/")
      .replace_all(old="月", new="/")
      .replace_all(old="日", new="")
    let p = Array::from_iter(normalized.split("/")).map(x => x.to_string())
    if p.length() == 3 {
      let y = w4_parse_uint(p[0])
      let m = w4_parse_uint(p[1])
      let d = w4_parse_uint(p[2])
      match (y, m, d) {
        (Some(y), Some(m), Some(d)) => return w4_valid_date_system(y, m, d, date1904)
        _ => return None
      }
    }
  }
  if clean.contains("-") {
    let p = Array::from_iter(clean.split("-")).map(x => x.to_string())
    if p.length() == 3 {
      let d = w4_parse_uint(p[0])
      let m = w4_month_number(p[1])
      let y = w4_parse_uint(p[2])
      match (y, m, d) {
        (Some(y), Some(m), Some(d)) => return w4_valid_date_system(y, m, d, date1904)
        _ => return None
      }
    }
  }
  None
}

///|
fn w4_date_text(s : String) -> Int32? {
  w4_date_text_system(s, false)
}

///|
fn w4_date_text_system(s : String, date1904 : Bool) -> Int32? {
  let t = s.trim().to_string()
  if t.length() == 0 {
    return None
  }
  // Numeric-looking strings are not dates for DATEVALUE.
  if !t.contains("-") &&
    !t.contains("/") &&
    !t.contains("年") &&
    !t.contains(",") &&
    !@value.unicode_lower(t).contains("jan") &&
    !@value.unicode_lower(t).contains("feb") &&
    !@value.unicode_lower(t).contains("mar") &&
    !@value.unicode_lower(t).contains("apr") &&
    !@value.unicode_lower(t).contains("may") &&
    !@value.unicode_lower(t).contains("jun") &&
    !@value.unicode_lower(t).contains("jul") &&
    !@value.unicode_lower(t).contains("aug") &&
    !@value.unicode_lower(t).contains("sep") &&
    !@value.unicode_lower(t).contains("oct") &&
    !@value.unicode_lower(t).contains("nov") &&
    !@value.unicode_lower(t).contains("dec") {
    return None
  }
  match to_number_system(Value::Text(t), date1904) {
    Ok(d) => {
      let upper = if date1904 { 2957003.0 } else { 2958465.0 }
      if d.is_finite() && d >= 0.0 && d <= upper {
        match serial_to_ymd_system(d, date1904) {
          Ok(_) => Some(d.trunc().to_int())
          Err(_) => None
        }
      } else {
        None
      }
    }
    Err(_) => w4_parse_named_date_system(t, date1904)
  }
}

///|
fn w4_parse_decimal(s : String) -> Double? {
  let t = s.trim().to_string()
  if t.length() == 0 {
    return None
  }
  Some(@string.parse_double(t[:]) catch { _ => return None })
}

///|
fn w4_time_text(s : String, with_date : Bool) -> Double? {
  w4_time_text_system(s, with_date, false)
}

///|
fn w4_time_text_system(
  s : String,
  with_date : Bool,
  date1904 : Bool,
) -> Double? {
  let raw = s.trim().to_string()
  if raw.length() == 0 {
    return None
  }
  let lower = @value.unicode_lower(raw)
  let mut body = lower
  let mut pm = false
  let mut am = false
  if body.ends_with("pm") {
    pm = true
    body = body.substring(start=0, end=body.length() - 2).trim().to_string()
  } else if body.ends_with("am") {
    am = true
    body = body.substring(start=0, end=body.length() - 2).trim().to_string()
  }
  let mut date_serial = 0
  let mut clock = body
  if body.contains("-") || body.contains("/") {
    match w4_date_text_system(body, date1904) {
      Some(ds) => {
        date_serial = ds
        let chars = Array::from_iter(body.iter())
        let mut sp = -1
        for i in 0..<chars.length() {
          if chars[i] == ' ' {
            sp = i
            break
          }
        }
        if sp < 0 || sp + 1 >= body.length() {
          return None
        }
        clock = body.substring(start=sp + 1).trim().to_string()
      }
      None => return None
    }
  }
  let p = Array::from_iter(clock.split(":")).map(x => x.to_string())
  if p.length() < 2 || p.length() > 3 {
    return None
  }
  let h = match w4_parse_decimal(p[0]) {
    Some(v) => v
    None => return None
  }
  let m = match w4_parse_decimal(p[1]) {
    Some(v) => v
    None => return None
  }
  let sec = if p.length() == 3 {
    match w4_parse_decimal(p[2]) {
      Some(v) => v
      None => return None
    }
  } else {
    0.0
  }
  let mut hh = h.trunc()
  if pm && hh < 12.0 {
    hh += 12.0
  }
  if am && hh == 12.0 {
    hh = 0.0
  }
  if hh < 0.0 || m < 0.0 || sec < 0.0 {
    return None
  }
  let frac = (hh * 3600.0 + m.trunc() * 60.0 + sec) / 86400.0
  let frac = frac - frac.floor()
  if with_date && date_serial > 0 {
    Some(date_serial.to_double() + frac - date_serial.to_double())
  } else {
    Some(frac)
  }
}

///|
fn w4_clock(v : Value) -> Result[Double, XlError] {
  match scalarize(v) {
    Text(s) =>
      match w4_time_text(s, false) {
        Some(d) => Ok(d)
        None =>
          match w4_parse_decimal(s) {
            Some(d) =>
              if d.is_finite() && d >= 0.0 && d <= 2958465.999999999 {
                Ok(d)
              } else {
                Err(XlError::Num)
              }
            None => Err(XlError::Value)
          }
      }
    _ =>
      match w4_number_any(v) {
        Ok(d) =>
          if d.is_finite() && d >= 0.0 && d <= 2958465.999999999 {
            Ok(d)
          } else {
            Err(XlError::Num)
          }
        Err(e) => Err(e)
      }
  }
}

///|
fn fn_datevalue(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  match scalarize(vals[0]) {
    Text(s) =>
      match w4_date_text_system(s, ctx.grid.date1904) {
        Some(d) => Value::Num(d.to_double())
        None => Value::Err(XlError::Value)
      }
    Err(e) => Value::Err(e)
    _ => Value::Err(XlError::Value)
  }
}

///|
fn fn_timevalue(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  match scalarize(vals[0]) {
    Text(s) =>
      match w4_time_text_system(s, true, ctx.grid.date1904) {
        Some(d) => w4_out(d)
        None => Value::Err(XlError::Value)
      }
    Err(e) => Value::Err(e)
    _ => Value::Err(XlError::Value)
  }
}

///|
fn w4_clock_part(v : Value, part : Int32) -> Value {
  let d = match w4_clock(v) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let frac = d - d.floor()
  let raw_seconds = frac * 86400.0
  let whole_seconds = (raw_seconds + 1.0e-7).floor().to_int()
  let fraction = raw_seconds - whole_seconds.to_double()
  let rounded = if fraction > 0.5000001 { whole_seconds + 1 } else { whole_seconds }
  let seconds = w4_mod(rounded, 86400)
  let n = if part == 0 {
    seconds / 3600
  } else if part == 1 {
    seconds % 3600 / 60
  } else {
    seconds % 60
  }
  Value::Num(n.to_double())
}

///|
fn fn_hour(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w4_clock_part(args[0](), 0)
}

///|
fn fn_minute(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w4_clock_part(args[0](), 1)
}

///|
fn fn_second(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w4_clock_part(args[0](), 2)
}

///|
fn fn_days(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let end = match w4_number_any(vals[0]) {
    Ok(d) =>
      if !d.is_finite() || d < 0.0 || d > 2958465.0 {
        return Value::Err(XlError::Num)
      } else {
        d.trunc().to_int()
      }
    Err(e) => return Value::Err(e)
  }
  let start = match w4_number_any(vals[1]) {
    Ok(d) =>
      if !d.is_finite() || d < 0.0 || d > 2958465.0 {
        return Value::Err(XlError::Num)
      } else {
        d.trunc().to_int()
      }
    Err(e) => return Value::Err(e)
  }
  Value::Num((end - start).to_double())
}

///|
fn fn_days360(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let a = match w4_date_system(vals[0], ctx.grid.date1904) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let b = match w4_date_system(vals[1], ctx.grid.date1904) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let european = if vals.length() >= 3 {
    match w4_number_any(vals[2]) {
      Ok(d) => d != 0.0
      Err(e) => return w4_err(e)
    }
  } else {
    false
  }
  Value::Num(w4_days360(a, b, european).to_double())
}

///|
fn fn_edate(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let start = match w4_date_system(vals[0], ctx.grid.date1904) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let months = match w4_int(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  match w4_add_months_system(start, months, ctx.grid.date1904) {
    Ok(v) => Value::Num(v.to_double())
    Err(e) => w4_err(e)
  }
}

///|
fn fn_datedif(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let start = match w4_date(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let end = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let unit = match to_text(scalarize(vals[2])) {
    Ok(s) => @value.ascii_upper(s)
    Err(e) => return w4_err(e)
  }
  if end < start {
    return Value::Err(XlError::Num)
  }
  let (sy, sm, sd) = serial_to_ymd(start.to_double()).unwrap()
  let (ey, em, ed) = serial_to_ymd(end.to_double()).unwrap()
  let mut years = ey - sy
  if em < sm || (em == sm && ed < sd) {
    years -= 1
  }
  let mut months = (ey - sy) * 12 + (em - sm)
  if ed < sd {
    months -= 1
  }
  let n = match unit {
    "Y" => years
    "M" => months
    "D" => end - start
    "MD" => {
      let mut d = ed - sd
      if d < 0 {
        let pm = if em == 1 { 12 } else { em - 1 }
        let py = if em == 1 { ey - 1 } else { ey }
        d += days_in_month(py, pm)
      }
      d
    }
    "YM" => months - years * 12
    "YD" => {
      let mut yy = ey
      if em < sm || (em == sm && ed < sd) {
        yy -= 1
      }
      let anchor = match date_serial(yy, sm, sd) {
        Ok(v) => v
        Err(e) => return w4_err(e)
      }
      end - anchor
    }
    _ => return Value::Err(XlError::Num)
  }
  Value::Num(n.to_double())
}

///|
fn fn_weekday(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let d = match w4_date_system(vals[0], ctx.grid.date1904) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let typ = if vals.length() >= 2 {
    match w4_int(vals[1]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    1
  }
  let wd = w4_weekday_mon0_system(d, ctx.grid.date1904)
  let n = match typ {
    1 => w4_mod(wd + 1, 7) + 1
    2 => wd + 1
    3 => wd
    11..<=17 => w4_mod(wd - (typ - 11), 7) + 1
    _ => return Value::Err(XlError::Num)
  }
  Value::Num(n.to_double())
}

///|
fn w4_iso_week(serial : Int32) -> Int32 {
  w4_iso_week_system(serial, false)
}

///|
fn w4_iso_week_system(serial : Int32, date1904 : Bool) -> Int32 {
  if !date1904 && serial == 1 {
    return 52
  }
  let wd = w4_weekday_mon0_system(serial, date1904)
  let thursday = serial + (3 - wd)
  // The Thursday of serial 0 is in 1899. Use the underlying proleptic
  // calendar for ISO-year arithmetic instead of rejecting that intermediate
  // serial through the Excel-facing [0, 2958465] date bounds.
  let (iso_year, _, _) = civil_from_days(serial_to_days(thursday, date1904))
  let jan4 = days_to_serial(days_from_civil(iso_year, 1, 4), date1904)
  let week1 = jan4 - w4_weekday_mon0_system(jan4, date1904)
  (thursday - week1) / 7 + 1
}

///|
fn fn_isoweeknum(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  match w4_date_system(vals[0], ctx.grid.date1904) {
    Ok(d) => Value::Num(w4_iso_week_system(d, ctx.grid.date1904).to_double())
    Err(e) => w4_err(e)
  }
}

///|
fn fn_weeknum(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let d = match w4_date_system(vals[0], ctx.grid.date1904) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let typ = if vals.length() >= 2 {
    match w4_int(vals[1]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    1
  }
  if typ == 21 {
    return Value::Num(w4_iso_week_system(d, ctx.grid.date1904).to_double())
  }
  if typ != 1 && typ != 2 && (typ < 11 || typ > 17) {
    return Value::Err(XlError::Num)
  }
  let (y, _, _) = serial_to_ymd_system(d.to_double(), ctx.grid.date1904).unwrap()
  let jan1 = match date_serial_system(y, 1, 1, ctx.grid.date1904) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let first_wd = if typ == 2 {
    w4_weekday_mon0_system(jan1, ctx.grid.date1904)
  } else if typ >= 11 && typ <= 17 {
    w4_mod(
      w4_weekday_mon0_system(jan1, ctx.grid.date1904) - (typ - 11),
      7,
    )
  } else {
    w4_mod(w4_weekday_mon0_system(jan1, ctx.grid.date1904) + 1, 7)
  }
  let week = (d - jan1 + first_wd) / 7 + 1
  Value::Num(week.to_double())
}

///|
fn fn_yearfrac(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if scalarize(vals[0]) is Bool(_) || scalarize(vals[1]) is Bool(_) {
    return Value::Err(XlError::Value)
  }
  let a = match w4_date_system(vals[0], ctx.grid.date1904) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let b = match w4_date_system(vals[1], ctx.grid.date1904) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let basis = if vals.length() >= 3 {
    match w4_basis(vals[2]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  w4_out(w4_yearfrac_system(a, b, basis, ctx.grid.date1904))
}

///|
fn w4_weekend_mask(v : Value, intl : Bool) -> Result[Array[Bool], XlError] {
  let mask : Array[Bool] = []
  match scalarize(v) {
    Text(s) => {
      if !intl || s.length() != 7 {
        return Err(XlError::Value)
      }
      let chars = Array::from_iter(s.iter())
      for c in chars {
        if c != '0' && c != '1' {
          return Err(XlError::Value)
        }
        mask.push(c == '1')
      }
      Ok(mask)
    }
    _ => {
      let n = match w4_int(v) {
        Ok(n) => n
        Err(e) => return Err(e)
      }
      let mut bits : Array[Bool] = []
      match n {
        1 => bits = [false, false, false, false, false, true, true]
        2 => bits = [true, false, false, false, false, false, true]
        3 => bits = [true, true, false, false, false, false, false]
        4 => bits = [false, true, true, false, false, false, false]
        5 => bits = [false, false, true, true, false, false, false]
        6 => bits = [false, false, false, true, true, false, false]
        7 => bits = [false, false, false, false, true, true, false]
        11 => bits = [false, false, false, false, false, false, true]
        12 => bits = [true, false, false, false, false, false, false]
        13 => bits = [false, true, false, false, false, false, false]
        14 => bits = [false, false, true, false, false, false, false]
        15 => bits = [false, false, false, true, false, false, false]
        16 => bits = [false, false, false, false, true, false, false]
        17 => bits = [false, false, false, false, false, true, false]
        _ => return Err(XlError::Num)
      }
      Ok(bits)
    }
  }
}

///|
fn w4_holidays(v : Value) -> Result[Map[Int32, Bool], XlError] {
  let out : Map[Int32, Bool] = Map::new()
  let cells = match v {
    Range(r) => r.cells
    _ => [scalarize(v)]
  }
  for c in cells {
    match c {
      Blank => ()
      Bool(_) => return Err(XlError::Value)
      Text(_) =>
        match to_number(c) {
          Ok(d) =>
            if !d.is_finite() || d < 0.0 || d > 2958465.0 {
              return Err(XlError::Value)
            } else {
              out[d.trunc().to_int()] = true
            }
          Err(_) => return Err(XlError::Value)
        }
      _ =>
        match w4_number_any(c) {
          Ok(d) =>
            if !d.is_finite() || d < 0.0 || d > 2958465.0 {
              return Err(XlError::Value)
            } else {
              out[d.trunc().to_int()] = true
            }
          Err(e) => return Err(e)
        }
    }
  }
  Ok(out)
}

///|
fn w4_networkdays_count(
  start : Int32,
  end : Int32,
  mask : Array[Bool],
  holidays : Map[Int32, Bool],
  date1904 : Bool,
) -> Int32 {
  if start == end {
    return if mask[w4_weekday_mon0_system(start, date1904)] || holidays.contains(start) {
      0
    } else {
      1
    }
  }
  let sign = if start < end { 1 } else { -1 }
  let lo = if start < end { start } else { end }
  let hi = if start > end { start } else { end }
  let mut count = 0
  for d in lo..<(hi + 1) {
    if !mask[w4_weekday_mon0_system(d, date1904)] && !holidays.contains(d) {
      count += 1
    }
  }
  sign * count
}

///|
fn fn_networkdays(ctx : Ctx, args : Array[Thunk]) -> Value {
  fn_networkdays_impl(args, false, ctx.grid.date1904)
}

///|
fn fn_networkdays_intl(ctx : Ctx, args : Array[Thunk]) -> Value {
  fn_networkdays_impl(args, true, ctx.grid.date1904)
}

///|
fn fn_networkdays_impl(
  args : Array[Thunk],
  intl : Bool,
  date1904 : Bool,
) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let start = match w4_date_system(vals[0], date1904) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let end = match w4_date_system(vals[1], date1904) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let mask = if intl && vals.length() >= 3 {
    match w4_weekend_mask(vals[2], true) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    [false, false, false, false, false, true, true]
  }
  let hi = if intl { 3 } else { 2 }
  let holidays = if vals.length() > hi {
    match w4_holidays(vals[hi]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    Map::new()
  }
  Value::Num(w4_networkdays_count(start, end, mask, holidays, date1904).to_double())
}

///|
fn fn_workday(ctx : Ctx, args : Array[Thunk]) -> Value {
  fn_workday_impl(args, false, ctx.grid.date1904)
}

///|
fn fn_workday_intl(ctx : Ctx, args : Array[Thunk]) -> Value {
  fn_workday_impl(args, true, ctx.grid.date1904)
}

///|
fn fn_workday_impl(
  args : Array[Thunk],
  intl : Bool,
  date1904 : Bool,
) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let start = match w4_date_system(vals[0], date1904) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let days = match w4_int(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let mask = if intl && vals.length() >= 3 {
    match w4_weekend_mask(vals[2], true) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    [false, false, false, false, false, true, true]
  }
  let hi = if intl { 3 } else { 2 }
  let holidays = if vals.length() > hi {
    match w4_holidays(vals[hi]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    Map::new()
  }
  if days == 0 {
    return Value::Num(start.to_double())
  }
  let step = if days > 0 { 1 } else { -1 }
  let mut left = if days > 0 { days } else { -days }
  let mut d = start
  let mut steps = 0
  while left > 0 {
    d += step
    steps += 1
    let upper = if date1904 { 2957003 } else { 2958465 }
    if d < 0 || d > upper || steps > upper + 1 {
      return Value::Err(XlError::Num)
    }
    if !mask[w4_weekday_mon0_system(d, date1904)] && !holidays.contains(d) {
      left -= 1
    }
  }
  Value::Num(d.to_double())
}

///|
fn w4_add_coupon_months(serial : Int32, months : Int32) -> Result[Int32, XlError] {
  let (y, m, d) = match serial_to_ymd(serial.to_double()) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  if d != days_in_month(y, m) {
    return w4_add_months(serial, months)
  }
  let total = y * 12 + (m - 1) + months
  let yy = fdiv(total, 12)
  let mm = total - yy * 12 + 1
  if yy < 1900 || yy > 9999 {
    return Err(XlError::Num)
  }
  date_serial(yy, mm, days_in_month(yy, mm))
}

///|
fn w4_coupon_pair_with(
  add_months : (Int32, Int32) -> Result[Int32, XlError],
  settlement : Int32,
  maturity : Int32,
  frequency : Int32,
) -> (Int32, Int32)? {
  if maturity <= settlement {
    return None
  }
  let step = 12 / frequency
  let (sy, sm, sd) = match serial_to_ymd(settlement.to_double()) {
    Ok(v) => v
    Err(_) => return None
  }
  let (my, mm, _) = match serial_to_ymd(maturity.to_double()) {
    Ok(v) => v
    Err(_) => return None
  }
  let mut months = (my - sy) * 12 + (mm - sm)
  let maturity_day = match serial_to_ymd(maturity.to_double()) {
    Ok((_, _, d)) => d
    Err(_) => return None
  }
  if sd > maturity_day {
    months += 1
  }
  let n = fdiv(months + step - 1, step)
  if n <= 0 {
    return None
  }
  let mut prev = match add_months(maturity, -n * step) {
    Ok(v) => v
    Err(_) => return None
  }
  let mut next = match add_months(maturity, -(n - 1) * step) {
    Ok(v) => v
    Err(_) => return None
  }
  while next <= settlement {
    prev = next
    next = match add_months(prev, step) {
      Ok(v) => v
      Err(_) => return None
    }
  }
  while prev > settlement {
    next = prev
    prev = match add_months(prev, -step) {
      Ok(v) => v
      Err(_) => return None
    }
  }
  Some((prev, next))
}

///|
fn w4_coupon_pair(
  settlement : Int32,
  maturity : Int32,
  frequency : Int32,
) -> (Int32, Int32)? {
  w4_coupon_pair_with(w4_add_coupon_months, settlement, maturity, frequency)
}

///|
fn w4_coupon_count(
  settlement : Int32,
  maturity : Int32,
  frequency : Int32,
) -> Int32? {
  match w4_coupon_pair(settlement, maturity, frequency) {
    None => None
    Some((_, ncd)) => {
      let step = 12 / frequency
      let mut n = 0
      let mut d = ncd
      while d <= maturity {
        n += 1
        if d == maturity {
          break
        }
        d = match w4_add_coupon_months(d, step) {
          Ok(v) => v
          Err(_) => return None
        }
      }
      Some(n)
    }
  }
}

///|
fn w4_coupon_days(
  pcd : Int32,
  ncd : Int32,
  frequency : Int32,
  basis : Int32,
) -> Double {
  if basis == 1 {
    (ncd - pcd).to_double()
  } else if basis == 3 {
    365.0 / frequency.to_double()
  } else {
    360.0 / frequency.to_double()
  }
}

///|
fn w4_coupon_args(
  vals : Array[Value],
) -> Result[(Int32, Int32, Int32, Int32), XlError] {
  let s = match w4_date(vals[0]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let m = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let f = match w4_frequency(vals[2]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let b = if vals.length() >= 4 {
    match w4_basis(vals[3]) {
      Ok(v) => v
      Err(e) => return Err(e)
    }
  } else {
    0
  }
  if m <= s {
    return Err(XlError::Num)
  }
  Ok((s, m, f, b))
}

///|
fn w4_coupon_values(
  s : Int32,
  m : Int32,
  f : Int32,
  b : Int32,
) -> Result[(Int32, Int32, Int32, Double, Double, Double), XlError] {
  let (pcd, ncd) = match w4_coupon_pair(s, m, f) {
    Some(v) => v
    None => return Err(XlError::Num)
  }
  let n = match w4_coupon_count(s, m, f) {
    Some(v) => v
    None => return Err(XlError::Num)
  }
  let e = w4_coupon_days(pcd, ncd, f, b)
  let dsc = if s == pcd { e } else { w4_day_count(s, ncd, b) }
  let a = e - dsc
  if e <= 0.0 {
    return Err(XlError::Num)
  }
  Ok((pcd, ncd, n, e, dsc, a))
}

///|
fn fn_coupdaybs(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (s, m, f, b) = match w4_coupon_args(vals) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  match w4_coupon_values(s, m, f, b) {
    Ok((pcd, _, _, e, dsc, _)) =>
      w4_out(
        if b == 1 || b == 2 || b == 3 {
          (s - pcd).to_double()
        } else {
          e - dsc
        },
      )
    Err(e) => w4_err(e)
  }
}

///|
fn fn_coupdays(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (s, m, f, b) = match w4_coupon_args(vals) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (pcd, ncd) = match w4_coupon_pair_with(w4_add_months, s, m, f) {
    Some(v) => v
    None => return Err(XlError::Num)
  }
  w4_out(w4_coupon_days(pcd, ncd, f, b))
}

///|
fn fn_coupdaysnc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (s, m, f, b) = match w4_coupon_args(vals) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  match w4_coupon_values(s, m, f, b) {
    Ok((_, ncd, _, _, _, _)) =>
      w4_out(
        match b {
          0 => w4_days360(s, ncd, false).to_double()
          4 => w4_days360(s, ncd, true).to_double()
          _ => (ncd - s).to_double()
        },
      )
    Err(e) => w4_err(e)
  }
}

///|
fn fn_coupncd(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (s, m, f, b) = match w4_coupon_args(vals) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  match w4_coupon_values(s, m, f, b) {
    Ok((_, ncd, _, _, _, _)) => Value::Num(ncd.to_double())
    Err(e) => w4_err(e)
  }
}

///|
fn fn_couppcd(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (s, m, f, b) = match w4_coupon_args(vals) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  match w4_coupon_values(s, m, f, b) {
    Ok((pcd, _, _, _, _, _)) => Value::Num(pcd.to_double())
    Err(e) => w4_err(e)
  }
}

///|
fn fn_coupnum(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (s, m, f, b) = match w4_coupon_args(vals) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  match w4_coupon_count(s, m, f) {
    Some(n) => Value::Num(n.to_double())
    None => w4_err(XlError::Num)
  }
}

///|
fn fn_accrint(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let issue = match w4_date(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let first = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let settle = match w4_date(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let rate = match w4_number(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let par = match w4_number(vals[4]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let f = match w4_frequency(vals[5]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let b = if vals.length() >= 7 {
    match w4_basis(vals[6]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  if rate <= 0.0 || par <= 0.0 || first <= issue || settle <= issue {
    return Value::Err(XlError::Num)
  }
  let prev = match w4_add_coupon_months(first, -(12 / f)) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let e = w4_coupon_days(prev, first, f, b)
  let a = w4_day_count(issue, settle, b)
  w4_out(par * rate / f.to_double() * a / e)
}

///|
fn fn_accrintm(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let issue = match w4_date(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let settle = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let rate = match w4_number(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let par = match w4_number(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let b = if vals.length() >= 5 {
    match w4_basis(vals[4]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  if settle < issue || rate <= 0.0 || par <= 0.0 {
    return Value::Err(XlError::Num)
  }
  let denom = w4_basis_year_days(issue, settle, b)
  w4_out(par * rate * w4_day_count(issue, settle, b) / denom)
}

///|
fn w4_pmt(
  rate : Double,
  nper : Double,
  pv : Double,
  fv : Double,
  typ : Int32,
) -> Double? {
  if nper == 0.0 {
    return None
  }
  if rate == 0.0 {
    Some(-(fv + pv) / nper)
  } else {
    let q = 1.0 + rate
    if q <= 0.0 {
      return None
    }
    let z = nper * w3_log1p(rate)
    let timing = if typ == 1 { q } else { 1.0 }
    if z > 700.0 {
      Some(-(pv + fv * w3_exp(-z)) * rate / timing)
    } else {
      let growth = q.pow(nper)
      let denom = 1.0 - growth
      if denom == 0.0 {
        None
      } else {
        Some((fv + pv * growth) * rate / (timing * denom))
      }
    }
  }
}

///|
fn w4_fv(
  rate : Double,
  nper : Double,
  pmt : Double,
  pv : Double,
  typ : Int32,
) -> Double? {
  if rate == 0.0 {
    Some(-(pv + nper * pmt))
  } else {
    let q = 1.0 + rate
    if q <= 0.0 {
      return None
    }
    let growth = if nper.is_finite() &&
      nper.abs() < 2147483647.0 &&
      nper.trunc() == nper {
      w4_integer_pow(q, nper.trunc().to_int()) - 1.0
    } else {
      w3_expm1(nper * w3_log1p(rate))
    }
    Some(
      -growth * (if typ == 1 { q } else { 1.0 }) * pmt / rate - pv * q.pow(nper),
    )
  }
}

///|
fn w4_pv(
  rate : Double,
  nper : Double,
  pmt : Double,
  fv : Double,
  typ : Int32,
) -> Double? {
  if rate == 0.0 {
    Some(-(nper * pmt + fv))
  } else {
    let q = 1.0 + rate
    if q <= 0.0 {
      return None
    }
    Some(
      (1.0 - q.pow(nper)) /
      rate *
      (if typ == 1 { q } else { 1.0 }) *
      pmt /
      q.pow(nper) -
      fv / q.pow(nper),
    )
  }
}

///|
fn w4_payment_type(v : Value) -> Result[Int32, XlError] {
  match w4_number_any(v) {
    Ok(d) => Ok(if d.trunc() == 0.0 { 0 } else { 1 })
    Err(e) => Err(e)
  }
}

///|
fn fn_pmt(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let r = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let n = match w4_number_any(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let pv = match w4_number_any(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let fv = match w4_opt_number(vals, 3, 0.0, false) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let typ = if vals.length() >= 5 {
    match w4_payment_type(vals[4]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  match w4_pmt(r, n, pv, fv, typ) {
    Some(v) => w4_out(v)
    None => w4_err(XlError::Num)
  }
}

///|
fn fn_fv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let r = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let n = match w4_number_any(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let p = match w4_number_any(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let pv = match w4_opt_number(vals, 3, 0.0, false) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let typ = if vals.length() >= 5 {
    match w4_payment_type(vals[4]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  match w4_fv(r, n, p, pv, typ) {
    Some(v) => w4_out(v)
    None => w4_err(XlError::Num)
  }
}

///|
fn fn_pv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let r = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let n = match w4_number_any(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let p = match w4_number_any(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let fv = match w4_opt_number(vals, 3, 0.0, false) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let typ = if vals.length() >= 5 {
    match w4_payment_type(vals[4]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  match w4_pv(r, n, p, fv, typ) {
    Some(v) => w4_out(v)
    None => w4_err(XlError::Num)
  }
}

///|
fn fn_nper(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let r = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let p = match w4_number_any(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let pv = match w4_number_any(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let fv = match w4_opt_number(vals, 3, 0.0, false) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let typ = if vals.length() >= 5 {
    match w4_payment_type(vals[4]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  if r == 0.0 {
    if p == 0.0 {
      return Value::Err(XlError::Num)
    }
    return w4_out(-(fv + pv) / p)
  }
  if r <= -1.0 {
    return Value::Err(XlError::Num)
  }
  let q = 1.0 + r
  let ryr = (if typ == 1 { q } else { 1.0 }) * p / r
  let a = (ryr - fv).abs()
  let b = (pv + ryr).abs()
  if a <= 0.0 || b <= 0.0 {
    return Value::Err(XlError::Num)
  }
  w4_out(w3_ln(a / b) / w3_ln(q))
}

///|
fn w4_newton(
  f : (Double) -> Double,
  guess : Double,
  lo : Double,
  hi : Double,
) -> Double? {
  let mut x = if guess > lo && guess < hi { guess } else { (lo + hi) / 2.0 }
  for _ in 0..<80 {
    let fx = f(x)
    if !fx.is_finite() {
      return None
    }
    if fx.abs() <= 1.0e-12 * (1.0 + x.abs()) {
      return Some(x)
    }
    let h = 1.0e-6 * (1.0 + x.abs())
    let xp = if x + h < hi { x + h } else { x }
    let xm = if x - h > lo { x - h } else { x }
    let df = if xp != xm { (f(xp) - f(xm)) / (xp - xm) } else { 0.0 }
    if !df.is_finite() || df == 0.0 {
      return None
    }
    let mut nx = x - fx / df
    if !nx.is_finite() || nx <= lo || nx >= hi {
      nx = (x + (if fx > 0.0 { lo } else { hi })) / 2.0
    }
    if (nx - x).abs() <= 1.0e-14 * (1.0 + x.abs()) {
      x = nx
      break
    }
    x = nx
  }
  if f(x).is_finite() && f(x).abs() <= 1.0e-8 * (1.0 + x.abs()) {
    Some(x)
  } else {
    None
  }
}

///|
fn w4_bisect(f : (Double) -> Double, lo : Double, hi : Double) -> Double? {
  let mut lo = lo
  let mut hi = hi
  let mut flo = f(lo)
  let mut fhi = f(hi)
  if !flo.is_finite() || !fhi.is_finite() || flo == 0.0 || fhi == 0.0 {
    return if flo == 0.0 {
      Some(lo)
    } else if fhi == 0.0 {
      Some(hi)
    } else {
      None
    }
  }
  if (flo > 0.0) == (fhi > 0.0) {
    return None
  }
  for _ in 0..<180 {
    let mid = (lo + hi) / 2.0
    let fm = f(mid)
    if !fm.is_finite() {
      return None
    }
    if fm == 0.0 || (hi - lo).abs() <= 1.0e-14 * (1.0 + mid.abs()) {
      return Some(mid)
    }
    if (flo > 0.0) == (fm > 0.0) {
      lo = mid
      flo = fm
    } else {
      hi = mid
      fhi = fm
    }
  }
  Some((lo + hi) / 2.0)
}

///|
fn w4_solve(f : (Double) -> Double, guess : Double, lower : Double) -> Double? {
  match w4_newton(f, guess, lower, 1.0e12) {
    Some(v) => Some(v)
    None => {
      let mut hi = 1.0
      let mut result = None
      for _ in 0..<45 {
        result = w4_bisect(f, lower, hi)
        if result is Some(_) {
          break
        }
        hi *= 2.0
      }
      result
    }
  }
}

///|
fn w4_rate_eval(
  rate : Double,
  n : Double,
  p : Double,
  pv : Double,
  fv : Double,
  typ : Int32,
) -> Double {
  if rate == 0.0 {
    return pv + p * n + fv
  }
  let growth = (rate + 1.0).pow(n)
  let timing = rate * typ.to_double() + 1.0
  pv * growth + p * timing * (growth - 1.0) / rate + fv
}

fn w4_rate_legacy(
  n : Double,
  p : Double,
  pv : Double,
  fv : Double,
  typ : Int32,
  guess : Double,
) -> Double? {
  let mut rate = guess
  for _ in 0..<20 {
    if rate == 0.0 {
      return if pv + n * p + fv == 0.0 { Some(0.0) } else { None }
    }
    let growth = (1.0 + rate).pow(n)
    let previous = (1.0 + rate).pow(n - 1.0)
    let timing = rate * typ.to_double() + 1.0
    let residual = fv + growth * pv + p * (growth - 1.0) * timing / rate
    let derivative = n * previous * pv -
      p * (growth - 1.0) * timing / (rate * rate) +
      n * p * previous * timing / rate +
      p * (growth - 1.0) * typ.to_double() / rate
    if !residual.is_finite() || !derivative.is_finite() || derivative == 0.0 {
      return None
    }
    let next = rate - residual / derivative
    if !next.is_finite() || next <= -1.0 {
      return None
    }
    if (next - rate).abs() < 1.0e-7 {
      return Some(next)
    }
    rate = next
  }
  None
}

///|
fn w4_rate_solve(
  n : Double,
  p : Double,
  pv : Double,
  fv : Double,
  typ : Int32,
  guess : Double,
) -> (Double?, Double) {
  if typ != 0 && typ != 1 {
    return (w4_rate_legacy(n, p, pv, fv, typ, guess), 0.0)
  }
  if guess >= 1.0 {
    return (w4_rate_legacy(n, p, pv, fv, typ, guess), 0.0)
  }
  if guess == 0.0 {
    return (if pv + n * p + fv == 0.0 { Some(0.0) } else { None }, 0.0)
  }
  let mut rate0 = guess
  let mut y0 = w4_rate_eval(rate0, n, p, pv, fv, typ)
  let mut rate1 = if y0 > 0.0 {
    rate0 * 0.5 + 2.0 * rate0 * rate0
  } else {
    rate0 * 2.0
  }
  let mut y1 = w4_rate_eval(rate1, n, p, pv, fv, typ)
  for _ in 0..<40 {
    if y1 == y0 {
      rate0 = if rate1 > rate0 { rate0 - 0.00001 } else { rate0 + 0.00001 }
      y0 = w4_rate_eval(rate0, n, p, pv, fv, typ)
      if y1 == y0 {
        return (None, y1)
      }
    }
    rate0 = rate1 - (rate1 - rate0) * y1 / (y1 - y0)
    y0 = w4_rate_eval(rate0, n, p, pv, fv, typ)
    if y0.abs() < 0.0000001 {
      return (Some(rate0), y0)
    }
    let previous_y = y0
    y0 = y1
    y1 = previous_y
    let previous_rate = rate0
    rate0 = rate1
    rate1 = previous_rate
  }
  if typ == 1 {
    (w4_rate_legacy(n, p, pv, fv, typ, guess), 0.0)
  } else {
    (None, y0)
  }
}

///|
fn fn_rate(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let n = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let p = match w4_number_any(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  match scalarize(vals[2]) {
    Bool(_) => return Value::Err(XlError::Num)
    _ => ()
  }
  let pv = match w4_number_any(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let fv = match w4_opt_number(vals, 3, 0.0, false) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let typ = if vals.length() >= 5 {
    match w4_payment_type(vals[4]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  let guess = match w4_opt_number(vals, 5, 0.1, false) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if n <= 0.0 ||
    !n.is_finite() ||
    !guess.is_finite() ||
    guess < 0.0 ||
    pv.is_nan() ||
    p.is_nan() ||
    fv.is_nan() {
    return Value::Err(XlError::Num)
  }
  let (result, _) = w4_rate_solve(n, p, pv, fv, typ, guess)
  match result {
    Some(v) => if v <= -1.0 + 1.0e-12 { w4_err(XlError::Num) } else { w4_out(v) }
    None => w4_err(XlError::Num)
  }
}

///|
fn w4_balance(
  rate : Double,
  nper : Double,
  pv : Double,
  pmt : Double,
  k : Double,
) -> Double {
  if rate == 0.0 {
    pv + pmt * k
  } else {
    let q = 1.0 + rate
    pv * q.pow(k) + pmt * (q.pow(k) - 1.0) / rate
  }
}

///|
fn w4_interest(
  rate : Double,
  nper : Double,
  pv : Double,
  fv : Double,
  typ : Int32,
  per : Double,
) -> Double {
  if typ == 1 && per == 1.0 {
    return 0.0
  }
  let q = 1.0 + rate
  let log_q = w3_log1p(rate)
  let k = per - 1.0
  let zn = nper * log_q
  let zk = k * log_q
  let balance = if zn > 700.0 {
    let ratio = w3_exp((k - nper) * log_q)
    pv * (1.0 - ratio) + fv * (ratio - w3_exp(-zn))
  } else if zn < -745.0 {
    -fv
  } else {
    let qn = w3_exp(zn)
    let qk = w3_exp(zk)
    (pv * (qn - qk) + fv * (1.0 - qk)) / w3_expm1(zn)
  }
  -rate * balance / (if typ == 1 { q } else { 1.0 })
}

///|
fn fn_ipmt(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w4_amort(args, 0)
}

///|
fn fn_ppmt(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w4_amort(args, 1)
}

///|
fn w4_amort(args : Array[Thunk], principal : Int32) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let r = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let per = match w4_number_any(vals[1]) {
    Ok(v) => v.trunc()
    Err(e) => return w4_err(e)
  }
  let n = match w4_number_any(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  match scalarize(vals[3]) {
    Bool(_) => return Value::Err(XlError::Num)
    _ => ()
  }
  let pv = match w4_number_any(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let fv = match w4_opt_number(vals, 4, 0.0, false) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let typ = if vals.length() >= 6 {
    match w4_payment_type(vals[5]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  if r <= -1.0 ||
    n <= 0.0 ||
    per < 1.0 ||
    per > n ||
    (r < 0.0 && n * w3_log1p(r) < -745.0) {
    return Value::Err(XlError::Num)
  }
  let pmt = match w4_pmt(r, n, pv, fv, typ) {
    Some(v) => v
    None => return Value::Err(XlError::Num)
  }
  if r == 0.0 {
    return Value::Num(if principal == 1 { pmt } else { 0.0 })
  }
  let interest = w4_interest(r, n, pv, fv, typ, per)
  let prin = pmt - interest
  if principal == 1 && prin.abs() < 1.0e-10 * (1.0 + pmt.abs()) {
    Value::Num(0.0)
  } else {
    w4_out(if principal == 1 { prin } else { interest })
  }
}

///|
fn fn_ispmt(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let r = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let per = match w4_number_any(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let n = match w4_number_any(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let pv = match w4_number_any(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if n == 0.0 {
    return Value::Err(XlError::Div0)
  }
  w4_out(-pv * r * (1.0 - per / n))
}

///|
fn fn_cumipmt(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w4_cumulative(args, 0)
}

///|
fn fn_cumprinc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w4_cumulative(args, 1)
}

///|
fn w4_cumulative(args : Array[Thunk], want_principal : Int32) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let r = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let n = match w4_number_any(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let pv_raw = vals[2]
  let pv = match w4_number_any(pv_raw) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if scalarize(pv_raw) is Bool(_) {
    return Value::Err(XlError::Value)
  }
  let start = match w4_number_any(vals[3]) {
    Ok(v) => v.ceil().to_int()
    Err(e) => return w4_err(e)
  }
  let end = match w4_number_any(vals[4]) {
    Ok(v) => v.floor().to_int()
    Err(e) => return w4_err(e)
  }
  let typ = if vals.length() >= 6 {
    match w4_int(vals[5]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  if r <= 0.0 ||
    pv <= 0.0 ||
    n <= 0.0 ||
    start < 1 ||
    end < start ||
    end > n.trunc().to_int() ||
    (typ != 0 && typ != 1) {
    return Value::Err(XlError::Num)
  }
  let pmt = match w4_pmt(r, n, pv, 0.0, 0) {
    Some(v) => v
    None => return Value::Err(XlError::Num)
  }
  let periods = (end - start + 1).to_double()
  let (interest_paid, principal_paid) = if typ == 1 {
    let first_balance = if start == 1 { 1 } else { start - 1 }
    let count = end - first_balance
    let q = 1.0 + r
    let growth = q.pow(end.to_double()) - q.pow(first_balance.to_double())
    let balance_sum = pv * growth / r + pmt * (growth / r - count.to_double()) / r
    let interest = -r * balance_sum / q
    (interest, periods * pmt / q - interest)
  } else {
    let before = w4_balance(r, n, pv, pmt, (start - 1).to_double())
    let after = w4_balance(r, n, pv, pmt, end.to_double())
    let principal = after - before
    (periods * pmt - principal, principal)
  }
  w4_out(if want_principal == 1 { principal_paid } else { interest_paid })
}

///|
fn w4_cashflow_cells(
  v : Value,
  ignore_text : Bool,
) -> Result[Array[Double], XlError] {
  let out : Array[Double] = []
  let cells = match v {
    Range(r) => r.cells
    _ => [scalarize(v)]
  }
  for c in cells {
    match c {
      Num(d) => out.push(d)
      Blank => if v is Range(_) { () } else { out.push(0.0) }
      Bool(_) | Text(_) =>
        if v is Range(_) && (ignore_text || c is Bool(_)) {
          ()
        } else {
          match to_number(c) {
            Ok(d) => out.push(d)
            Err(e) => return Err(e)
          }
        }
      Err(e) => return Err(e)
      Range(_) | Callable(_) | Omitted => return Err(XlError::Value)
    }
  }
  Ok(out)
}

///|
fn w4_cashflows(
  vals : Array[Value],
  from : Int32,
  ignore_text : Bool,
) -> Result[Array[Double], XlError] {
  let out : Array[Double] = []
  for i in from..<vals.length() {
    match vals[i] {
      Range(_) =>
        match w4_cashflow_cells(vals[i], ignore_text) {
          Ok(xs) =>
            for x in xs {
              out.push(x)
            }
          Err(e) => return Err(e)
        }
      Blank => out.push(0.0)
      _ =>
        match to_number(scalarize(vals[i])) {
          Ok(d) => out.push(d)
          Err(e) => return Err(e)
        }
    }
  }
  Ok(out)
}

///|
fn fn_npv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let r = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let cash = match w4_cashflows(vals, 1, true) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if r <= -1.0 {
    return Value::Err(XlError::Num)
  }
  let mut total = 0.0
  let mut denom = 1.0 + r
  for c in cash {
    total += c / denom
    denom *= 1.0 + r
  }
  w4_out(total)
}

///|
fn w4_npv_rate(values : Array[Double], rate : Double) -> Double {
  let mut q = 1.0 + rate
  let mut total = 0.0
  for c in values {
    total += c / q
    q *= 1.0 + rate
  }
  total
}

///|
fn fn_irr(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let cash = match w4_cashflow_cells(vals[0], true) {
    Ok(v) => v
    Err(_) => return Value::Err(XlError::Value)
  }
  let guess = if vals.length() >= 2 {
    match w4_number_any(vals[1]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0.1
  }
  if cash.length() < 2 {
    return Value::Err(XlError::Num)
  }
  let mut pos = false
  let mut neg = false
  for c in cash {
    if c > 0.0 {
      pos = true
    }
    if c < 0.0 {
      neg = true
    }
  }
  if !pos || !neg {
    return Value::Err(XlError::Num)
  }
  let f = r => w4_npv_rate(cash, r)
  let solved = match w4_solve(f, guess, -0.999999999) {
    Some(v) => Some(v)
    None => if guess >= 0.0 { w4_bisect(f, 0.0, 1.0) } else { None }
  }
  match solved {
    Some(v) => if v.abs() < 1.0e-12 { Value::Num(0.0) } else { w4_out(v) }
    None => w4_err(XlError::Num)
  }
}

///|
fn fn_mirr(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let cash = match w4_cashflow_cells(vals[0], true) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let fr = match w4_number_any(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let rr = match w4_number_any(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if cash.length() < 2 || fr <= -1.0 || rr <= -1.0 {
    return Value::Err(XlError::Div0)
  }
  let mut pvneg = 0.0
  let mut fvpos = 0.0
  let n = cash.length()
  for i in 0..<n {
    if cash[i] < 0.0 {
      pvneg += cash[i] / (1.0 + fr).pow(i.to_double())
    } else {
      fvpos += cash[i] * (1.0 + rr).pow((n - 1 - i).to_double())
    }
  }
  if pvneg == 0.0 {
    return Value::Err(XlError::Div0)
  }
  let ratio = fvpos / -pvneg
  if ratio < 0.0 {
    return Value::Err(XlError::Div0)
  }
  w4_out(ratio.pow(1.0 / (n - 1).to_double()) - 1.0)
}

///|
fn w4_x_cashflows(
  values : Value,
  dates : Value,
  text_error : XlError,
) -> Result[(Array[Double], Array[Int32]), XlError] {
  let vc = match values {
    Range(r) => r.cells
    _ => [scalarize(values)]
  }
  let dc = match dates {
    Range(r) => r.cells
    _ => [scalarize(dates)]
  }
  if vc.length() != dc.length() || vc.length() == 0 {
    return Err(XlError::Num)
  }
  let amounts : Array[Double] = []
  let serials : Array[Int32] = []
  for i in 0..<vc.length() {
    let amount = match vc[i] {
      Num(d) => Ok(d)
      Bool(_) => Err(XlError::Num)
      Text(_) => Err(text_error)
      Blank => Err(XlError::Num)
      Err(e) => Err(e)
      Range(_) | Callable(_) | Omitted => Err(XlError::Value)
    }
    let amount = match amount {
      Ok(v) => v
      Err(e) => return Err(e)
    }
    let date = match to_number(dc[i]) {
      Ok(d) =>
        if d.is_finite() && d >= 0.0 && d <= 2958465.0 {
          d.trunc().to_int()
        } else {
          return Err(XlError::Num)
        }
      Err(e) => return Err(e)
    }
    amounts.push(amount)
    serials.push(date)
  }
  Ok((amounts, serials))
}

///|
fn fn_xnpv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let rate = match w4_number(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (cash, dates) = match w4_x_cashflows(vals[1], vals[2], XlError::Num) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if rate <= 0.0 {
    return Value::Err(XlError::Num)
  }
  let d0 = dates[0]
  let mut total = 0.0
  for i in 0..<cash.length() {
    if dates[i] <= 0 || dates[i] < d0 {
      return Value::Err(XlError::Num)
    }
    total += cash[i] / (1.0 + rate).pow((dates[i] - d0).to_double() / 365.0)
  }
  w4_out(total)
}

///|
fn fn_xirr(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (cash, dates) = match w4_x_cashflows(vals[0], vals[1], XlError::Value) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let guess = if vals.length() >= 3 {
    match w4_number_any(vals[2]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0.1
  }
  if !guess.is_finite() || guess < 0.0 {
    return Value::Err(XlError::Num)
  }
  let mut pos = false
  let mut neg = false
  let mut span = false
  for i in 0..<cash.length() {
    if cash[i] > 0.0 {
      pos = true
    }
    if cash[i] < 0.0 {
      neg = true
    }
    if i > 0 && dates[i] != dates[0] {
      span = true
    }
  }
  if !pos || !neg || !span {
    return Value::Err(XlError::Num)
  }
  let d0 = dates[0]
  let f = r => {
    let mut sum = 0.0
    for i in 0..<cash.length() {
      sum += cash[i] / (1.0 + r).pow((dates[i] - d0).to_double() / 365.0)
    }
    sum
  }
  let solved = match w4_solve(f, guess, -0.999999999) {
    Some(v) => Some(v)
    None => w4_bisect(f, 0.0, 1.0)
  }
  match solved {
    Some(v) => w4_out(v)
    None => w4_err(XlError::Num)
  }
}

///|
fn fn_fvschedule(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let principal = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if vals[1] is Range(r) {
    for c in r.cells {
      if c is Bool(_) {
        return Value::Err(XlError::Value)
      }
      if c is Err(e) {
        return Value::Err(e)
      }
    }
  }
  let rates = match w4_cashflow_cells(vals[1], false) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let mut total = principal
  for r in rates {
    total *= 1.0 + r
  }
  w4_out(total)
}

///|
fn w4_integer_pow(base : Double, exponent : Int32) -> Double {
  // Excel's integer POWER path uses exponentiation by squaring. Besides
  // avoiding overflow in the exponent, this preserves its rounding at large
  // frequencies such as EFFECT(0.1, 1000000).
  if exponent < 0 {
    return 1.0 / w4_integer_pow(base, -exponent)
  }
  let mut result = 1.0
  let mut factor = base
  let mut n = exponent
  while n > 0 {
    if n % 2 == 1 {
      result *= factor
    }
    factor *= factor
    n = fdiv(n, 2)
  }
  result
}

///|
fn fn_effect(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let r = match w4_number(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let n = match w4_int(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if r <= 0.0 || n < 1 {
    return Value::Err(XlError::Num)
  }
  w4_out(w4_integer_pow(1.0 + r / n.to_double(), n) - 1.0)
}

///|
fn fn_nominal(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let r = match w4_number(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let n = match w4_int(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if r <= 0.0 || n < 1 {
    return Value::Err(XlError::Num)
  }
  w4_out(n.to_double() * ((1.0 + r).pow(1.0 / n.to_double()) - 1.0))
}

///|
fn fn_pduration(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let r = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let pv = match w4_number_any(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let fv = match w4_number_any(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if r <= 0.0 || pv <= 0.0 || fv <= 0.0 {
    return Value::Err(XlError::Num)
  }
  w4_out(w3_ln(fv / pv) / w3_ln(1.0 + r))
}

///|
fn fn_rri(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let n = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let pv = match w4_number_any(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let fv = match w4_number_any(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if n <= 0.0 || pv == 0.0 || fv < 0.0 || (pv < 0.0 && fv < 0.0) {
    if pv < 0.0 && fv < 0.0 && n > 0.0 {
      return w4_out((fv / pv).pow(1.0 / n) - 1.0)
    }
    return Value::Err(XlError::Num)
  }
  w4_out((fv / pv).pow(1.0 / n) - 1.0)
}

///|
fn fn_dollarde(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w4_dollar_conversion(args, false)
}

///|
fn fn_dollarfr(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w4_dollar_conversion(args, true)
}

///|
fn w4_dollar_conversion(args : Array[Thunk], fractional : Bool) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let d = match w4_number(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let raw_f = match w4_number(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if raw_f < 0.0 {
    return Value::Err(XlError::Num)
  }
  if raw_f < 1.0 {
    return Value::Err(XlError::Div0)
  }
  let f = raw_f.trunc().to_int()
  let sign = if d < 0.0 { -1.0 } else { 1.0 }
  let a = d.abs()
  let whole = a.trunc()
  let frac = a - whole
  let digits = if f <= 1 { 0 } else { @math.log10(f.to_double()).ceil().to_int() }
  let scale = 10.0.pow(digits.to_double())
  let result = if fractional {
    // The numerator is encoded in the decimal positions afforded by the
    // denominator (for example 4/32 is written as the digits ".04").
    whole + frac * f.to_double() / scale
  } else {
    // Decimal fractional digits are already an exact count of 1/f units;
    // rounding the scaled fraction would double-round values such as .125/32.
    whole + frac * scale / f.to_double()
  }
  w4_out(sign * result)
}

///|
fn fn_sln(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let cost = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let salvage = match w4_number_any(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let life = match w4_number_any(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if life == 0.0 {
    return Value::Err(XlError::Div0)
  }
  w4_out((cost - salvage) / life)
}

///|
fn fn_syd(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let cost = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let salvage = match w4_number_any(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let life = match w4_number_any(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let per = match w4_number_any(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if life <= 0.0 || per < 1.0 || per > life {
    return Value::Err(XlError::Num)
  }
  w4_out((cost - salvage) * (life - per + 1.0) / (life * (life + 1.0) / 2.0))
}

///|
fn fn_ddb(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let cost = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let salvage = match w4_number_any(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let life = match w4_number_any(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let per = match w4_number_any(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let factor = match w4_opt_number(vals, 4, 2.0, false) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if life <= 0.0 || per < 1.0 || per > life {
    return Value::Err(XlError::Num)
  }
  let rate = factor / life
  let book = cost * (1.0 - rate).pow(per - 1.0)
  let dep = cost * rate * (1.0 - rate).pow(per - 1.0)
  w4_out(if dep > book - salvage { book - salvage } else { dep })
}

///|
fn fn_db(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let cost = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let salvage = match w4_number_any(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let life = match w4_number_any(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let per = match w4_number_any(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let month = match w4_opt_number(vals, 4, 12.0, false) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if cost < 0.0 ||
    salvage < 0.0 ||
    life <= 0.0 ||
    per <= 0.0 ||
    per > life.trunc() ||
    month <= 0.0 ||
    month.trunc() > 12.0 {
    return Value::Err(XlError::Num)
  }
  if cost == 0.0 {
    return Value::Num(0.0)
  }
  if salvage == 0.0 {
    return Value::Num(if per.trunc() == 1.0 { cost } else { 0.0 })
  }
  let rate = round_excel(1.0 - (salvage / cost).pow(1.0 / life), 3, 0)
  let period = if per.trunc() < 1.0 { 1.0 } else { per.trunc() }
  let months = month.trunc()
  let cap = cost - salvage
  fn accumulate(upto : Double) -> Double {
    if upto < 1.0 || rate <= 0.0 {
      return 0.0
    }
    if upto <= 10000.0 {
      let mut total = cost * rate * months / 12.0
      if total > cap {
        total = cap
      }
      let mut i = 1
      while i < upto.to_int() && total < cap {
        total += (cost - total) * rate
        i += 1
      }
      return total
    }
    let decay = (1.0 - rate).pow(upto - 1.0)
    let total = cost * (1.0 - (1.0 - rate).pow(upto)) +
      cost * rate * (months / 12.0 - 1.0) * decay
    if total > cap { cap } else { total }
  }
  w4_out(accumulate(period) - accumulate(period - 1.0))
}

fn vdb_ddb_book(book : Double, salvage : Double, rate : Double, periods : Double) -> Double {
  let full = periods.floor()
  let partial = periods - full
  let exponent = if rate < 1.0e-8 {
    -full * rate
  } else {
    full * @math.ln(1.0 - rate)
  }
  let after_full = book * @math.exp(exponent)
  let capped = if after_full < salvage { salvage } else { after_full }
  let after_partial = capped * (1.0 - rate * partial)
  if after_partial < salvage { salvage } else { after_partial }
}

///|
fn fn_vdb(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let cost = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let salvage = match w4_number_any(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let life = match w4_number_any(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let start = match w4_number_any(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let end = match w4_number_any(vals[4]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let factor = match w4_opt_number(vals, 5, 2.0, false) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let no_switch = if vals.length() >= 7 {
    match to_bool(scalarize(vals[6])) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    false
  }
  if cost < 0.0 ||
    salvage < 0.0 ||
    salvage > cost ||
    life <= 0.0 ||
    start < 0.0 ||
    end < start ||
    end > life {
    return Value::Err(XlError::Num)
  }
  if start == end {
    return Value::Num(0.0)
  }
  if cost == 0.0 {
    return Value::Num(0.0)
  }
  if factor == 0.0 {
    return w4_out((cost - salvage) * (end - start) / life)
  }
  let rate = factor / life
  let mut book = cost
  let mut t = 0.0
  let mut switched = false
  if start > 10000.0 && rate > 0.0 && rate < 1.0 {
    book = vdb_ddb_book(book, salvage, rate, start)
    t = start
  }
  let mut operations = 0
  while t < start - 1.0e-12 {
    operations += 1
    if operations > 100000 {
      return Value::Err(XlError::Num)
    }
    let dt = if t + 1.0 < start { 1.0 } else { start - t }
    if dt <= 0.0 || t + dt <= t {
      return Value::Err(XlError::Num)
    }
    let dep = if book * rate * dt > book - salvage {
      book - salvage
    } else {
      book * rate * dt
    }
    book -= dep
    t += dt
  }
  let initial = book
  if no_switch && end - t > 10000.0 && rate > 0.0 && rate < 1.0 {
    book = vdb_ddb_book(book, salvage, rate, end - t)
    t = end
  }
  while t < end - 1.0e-12 {
    operations += 1
    if operations > 100000 {
      return Value::Err(XlError::Num)
    }
    let dt = if t + 1.0 < end { 1.0 } else { end - t }
    if dt <= 0.0 || t + dt <= t {
      return Value::Err(XlError::Num)
    }
    let ddb = book * rate * dt
    let sl = (book - salvage) / (life - t) * dt
    let dep = if t + dt >= life {
      book - salvage
    } else if !no_switch && !switched && sl >= ddb {
      switched = true
      if sl > book - salvage {
        book - salvage
      } else {
        sl
      }
    } else if ddb > book - salvage {
      book - salvage
    } else {
      ddb
    }
    book -= dep
    t += dt
  }
  w4_out(initial - book)
}

///|
fn fn_amorlinc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let cost = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let purchased = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let first = match w4_date(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let salvage = match w4_number_any(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let per = match w4_int(vals[4]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let rate = match w4_number_any(vals[5]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let basis = if vals.length() >= 7 {
    match w4_basis(vals[6]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  if cost <= 0.0 ||
    salvage < 0.0 ||
    salvage > cost ||
    first < purchased ||
    per < 0 ||
    rate <= 0.0 ||
    (basis != 0 && basis != 1 && basis != 3 && basis != 4) {
    return Value::Err(XlError::Num)
  }
  if per == 0 {
    let frac = if first == purchased {
      1.0
    } else {
      w4_yearfrac(purchased, first, basis)
    }
    return w4_out(cost * rate * frac)
  }
  let dep = cost * rate
  w4_out(if dep > cost - salvage { cost - salvage } else { dep })
}

///|
fn fn_amordegrc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let cost = match w4_number_any(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let purchased = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let first = match w4_date(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let salvage = match w4_number_any(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let per = match w4_int(vals[4]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let rate = match w4_number_any(vals[5]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let basis = if vals.length() >= 7 {
    match w4_basis(vals[6]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  if cost < salvage ||
    salvage < 0.0 ||
    first < purchased ||
    per < 0 ||
    rate <= 0.0 ||
    (basis != 0 && basis != 1 && basis != 3 && basis != 4) {
    return Value::Err(XlError::Num)
  }
  if cost == salvage {
    return Value::Num(0.0)
  }
  let life = (1.0 / rate).ceil().to_int()
  if per >= life || life < 3 {
    return Value::Num(0.0)
  }
  let coeff = if life <= 4 { 1.5 } else if life <= 6 { 2.0 } else { 2.5 }
  let frac = if first == purchased {
    1.0
  } else {
    w4_yearfrac(purchased, first, basis)
  }
  let cap = cost - salvage
  let mut dep = round_excel(
    if frac * coeff * cost * rate < cap {
      frac * coeff * cost * rate
    } else {
      cap
    },
    0,
    0,
  )
  let mut total = 0.0
  if per == 0 {
    return w4_out(dep)
  }
  for i in 3..<(per + 3) {
    total += dep
    if total > cap {
      return Value::Num(0.0)
    }
    if i < life {
      dep = coeff * rate * (cost - total)
    } else if i == life {
      dep = (cost - total) / 2.0
    }
  }
  w4_out(round_excel(dep, 0, 0))
}

///|
struct W4Bond {
  pcd : Int32
  ncd : Int32
  n : Int32
  e : Double
  dsc : Double
  accrued_days : Double
}

///|
fn w4_bond_context(
  s : Int32,
  m : Int32,
  f : Int32,
  b : Int32,
) -> Result[W4Bond, XlError] {
  match w4_coupon_values(s, m, f, b) {
    Ok((pcd, ncd, n, e, dsc, a)) =>
      Ok({ pcd, ncd, n, e, dsc, accrued_days: a, })
    Err(e) => Err(e)
  }
}

///|
fn w4_bond_price(
  bond : W4Bond,
  coupon : Double,
  yld : Double,
  redemption : Double,
  frequency : Int32,
) -> Double {
  let q = 1.0 + yld / frequency.to_double()
  let c = 100.0 * coupon / frequency.to_double()
  let y = bond.dsc / bond.e
  let mut price = redemption / q.pow(bond.n.to_double() - 1.0 + y)
  price -= c * bond.accrued_days / bond.e
  for k in 1..<(bond.n + 1) {
    price += c / q.pow(k.to_double() - 1.0 + y)
  }
  price
}

///|
fn w4_bond_duration(
  bond : W4Bond,
  coupon : Double,
  yld : Double,
  redemption : Double,
  frequency : Int32,
  modified : Bool,
) -> Double {
  let q = 1.0 + yld / frequency.to_double()
  let c = 100.0 * coupon / frequency.to_double()
  let y = bond.dsc / bond.e
  let mut weighted = 0.0
  let mut dirty = 0.0
  for k in 1..<(bond.n + 1) {
    let exponent = k.to_double() - 1.0 + y
    let cf = c + (if k == bond.n { redemption } else { 0.0 })
    let pv = cf / q.pow(exponent)
    dirty += pv
    weighted += exponent / frequency.to_double() * pv
  }
  let d = weighted / dirty
  if modified {
    d / q
  } else {
    d
  }
}

///|
fn w4_bond_args(
  vals : Array[Value],
) -> Result[(Int32, Int32, Double, Double, Double, Int32, Int32), XlError] {
  let s = match w4_date(vals[0]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let m = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let coupon = match w4_number(vals[2]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let yld = match w4_number(vals[3]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let red = if vals.length() >= 5 {
    match w4_number(vals[4]) {
      Ok(v) => v
      Err(e) => return Err(e)
    }
  } else {
    100.0
  }
  let f = if vals.length() >= 6 {
    match w4_frequency(vals[5]) {
      Ok(v) => v
      Err(e) => return Err(e)
    }
  } else {
    2
  }
  let b = if vals.length() >= 7 {
    match w4_basis(vals[6]) {
      Ok(v) => v
      Err(e) => return Err(e)
    }
  } else {
    0
  }
  if m <= s || coupon < 0.0 || yld < 0.0 || red <= 0.0 {
    return Err(XlError::Num)
  }
  Ok((s, m, coupon, yld, red, f, b))
}

///|
fn fn_price(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (s, m, c, y, red, f, b) = match w4_bond_args(vals) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let bond = match w4_bond_context(s, m, f, b) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  w4_out(w4_bond_price(bond, c, y, red, f))
}

///|
fn fn_yield(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let s = match w4_date(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let m = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let coupon = match w4_number(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let price = match w4_number(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let red = match w4_number(vals[4]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let f = match w4_frequency(vals[5]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let b = if vals.length() >= 7 {
    match w4_basis(vals[6]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  if m <= s || coupon < 0.0 || price <= 0.0 || red <= 0.0 {
    return Value::Err(XlError::Num)
  }
  let bond = match w4_bond_context(s, m, f, b) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let func = y => w4_bond_price(bond, coupon, y, red, f) - price
  match w4_solve(func, coupon, -f.to_double() + 1.0e-9) {
    Some(v) => w4_out(v)
    None => w4_err(XlError::Num)
  }
}

///|
fn fn_duration(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w4_duration(args, false)
}

///|
fn fn_mduration(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w4_duration(args, true)
}

///|
fn w4_duration(args : Array[Thunk], modified : Bool) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let s = match w4_date(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let m = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let c = match w4_number(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let y = match w4_number(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let f = match w4_frequency(vals[4]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let b = if vals.length() >= 6 {
    match w4_basis(vals[5]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  if m <= s || c < 0.0 || y < 0.0 {
    return Value::Err(XlError::Num)
  }
  let bond = match w4_bond_context(s, m, f, b) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  w4_out(w4_bond_duration(bond, c, y, 100.0, f, modified))
}

///|
fn w4_forward_coupon_count(
  first : Int32,
  maturity : Int32,
  frequency : Int32,
) -> Int32? {
  let step = 12 / frequency
  let mut d = first
  let mut n = 1
  let mut steps = 0
  while d < maturity {
    d = match w4_add_coupon_months(d, step) {
      Ok(v) => v
      Err(_) => return None
    }
    if d > maturity {
      return None
    }
    n += 1
    steps += 1
    if steps > 100000 {
      return None
    }
  }
  if d == maturity {
    Some(n)
  } else {
    None
  }
}

///|
fn w4_coupon_schedule_back(
  settlement : Int32,
  anchor : Int32,
  frequency : Int32,
) -> Array[Int32]? {
  let dates = [anchor]
  let mut current = anchor
  let mut steps = 0
  while current > settlement {
    current = match w4_add_coupon_months(current, -(12 / frequency)) {
      Ok(v) => v
      Err(_) => return None
    }
    dates.push(current)
    steps += 1
    if steps > 100000 {
      return None
    }
  }
  Some(dates)
}

///|
fn w4_oddf_price(
  s : Int32,
  m : Int32,
  issue : Int32,
  first : Int32,
  coupon : Double,
  yld : Double,
  redemption : Double,
  f : Int32,
  b : Int32,
) -> Double? {
  let prev = match w4_add_coupon_months(first, -(12 / f)) {
    Ok(v) => v
    Err(_) => return None
  }
  let e = w4_coupon_days(prev, first, f, b)
  let dfc = w4_day_count(issue, first, b)
  let coupon_count = match w4_forward_coupon_count(first, m, f) {
    Some(v) => v
    None => return None
  }
  let remaining = coupon_count - 1
  let q = 1.0 + yld / f.to_double()
  let c = 100.0 * coupon / f.to_double()
  if dfc < e {
    let dsc = w4_day_count(s, first, b)
    let a = w4_day_count(issue, s, b)
    let y = dsc / e
    let mut price = redemption / q.pow(coupon_count.to_double() - 1.0 + y)
    price += c * dfc / e / q.pow(y)
    for i in 1..<coupon_count {
      price += c / q.pow(i.to_double() + y)
    }
    Some(price - c * a / e)
  } else {
    let dates = match w4_coupon_schedule_back(s, first, f) {
      Some(v) => v
      None => return None
    }
    let mut dcnl = 0.0
    let mut anl = 0.0
    let mut i = dates.length() - 1
    while i > 0 {
      let start = dates[i]
      let end = dates[i - 1]
      let nl = if b == 1 { w4_day_count(start, end, b) } else { e }
      let dci = if i == dates.length() - 1 {
        let issue_end = if issue > end { issue } else { end }
        w4_day_count(issue, issue_end, b)
      } else {
        nl
      }
      let accrued_start = if issue > start { issue } else { start }
      let accrued_end = if s < end { s } else { end }
      let accrued = if accrued_end > accrued_start {
        w4_day_count(accrued_start, accrued_end, b)
      } else {
        0.0
      }
      dcnl += dci / nl
      anl += accrued / nl
      i -= 1
    }
    let pcd = dates[dates.length() - 1]
    let ncd = dates[dates.length() - 2]
    let dsc = if b == 1 {
      let coupon_actual = w4_day_count(pcd, ncd, b)
      e - w4_day_count(pcd, s, b) * e / coupon_actual
    } else if b == 2 || b == 3 {
      w4_day_count(s, dates[dates.length() - 2], b)
    } else {
      e - w4_day_count(pcd, s, b)
    }
    let nq = dates.length() - 2
    let y = dsc / e
    let mut price = redemption / q.pow((nq + remaining).to_double() + y)
    price += c * dcnl / q.pow(nq.to_double() + y)
    for i in (nq + 1)..<=(nq + remaining) {
      price += c / q.pow(i.to_double() + y)
    }
    Some(price - anl * c)
  }
}

///|
fn fn_oddfprice(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let s = match w4_date(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let m = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let issue = match w4_date(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let first = match w4_date(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let coupon = match w4_number(vals[4]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let yld = match w4_number(vals[5]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let red = match w4_number(vals[6]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let f = match w4_frequency(vals[7]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let b = if vals.length() >= 9 {
    match w4_basis(vals[8]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  if !(m > first && first > s && s > issue) ||
    coupon < 0.0 ||
    yld < 0.0 ||
    red <= 0.0 {
    return Value::Err(XlError::Num)
  }
  match w4_oddf_price(s, m, issue, first, coupon, yld, red, f, b) {
    Some(v) => w4_out(v)
    None => w4_err(XlError::Num)
  }
}

///|
fn fn_oddfyield(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let s = match w4_date(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let m = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let issue = match w4_date(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let first = match w4_date(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let coupon = match w4_number(vals[4]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let price = match w4_number(vals[5]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let red = match w4_number(vals[6]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let f = match w4_frequency(vals[7]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let b = if vals.length() >= 9 {
    match w4_basis(vals[8]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  if !(m > first && first > s && s > issue) ||
    coupon < 0.0 ||
    price <= 0.0 ||
    red <= 0.0 {
    return Value::Err(XlError::Num)
  }
  let func = y => {
    match w4_oddf_price(s, m, issue, first, coupon, y, red, f, b) {
      Some(v) => v - price
      None => 1.0e300
    }
  }
  match w4_solve(func, coupon, -f.to_double() + 1.0e-9) {
    Some(v) => w4_out(v)
    None => w4_err(XlError::Num)
  }
}

///|
fn w4_oddl_components(
  s : Int32,
  m : Int32,
  last : Int32,
  f : Int32,
  b : Int32,
) -> (Double, Double, Double)? {
  if !(m > s && s > last) {
    return None
  }
  let denom = if b == 0 || b == 4 {
    360.0
  } else {
    let next = match w4_add_coupon_months(last, 12 / f) {
      Ok(v) => v
      Err(_) => return None
    }
    (next - last).to_double() * f.to_double()
  }
  let dc = w4_day_count(last, m, b) / denom
  let ds = w4_day_count(s, m, b) / denom
  let ai = w4_day_count(last, s, b) / denom
  Some((dc, ds, ai))
}

///|
fn fn_oddlprice(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let s = match w4_date(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let m = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let last = match w4_date(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let coupon = match w4_number(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let yld = match w4_number(vals[4]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let red = match w4_number(vals[5]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let f = match w4_frequency(vals[6]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let b = if vals.length() >= 8 {
    match w4_basis(vals[7]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  if coupon < 0.0 || yld < 0.0 || red <= 0.0 {
    return Value::Err(XlError::Num)
  }
  let (dc, ds, ai) = match w4_oddl_components(s, m, last, f, b) {
    Some(v) => v
    None => return Value::Err(XlError::Num)
  }
  w4_out((red + 100.0 * dc * coupon) / (ds * yld + 1.0) - 100.0 * ai * coupon)
}

///|
fn fn_oddlyield(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let s = match w4_date(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let m = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let last = match w4_date(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let coupon = match w4_number(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let price = match w4_number(vals[4]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let red = match w4_number(vals[5]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let f = match w4_frequency(vals[6]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let b = if vals.length() >= 8 {
    match w4_basis(vals[7]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  if coupon < 0.0 || price <= 0.0 || red <= 0.0 {
    return Value::Err(XlError::Num)
  }
  let (dc, ds, ai) = match w4_oddl_components(s, m, last, f, b) {
    Some(v) => v
    None => return Value::Err(XlError::Num)
  }
  let denom = price + 100.0 * ai * coupon
  if denom == 0.0 || ds == 0.0 {
    return Value::Err(XlError::Num)
  }
  w4_out(((red + 100.0 * dc * coupon) / denom - 1.0) / ds)
}

///|
fn w4_discount_args(
  vals : Array[Value],
) -> Result[(Int32, Int32, Double, Double, Int32), XlError] {
  let s = match w4_date(vals[0]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let m = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let x = match w4_number(vals[2]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let red = match w4_number(vals[3]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let b = if vals.length() >= 5 {
    match w4_basis(vals[4]) {
      Ok(v) => v
      Err(e) => return Err(e)
    }
  } else {
    0
  }
  if m <= s || red <= 0.0 {
    return Err(XlError::Num)
  }
  Ok((s, m, x, red, b))
}

///|
fn fn_pricedisc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (s, m, rate, red, b) = match w4_discount_args(vals) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if rate <= 0.0 {
    return Value::Err(XlError::Num)
  }
  w4_out(
    red * (1.0 - rate * w4_day_count(s, m, b) / w4_basis_year_days(s, m, b)),
  )
}

///|
fn fn_disc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (s, m, price, red, b) = match w4_discount_args(vals) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if price <= 0.0 {
    return Value::Err(XlError::Num)
  }
  w4_out(
    (red - price) / red / (w4_day_count(s, m, b) / w4_basis_year_days(s, m, b)),
  )
}

///|
fn fn_yielddisc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (s, m, price, red, b) = match w4_discount_args(vals) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if price <= 0.0 {
    return Value::Err(XlError::Num)
  }
  w4_out(
    (red / price - 1.0) / w4_day_count(s, m, b) * w4_basis_year_days(s, m, b),
  )
}

///|
fn fn_intrate(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (s, m, investment, redemption, b) = match w4_discount_args(vals) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if investment <= 0.0 {
    return Value::Err(XlError::Num)
  }
  w4_out(
    (redemption - investment) /
    investment /
    (w4_day_count(s, m, b) / w4_basis_year_days(s, m, b)),
  )
}

///|
fn fn_received(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (s, m, investment, discount, b) = match w4_discount_args(vals) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if discount <= 0.0 || investment <= 0.0 {
    return Value::Err(XlError::Num)
  }
  let denom = 1.0 -
    discount * w4_day_count(s, m, b) / w4_basis_year_days(s, m, b)
  if denom <= 0.0 {
    return Value::Err(XlError::Num)
  }
  w4_out(investment / denom)
}

///|
fn w4_mat_args(
  vals : Array[Value],
) -> Result[(Int32, Int32, Int32, Double, Double, Int32), XlError] {
  let s = match w4_date(vals[0]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let m = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let issue = match w4_date(vals[2]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let rate = match w4_number(vals[3]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let yld = match w4_number(vals[4]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let b = if vals.length() >= 6 {
    match w4_basis(vals[5]) {
      Ok(v) => v
      Err(e) => return Err(e)
    }
  } else {
    0
  }
  if !(m > s && s > issue) || rate < 0.0 || yld < 0.0 {
    return Err(XlError::Num)
  }
  Ok((s, m, issue, rate, yld, b))
}

///|
fn fn_pricemat(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (s, m, issue, rate, yld, b) = match w4_mat_args(vals) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let denom = w4_basis_year_days(s, m, b)
  let dsm = w4_day_count(s, m, b)
  let dim = w4_day_count(issue, m, b)
  let a = w4_day_count(issue, s, b)
  let price = (100.0 + dim / denom * rate * 100.0) / (1.0 + dsm / denom * yld)
  w4_out(price - a / denom * rate * 100.0)
}

///|
fn fn_yieldmat(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let s = match w4_date(vals[0]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let m = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let issue = match w4_date(vals[2]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let rate = match w4_number(vals[3]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let price = match w4_number(vals[4]) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let b = if vals.length() >= 6 {
    match w4_basis(vals[5]) {
      Ok(v) => v
      Err(e) => return w4_err(e)
    }
  } else {
    0
  }
  if !(m > s && s > issue) || rate < 0.0 || price <= 0.0 {
    return Value::Err(XlError::Num)
  }
  let yim = if b == 1 {
    w4_yearfrac(issue, m, b)
  } else {
    w4_day_count(issue, m, b) / w4_basis_year_days(issue, m, b)
  }
  let yis = if b == 1 {
    w4_yearfrac(issue, s, b)
  } else {
    w4_day_count(issue, s, b) / w4_basis_year_days(issue, s, b)
  }
  let ysm = if b == 1 {
    w4_yearfrac(s, m, b)
  } else {
    w4_day_count(s, m, b) / w4_basis_year_days(s, m, b)
  }
  let denom = price / 100.0 + rate * yis
  if denom == 0.0 || ysm == 0.0 {
    return Value::Err(XlError::Num)
  }
  w4_out((1.0 + rate * yim - denom) / denom / ysm)
}

///|
fn w4_tbill_args(
  vals : Array[Value],
) -> Result[(Int32, Int32, Double), XlError] {
  let s = match w4_date(vals[0]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let m = match w4_date(vals[1]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let x = match w4_number(vals[2]) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let days = m - s
  if days <= 0 || days > 365 {
    return Err(XlError::Num)
  }
  Ok((s, m, x))
}

///|
fn fn_tbillprice(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (s, m, rate) = match w4_tbill_args(vals) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if rate <= 0.0 {
    return Value::Err(XlError::Num)
  }
  let price = 100.0 * (1.0 - rate * (m - s).to_double() / 360.0)
  if price <= 0.0 {
    Value::Err(XlError::Num)
  } else {
    w4_out(price)
  }
}

///|
fn fn_tbillyield(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (s, m, price) = match w4_tbill_args(vals) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if price <= 0.0 {
    return Value::Err(XlError::Num)
  }
  w4_out((100.0 - price) / price * 360.0 / (m - s).to_double())
}

///|
fn fn_tbilleq(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = match w4_args(args) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  let (s, m, rate) = match w4_tbill_args(vals) {
    Ok(v) => v
    Err(e) => return w4_err(e)
  }
  if rate <= 0.0 {
    return Value::Err(XlError::Num)
  }
  let days = (m - s).to_double()
  if days <= 182.0 {
    w4_out(365.0 * rate / (360.0 - days * rate))
  } else {
    let price = 100.0 * (1.0 - rate * days / 360.0)
    if price <= 0.0 {
      return Value::Err(XlError::Num)
    }
    let v = days / 365.0
    let root = ((v * v - (2.0 * v - 1.0) * (1.0 - 100.0 / price)).sqrt() - v) /
      (v - 0.5)
    if root < 0.0 {
      Value::Err(XlError::Num)
    } else {
      w4_out(root)
    }
  }
}
