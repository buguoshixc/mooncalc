// Grid/value <-> JSON codec shared by the CLI and the wasm playground.
// Cell encoding follows corpus/schema.md (mooncalc-corpus/1).

/// JSON 编解码失败（字段缺失、类型不符、非法地址等）。
pub suberror CodecError {
  /// 携带人类可读的错误原因。
  CodecError(String)
}

/// 去掉开头的 UTF-8 BOM（U+FEFF）。Excel/VBA（ADODB.Stream）导出的 JSON 带 BOM，
/// 而 `@json.parse` 只接受裸文本。
pub fn strip_utf8_bom(s : String) -> String {
  if s.length() > 0 && s.substring(start=0, end=1) == "\u{FEFF}" {
    s.substring(start=1, end=s.length())
  } else {
    s
  }
}

fn obj(pairs : Array[(String, Json)]) -> Json {
  let m : Map[String, Json] = Map::new()
  for p in pairs {
    m[p.0] = p.1
  }
  Json::object(m)
}

fn jfield(j : Json, name : String) -> Json raise CodecError {
  match j.value(name) {
    Some(v) => v
    None => raise CodecError("missing field: " + name)
  }
}

fn jstr(j : Json) -> String raise CodecError {
  match j.as_string() {
    Some(s) => s
    None => raise CodecError("expected a JSON string")
  }
}

fn jnum(j : Json) -> Double raise CodecError {
  match j.as_number() {
    Some(d) => d
    None => raise CodecError("expected a JSON number")
  }
}

/// 值 → JSON（`{type, value}`，区域另带 `rows`/`cols`/`values`），见 corpus/schema.md。
// Display-only sanitization: lone UTF-16 surrogates (e.g. REPLACE splitting an
// emoji pair) cannot be UTF-8 encoded and would panic report writing. Raw
// value comparison in bench is unaffected.
fn normalize_surrogates(s : String) -> String {
  let mut out = ""
  for c in s.iter() {
    let cp = c.to_int()
    if cp >= 0xD800 && cp <= 0xDFFF {
      out = out + "\u{FFFD}"
    } else {
      out = out + c.to_string()
    }
  }
  out
}

fn json_safe_text(s : String) -> String {
  normalize_surrogates(s)
}

pub fn value_to_json(v : Value) -> Json {
  match v {
    Num(d) => obj([("type", Json::string("number")), ("value", Json::number(d))])
    Text(s) => obj([("type", Json::string("text")), ("value", Json::string(json_safe_text(s)))])
    Bool(b) => obj([("type", Json::string("bool")), ("value", Json::boolean(b))])
    Err(e) =>
      obj([
        ("type", Json::string("error")),
        ("value", Json::string(e.to_string())),
      ])
    Blank => obj([("type", Json::string("blank")), ("value", Json::null())])
    Omitted =>
      obj([
        ("type", Json::string("error")),
        ("value", Json::string("#VALUE!")),
      ])
    Callable(_) =>
      obj([
        ("type", Json::string("error")),
        ("value", Json::string("#CALC!")),
      ])
    Range(r) =>
      obj([
        ("type", Json::string("range")),
        ("rows", Json::number(r.rows.to_double())),
        ("cols", Json::number(r.cols.to_double())),
        ("values", Json::array(r.cells.map(value_to_json))),
      ])
  }
}

fn decode_value(j : Json) -> Value raise CodecError {
  let t = jstr(jfield(j, "type"))
  if t == "range" {
    let rows = jnum(jfield(j, "rows")).to_int()
    let cols = jnum(jfield(j, "cols")).to_int()
    if rows <= 0 || cols <= 0 {
      raise CodecError("range rows/cols must be positive")
    }
    let arr = match jfield(j, "values").as_array() {
      Some(a) => a
      None => raise CodecError("range.values must be an array")
    }
    if arr.length() != rows * cols {
      raise CodecError("range.values length does not match rows*cols")
    }
    let cells : Array[Value] = []
    for item in arr {
      let v = decode_value(item)
      match v {
        Range(_) => raise CodecError("nested ranges are not supported")
        _ => cells.push(v)
      }
    }
    return Value::Range(@value.RangeValue::array(rows, cols, cells))
  }
  let v = jfield(j, "value")
  match t {
    "number" => Value::Num(jnum(v))
    "text" => Value::Text(jstr(v))
    "bool" =>
      match v.as_bool() {
        Some(b) => Value::Bool(b)
        None => raise CodecError("expected.value must be a bool")
      }
    "error" =>
      match @value.XlError::parse(jstr(v)) {
        Some(e) => Value::Err(e)
        None => raise CodecError("unknown error name in expected.value")
      }
    "blank" => Value::Blank
    _ => raise CodecError("unknown value type: " + t)
  }
}
/// JSON → 值（`value_to_json` 的逆操作）；不支持区域编码（语料期望值均为标量）。
pub fn value_from_json(j : Json) -> Result[Value, String] {
  try Ok(decode_value(j)) catch {
    CodecError(m) => Err(m)
  }
}

