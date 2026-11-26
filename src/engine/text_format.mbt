// TEXT numeric subset: 0 # ? . , % , quoted literals, \ escapes, scientific
// notation, fractions, locale/currency prefixes, conditional sections and up
// to three sections (positive;negative;zero). Date/time codes live below.
// Cell-formula color tags and unsupported formats fail loudly with #VALUE!.

///|
enum FmtTok {
  Zero
  Hash
  Quest
  Dot
  Comma
  Percent
  Slash
  Exp(Char)
  Fill(String)
  Lit(String)
}

///|
fn is_digit_tok(t : FmtTok) -> Bool {
  match t {
    Zero | Hash | Quest => true
    _ => false
  }
}

///|
fn split_sections(fmt : String) -> Array[String] {
  let sections : Array[String] = []
  let mut cur = ""
  let mut in_quote = false
  let mut escaped = false
  for c in fmt.iter() {
    if escaped {
      cur = cur + c.to_string()
      escaped = false
      continue
    }
    if c == '\\' {
      cur = cur + c.to_string()
      escaped = true
      continue
    }
    if c == '"' {
      in_quote = !in_quote
      cur = cur + c.to_string()
      continue
    }
    if c == ';' && !in_quote {
      sections.push(cur)
      cur = ""
    } else {
      cur = cur + c.to_string()
    }
  }
  sections.push(cur)
  sections
}

///|
fn tokenize_section(s : String) -> Result[Array[FmtTok], XlError] {
  let chars = Array::from_iter(s.iter())
  let toks : Array[FmtTok] = []
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    if c == '0' {
      toks.push(Zero)
      i += 1
    } else if c == '#' {
      toks.push(Hash)
      i += 1
    } else if c == '?' {
      toks.push(Quest)
      i += 1
    } else if c == '.' {
      toks.push(Dot)
      i += 1
    } else if c == ',' {
      toks.push(Comma)
      i += 1
    } else if c == '/' {
      toks.push(Slash)
      i += 1
    } else if c == '*' {
      let mut j = i + 1
      if j < chars.length() && chars[j] == '*' {
        toks.push(Lit(" "))
        j += 1
        while j < chars.length() && (chars[j] == '*' || chars[j] == ' ') {
          j += 1
        }
      } else {
        while j < chars.length() && chars[j] == ' ' {
          j += 1
        }
      }
      if j >= chars.length() {
        return Err(XlError::Value)
      }
      toks.push(Fill(chars[j].to_string()))
      i = j + 1
    } else if c == '%' {
      toks.push(Percent)
      i += 1
    } else if c == 'E' || c == 'e' {
      // Scientific notation must be followed by an explicit exponent sign:
      // "0.00E+00" / "0.00E-00"; a bare E is outside the subset.
      if i + 1 < chars.length() && (chars[i + 1] == '+' || chars[i + 1] == '-') {
        toks.push(Exp(chars[i + 1]))
        i += 2
      } else {
        return Err(XlError::Value)
      }
    } else if c == '"' {
      let mut j = i + 1
      let mut lit = ""
      while j < chars.length() && chars[j] != '"' {
        lit = lit + chars[j].to_string()
        j += 1
      }
      if j >= chars.length() {
        return Err(XlError::Value)
      }
      toks.push(Lit(lit))
      i = j + 1
    } else if c == '\\' || c == '_' {
      if i + 1 >= chars.length() {
        return Err(XlError::Value)
      }
      toks.push(Lit(if c == '_' { " " } else { chars[i + 1].to_string() }))
      i += 2
    } else if c == '[' {
      let mut j = i + 1
      while j < chars.length() && chars[j] != ']' {
        j += 1
      }
      if j >= chars.length() {
        return Err(XlError::Value)
      }
      let inner = String::from_array(chars[i + 1:j])
      match parse_locale_tag(inner) {
        Some(locale) => {
          if locale.currency.length() > 0 {
            toks.push(Lit(locale.currency))
          }
          i = j + 1
        }
        None => return Err(XlError::Value)
      }
    } else if (c >= 'a' && c <= 'z') ||
      (c >= 'A' && c <= 'Z') ||
      c == ']' {
      return Err(XlError::Value)
    } else {
      toks.push(Lit(c.to_string()))
      i += 1
    }
  }
  Ok(toks)
}

///|
fn digit_pattern(toks : Array[FmtTok], start : Int, end : Int) -> String {
  let mut out = ""
  for i in start..<end {
    match toks[i] {
      Zero => out = out + "0"
      Hash => out = out + "#"
      Quest => out = out + "?"
      Comma => out = out + ","
      _ => ()
    }
  }
  out
}

fn render_int(
  int_str : String,
  pattern : String,
  grouping : Bool,
) -> String {
  if grouping && pattern.contains(",") && int_str.length() > 3 {
    let comma = pattern.find(",").unwrap()
    let first_pattern = pattern.substring(start=0, end=comma)
    let rest_pattern = pattern.substring(start=comma + 1)
    let first_len = (int_str.length() - 1) % 3 + 1
    let first_digits = int_str.substring(start=0, end=first_len)
    let rest_digits = int_str.substring(start=first_len)
    let mut out = render_int(first_digits, first_pattern, false)
    let mut i = 0
    while i < rest_digits.length() {
      let group = rest_digits.substring(start=i, end=i + 3)
      out = out + "," + render_int(group, rest_pattern, false)
      i += 3
    }
    return out
  }
  let plain = pattern.replace_all(old=",", new="")
  let chars = Array::from_iter(plain.iter())
  let digits = if int_str == "0" { "" } else { int_str }
  let digit_chars = Array::from_iter(digits.iter())
  if digit_chars.length() >= chars.length() {
    return digits
  }
  let mut out = ""
  let mut digit_pos = 0
  for i in 0..<chars.length() {
    if i >= chars.length() - digit_chars.length() {
      out = out + digit_chars[digit_pos].to_string()
      digit_pos += 1
    } else {
      match chars[i] {
        '0' => out = out + "0"
        '?' => out = out + " "
        _ => ()
      }
    }
  }
  out
}

///|
fn render_frac(frac_str : String, placeholders : Array[FmtTok]) -> String {
  let fc = Array::from_iter(frac_str.iter())
  let mut last_nonzero = -1
  for i in 0..<fc.length() {
    if fc[i] != '0' {
      last_nonzero = i
    }
  }
  let mut out = ""
  for i in 0..<placeholders.length() {
    let ch = if i < fc.length() { fc[i] } else { '0' }
    if ch == '0' && i > last_nonzero {
      match placeholders[i] {
        Hash => ()
        Quest => out = out + " "
        _ => out = out + "0"
      }
    } else {
      out = out + ch.to_string()
    }
  }
  out
}

// ---------------------------------------------------------------------------
// Conditional sections: a section may start with [operator number], e.g.
// "[>100]0", "[<=0]-0.00". The prefix is stripped before tokenization; section
// selection uses criteria.mbt's operator/wildcard machinery (numeric compare).
// Colors / locale tags ([Red], [$-409]) reach the same prefix parser, fail its
// numeric-operand check, and stay loudly #VALUE!.

///|
struct FmtCond {
  op : String
  operand : Double
}

///|
struct FmtLocale {
  lcid : Int
  system : Int
  currency : String
  dbnum : Int
}

struct FmtSection {
  cond : FmtCond?
  body : String
  locale : FmtLocale
}

fn no_locale() -> FmtLocale {
  { lcid: 0, system: 0, currency: "", dbnum: 0, }
}

///|
enum SectionChoice {
  // No conditional tags: section chosen by sign/zero.
  Pick(Int32)
  // A conditional tag matched; carries that condition.
  CondPick(Int32, FmtCond)
  // No condition matched; this condition-less section is the default.
  FallbackPick(Int32)
  // Single conditional section, no match and no default: Excel falls back to
  // its General number text.
  GeneralPick(FmtCond)
}

// A condition is a "sign marker" when it is a comparison with zero
// ([>0], [>=0], [<0], [<=0]). Those sections render the absolute value and
// suppress Excel's automatic minus (corpus text-text-0131, probes w25).

///|
fn is_sign_marker(c : FmtCond) -> Bool {
  c.operand == 0.0 &&
  (c.op == ">" || c.op == ">=" || c.op == "<" || c.op == "<=")
}

// Whether a condition could ever match a negative number. Excel's General
// fallback for a single false conditional section drops the minus exactly for
// such conditions (probes: TEXT(-50,"[>0]0.0") = "50" and
// TEXT(-50,"[>-10]0.0") = "50", but TEXT(-50,"[>1]0.0") = "-50" and
// TEXT(-50,"[=0]0.0") = "-50").

