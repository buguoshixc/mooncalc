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
  match jget(j, name) {
    Some(v) => v
    None => raise CodecError("missing field: " + name)
  }
}

fn jstr(j : Json) -> String raise CodecError {
  match json_string_opt(j) {
    Some(s) => s
    None => raise CodecError("expected a JSON string")
  }
}

fn jnum(j : Json) -> Double raise CodecError {
  match json_number_opt(j) {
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
    Num(d) =>
      if d.is_finite() {
        obj([("type", Json::string("number")), ("value", Json::number(d))])
      } else {
        obj([("type", Json::string("error")), ("value", Json::string("#NUM!"))])
      }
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
    validate_array_shape(rows, cols, false, "range")
    let arr = match json_array_opt(jfield(j, "values")) {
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
      match json_bool_opt(v) {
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
  let m = match json_object_opt(j) {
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

fn host_services(grid : Grid) -> @facade.HostServices {
  match grid.host_services {
    Some(services) => services
    None => {
      let services = @facade.new_host_services()
      grid.host_services = Some(services)
      services
    }
  }
}

fn decode_host_value(j : Json) -> Value raise CodecError {
  match j {
    Null => Value::Blank
    True => Value::Bool(true)
    False => Value::Bool(false)
    String(s) => Value::Text(s)
    Number(d) => Value::Num(d)
    Object(_) =>
      match jget(j, "error") {
        Some(error) =>
          match @value.XlError::parse(jstr(error)) {
            Some(e) => Value::Err(e)
            None => raise CodecError("unknown error in pivot source")
          }
        None => raise CodecError("pivot source objects must be error values")
      }
    _ => raise CodecError("unsupported pivot source value")
  }
}

fn decode_pivot_cache(j : Json) -> @facade.PivotCacheDef raise CodecError {
  let (sheet, anchor) = match @value.parse_qualified_addr(jstr(jfield(j, "anchor"))) {
    Some(x) => x
    None => raise CodecError("invalid pivot cache anchor")
  }
  let rows = match json_number_opt(jfield(j, "rows")) {
    Some(d) if d.is_finite() && d > 0.0 && d <= 1_048_576.0 => d.to_int()
    _ => raise CodecError("pivot rows must be a positive integer")
  }
  let cols = match json_number_opt(jfield(j, "cols")) {
    Some(d) if d.is_finite() && d > 0.0 && d <= 16_384.0 => d.to_int()
    _ => raise CodecError("pivot cols must be a positive integer")
  }
  validate_array_shape(rows, cols, false, "pivot")
  let source_json = match json_array_opt(jfield(j, "source")) {
    Some(a) => a
    None => raise CodecError("pivot source must be an array")
  }
  if source_json.length() < 2 {
    raise CodecError("pivot source needs a header and data row")
  }
  let first_row = match json_array_opt(source_json[0]) {
    Some(values) => values
    None => raise CodecError("pivot source rows must be arrays")
  }
  validate_array_shape(source_json.length(), first_row.length(), false, "pivot source")
  let source : Array[Array[Value]] = []
  let mut width = -1
  for row in source_json {
    let values = match json_array_opt(row) {
      Some(a) => a
      None => raise CodecError("pivot source rows must be arrays")
    }
    if width < 0 {
      width = values.length()
    }
    if width < 1 || values.length() != width {
      raise CodecError("pivot source must be a nonempty rectangle")
    }
    source.push(values.map(decode_host_value))
  }
  let fields_json = match json_array_opt(jfield(j, "fields")) {
    Some(a) => a
    None => raise CodecError("pivot fields must be an array")
  }
  let fields : Array[@facade.PivotFieldDef] = []
  for field in fields_json {
    let name = jstr(jfield(field, "name"))
    let role = jstr(jfield(field, "role"))
    if name == "" || !["row", "column", "page", "source", "data"].contains(role) {
      raise CodecError("invalid pivot field definition")
    }
    fields.push({ name, role, })
  }
  if fields.length() != width {
    raise CodecError("pivot fields must match source width")
  }
  let data_field = jstr(jfield(j, "data_field"))
  let caption = match jget(j, "caption") {
    Some(value) => jstr(value)
    None => data_field
  }
  let aggregation = jstr(jfield(j, "aggregation"))
  if data_field == "" || !["sum", "count", "average", "min", "max"].contains(aggregation) {
    raise CodecError("invalid pivot data field or aggregation")
  }
  { sheet, anchor, rows, cols, source, fields, data_field, caption, aggregation, }
}

fn decode_grid(j : Json) -> Grid raise CodecError {
  let m = match json_object_opt(j) {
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
      g.date1904 = match json_bool_opt(cj) {
        Some(b) => b
        None => raise CodecError("date1904 must be a bool")
      }
      continue
    }
    if addr == "sheetOrder" {
      let arr = match json_array_opt(cj) {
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
    if addr == "webResponses" {
      let responses = match json_object_opt(cj) {
        Some(m) => m
        None => raise CodecError("webResponses must be an object")
      }
      let services = host_services(g)
      for url, response in responses {
        services.web_responses[url] = jstr(response)
      }
      continue
    }
    if addr == "pivotCaches" {
      let caches = match json_array_opt(cj) {
        Some(a) => a
        None => raise CodecError("pivotCaches must be an array")
      }
      let services = host_services(g)
      for cache in caches {
        services.pivot_caches.push(decode_pivot_cache(cache))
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
        if jget(cj, "formula") is Some(fj) {
          Cell::Formula(jstr(fj))
        } else if jget(cj, "error") is Some(ej) {
          match @value.XlError::parse(jstr(ej)) {
            Some(e) => Cell::Literal(Value::Err(e))
            None => raise CodecError("unknown error in grid cell " + addr)
          }
        } else {
          raise CodecError("grid cell object needs formula or error: " + addr)
        }
      _ =>
        match json_number_opt(cj) {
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