/// 名称表解码：`{"Rate":"Data!$A$1"}` → ASCII 大写名称 → 引用文本。
fn decode_names(j : Json) -> Map[String, String] raise CodecError {
  let m = match j.as_object() {
    Some(m) => m
    None => raise CodecError("names must be a JSON object")
  }
  let out : Map[String, String] = Map::new()
  for name, nj in m {
    let (scope, raw_name) = @value.split_key(name)
    let key_name = @value.ascii_upper(raw_name)
    if (scope != "" && !@value.valid_sheet_ref(scope)) || !@value.valid_name_token(key_name) {
      raise CodecError("invalid defined name: " + name)
    }
    let key = if scope == "" { key_name } else { scope + "!" + key_name }
    out[key] = jstr(nj)
  }
  out
}

fn decode_grid(j : Json) -> Grid raise CodecError {
  let m = match j.as_object() {
    Some(m) => m
    None => raise CodecError("grid must be a JSON object")
  }
  let g = @facade.new_grid()
  for addr, cj in m {
    if addr == "referenceStyle" {
      g.reference_style = jstr(cj)
      if g.reference_style != "a1" && g.reference_style != "r1c1" {
        raise CodecError("referenceStyle must be a1 or r1c1")
      }
      continue
    }
    if addr == "date1904" {
      g.date1904 = match cj.as_bool() {
        Some(b) => b
        None => raise CodecError("date1904 must be a bool")
      }
      continue
    }
    if addr == "sheetOrder" {
      let arr = match cj.as_array() {
        Some(a) => a
        None => raise CodecError("sheetOrder must be an array")
      }
      let seen : Map[String, Bool] = Map::new()
      for item in arr {
        let sheet = @value.ascii_upper(jstr(item))
        if !@value.valid_sheet_ref(sheet) || seen.contains(sheet) {
          raise CodecError("invalid or duplicate sheetOrder entry")
        }
        seen[sheet] = true
        g.sheet_order.push(sheet)
      }
      continue
    }
    // 保留键 `names`（不是合法地址）：工作簿级或工作表级定义名称表。
    if addr == "names" {
      for name, ref in decode_names(cj) {
        g.names[name] = ref
      }
      continue
    }
    let (sheet, a) = match @value.parse_qualified_addr(addr) {
      Some(x) => x
      None => raise CodecError("invalid cell address: " + addr)
    }
    let cell = match cj {
      Null => Cell::Literal(Value::Blank)
      True => Cell::Literal(Value::Bool(true))
      False => Cell::Literal(Value::Bool(false))
      String(s) => Cell::Literal(Value::Text(s))
      Object(_) =>
        if cj.value("formula") is Some(fj) {
          Cell::Formula(jstr(fj))
        } else if cj.value("error") is Some(ej) {
          match @value.XlError::parse(jstr(ej)) {
            Some(e) => Cell::Literal(Value::Err(e))
            None => raise CodecError("unknown error in grid cell " + addr)
          }
        } else {
          raise CodecError("grid cell object needs formula or error: " + addr)
        }
      _ =>
        match cj.as_number() {
          Some(d) => Cell::Literal(Value::Num(d))
          None => raise CodecError("unsupported grid cell encoding: " + addr)
        }
    }
    g.cells[@value.sheet_key(sheet, a)] = cell
  }
  g
}

/// JSON 对象 → 网格。键为 A1 地址；值为字面量（数字/字符串/布尔/null=空白）
/// 或 `{formula:"=..."}` / `{error:"#DIV/0!"}`。地址会归一化为大写键。
pub fn grid_from_json(j : Json) -> Result[Grid, String] {
  try Ok(decode_grid(j)) catch {
    CodecError(m) => Err(m)
  }
}