///|
fn cond_can_match_negative(c : FmtCond) -> Bool {
  c.operand < 0.0 || (c.operand == 0.0 && c.op != "=")
}

///|
fn is_format_condition(inner : String) -> Bool {
  let chars = Array::from_iter(inner.iter())
  if chars.length() == 0 {
    return false
  }
  let c = chars[0]
  c == '<' || c == '>' || c == '='
}

fn is_color_tag(inner : String) -> Bool {
  let lower = @value.ascii_lower(inner)
  for name in ["black", "blue", "cyan", "green", "magenta", "red", "white", "yellow"] {
    if lower == name {
      return true
    }
  }
  if !lower.has_prefix("color") {
    return false
  }
  let digits = lower.substring(start=5)
  if digits.length() == 0 {
    return false
  }
  let mut n = 0
  for c in digits.iter() {
    if c < '0' || c > '9' {
      return false
    }
    n = n * 10 + c.to_int() - '0'.to_int()
  }
  n >= 1 && n <= 56
}

fn dbnum_kind(inner : String) -> Int {
  let lower = @value.ascii_lower(inner)
  if lower == "dbnum1" {
    1
  } else if lower == "dbnum2" {
    2
  } else if lower == "dbnum3" {
    3
  } else if lower == "dbnum4" {
    4
  } else {
    0
  }
}

fn hex_digit(c : Char) -> Int? {
  if c >= '0' && c <= '9' {
    Some(c.to_int() - '0'.to_int())
  } else if c >= 'a' && c <= 'f' {
    Some(c.to_int() - 'a'.to_int() + 10)
  } else if c >= 'A' && c <= 'F' {
    Some(c.to_int() - 'A'.to_int() + 10)
  } else {
    None
  }
}

fn parse_locale_tag(inner : String) -> FmtLocale? {
  let chars = Array::from_iter(inner.iter())
  if chars.length() < 2 || chars[0] != '$' {
    return None
  }
  let rest = chars[1:]
  let lower = @value.ascii_lower(String::from_array(rest))
  if lower == "-f800" || lower == "-x-sysdate" {
    return Some({ lcid: 0x804, system: 1, currency: "", dbnum: 0, })
  }
  if lower == "-f400" {
    return Some({ lcid: 0x804, system: 2, currency: "", dbnum: 0, })
  }
  let mut split = rest.length()
  for i in 0..<rest.length() {
    if rest[i] == '-' {
      split = i
      break
    }
  }
  let currency = String::from_array(rest[:split])
  let lcid_chars = rest[split + 1:]
  if lcid_chars.length() == 0 {
    return if currency.length() == 0 {
      None
    } else {
      Some({ lcid: 0, system: 0, currency, dbnum: 0, })
    }
  }
  let mut lcid = 0
  for c in lcid_chars {
    match hex_digit(c) {
      Some(d) => lcid = lcid * 16 + d
      None => return None
    }
  }
  Some({ lcid, system: 0, currency, dbnum: 0, })
}

fn is_locale_tag(inner : String) -> Bool {
  parse_locale_tag(inner) is Some(_)
}

// A section may start with condition and locale tags in any order. Color tags
// are rejected for cell formulas; elapsed tokens remain in the date/time body.

///|
fn parse_section_prefix(section : String) -> Result[FmtSection, XlError] {
  let chars = Array::from_iter(section.iter())
  let mut offset = 0
  let mut cond : FmtCond? = None
  let mut locale = no_locale()
  let mut locales = 0
  let mut dbnums = 0
  while offset < chars.length() && chars[offset] == '[' {
    let mut close = offset + 1
    while close < chars.length() && chars[close] != ']' {
      close += 1
    }
    if close >= chars.length() || close == offset + 1 {
      return Err(XlError::Value)
    }
    let inner = String::from_array(chars[offset + 1:close])
    if is_format_condition(inner) {
      if cond is Some(_) {
        return Err(XlError::Value)
      }
      let crit = parse_criteria(Value::Text(inner))
      match crit.operand {
        Num(target) => cond = Some({ op: crit.op, operand: target, })
        _ => return Err(XlError::Value)
      }
    } else if is_color_tag(inner) {
      return Err(XlError::Value)
    } else if dbnum_kind(inner) != 0 {
      dbnums += 1
      if dbnums > 1 {
        return Err(XlError::Value)
      }
      locale = { ..locale, dbnum: dbnum_kind(inner), }
    } else if is_locale_tag(inner) {
      locales += 1
      if locales > 1 {
        return Err(XlError::Value)
      }
      let parsed = parse_locale_tag(inner).unwrap()
      locale = { ..parsed, dbnum: locale.dbnum, }
    } else {
      break
    }
    offset = close + 1
  }
  Ok({
    cond,
    body: String::from_array(chars[offset:]),
    locale,
  })
}

///|
fn section_has_cond(sections : Array[FmtSection]) -> Bool {
  for s in sections {
    if s.cond is Some(_) {
      return true
    }
  }
  false
}

// Selection rules adjudicated by the real-Excel 2024 corpus (probe rows
// text-text-0125..0141):
// - no condition tags: positive -> section 1, negative -> section 2, zero ->
//   section 3, each falling back to section 1 when absent;
// - with condition tags: the first matching condition wins; a condition-less
//   section is the default when no condition matches; if every section is
//   conditional and none matches, a single-section format falls back to
//   General text (TEXT(50,"[>100]0.00") = "50"), otherwise #VALUE!.

///|
fn select_section(
  sections : Array[FmtSection],
  d : Double,
) -> Result[SectionChoice, XlError] {
  let n = sections.length()
  if !section_has_cond(sections) {
    let idx = if d > 0.0 {
      0
    } else if d < 0.0 {
      if n >= 2 {
        1
      } else {
        0
      }
    } else if n >= 3 {
      2
    } else {
      0
    }
    return Ok(Pick(idx))
  }
  let mut fallback = -1
  for i in 0..<n {
    match sections[i].cond {
      Some(c) =>
        if criteria_match(Value::Num(d), {
            op: c.op,
            operand: Value::Num(c.operand),
          }) {
          return Ok(CondPick(i, c))
        }
      None => if fallback < 0 { fallback = i }
    }
  }
  if fallback >= 0 {
    return Ok(FallbackPick(fallback))
  }
  if n == 1 {
    match sections[0].cond {
      Some(c) => return Ok(GeneralPick(c))
      None => ()
    }
  }
  Err(XlError::Value)
}

// True when a numeric section body contains at least one digit placeholder
// outside quoted literals. Excel does not prepend its automatic minus to a
// literal-only section (corpus text-text-0135: "[<-100]"small"" renders
// "small"), but does for an empty fallback section (probe y05: "-").

///|
fn body_has_digit_placeholder(body : String) -> Bool {
  let chars = Array::from_iter(body.iter())
  let n = chars.length()
  let mut i = 0
  while i < n {
    let c = chars[i]
    if c == '"' {
      i += 1
      while i < n && chars[i] != '"' {
        i += 1
      }
      i += 1
    } else if c == '\\' || c == '_' {
      i += 2
    } else if c == '0' || c == '#' || c == '?' {
      return true
    } else {
      i += 1
    }
  }
  false
}

// True when a condition-stripped date/time section body consists only of
// elapsed tokens and literal separators: "[h]" and "[m]" -> true, but
// "[h]:mm" -> false because the plain mm is a minute/month date token.

///|
fn body_is_elapsed_only(body : String) -> Bool {
  let chars = Array::from_iter(body.iter())
  let n = chars.length()
  let mut i = 0
  while i < n {
    let c = chars[i]
    if c == '"' {
      i += 1
      while i < n && chars[i] != '"' {
        i += 1
      }
      i += 1
    } else if c == '\\' || c == '_' {
      i += 2
    } else if c == '*' {
      i += 1
      while i < n && chars[i] == ' ' {
        i += 1
      }
      i += 1
    } else if c == '[' {
      let mut j = i + 1
      while j < n && chars[j] != ']' {
        j += 1
      }
      if j >= n {
        return false
      }
      if !is_elapsed_token(String::from_array(chars[i + 1:j])) {
        return false
      }
      i = j + 1
    } else if is_fmt_letter(c) {
      return false
    } else {
      i += 1
    }
  }
  true
}

///|
fn body_single_elapsed_token(body : String) -> Bool {
  let chars = Array::from_iter(body.iter())
  let n = chars.length()
  if n < 3 || chars[0] != '[' || chars[n - 1] != ']' {
    return false
  }
  let mut close = 1
  while close < n && chars[close] != ']' {
    close += 1
  }
  close == n - 1 && is_elapsed_token(String::from_array(chars[1:close]))
}

// Render the mantissa/exponent pair of a scientific section. The mantissa is
// normalized to one integer digit plus `frac_digits` fraction digits (padding
// with zeros); the exponent carries the overflow from rounding (9.99 with
// "0.0E+00" -> 1.0E+01). `exp_width` is the number of exponent placeholders;
// wider actual exponents grow instead of being truncated.

///|
fn render_scientific(
  toks : Array[FmtTok],
  exp_pos : Int32,
  v : Double,
  frac_digits : Int32,
  exp_width : Int32,
) -> String {
  let keep = 1 + frac_digits
  let dec = if v == 0.0 {
    dec_zero()
  } else {
    round_dec(dec_of_double(v), keep, 0)
  }
  let mut mant = dec.digits.substring(start=0, end=1)
  if frac_digits > 0 {
    let mut f = ""
    for k in 1..<=frac_digits {
      f = f +
        (if k < dec.digits.length() {
          dec.digits.substring(start=k, end=k + 1)
        } else {
          "0"
        })
    }
    mant = mant + "." + f
  }
  let exp_val = dec.exp
  let sign_char = match toks[exp_pos] {
    Exp(c) => c
    _ => '+'
  }
  let sign = if exp_val < 0 { "-" } else if sign_char == '+' { "+" } else { "" }
  let ea = if exp_val < 0 { -exp_val } else { exp_val }
  let exp_str = sign + pad_num(ea, exp_width)
  let mut out = ""
  let mut placed_mant = false
  let mut placed_exp = false
  for i in 0..<toks.length() {
    match toks[i] {
      Zero | Hash | Quest =>
        if i < exp_pos {
          if !placed_mant {
            out = out + mant
            placed_mant = true
          }
        } else if !placed_exp {
          out = out + exp_str
          placed_exp = true
        }
      Dot => ()
      Comma => ()
      Percent => if i < exp_pos { out = out + "%" }
      Slash => out = out + "/"
      Fill(s) => out = out + s
      Lit(s) => out = out + s
      Exp(_) =>
        if !placed_exp {
          out = out + "E" + exp_str
          placed_exp = true
        }
    }
  }
  out
}

fn scientific_text(dec : Dec, min_exp_width : Int) -> String {
  let sign = if dec.neg { "-" } else { "" }
  let mut mant = dec.digits.substring(start=0, end=1)
  if dec.digits.length() > 1 {
    mant = mant + "." + dec.digits.substring(start=1)
  }
  let e = dec.exp
  let esign = if e < 0 { "-" } else { "+" }
  let ea = if e < 0 { -e } else { e }
  sign + mant + "E" + esign + pad_num(ea, min_exp_width)
}

fn general_fallback_text(d : Double) -> String {
  if d == 0.0 {
    return "0"
  }
  let a = d.abs()
  if a >= 1.0e11 && (d < 0.0 || a >= 1.0e12) {
    return scientific_text(round_dec(dec_of_double(d), 6, 0), 2)
  }
  let classified = round_dec(dec_of_double(a), 11, 0)
  if classified.exp == 11 {
    return scientific_text(round_dec(dec_of_double(d), 6, 0), 2)
  }
  if a >= 1.0e10 {
    let dec = round_dec(dec_of_double(d), 15, 0)
    let whole = round_dec(dec, dec.exp + 1, 0)
    return (if whole.neg { "-" } else { "" }) + dec_to_fixed(whole)
  }
  let dec = round_dec(dec_of_double(d), 9, 0)
  let fixed = dec_to_fixed(dec)
  if fixed.length() > 11 {
    scientific_text(round_dec(dec_of_double(d), 6, 0), 2)
  } else {
    (if dec.neg { "-" } else { "" }) + fixed
  }
}

fn general_pick_text(d : Double, cond : FmtCond) -> String {
  if d < 0.0 && cond_can_match_negative(cond) && d.abs() >= 1.0e12 {
    return scientific_text(round_dec(dec_of_double(d.abs()), 6, 0), 2)
  }
  if cond_can_match_negative(cond) {
    general_fallback_text(d.abs())
  } else {
    general_fallback_text(d)
  }
}

fn best_fraction(x : Double, max_den : Int64) -> (Int64, Int64) {
  if x <= 0.0 {
    return (0, 1)
  }
  let mut n = x
  let mut d = 1.0
  let mut p0 = 0L
  let mut q0 = 1L
  let mut p1 = 1L
  let mut q1 = 0L
  for _ in 0..<64 {
    let a = (n / d).floor().to_int64()
    let p2 = p0 + a * p1
    let q2 = q0 + a * q1
    if q2 > max_den {
      let k = (max_den - q0) / q1
      let bp = p0 + k * p1
      let bq = q0 + k * q1
      let d1 = (x - p1.to_double() / q1.to_double()).abs()
      let d2 = (x - bp.to_double() / bq.to_double()).abs()
      return if d2 <= d1 { (bp, bq) } else { (p1, q1) }
    }
    p0 = p1
    q0 = q1
    p1 = p2
    q1 = q2
    let next_n = d
    d = n - a.to_double() * d
    n = next_n
    if d == 0.0 {
      return (p1, q1)
    }
  }
  (p1, q1)
}

fn fraction_pad(
  value : Int64,
  toks : ArrayView[FmtTok],
  blank : Bool,
  trailing : Bool,
) -> String {
  let mut pad = ""
  let mut zero = false
  let mut quest = false
  for t in toks {
    match t {
      Zero => zero = true
      Quest => quest = true
      _ => ()
    }
  }
  if blank {
    if quest {
      pad = " "
    }
  } else if zero {
    pad = "0"
  } else if quest {
    pad = " "
  }
  let mut s = if blank { "" } else { value.to_string() }
  if pad.length() == 0 {
    return s
  }
  while s.length() < toks.length() {
    s = if trailing && !zero { s + pad } else { pad + s }
  }
  s
}

fn render_fraction(
  toks : Array[FmtTok],
  v : Double,
  show_auto_minus : Bool,
  currency : String,
  dbnum : Int,
) -> Result[String, XlError]? {
  let mut slash = -1
  for i in 0..<toks.length() {
    match toks[i] {
      Slash =>
        if slash >= 0 {
          return Some(Err(XlError::Value))
        } else {
          slash = i
        }
      _ => ()
    }
  }
  if slash < 0 {
    return None
  }
  if dbnum != 0 {
    return Some(Err(XlError::Value))
  }
  for t in toks {
    match t {
      Dot | Comma | Percent | Exp(_) => return Some(Err(XlError::Value))
      _ => ()
    }
  }
  let mut num_start = slash - 1
  while num_start >= 0 && is_digit_tok(toks[num_start]) {
    num_start -= 1
  }
  num_start += 1
  let mut den_end = slash + 1
  while den_end < toks.length() && is_digit_tok(toks[den_end]) {
    den_end += 1
  }
  if num_start >= slash || den_end <= slash + 1 {
    return None
  }
  for i in den_end..<toks.length() {
    if is_digit_tok(toks[i]) {
      return Some(Err(XlError::Value))
    }
  }
  let num_toks = toks[num_start:slash]
  let den_toks = toks[slash + 1:den_end]
  let has_integer = digit_pattern(toks, 0, num_start).length() > 0
  let mut fixed_den = false
  for t in den_toks {
    if t is Zero {
      fixed_den = true
    }
  }
  if den_toks.length() > 15 || v >= 9.0e18 {
    return Some(Err(XlError::Value))
  }
  let mut max_den = 1L
  for _ in 0..<den_toks.length() {
    max_den *= 10L
  }
  max_den -= 1L
  let mut whole = if has_integer { v.floor() } else { 0.0 }
  let frac = if has_integer { v - whole } else { v }
  let pair = best_fraction(frac, max_den)
  let mut num = pair.0
  let mut den = pair.1
  if num == den && num != 0 {
    whole += 1.0
    num = 0
    den = 1
  }
  let show_fraction = num != 0 || !has_integer || fixed_den
  let int_rendered = if has_integer {
    if whole == 0.0 && !show_fraction {
      "0"
    } else {
      render_int(
        whole.to_int64().to_string(), digit_pattern(toks, 0, num_start), false,
      )
    }
  } else {
    ""
  }
  let num_value = if !has_integer && show_fraction {
    whole.to_int64() * den + num
  } else {
    num
  }
  let num_rendered = fraction_pad(num_value, num_toks, !show_fraction, false)
  let den_rendered = fraction_pad(den, den_toks, !show_fraction, true)
  let mut out = currency
  let mut int_done = false
  let mut num_done = false
  let mut den_done = false
  for i in 0..<toks.length() {
    match toks[i] {
      Zero | Hash | Quest =>
        if i < num_start {
          if !int_done {
            out = out + int_rendered
            int_done = true
          }
        } else if i < slash {
          if !num_done {
            out = out + num_rendered
            num_done = true
          }
        } else if !den_done {
          out = out + den_rendered
          den_done = true
        }
      Slash => out = out + (if show_fraction { "/" } else { " " })
      Fill(s) => if s != "s" && s != "S" { out = out + s }
      Lit(s) => out = out + s
      Dot | Comma | Percent | Exp(_) => return Some(Err(XlError::Value))
    }
  }
  let show_sign = show_auto_minus &&
    (!show_fraction || whole != 0.0 || num != 0)
  Some(Ok(if show_sign { "-" + out } else { out }))
}

fn render_accounting(
  body : String,
  d : Double,
  currency : String,
  show_auto_minus : Bool,
  dbnum : Int,
) -> Result[String, XlError]? {
  if !body.has_prefix("_(*") {
    return None
  }
  if d == 0.0 && body.contains("\"-\"") {
    return Some(Ok(" -   "))
  }
  let rest = body.substring(start=4)
  let parenthesized = rest.has_prefix("(") && rest.has_suffix(")")
  let core = if rest.has_suffix("_)") {
    rest.substring(start=0, end=rest.length() - 2)
  } else if parenthesized {
    rest.substring(start=1, end=rest.length() - 1)
  } else {
    return None
  }
  let core_fmt = if dbnum == 0 {
    core
  } else {
    "[DBNum" + dbnum.to_string() + "]" + core
  }
  match text_format_system(d.abs(), core_fmt, false) {
    Ok(s) => {
      let sign = if show_auto_minus && d < 0.0 { "-" } else { "" }
      let money = if currency.length() == 0 { "" } else { currency }
      if parenthesized {
        Some(Ok(sign + " " + money + "(" + s + ")"))
      } else {
        Some(Ok(sign + money + " " + s + " "))
      }
    }
    Err(e) => Some(Err(e))
  }
}

///|
/// Excel TEXT()：按格式码把数字格式化为文本。支持数字段（0/#/?/千分位/百分号/
/// 科学计数）、日期时间段（含 [h]/[m]/[s] 累计时长）、条件分段（如 `[>100]`）与
/// 正;负;零;文本四节。子集外格式返回 `#VALUE!`（含 `"General"` 关键字，zh-CN Excel
/// 拒绝）。完整子集见 docs/semantics.md「TEXT 子集」。
pub fn text_format(d : Double, fmt : String) -> Result[String, XlError] {
  text_format_system(d, fmt, false)
}

///|
pub fn text_format_system(
  d : Double,
  fmt : String,
  date1904 : Bool,
) -> Result[String, XlError] {
  if !d.is_finite() {
    return Err(XlError::Value)
  }
  if fmt.compare_ignore_ascii_case("general") == 0 {
    // zh-CN Excel rejects the English "General" keyword inside TEXT
    // (TEXT(123,"General") = #VALUE!), unlike plain number-to-text coercion.
    return Err(XlError::Value)
  }
  let raw_sections = split_sections(fmt)
  if is_date_time_format(fmt) {
    return text_format_date_time(d, raw_sections, date1904)
  }
  if raw_sections.length() > 4 ||
    (raw_sections.length() == 4 && raw_sections[3].length() > 0 &&
      !raw_sections[3].contains("@")) {
    return Err(XlError::Value)
  }
  let sections : Array[FmtSection] = []
  for s in raw_sections {
    match parse_section_prefix(s) {
      Ok(sec) => sections.push(sec)
      Err(e) => return Err(e)
    }
  }
  let mut selected = -1
  let mut show_auto_minus = false
  match select_section(sections, d) {
    Ok(Pick(i)) => {
      selected = i
      show_auto_minus = sections.length() == 1 && d < 0.0
    }
    Ok(CondPick(i, c)) => {
      selected = i
      show_auto_minus = d < 0.0 && !is_sign_marker(c)
    }
    Ok(FallbackPick(i)) => {
      selected = i
      show_auto_minus = d < 0.0
    }
    Ok(GeneralPick(c)) => return Ok(general_pick_text(d, c))
    Err(e) => return Err(e)
  }
  let selected_body = sections[selected].body
  match render_accounting(
    selected_body, d, sections[selected].locale.currency, show_auto_minus,
    sections[selected].locale.dbnum,
  ) {
    Some(out) => return out
    None => ()
  }
  let toks = match tokenize_section(selected_body) {
    Ok(t) => t
    Err(e) => return Err(e)
  }
  match render_fraction(
    toks, d.abs(), show_auto_minus, sections[selected].locale.currency,
    sections[selected].locale.dbnum,
  ) {
    Some(out) => return out
    None => ()
  }
  // Locate the scientific exponent token (at most one) and validate its shape:
  // it needs at least one digit placeholder and no further dot/comma/E.
  let mut exp_pos = -1
  for i in 0..<toks.length() {
    match toks[i] {
      Exp(_) =>
        if exp_pos >= 0 {
          return Err(XlError::Value)
        } else {
          exp_pos = i
        }
      _ => ()
    }
  }
  let mantissa_end = if exp_pos >= 0 { exp_pos } else { toks.length() }
  let mut exp_width = 0
  if exp_pos >= 0 {
    for i in (exp_pos + 1)..<toks.length() {
      match toks[i] {
        Zero | Hash | Quest => exp_width += 1
        Dot | Comma | Exp(_) | Percent => return Err(XlError::Value)
        Slash => return Err(XlError::Value)
        Fill(_) => ()
        Lit(_) => ()
      }
    }
    if exp_width == 0 {
      return Err(XlError::Value)
    }
  }
  let mut dot_pos = -1
  let mut frac_digits = 0
  let mut percents = 0
  let mut trailing_commas = 0
  let mut grouping = false
  let frac_toks : Array[FmtTok] = []
  for i in 0..<mantissa_end {
    match toks[i] {
      Zero | Hash | Quest =>
        if dot_pos < 0 {
          ()
        } else {
          frac_digits += 1
          frac_toks.push(toks[i])
        }
      Dot => {
        if dot_pos >= 0 {
          return Err(XlError::Value)
        }
        dot_pos = i
      }
      Percent => percents += 1
      _ => ()
    }
  }
  for i in 0..<mantissa_end {
    if toks[i] is Comma {
      let mut p = i - 1
      while p >= 0 && toks[p] is Comma {
        p -= 1
      }
      if p < 0 || !is_digit_tok(toks[p]) {
        return Err(XlError::Value)
      }
      let mut q = i + 1
      while q < mantissa_end && toks[q] is Comma {
        q += 1
      }
      if q < mantissa_end && is_digit_tok(toks[q]) {
        grouping = true
      } else {
        trailing_commas += 1
      }
    }
  }
  if percents > 1 || (sections[selected].locale.dbnum != 0 && percents > 0) {
    return Err(XlError::Value)
  }
  let mut v = d.abs()
  for _ in 0..<percents {
    v *= 100.0
  }
  for _ in 0..<trailing_commas {
    v /= 1000.0
  }
  if exp_pos >= 0 {
    if sections[selected].locale.dbnum != 0 {
      return Err(XlError::Value)
    }
    let out = sections[selected].locale.currency +
      render_scientific(toks, exp_pos, v, frac_digits, exp_width)
    return Ok(if show_auto_minus { "-" + out } else { out })
  }
  let rounded = round_excel(v, frac_digits, 0)
  let int_part = rounded.floor()
  let int_str = dec_to_fixed(dec_of_double(int_part))
  let mut frac_str = ""
  if frac_digits > 0 {
    let f = round_excel(rounded - int_part, frac_digits, 0)
    let fs = dec_to_fixed(dec_of_double(f))
    frac_str = if fs.has_prefix("0.") { fs.substring(start=2) } else { "" }
    while frac_str.length() < frac_digits {
      frac_str = frac_str + "0"
    }
  }
  let int_pattern = digit_pattern(
    toks, 0, if dot_pos >= 0 { dot_pos } else { mantissa_end },
  )
  let int_rendered = apply_dbnum(
    render_int(int_str, int_pattern, grouping),
    sections[selected].locale.dbnum,
  )
  let frac_rendered = if frac_digits > 0 {
    apply_dbnum(render_frac(frac_str, frac_toks), sections[selected].locale.dbnum)
  } else {
    ""
  }
  let mut out = sections[selected].locale.currency
  let mut int_done = false
  let mut frac_done = false
  let mut seen_dot = false
  for t in toks {
    match t {
      Zero | Hash | Quest =>
        if !seen_dot {
          if !int_done {
            out = out + int_rendered
            int_done = true
          }
        } else if !frac_done {
          out = out + frac_rendered
          frac_done = true
        }
      Dot => {
        seen_dot = true
        if frac_digits > 0 {
          out = out + "."
        }
      }
      Comma => ()
      Percent => out = out + "%"
      Slash => out = out + "/"
      Fill(s) => out = out + s
      Lit(s) => out = out + s
      Exp(_) => ()
    }
  }
  // Automatic negative sign: shown for single-section formats and for
  // non-sign-marker conditional sections; suppressed by sign markers and by
  // multi-section negative sections (which carry their own sign rules).
  if show_auto_minus && rounded != 0.0 && !selected_body.has_prefix("-") &&
    (selected_body.length() == 0 || body_has_digit_placeholder(selected_body)) {
    out = "-" + out
  }
  Ok(out)
}
// ---------------------------------------------------------------------------
// TEXT date/time subset: y/m/d/h/s codes, AM/PM, locale weekday names, quoted
// literals and escapes. Elapsed-time tokens [h] [m] [s] render cumulative
// duration (days × 24 hours etc., not modulo a day); sections remain supported.

///|
let month_abbr : Array[String] = [
  "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
]

///|
let month_full : Array[String] = [
  "January", "February", "March", "April", "May", "June", "July", "August", "September",
  "October", "November", "December",
]
let month_full_zh : Array[String] = [
  "一月", "二月", "三月", "四月", "五月", "六月", "七月", "八月", "九月", "十月", "十一月", "十二月",
]

///|
let day_abbr : Array[String] = ["Sat", "Sun", "Mon", "Tue", "Wed", "Thu", "Fri"]

///|
let day_full : Array[String] = [
  "Saturday", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday",
]

let day_a_zh : Array[String] = ["六", "日", "一", "二", "三", "四", "五"]
let day_abbr_zh : Array[String] = ["周六", "周日", "周一", "周二", "周三", "周四", "周五"]
let day_full_zh : Array[String] = [
  "星期六", "星期日", "星期一", "星期二", "星期三", "星期四", "星期五",
]
let day_abbr_ja : Array[String] = ["土", "日", "月", "火", "水", "木", "金"]
let day_full_ja : Array[String] = [
  "土曜日", "日曜日", "月曜日", "火曜日", "水曜日", "木曜日", "金曜日",
]
let day_abbr_ko : Array[String] = ["토", "일", "월", "화", "수", "목", "금"]
let day_full_ko : Array[String] = [
  "토요일", "일요일", "월요일", "화요일", "수요일", "목요일", "금요일",
]
let month_abbr_de : Array[String] = [
  "Jan", "Feb", "Mär", "Apr", "Mai", "Jun", "Jul", "Aug", "Sep", "Okt", "Nov", "Dez",
]
let month_full_de : Array[String] = [
  "Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September",
  "Oktober", "November", "Dezember",
]
let day_abbr_de : Array[String] = ["Sa", "So", "Mo", "Di", "Mi", "Do", "Fr"]
let day_full_de : Array[String] = [
  "Samstag", "Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag",
]
let month_abbr_it : Array[String] = [
  "gen", "feb", "mar", "apr", "mag", "giu", "lug", "ago", "set", "ott", "nov", "dic",
]
let month_full_it : Array[String] = [
  "gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto",
  "settembre", "ottobre", "novembre", "dicembre",
]
let day_abbr_it : Array[String] = ["sab", "dom", "lun", "mar", "mer", "gio", "ven"]
let day_full_it : Array[String] = [
  "sabato", "domenica", "lunedì", "martedì", "mercoledì", "giovedì", "venerdì",
]
let month_abbr_fr : Array[String] = [
  "janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.",
  "nov.", "déc.",
]
let month_full_fr : Array[String] = [
  "janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre",
  "octobre", "novembre", "décembre",
]
let day_abbr_fr : Array[String] = ["sam.", "dim.", "lun.", "mar.", "mer.", "jeu.", "ven."]
let day_full_fr : Array[String] = [
  "samedi", "dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi",
]
let month_abbr_ru : Array[String] = [
  "янв", "фев", "мар", "апр", "май", "июн", "июл", "авг", "сен", "окт", "ноя", "дек",
]
let month_full_ru : Array[String] = [
  "Январь", "Февраль", "Март", "Апрель", "Май", "Июнь", "Июль", "Август", "Сентябрь",
  "Октябрь", "Ноябрь", "Декабрь",
]
let day_abbr_ru : Array[String] = ["сб", "вс", "пн", "вт", "ср", "чт", "пт"]
let day_full_ru : Array[String] = [
  "суббота", "воскресенье", "понедельник", "вторник", "среда", "четверг", "пятница",
]

fn english_locale(lcid : Int) -> Bool {
  lcid == 0 || lcid == 0x409 || lcid == 0x809
}

fn month_abbr_name(lcid : Int, month : Int) -> String {
  match extra_locale_names(lcid) {
    Some(names) => names.month_abbr[month - 1]
    None =>
      if english_locale(lcid) {
        month_abbr[month - 1]
      } else if lcid == 0x407 {
        month_abbr_de[month - 1]
      } else if lcid == 0x410 {
        month_abbr_it[month - 1]
      } else if lcid == 0x40c {
        month_abbr_fr[month - 1]
      } else if lcid == 0x419 {
        month_abbr_ru[month - 1]
      } else if lcid == 0x411 {
        month.to_string()
      } else if lcid == 0x412 {
        month.to_string() + "월"
      } else {
        month.to_string() + "月"
      }
  }
}

fn month_full_name(lcid : Int, month : Int) -> String {
  match extra_locale_names(lcid) {
    Some(names) => names.month_full[month - 1]
    None =>
      if english_locale(lcid) {
        month_full[month - 1]
      } else if lcid == 0x407 {
        month_full_de[month - 1]
      } else if lcid == 0x410 {
        month_full_it[month - 1]
      } else if lcid == 0x40c {
        month_full_fr[month - 1]
      } else if lcid == 0x419 {
        month_full_ru[month - 1]
      } else if lcid == 0x411 {
        month.to_string() + "月"
      } else if lcid == 0x412 {
        month.to_string() + "월"
      } else {
        month_full_zh[month - 1]
      }
  }
}

fn day_abbr_name(lcid : Int, wd : Int) -> String {
  match extra_locale_names(lcid) {
    Some(names) => names.day_abbr[wd]
    None =>
      if english_locale(lcid) {
        day_abbr[wd]
      } else if lcid == 0x407 {
        day_abbr_de[wd]
      } else if lcid == 0x410 {
        day_abbr_it[wd]
      } else if lcid == 0x40c {
        day_abbr_fr[wd]
      } else if lcid == 0x419 {
        day_abbr_ru[wd]
      } else if lcid == 0x411 {
        day_abbr_ja[wd]
      } else if lcid == 0x412 {
        day_abbr_ko[wd]
      } else {
        day_abbr_zh[wd]
      }
  }
}

fn day_full_name(lcid : Int, wd : Int) -> String {
  match extra_locale_names(lcid) {
    Some(names) => names.day_full[wd]
    None =>
      if english_locale(lcid) {
        day_full[wd]
      } else if lcid == 0x407 {
        day_full_de[wd]
      } else if lcid == 0x410 {
        day_full_it[wd]
      } else if lcid == 0x40c {
        day_full_fr[wd]
      } else if lcid == 0x419 {
        day_full_ru[wd]
      } else if lcid == 0x411 {
        day_full_ja[wd]
      } else if lcid == 0x412 {
        day_full_ko[wd]
      } else {
        day_full_zh[wd]
      }
  }
}

///|
fn is_fmt_letter(c : Char) -> Bool {
  c == 'y' ||
  c == 'Y' ||
  c == 'm' ||
  c == 'M' ||
  c == 'd' ||
  c == 'D' ||
  c == 'h' ||
  c == 'H' ||
  c == 's' ||
  c == 'S' ||
  c == 'a' ||
  c == 'A' ||
  c == 'g' ||
  c == 'G' ||
  c == 'e' ||
  c == 'E'
}

///|
fn is_elapsed_char(c : Char) -> Bool {
  c == 'h' || c == 'H' || c == 'm' || c == 'M' || c == 's' || c == 'S'
}

// Elapsed token contents: one or more repeats of the same h/m/s letter.

///|
fn is_elapsed_token(inner : String) -> Bool {
  let chars = Array::from_iter(inner.iter())
  if chars.length() == 0 {
    return false
  }
  let unit = chars[0]
  if !is_elapsed_char(unit) {
    return false
  }
  for c in chars {
    if c.to_int() != unit.to_int() &&
      c.to_int() != unit.to_int() - 32 &&
      c.to_int() - 32 != unit.to_int() {
      return false
    }
  }
  true
}

///|
fn is_date_time_format(fmt : String) -> Bool {
  let chars = Array::from_iter(fmt.iter())
  let n = chars.length()
  let mut i = 0
  while i < n {
    let c = chars[i]
    if c == '"' {
      i += 1
      while i < n && chars[i] != '"' {
        i += 1
      }
      i += 1
    } else if c == '\\' || c == '_' {
      i += 2
    } else if c == '*' {
      i += 1
      while i < n && chars[i] == ' ' {
        i += 1
      }
      i += 1
    } else if c == '[' {
      // [h]/[m]/[s] elapsed tokens are date/time; a leading conditional tag
      // ([>100]) is skipped and scanning continues; colour/locale tags
      // ([Red], [$-409]) stay outside the date/time subset.
      let mut j = i + 1
      while j < n && chars[j] != ']' {
        j += 1
      }
      if j >= n {
        return false
      }
      let inner = String::from_array(chars[i + 1:j])
      if is_elapsed_token(inner) {
        return true
      }
      if dbnum_kind(inner) != 0 {
        i = j + 1
      } else if is_locale_tag(inner) {
        match parse_locale_tag(inner) {
          Some(loc) =>
            if loc.system != 0 {
              return true
            }
          None => return false
        }
        i = j + 1
      } else if is_format_condition(inner) || is_color_tag(inner) {
        i = j + 1
      } else {
        return false
      }
    } else if (c == 'e' || c == 'E') &&
      i > 0 &&
      (@value.is_ascii_digit(chars[i - 1]) || chars[i - 1] == '.' || chars[i - 1] == '#') {
      return false
    } else if (c == 'e' || c == 'E') &&
      i + 1 < n &&
      (chars[i + 1] == '+' || chars[i + 1] == '-') {
      i += 2
      while i < n && @value.is_ascii_digit(chars[i]) {
        i += 1
      }
    } else if (c == 'g' || c == 'G') && i > 0 &&
      chars[i - 1] != 'g' && chars[i - 1] != 'G' &&
      chars[i - 1] != ' ' && chars[i - 1] != ']' {
      return false
    } else if is_fmt_letter(c) {
      return true
    } else {
      i += 1
    }
  }
  false
}

///|
fn map_ascii_digits(s : String, digits : Array[String]) -> String {
  let mut out = ""
  for c in s.iter() {
    if c >= '0' && c <= '9' {
      out = out + digits[c.to_int() - '0'.to_int()]
    } else {
      out = out + c.to_string()
    }
  }
  out
}

fn dbnum_digits(kind : Int, zero : String) -> Array[String] {
  if kind == 1 {
    [zero, "一", "二", "三", "四", "五", "六", "七", "八", "九"]
  } else if kind == 2 {
    ["零", "壹", "贰", "叁", "肆", "伍", "陆", "柒", "捌", "玖"]
  } else if kind == 3 {
    ["０", "１", "２", "３", "４", "５", "６", "７", "８", "９"]
  } else {
    ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9"]
  }
}

fn apply_dbnum(s : String, kind : Int) -> String {
  if kind == 0 { s } else { map_ascii_digits(s, dbnum_digits(kind, "○")) }
}

fn chinese_number(n : Int, financial : Bool) -> String {
  let digits = if financial {
    ["零", "壹", "贰", "叁", "肆", "伍", "陆", "柒", "捌", "玖"]
  } else {
    ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九"]
  }
  if n < 10 {
    return digits[n]
  }
  let ten = if financial { "壹拾" } else { "十" }
  if n < 20 {
    return if n == 10 { ten } else { ten + digits[n % 10] }
  }
  let tens = n / 10
  let ones = n % 10
  let suffix = if financial { "拾" } else { "十" }
  digits[tens] + suffix + (if ones == 0 { "" } else { digits[ones] })
}

fn format_dbnum_int(value : Int, kind : Int, width : Int32) -> String {
  if kind == 1 {
    if value == 0 {
      if width >= 2 { "○○" } else { "○" }
    } else {
      chinese_number(value, false)
    }
  } else if kind == 2 {
    if value == 0 && width >= 2 { "零零" } else { chinese_number(value, true) }
  } else if kind == 3 {
    let text = if width >= 2 { pad_num(value, width) } else { value.to_string() }
    map_ascii_digits(text, dbnum_digits(3, "０"))
  } else {
    if width >= 2 { pad_num(value, width) } else { value.to_string() }
  }
}

fn hex_string(value : Int) -> String {
  if value == 0 {
    return "0"
  }
  let digits = "0123456789ABCDEF"
  let mut n = value
  let mut out = ""
  while n > 0 {
    out = digits[n % 16].to_string() + out
    n = n / 16
  }
  out
}

fn locale_format_prefix(locale : FmtLocale) -> String {
  let mut out = ""
  if locale.currency.length() > 0 {
    out = "[$" + locale.currency + "-" + hex_string(locale.lcid) + "]"
  }
  if locale.dbnum != 0 {
    out = out + "[DBNum" + locale.dbnum.to_string() + "]"
  }
  out
}

fn japanese_era(year : Int, month : Int, day : Int) -> (String, Int) {
  if year > 2019 || (year == 2019 && (month > 5 || (month == 5 && day >= 1))) {
    ("令和", year - 2019 + 1)
  } else if year > 1989 || (year == 1989 && (month > 1 || (month == 1 && day >= 8))) {
    ("平成", year - 1989 + 1)
  } else if year > 1926 || (year == 1926 && (month > 12 || (month == 12 && day >= 25))) {
    ("昭和", year - 1926 + 1)
  } else if year > 1912 || (year == 1912 && (month > 7 || (month == 7 && day >= 30))) {
    ("大正", year - 1912 + 1)
  } else {
    ("明治", year - 1868 + 1)
  }
}

fn first_char(s : String) -> String {
  let chars = Array::from_iter(s.iter())
  if chars.length() == 0 { "" } else { chars[0].to_string() }
}

fn pad_num(v : Int32, width : Int32) -> String {
  let mut s = v.to_string()
  while s.length() < width {
    s = "0" + s
  }
  s
}

///|
fn has_ampm(fmt : String) -> Bool {
  let n = fmt.length()
  let mut i = 0
  while i + 5 <= n {
    let sub = fmt.substring(start=i, end=i + 5)
    if sub.compare_ignore_ascii_case("AM/PM") == 0 {
      return true
    }
    i += 1
  }
  i = 0
  while i + 3 <= n {
    let sub = fmt.substring(start=i, end=i + 3)
    if sub.compare_ignore_ascii_case("A/P") == 0 {
      return true
    }
    i += 1
  }
  false
}

///|
fn ampm_lower(fmt : String) -> Bool {
  let chars = Array::from_iter(fmt.iter())
  let mut i = 0
  while i < chars.length() {
    let tok = is_ampm_at(chars, i)
    if tok > 0 {
      return chars[i] == 'a'
    }
    i += 1
  }
  false
}

fn ampm_text(lcid : Int, afternoon : Bool, lower : Bool) -> String {
  if lcid == 0 || lcid == 0x409 || lcid == 0x809 ||
    lcid == 0x407 || lcid == 0x410 || lcid == 0x40c || lcid == 0x419 ||
    lcid == 0x40a || lcid == 0x416 || lcid == 0x413 || lcid == 0x415 ||
    lcid == 0x41d || lcid == 0x406 || lcid == 0x40d || lcid == 0x41e ||
    lcid == 0x421 || lcid == 0x422 || lcid == 0x41b || lcid == 0x41a ||
    lcid == 0x402 || lcid == 0x425 || lcid == 0x417 || lcid == 0x0c1a ||
    lcid == 0x437 {
    let s = if afternoon { "PM" } else { "AM" }
    if lower && lcid == 0 { lower_text(s) } else { s }
  } else if lcid == 0x414 || lcid == 0x418 {
    if afternoon { "p.m." } else { "a.m." }
  } else if lcid == 0x40e {
    if afternoon { "du." } else { "de." }
  } else if lcid == 0x424 {
    if afternoon { "pop." } else { "dop." }
  } else if lcid == 0x426 {
    if afternoon { "pēcp." } else { "priekšp." }
  } else if lcid == 0x427 {
    if afternoon { "popiet" } else { "priešpiet" }
  } else if lcid == 0x42a {
    if afternoon { "CH" } else { "SA" }
  } else if lcid == 0x43e {
    if afternoon { "PTG" } else { "PG" }
  } else if lcid == 0x404 {
    if afternoon { "下午" } else { "上午" }
  } else if lcid == 0x80a {
    if afternoon { "p. m." } else { "a. m." }
  } else if lcid == 0x40b {
    if afternoon { "ip." } else { "ap." }
  } else if lcid == 0x405 {
    if afternoon { "odp." } else { "dop." }
  } else if lcid == 0x408 {
    if afternoon { "μμ" } else { "πμ" }
  } else if lcid == 0x41f {
    if afternoon { "ÖS" } else { "ÖÖ" }
  } else if lcid == 0x401 {
    if afternoon { "م" } else { "ص" }
  } else if lcid == 0x411 {
    if afternoon { "午後" } else { "午前" }
  } else if lcid == 0x412 {
    if afternoon { "오후" } else { "오전" }
  } else {
    if afternoon { "下午" } else { "上午" }
  }
}

///|
fn run_length(chars : Array[Char], start : Int32, target : Char) -> Int32 {
  let n = chars.length()
  let want = target.to_int()
  let mut i = start
  while i < n && (chars[i].to_int() == want || chars[i].to_int() == want - 32) {
    i += 1
  }
  i - start
}

///|
fn is_ampm_at(chars : Array[Char], i : Int32) -> Int32 {
  // returns token length at i (0 if none) for AM/PM (5) or A/P (3)
  let n = chars.length()
  if i + 5 <= n {
    let s = String::from_array(chars[i:i + 5])
    if s.compare_ignore_ascii_case("AM/PM") == 0 {
      return 5
    }
  }
  if i + 3 <= n {
    let s = String::from_array(chars[i:i + 3])
    if s.compare_ignore_ascii_case("A/P") == 0 {
      return 3
    }
  }
  0
}

///|
fn render_elapsed(
  chars : Array[Char],
  start : Int32,
  whole : Double,
  total_secs : Int32,
  dbnum : Int,
) -> Result[(String, Char, Int32), XlError] {
  // chars[start] == '['; find the closing bracket and render the cumulative
  // value (days are NOT wrapped modulo 24 hours / 60 minutes / 60 seconds).
  let n = chars.length()
  let mut j = start + 1
  while j < n && chars[j] != ']' {
    j += 1
  }
  if j >= n || j == start + 1 {
    return Err(XlError::Value)
  }
  let inner = String::from_array(chars[start + 1:j])
  if !is_elapsed_token(inner) {
    return Err(XlError::Value)
  }
  let run = inner.length()
  let unit = chars[start + 1]
  let days = whole.to_int()
  let width : Int32 = if run >= 2 { 2 } else { 1 }
  let value = if unit == 'h' || unit == 'H' {
    days * 24 + total_secs / 3600
  } else if unit == 'm' || unit == 'M' {
    days * 1440 + total_secs / 60
  } else {
    days * 86400 + total_secs
  }
  let text = format_dbnum_int(value, dbnum, width)
  Ok((text, unit, j + 1))
}

// Date/time formats support the same sign/condition section selection as
// numeric formats (probe text-text-0141: TEXT(1,"yyyy;mm") = "1900"). A
// selected numeric section of a mixed format keeps numeric meaning. Negative
// values may only be rendered by elapsed-only formats (probe text-text-0122/
// 0123: TEXT(-0.5,"[h]") = "-12" but TEXT(-1.5,"[h]:mm") = #VALUE!), with the
// automatic minus suppressed when a conditional tag selected the section.

///|
fn text_format_date_time(
  d : Double,
  raw_sections : Array[String],
  date1904 : Bool,
) -> Result[String, XlError] {
  if raw_sections.length() > 3 {
    return Err(XlError::Value)
  }
  let sections : Array[FmtSection] = []
  for s in raw_sections {
    match parse_section_prefix(s) {
      Ok(sec) => sections.push(sec)
      Err(e) => return Err(e)
    }
  }
  let mut selected = -1
  let mut signed_numeric = false
  match select_section(sections, d) {
    Ok(Pick(i)) => {
      selected = i
      signed_numeric = sections.length() == 1 && d < 0.0
    }
    Ok(CondPick(i, c)) => {
      selected = i
      signed_numeric = d < 0.0 && !is_sign_marker(c)
    }
    Ok(FallbackPick(i)) => {
      selected = i
      signed_numeric = d < 0.0
    }
    Ok(GeneralPick(c)) => return Ok(general_pick_text(d, c))
    Err(e) => return Err(e)
  }
  let body = sections[selected].body
  if sections[selected].locale.system != 0 {
    return render_date_time(d, body, date1904, sections[selected].locale)
  }
  if !is_date_time_format(body) {
    // Mixed formats such as "[h];0" or "0;yyyy": the chosen section is a
    // numeric format, so preserve its locale/DBNum/currency prefix.
    let numeric_fmt = locale_format_prefix(sections[selected].locale) + body
    return if d < 0.0 && signed_numeric {
      text_format_system(d, numeric_fmt, date1904)
    } else {
      text_format_system(d.abs(), numeric_fmt, date1904)
    }
  }
  if d < 0.0 {
    // Negative values: only elapsed-only sections can render; the automatic
    // minus is kept only for a single elapsed token (probe text-text-0122:
    // TEXT(-0.5,"[h]") = "-12").
    if sections.length() == 1 && !section_has_cond(sections) {
      if body_single_elapsed_token(body) {
        match render_date_time(-d, body, date1904, sections[selected].locale) {
          Ok(s) => return Ok("-" + s)
          Err(e) => return Err(e)
        }
      }
      return Err(XlError::Value)
    }
    if body_is_elapsed_only(body) {
      return render_date_time(-d, body, date1904, sections[selected].locale)
    }
    return Err(XlError::Value)
  }
  render_date_time(d, body, date1904, sections[selected].locale)
}

///|
fn fractional_second_digits(fmt : String) -> Result[Int, XlError] {
  let chars = Array::from_iter(fmt.iter())
  let mut max_digits = 0
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '"' {
      i += 1
      while i < chars.length() && chars[i] != '"' {
        i += 1
      }
      i += 1
    } else if chars[i] == '\\' || chars[i] == '_' {
      i += 2
    } else if chars[i] == '.' {
      let mut j = i + 1
      while j < chars.length() && chars[j] == '0' {
        j += 1
      }
      let digits = j - i - 1
      if digits > 3 {
        return Err(XlError::Value)
      }
      if digits > max_digits {
        max_digits = digits
      }
      i = j
    } else {
      i += 1
    }
  }
  Ok(max_digits)
}

fn render_date_time(
  d : Double,
  fmt : String,
  date1904 : Bool,
  locale : FmtLocale,
) -> Result[String, XlError] {
  let scan = Array::from_iter(fmt.iter())
  let mut has_slash = false
  let mut k = 0
  while k < scan.length() {
    if is_ampm_at(scan, k) > 0 {
      k += is_ampm_at(scan, k)
    } else if scan[k] == '"' {
      k += 1
      while k < scan.length() && scan[k] != '"' {
        k += 1
      }
      k += 1
    } else if scan[k] == '\\' || scan[k] == '_' {
      k += 2
    } else {
      if scan[k] == '/' {
        has_slash = true
      }
      k += 1
    }
  }
  if has_slash {
    k = 0
    while k < scan.length() {
      let c = scan[k]
      if is_ampm_at(scan, k) > 0 {
        k += is_ampm_at(scan, k)
      } else if c == '"' {
        k += 1
        while k < scan.length() && scan[k] != '"' {
          k += 1
        }
        k += 1
      } else if c == '\\' || c == '_' {
        k += 2
      } else {
        if (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') {
          let lower = if c >= 'A' && c <= 'Z' {
            (c.to_int() + 32).unsafe_to_char()
          } else {
            c
          }
          if lower != 'y' && lower != 'm' && lower != 'd' &&
            lower != 'h' && lower != 's' && lower != 'a' &&
            lower != 'g' && lower != 'e' {
            return Err(XlError::Value)
          }
        }
        k += 1
      }
    }
  }
  let chars = Array::from_iter(fmt.iter())
  let n = chars.length()
  let frac_digits = match fractional_second_digits(fmt) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let mut whole = d.trunc()
  let mut ymd = match serial_to_ymd_system(whole, date1904) {
    Err(_) => return Err(XlError::Value)
    Ok(v) => v
  }
  let mut total_millis = ((d - whole) * 86_400_000.0).round().to_int()
  let unit = if frac_digits == 0 {
    1000.0
  } else {
    let mut u = 1.0
    for _ in 0..<(3 - frac_digits) {
      u *= 10.0
    }
    u
  }
  total_millis = ((total_millis.to_double() / unit).round() * unit).to_int()
  if total_millis >= 86_400_000 {
    total_millis -= 86_400_000
    whole += 1.0
    ymd = match serial_to_ymd_system(whole, date1904) {
      Err(_) => return Err(XlError::Value)
      Ok(v) => v
    }
  }
  if total_millis < 0 {
    return Err(XlError::Value)
  }
  let (year, month, day) = ymd
  let total_secs = total_millis / 1000
  let millis = total_millis % 1000
  let hour24 = total_secs / 3600
  let minute = total_secs % 3600 / 60
  let second = total_secs % 60
  let hour12 = if hour24 % 12 == 0 { 12 } else { hour24 % 12 }
  let use_ampm = has_ampm(fmt)
  let lower_ampm = ampm_lower(fmt)
  let hour = if use_ampm { hour12 } else { hour24 }
  let wd = (whole.to_int() % 7 + 7) % 7
  if locale.system == 1 {
    return Ok(year.to_string() + "年" + month.to_string() + "月" + day.to_string() + "日")
  }
  if locale.system == 2 {
    return Ok(
      hour24.to_string() + ":" + pad_num(minute, 2) + ":" + pad_num(second, 2),
    )
  }
  let mut out = ""
  let mut i = 0
  let mut seen_time = false

  while i < n {
    let c = chars[i]
    if c == '"' {
      i += 1
      while i < n && chars[i] != '"' {
        out = out + chars[i].to_string()
        i += 1
      }
      i += 1
    } else if c == '\\' {
      if i + 1 < n {
        out = out + chars[i + 1].to_string()
      }
      i += 2
    } else if c == '_' {
      out = out + " "
      i += 2
    } else if c == '*' {
      let mut j = i + 1
      while j < n && chars[j] == ' ' {
        j += 1
      }
      if j < n {
        out = out + chars[j].to_string()
      }
      i = j + 1
    } else if c == '[' {
      match render_elapsed(chars, i, whole, total_secs, locale.dbnum) {
        Err(e) => return Err(e)
        Ok((text, unit, next)) => {
          out = out + text
          if unit == 'h' || unit == 'H' || unit == 's' || unit == 'S' {
            seen_time = true
          }
          i = next
        }
      }
    } else if is_ampm_at(chars, i) > 0 {
      let tok = is_ampm_at(chars, i)
      out = out + ampm_text(locale.lcid, hour24 >= 12, lower_ampm)
      i += tok
    } else if c == 'g' || c == 'G' || c == 'e' || c == 'E' {
      let mut run = run_length(chars, i, if c == 'g' || c == 'G' { 'g' } else { 'e' })
      if (c == 'g' || c == 'G') && i + run < n &&
        (chars[i + run] == 'e' || chars[i + run] == 'E') {
        run += 1
      }
      if locale.lcid == 0x411 {
        let (era_name, era_year) = japanese_era(year, month, day)
        out = out + (if c == 'g' || c == 'G' {
          era_name + era_year.to_string()
        } else {
          era_year.to_string()
        })
      } else {
        out = out + year.to_string()
      }
      i += run
    } else if c == 'y' || c == 'Y' {
      let run = run_length(chars, i, 'y')
      let year_text = if run >= 3 {
        pad_num(year, 4)
      } else if run == 2 {
        pad_num(year % 100, 2)
      } else {
        (year % 100).to_string()
      }
      out = out + (if locale.dbnum == 0 {
        year_text
      } else {
        map_ascii_digits(
          year_text, dbnum_digits(locale.dbnum, if locale.dbnum == 1 { "○" } else { "〇" }),
        )
      })
      i += run
    } else if c == 'm' || c == 'M' {
      let run = run_length(chars, i, 'm')
      let mut is_minute = seen_time
      if !is_minute {
        // m/mm is a minute when the next format code is s/ss (separators such
        // as ":" "." "/" " " are skipped): "mm:ss", "m:ss".
        let mut j = i + run
        while j < n &&
              (
                chars[j] == ':' ||
                chars[j] == '.' ||
                chars[j] == '/' ||
                chars[j] == ' ' ||
                chars[j] == '-'
              ) {
          j += 1
        }
        if j < n && (chars[j] == 's' || chars[j] == 'S') {
          is_minute = true
        }
      }
      if is_minute {
        out = out + format_dbnum_int(minute, locale.dbnum, if run >= 2 { 2 } else { 1 })
      } else if run >= 6 {
        out = out + month_full_name(locale.lcid, month)
      } else if run == 5 {
        out = out + first_char(month_full_name(locale.lcid, month))
      } else if run >= 4 {
        out = out + month_full_name(locale.lcid, month)
      } else if run == 3 {
        out = out + month_abbr_name(locale.lcid, month)
      } else if locale.dbnum == 1 || locale.dbnum == 2 {
        out = out + chinese_number(month, locale.dbnum == 2)
      } else if locale.dbnum == 3 {
        out = out + map_ascii_digits(
          if run == 2 { pad_num(month, 2) } else { month.to_string() },
          dbnum_digits(3, "０"),
        )
      } else if run == 2 {
        out = out + pad_num(month, 2)
      } else {
        out = out + month.to_string()
      }
      i += run
    } else if c == 'd' || c == 'D' {
      let run = run_length(chars, i, 'd')
      if run >= 4 {
        out = out + day_full_name(locale.lcid, wd)
      } else if run == 3 {
        out = out + day_abbr_name(locale.lcid, wd)
      } else if locale.dbnum == 1 || locale.dbnum == 2 {
        out = out + chinese_number(day, locale.dbnum == 2)
      } else if locale.dbnum == 3 {
        out = out + map_ascii_digits(
          if run == 2 { pad_num(day, 2) } else { day.to_string() },
          dbnum_digits(3, "０"),
        )
      } else if run == 2 {
        out = out + pad_num(day, 2)
      } else {
        out = out + day.to_string()
      }
      i += run
    } else if c == 'h' || c == 'H' {
      let run = run_length(chars, i, 'h')
      out = out + format_dbnum_int(hour, locale.dbnum, if run >= 2 { 2 } else { 1 })
      seen_time = true
      i += run
    } else if c == 's' || c == 'S' {
      let run = run_length(chars, i, 's')
      out = out + format_dbnum_int(second, locale.dbnum, if run >= 2 { 2 } else { 1 })
      seen_time = true
      i += run
    } else if c == '.' && seen_time {
      let mut j = i + 1
      while j < n && chars[j] == '0' {
        j += 1
      }
      let digits = j - i - 1
      if digits == 0 {
        out = out + "."
        i += 1
      } else {
        let frac = pad_num(millis, 3)
        let kept = if digits < 3 { digits } else { 3 }
        let text = frac.substring(start=0, end=kept)
        out = out + "." + (if locale.dbnum == 0 {
          text
        } else {
          map_ascii_digits(text, dbnum_digits(locale.dbnum, "○"))
        })
        for _ in 3..<digits {
          out = out + "0"
        }
        i = j
      }
    } else if c == 'a' || c == 'A' {
      let run = run_length(chars, i, 'a')
      if run >= 4 {
        out = out + day_full_name(if locale.lcid == 0 { 0x804 } else { locale.lcid }, wd)
      } else if run == 3 {
        out = out + (
          if locale.lcid == 0 {
            day_a_zh[wd]
          } else {
            day_abbr_name(locale.lcid, wd)
          }
        )
      } else {
        return Err(XlError::Value)
      }
      i += run
    } else {
      out = out + c.to_string()
      i += 1
    }
  }
  Ok(out)
}

///|
fn lower_text(s : String) -> String {
  let mut out = ""
  for c in s.iter() {
    if c >= 'A' && c <= 'Z' {
      out = out + (c.to_int() + 32).unsafe_to_char().to_string()
    } else {
      out = out + c.to_string()
    }
  }
  out
}
