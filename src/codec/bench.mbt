// Pure bench engine: run records, classify diffs, aggregate.
// Excel is the only authoritative judge; manual sources are provisional.

/// 单条用例的对照结果。
pub(all) struct CaseResult {
  /// 用例标识。
  id : String
  /// 被求值的公式。
  formula : String
  /// 来源。
  source : String
  /// 标签。
  tags : Array[String]
  /// 是否通过（含 clock-tolerance / excel-precision /
  /// bessel-legacy-approximation 三个披露桶）。
  passed : Bool
  /// 归因桶：match / clock-tolerance / excel-precision /
  /// bessel-legacy-approximation / numeric-tolerance /
  /// value-mismatch / type-mismatch / parse-error。
  bucket : String
  /// 期望值 JSON。
  expected : Json
  /// 实际值 JSON。
  actual : Json
  /// 差异说明（通过且精确命中时为空）。
  detail : String
} derive(Show, Debug)

/// 语料对照聚合报告。
pub(all) struct BenchReport {
  /// 参与对照的用例数。
  total : Int
  /// 通过数。
  passed : Int
  /// 数值相对差容差（低于它但高于 1e-14 仍计失败，单列 numeric-tolerance）。
  tol : Double
  /// clock 用例的绝对天数容差。
  clock_tol : Double
  /// 逐条结果。
  results : Array[CaseResult]
  /// 按来源聚合（总数, 通过数）。
  by_source : Map[String, (Int, Int)]
  /// 按标签聚合（总数, 通过数）。
  by_tag : Map[String, (Int, Int)]
  /// 各归因桶计数。
  buckets : Map[String, Int]
}

fn bump(m : Map[String, (Int, Int)], key : String, passed : Bool) -> Unit {
  let (t, p) = match m.get(key) {
    Some(v) => v
    None => (0, 0)
  }
  m[key] = (t + 1, if passed { p + 1 } else { p })
}

// Corpus numbers are serialized by Excel/VBA with at most 15 significant
// decimal digits, so a relative difference below ~1e-14 is a representation
// artefact (15-digit round-trip), not a behavioural difference.
let excel_precision_tol : Double = 1.0e-14
let financial_solver_tol : Double = 1.0e-8
let complex_precision_tol : Double = 1.0e-12
// Excel's BESSEL* answer keys come from its own low-order approximations, which
// deviate from correctly rounded values by up to 4.7e-7 relative (ADR 0026).
let bessel_legacy_tol : Double = 1.0e-6

fn expr_has_call(expr : @syntax.Expr, name : String) -> Bool {
  match expr {
    @syntax.Expr::Call(actual, args) => {
      if actual == name {
        return true
      }
      for arg in args {
        if expr_has_call(arg, name) {
          return true
        }
      }
      false
    }
    @syntax.Expr::Lit(_) | @syntax.Expr::Ref(_) | @syntax.Expr::Range(_, _) |
    @syntax.Expr::WholeCols(_) | @syntax.Expr::WholeRows(_) | @syntax.Expr::Name(_) => false
    @syntax.Expr::Sheet(_, inner) | @syntax.Expr::Spill(inner) |
    @syntax.Expr::Implicit(inner) => expr_has_call(inner, name)
    @syntax.Expr::Sheet3D(_, _, inner) => expr_has_call(inner, name)
    @syntax.Expr::Unary(_, inner) => expr_has_call(inner, name)
    @syntax.Expr::Binary(_, left, right) => expr_has_call(left, name) || expr_has_call(right, name)
    @syntax.Expr::Invoke(inner, args) => {
      if expr_has_call(inner, name) {
        return true
      }
      for arg in args {
        if expr_has_call(arg, name) {
          return true
        }
      }
      false
    }
    @syntax.Expr::ArrayLit(rows) => {
      for row in rows {
        for cell in row {
          if expr_has_call(cell, name) {
            return true
          }
        }
      }
      false
    }
    @syntax.Expr::Intersect(left, right) | @syntax.Expr::Union(left, right) =>
      expr_has_call(left, name) || expr_has_call(right, name)
  }
}

fn formula_has_function(formula : String, name : String) -> Bool {
  try {
    expr_has_call(@syntax.parse(formula), name)
  } catch {
    _ => false
  }
}

fn formula_has_control(formula : String) -> Bool {
  formula_has_function(formula, "IF") || formula_has_function(formula, "IFS") ||
  formula_has_function(formula, "IFERROR") || formula_has_function(formula, "IFNA") ||
  formula_has_function(formula, "SWITCH") || formula_has_function(formula, "CHOOSE") ||
  formula_has_function(formula, "LET")
}

fn financial_solver_case(tags : Array[String], formula : String) -> Bool {
  let expr = try {
    @syntax.parse(formula)
  } catch {
    _ => return false
  }
  match expr {
    @syntax.Expr::Call(name, _) => {
      let upper = @value.ascii_upper(name).to_string()
      if !(upper == "RATE" || upper == "IRR" || upper == "XIRR" ||
        upper == "YIELD" || upper == "ODDFYIELD" || upper == "CUMIPMT" || upper == "CUMPRINC") {
        return false
      }
      for tag in tags {
        if @value.ascii_upper(tag).to_string() == upper {
          return true
        }
      }
      false
    }
    _ => false
  }
}

fn complex_precision_case(formula : String) -> Bool {
  let expr = try {
    @syntax.parse(formula)
  } catch {
    _ => return false
  }
  match expr {
    @syntax.Expr::Call(name, _) => [
      "IMABS", "IMAGINARY", "IMARGUMENT", "IMCONJUGATE", "IMCOS", "IMCOSH", "IMCOT",
      "IMCSC", "IMCSCH", "IMDIV", "IMEXP", "IMLN", "IMLOG10", "IMLOG2", "IMPOWER",
      "IMPRODUCT", "IMREAL", "IMSEC", "IMSECH", "IMSIN", "IMSINH", "IMSQRT", "IMSUB",
      "IMSUM", "IMTAN",
    ].contains(name)
    _ => false
  }
}

fn bessel_legacy_case(formula : String) -> Bool {
  let expr = try {
    @syntax.parse(formula)
  } catch {
    _ => return false
  }
  match expr {
    @syntax.Expr::Call(name, _) =>
      ["BESSELI", "BESSELJ", "BESSELK", "BESSELY"].contains(name)
    _ => false
  }
}

fn rel_diff(a : Double, b : Double) -> Double {
  let aa = a.abs()
  let ab = b.abs()
  let scale = if aa > ab { aa } else { ab }
  if scale == 0.0 { 0.0 } else { (a - b).abs() / scale }
}

fn parse_double_opt(s : String) -> Double? {
  let d = @string.parse_double(s[:]) catch { _ => return None }
  Some(d)
}

fn parse_complex_text(s : String) -> (Double, Double)? {
  let chars = Array::from_iter(s.trim().iter())
  if chars.length() == 0 {
    return None
  }
  let mut end = chars.length()
  let last = chars[end - 1]
  let suffix = last == 'i' || last == 'j'
  if suffix {
    end -= 1
  }
  if end == 0 && !suffix {
    return None
  }
  let mut split = -1
  for i in 1..<end {
    if (chars[i] == '+' || chars[i] == '-') && chars[i - 1] != 'e' && chars[i - 1] != 'E' {
      split = i
    }
  }
  if split >= 0 {
    let re_text = String::from_array(chars[:split])
    let im_text = String::from_array(chars[split:end])
    let re = match parse_double_opt(re_text) {
      Some(d) => d
      None => return None
    }
    let im = if im_text == "+" {
      1.0
    } else if im_text == "-" {
      -1.0
    } else {
      match parse_double_opt(im_text) {
        Some(d) => d
        None => return None
      }
    }
    Some((re, im))
  } else {
    let text = String::from_array(chars[:end])
    match parse_double_opt(text) {
      Some(d) => if suffix { Some((0.0, d)) } else { Some((d, 0.0)) }
      None => {
        if suffix && text == "+" {
          Some((0.0, 1.0))
        } else if suffix && text == "-" {
          Some((0.0, -1.0))
        } else if suffix && text == "" {
          Some((0.0, 1.0))
        } else {
          None
        }
      }
    }
  }
}

fn complex_text_close(a : String, b : String) -> Bool {
  match (parse_complex_text(a), parse_complex_text(b)) {
    (Some((ar, ai)), Some((br, bi))) =>
      (ar - br).abs() <= complex_precision_tol && (ai - bi).abs() <= complex_precision_tol
    _ => false
  }
}

fn optional_double_json(v : Double?) -> Json {
  match v {
    Some(d) => Json::number(d)
    None => Json::null()
  }
}

fn property_to_json(p : CaseProperty) -> Json {
  obj([
    ("kind", Json::string(p.kind)),
    ("min", Json::number(p.min)),
    ("max", Json::number(p.max)),
    ("max_inclusive", Json::boolean(p.max_inclusive)),
    ("integer", Json::boolean(p.integer)),
    ("mean_min", optional_double_json(p.mean_min)),
    ("mean_max", optional_double_json(p.mean_max)),
    ("min_unique", Json::number(p.min_unique.to_double())),
  ])
}

fn clock_cell_dependent(key : String, grid : @facade.Grid, seen : Map[String, Bool]) -> Bool {
  if seen.contains(key) {
    return false
  }
  seen[key] = true
  match grid.cells.get(key) {
    Some(@facade.Cell::Formula(formula)) => {
      let (sheet, _) = @value.split_key(key)
      clock_formula_dependent(formula, grid, sheet, seen)
    }
    _ => false
  }
}

fn clock_name_reference(name : String, sheet : String, grid : @facade.Grid) -> (String, String)? {
  let local_key = if sheet == "" { name } else { sheet + "!" + name }
  match grid.names.get(local_key) {
    Some(reference) => Some((reference, sheet))
    None =>
      match grid.names.get(name) {
        Some(reference) => Some((reference, ""))
        None => {
          let suffix = "!" + name
          let mut found_key = ""
          let mut found_reference = ""
          let mut count = 0
          for key, reference in grid.names {
            if key.has_suffix(suffix) {
              found_key = key
              found_reference = reference
              count += 1
            }
          }
          if count != 1 {
            None
          } else {
            let (defining_sheet, _) = @value.split_key(found_key)
            Some((found_reference, defining_sheet))
          }
        }
      }
  }
}

fn strip_unary_pos(expr : @syntax.Expr) -> @syntax.Expr {
  match expr {
    @syntax.Expr::Unary(@syntax.UnOp::Pos, inner) => strip_unary_pos(inner)
    _ => expr
  }
}

fn logic_short_circuits(name : String, args : Array[@syntax.Expr]) -> Bool {
  for arg in args {
    match arg {
      @syntax.Expr::Lit(@value.Value::Bool(value)) =>
        if (name == "OR" && value) || (name == "AND" && !value) {
          return true
        }
      _ => ()
    }
  }
  false
}

fn clock_expr_dependent(
  expr : @syntax.Expr,
  grid : @facade.Grid,
  sheet : String,
  seen : Map[String, Bool]
) -> Bool {
  match expr {
    @syntax.Expr::Call(name, args) => {
      if name == "NOW" || name == "TODAY" {
        return true
      }
      if logic_short_circuits(name, args) {
        return false
      }
      if value_projection_call(name) || name == "LET" {
        return false
      }
      if name == "POWER" && args.length() >= 1 && constant_number(args[0]) == Some(1.0) {
        return false
      }
      if name == "IF" || name == "IFS" || name == "CHOOSE" || name == "SWITCH" {
        if args.length() == 0 {
          return false
        }
        if name == "IFS" {
          let mut index = 0
          while index < args.length() {
            if clock_expr_dependent(args[index], grid, sheet, seen) {
              return true
            }
            index += 2
          }
          return false
        }
        return clock_expr_dependent(args[0], grid, sheet, seen)
      }
      let limit = if name == "IFNA" || name == "IFERROR" { 1 } else { args.length() }
      for index in 0..<limit {
        if clock_expr_dependent(args[index], grid, sheet, seen) {
          return true
        }
      }
      false
    }
    @syntax.Expr::Ref(addr) => clock_cell_dependent(@value.sheet_key(sheet, addr), grid, seen)
    @syntax.Expr::Sheet(name, inner) => clock_expr_dependent(inner, grid, name, seen)
    @syntax.Expr::Name(name) => {
      match clock_name_reference(name, sheet, grid) {
        Some((reference, defining_sheet)) => clock_formula_dependent(reference, grid, defining_sheet, seen)
        None => false
      }
    }
    @syntax.Expr::Lit(_) | @syntax.Expr::Range(_, _) | @syntax.Expr::WholeCols(_) |
    @syntax.Expr::WholeRows(_) | @syntax.Expr::Sheet3D(_, _, _) => false
    @syntax.Expr::Unary(_, inner) | @syntax.Expr::Implicit(inner) |
    @syntax.Expr::Spill(inner) => clock_expr_dependent(inner, grid, sheet, seen)
    @syntax.Expr::Binary(op, left, right) => {
      if op == @syntax.BinOp::Sub {
        let normalized_right = strip_unary_pos(right)
        if strip_unary_pos(left) == normalized_right {
          return false
        }
        match strip_unary_pos(left) {
          @syntax.Expr::Binary(@syntax.BinOp::Add, a, b) => {
            if strip_unary_pos(b) == normalized_right {
              return clock_expr_dependent(a, grid, sheet, seen)
            }
            if strip_unary_pos(a) == normalized_right {
              return clock_expr_dependent(b, grid, sheet, seen)
            }
          }
          _ => ()
        }
      }
      if op == @syntax.BinOp::Mul {
        if constant_number(left) == Some(0.0) || constant_number(right) == Some(0.0) {
          return false
        }
        if clock_expr_dependent(left, grid, sheet, seen) && constant_number(right) is None {
          return false
        }
        if clock_expr_dependent(right, grid, sheet, seen) && constant_number(left) is None {
          return false
        }
      }
      if op == @syntax.BinOp::Pow {
        if constant_number(left) == Some(1.0) || constant_number(right) == Some(0.0) {
          return false
        }
        if clock_expr_dependent(left, grid, sheet, seen) && constant_number(right) is None {
          return false
        }
      }
      clock_expr_dependent(left, grid, sheet, seen) || clock_expr_dependent(right, grid, sheet, seen)
    }
    @syntax.Expr::Invoke(inner, args) => {
      if clock_expr_dependent(inner, grid, sheet, seen) {
        return true
      }
      for arg in args {
        if clock_expr_dependent(arg, grid, sheet, seen) {
          return true
        }
      }
      false
    }
    @syntax.Expr::ArrayLit(rows) => {
      for row in rows {
        for cell in row {
          if clock_expr_dependent(cell, grid, sheet, seen) {
            return true
          }
        }
      }
      false
    }
    @syntax.Expr::Intersect(left, right) | @syntax.Expr::Union(left, right) =>
      clock_expr_dependent(left, grid, sheet, seen) || clock_expr_dependent(right, grid, sheet, seen)
  }
}

fn clock_formula_dependent(
  formula : String,
  grid : @facade.Grid,
  sheet : String,
  seen : Map[String, Bool]
) -> Bool {
  try {
    let expr = @syntax.parse_with_mode(formula, grid.reference_style, 0, 0)
    clock_expr_dependent(expr, grid, sheet, seen)
  } catch {
    _ => false
  }
}

fn clock_dependent(rec : CaseRecord) -> Bool {
  let scalar = match rec.expected {
    @value.Value::Range(_) => false
    _ => true
  }
  rec.now is Some(_) && rec.array is None && rec.property is None && scalar &&
  clock_formula_dependent(rec.formula, rec.grid, "", Map::new())
}

fn compare_case(rec : CaseRecord, tol : Double, clock_tol : Double) -> CaseResult {
  let is_clock = rec.tags.contains("clock") && clock_dependent(rec)
  let expected_json = match rec.property {
    Some(p) => property_to_json(p)
    None => value_to_json(rec.expected)
  }
  let base : CaseResult = {
    id: rec.id,
    formula: rec.formula,
    source: rec.source,
    tags: rec.tags,
    passed: false,
    bucket: "",
    expected: expected_json,
    actual: Json::null(),
    detail: "",
  }
  if rec.setup_arrays.length() > 0 {
    let actual = try actual_with_setup_arrays(rec) catch {
      CodecError(msg) =>
        return {
          ..base,
          passed: false,
          bucket: "parse-error",
          actual: Json::null(),
          detail: msg,
        }
    }
    return compare_actual(rec, actual, tol, clock_tol, is_clock, base)
  }
  let evaluated = match rec.iter {
    Some(it) =>
      @facade.eval_formula_iterative(rec.formula, rec.grid, { now: rec.now }, it)
    None =>
      match rec.anchor {
        Some(a) => {
          // 复刻 Excel 探针：公式写在宿主格（可能因此与引用区域成环）。
          let _ = try {
            let (_, text) = @value.split_key(a)
            let host = match @value.parse_addr(text) {
              Some(addr) => (addr.row, addr.col)
              None => (0, 0)
            }
            @syntax.parse_with_mode(rec.formula, rec.grid.reference_style, host.0, host.1)
          } catch {
            @syntax.ParseError(msg) =>
              return {
                ..base,
                passed: false,
                bucket: "parse-error",
                actual: Json::null(),
                detail: msg,
              }
          }
          rec.grid.cells[a] = @facade.Cell::Formula(rec.formula)
          Ok(@facade.eval_at_key(a, rec.grid, { now: rec.now }))
        }
        None => @facade.eval_formula(rec.formula, rec.grid, { now: rec.now })
      }
  }
  let out = match evaluated {
    Ok(o) => o
    Err(@syntax.ParseError(msg)) =>
      return {
        ..base,
        passed: false,
        bucket: "parse-error",
        actual: Json::null(),
        detail: msg,
      }
  }
  if rec.array is Some(spec) {
    let actual = try actual_for_array(rec, spec) catch {
      CodecError(msg) =>
        return {
          ..base,
          passed: false,
          bucket: "parse-error",
          actual: Json::null(),
          detail: msg,
        }
    }
    return compare_actual(rec, actual, tol, clock_tol, is_clock, base)
  }
  let actual = match out.value {
    Range(r) => if r.cells.length() == 1 { r.cells[0] } else { out.value }
    v => v
  }
  compare_actual(rec, actual, tol, clock_tol, is_clock, base)
}

fn compare_scalar(
  expected : Value,
  actual : Value,
  tol : Double,
  clock_tol : Double,
  is_clock : Bool,
  financial_solver : Bool,
  complex_precision : Bool,
  bessel_legacy : Bool
) -> (Bool, String, String) {
  match (expected, actual) {
    (Num(a), Num(b)) =>
      if a == b {
        (true, "match", "")
      } else if is_clock && (a - b).abs() <= clock_tol {
        (true, "clock-tolerance", "within clock tolerance")
      } else if rel_diff(a, b) <= excel_precision_tol {
        (
          true,
          "excel-precision",
          "within 15-significant-digit Excel representation",
        )
      } else if bessel_legacy && rel_diff(a, b) <= bessel_legacy_tol {
        (
          true,
          "bessel-legacy-approximation",
          "within Excel legacy Bessel approximation, relative diff " +
          rel_diff(a, b).to_string(),
        )
      } else if financial_solver && (a - b).abs() <= financial_solver_tol {
        (
          true,
          "financial-solver-tolerance",
          "within Excel iterative financial solver accuracy",
        )
      } else if rel_diff(a, b) < tol {
        (false, "numeric-tolerance", "relative diff " + rel_diff(a, b).to_string())
      } else {
        (false, "value-mismatch", "")
      }
    (Text(a), Text(b)) =>
      if a == b {
        (true, "match", "")
      } else if normalize_surrogates(a) == normalize_surrogates(b) {
        (
          true,
          "surrogate-representation",
          "lone surrogate serialized as U+FFFD by the VBA answer key",
        )
      } else if complex_precision && complex_text_close(a, b) {
        (
          true,
          "complex-precision",
          "within absolute complex-component tolerance 1e-12",
        )
      } else {
        (false, "value-mismatch", "")
      }
    (Bool(a), Bool(b)) =>
      if a == b { (true, "match", "") } else { (false, "value-mismatch", "") }
    (Err(a), Err(b)) =>
      if a == b { (true, "match", "") } else { (false, "value-mismatch", "") }
    (Blank, Blank) => (true, "match", "")
    _ =>
      (
        false,
        "type-mismatch",
        "expected " + expected.type_name() + ", got " + actual.type_name(),
      )
  }
}

fn compare_property(rec : CaseRecord, p : CaseProperty, actual : Value, base : CaseResult) -> CaseResult {
  let cells = match actual {
    Range(r) => r.cells
    v => [v]
  }
  let mut failure = ""
  if rec.array is Some(spec) {
    match actual {
      Range(r) =>
        if r.rows != spec.rows || r.cols != spec.cols {
          failure = "random shape expected " + spec.rows.to_string() + "x" +
            spec.cols.to_string() + ", got " + r.rows.to_string() + "x" + r.cols.to_string()
        }
      _ => failure = "random property expected a range"
    }
  }
  let nums : Array[Double] = []
  let mut sum = 0.0
  for v in cells {
    match v {
      Num(d) => {
        if !d.is_finite() {
          failure = "random value is not finite"
        } else if d < p.min || d > p.max || (!p.max_inclusive && d == p.max) {
          failure = "random value outside [" + p.min.to_string() + ", " +
            p.max.to_string() + (if p.max_inclusive { "]" } else { ")" })
        } else if p.integer && d != d.trunc() {
          failure = "random value is not an integer"
        }
        nums.push(d)
        sum += d
      }
      _ => failure = "random property expected numeric cells"
    }
  }
  if failure == "" && p.min_unique > 0 {
    let sorted = nums.copy()
    sorted.sort()
    let mut unique = 0
    let mut previous : Double? = None
    for d in sorted {
      if previous is None || previous != Some(d) {
        unique += 1
      }
      previous = Some(d)
    }
    if unique < p.min_unique {
      failure = "random unique count " + unique.to_string() + " < " + p.min_unique.to_string()
    }
  }
  if failure == "" && (p.mean_min is Some(lo) || p.mean_max is Some(hi)) {
    let mean = if cells.length() == 0 { 0.0 } else { sum / cells.length().to_double() }
    if p.mean_min is Some(lo) && mean < lo {
      failure = "random mean " + mean.to_string() + " below " + lo.to_string()
    }
    if p.mean_max is Some(hi) && mean > hi {
      failure = "random mean " + mean.to_string() + " above " + hi.to_string()
    }
  }
  {
    ..base,
    passed: failure == "",
    bucket: if failure == "" { "random-property" } else { "random-property-mismatch" },
    actual: value_to_json(actual),
    detail: failure,
  }
}

fn constant_number(expr : @syntax.Expr) -> Double? {
  match expr {
    @syntax.Expr::Lit(@value.Value::Num(number)) => Some(number)
    @syntax.Expr::Unary(op, inner) => {
      let number = constant_number(inner)
      match (op, number) {
        (@syntax.UnOp::Neg, Some(value)) => Some(-value)
        (@syntax.UnOp::Pos, Some(value)) => Some(value)
        (@syntax.UnOp::Percent, Some(value)) => Some(value / 100.0)
        _ => None
      }
    }
    @syntax.Expr::Binary(op, left, right) => {
      let a = constant_number(left)
      let b = constant_number(right)
      match (op, a, b) {
        (@syntax.BinOp::Add, Some(x), Some(y)) => Some(x + y)
        (@syntax.BinOp::Sub, Some(x), Some(y)) => Some(x - y)
        (@syntax.BinOp::Mul, Some(x), Some(y)) => Some(x * y)
        (@syntax.BinOp::Div, Some(x), Some(y)) => if y == 0.0 { None } else { Some(x / y) }
        (@syntax.BinOp::Pow, Some(x), Some(y)) => Some(x.pow(y))
        _ => None
      }
    }
    _ => None
  }
}

fn value_projection_call(name : String) -> Bool {
  name == "TYPE" || name == "ERROR.TYPE" || name == "ISBLANK" || name == "ISNUMBER" ||
  name == "ISTEXT" || name == "ISNONTEXT" || name == "ISLOGICAL" || name == "ISERROR" ||
  name == "ISERR" || name == "ISNA" || name == "ISREF" || name == "ISFORMULA" || name == "ISARRAY" ||
  name == "COUNT" || name == "COUNTA" || name == "COUNTBLANK" || name == "ROWS" || name == "COLUMNS" ||
  name == "T" || name == "ISOMITTED"
}

fn random_expr_dependent(expr : @syntax.Expr) -> Bool {
  match expr {
    @syntax.Expr::Call(name, args) => {
      if value_projection_call(name) {
        return false
      }
      if logic_short_circuits(name, args) {
        return false
      }
      if name == "POWER" && args.length() >= 1 && constant_number(args[0]) == Some(1.0) {
        return false
      }
      if name == "RAND" || name == "RANDBETWEEN" || name == "RANDARRAY" {
        return true
      }
      for arg in args {
        if random_expr_dependent(arg) {
          return true
        }
      }
      false
    }
    @syntax.Expr::Lit(_) | @syntax.Expr::Ref(_) | @syntax.Expr::Range(_, _) |
    @syntax.Expr::WholeCols(_) | @syntax.Expr::WholeRows(_) | @syntax.Expr::Name(_) => false
    @syntax.Expr::Sheet(_, inner) | @syntax.Expr::Spill(inner) |
    @syntax.Expr::Implicit(inner) => random_expr_dependent(inner)
    @syntax.Expr::Sheet3D(_, _, inner) => random_expr_dependent(inner)
    @syntax.Expr::Unary(_, inner) => random_expr_dependent(inner)
    @syntax.Expr::Binary(op, left, right) => {
      if op == @syntax.BinOp::Mul {
        if constant_number(left) == Some(0.0) || constant_number(right) == Some(0.0) {
          return false
        }
        if random_expr_dependent(left) && constant_number(right) is None {
          return false
        }
        if random_expr_dependent(right) && constant_number(left) is None {
          return false
        }
      }
      if op == @syntax.BinOp::Pow {
        if constant_number(left) == Some(1.0) || constant_number(right) == Some(0.0) {
          return false
        }
        if random_expr_dependent(left) && constant_number(right) is None {
          return false
        }
      }
      random_expr_dependent(left) || random_expr_dependent(right)
    }
    @syntax.Expr::Invoke(inner, args) => {
      if random_expr_dependent(inner) {
        return true
      }
      for arg in args {
        if random_expr_dependent(arg) {
          return true
        }
      }
      false
    }
    @syntax.Expr::ArrayLit(rows) => {
      for row in rows {
        for cell in row {
          if random_expr_dependent(cell) {
            return true
          }
        }
      }
      false
    }
    @syntax.Expr::Intersect(left, right) | @syntax.Expr::Union(left, right) =>
      random_expr_dependent(left) || random_expr_dependent(right)
  }
}

fn random_property_formula(formula : String) -> Bool {
  if formula_has_control(formula) {
    return false
  }
  try {
    random_expr_dependent(@syntax.parse(formula))
  } catch {
    _ => false
  }
}

fn random_name_shadowed(rec : CaseRecord) -> Bool {
  for name, _ in rec.names {
    let upper = @value.ascii_upper(name).to_string()
    if (upper == "RAND" || upper == "RANDBETWEEN" || upper == "RANDARRAY") &&
        formula_has_function(rec.formula, upper) {
      return true
    }
  }
  false
}

fn compare_actual(
  rec : CaseRecord,
  actual : Value,
  tol : Double,
  clock_tol : Double,
  is_clock : Bool,
  base : CaseResult
) -> CaseResult {
  match rec.property {
    Some(p) => {
      if !random_property_formula(rec.formula) || random_name_shadowed(rec) {
        return {
          ..base,
          passed: false,
          bucket: "random-property-mismatch",
          actual: value_to_json(actual),
          detail: "property assertion is only valid for RAND/RANDBETWEEN/RANDARRAY",
        }
      }
      return compare_property(rec, p, actual, base)
    }
    None => ()
  }
  let financial_solver = financial_solver_case(rec.tags, rec.formula)
  let complex_precision = complex_precision_case(rec.formula)
  let bessel_legacy = bessel_legacy_case(rec.formula)
  let (passed, bucket, detail) = match (rec.expected, actual) {
    (Range(e), Range(a)) => {
      if e.rows != a.rows || e.cols != a.cols {
        (
          false,
          "value-mismatch",
          "range shape expected " + e.rows.to_string() + "x" +
          e.cols.to_string() + ", got " + a.rows.to_string() + "x" +
          a.cols.to_string(),
        )
      } else {
        let mut ok = true
        let mut why = ""
        let mut first_bucket = "match"
        for i in 0..<e.cells.length() {
          let (p, b, d) = compare_scalar(
            e.cells[i], a.cells[i], tol, clock_tol, is_clock, financial_solver,
            complex_precision, bessel_legacy,
          )
          if !p {
            ok = false
            why = "cell " + (i / e.cols).to_string() + "," + (i % e.cols).to_string() +
              ": " + d
            first_bucket = b
            break
          } else if b != "match" && first_bucket == "match" {
            first_bucket = b
          }
        }
        (ok, first_bucket, why)
      }
    }
    _ => compare_scalar(
      rec.expected, actual, tol, clock_tol, is_clock, financial_solver,
      complex_precision, bessel_legacy,
    )
  }
  { ..base, passed, bucket, actual: value_to_json(actual), detail }
}

fn actual_for_array(rec : CaseRecord, spec : CaseArray) -> Value raise CodecError {
  validate_array_shape(spec.rows, spec.cols, false, "array")
  let layout = @facade.new_array_layout()
  if spec.kind == "cse" {
    layout.set_cse(spec.anchor, rec.formula, spec.rows, spec.cols)
  } else {
    layout.set_dynamic(spec.anchor, rec.formula)
  }
  let out = @facade.recalc_arrays(rec.grid, layout, { now: rec.now })
  if out.parse_errors.length() > 0 {
    raise CodecError(out.parse_errors[0].1)
  }
  let expected_range = match rec.expected {
    Range(_) => true
    _ => false
  }
  let wants_range = expected_range || rec.property is Some(_)
  if wants_range {
    let (sheet, text) = @value.split_key(spec.anchor)
    let host = match @value.parse_addr(text) {
      Some(a) => a
      None => raise CodecError("invalid array anchor: " + spec.anchor)
    }
    let (rows, cols) = if rec.property is Some(_) {
      match out.ranges.get(spec.anchor) {
        Some(size) => size
        None => raise CodecError("missing random array range")
      }
    } else {
      (spec.rows, spec.cols)
    }
    let cells : Array[Value] = []
    validate_array_shape(rows, cols, false, "random array")
    for dr in 0..<rows {
      for dc in 0..<cols {
        let a : @value.CellAddr = {
          row: host.row + dr,
          col: host.col + dc,
          abs_row: false,
          abs_col: false,
        }
        let key = @value.sheet_key(sheet, a)
        cells.push(match out.values.get(key) {
          Some(v) => v
          None => Value::Blank
        })
      }
    }
    Value::Range(@value.RangeValue::array(rows, cols, cells))
  } else {
    match out.cells.get(spec.anchor) {
      Some(o) => o.value
      None => Value::Blank
    }
  }
}

fn actual_with_setup_arrays(rec : CaseRecord) -> Value raise CodecError {
  for spec in rec.setup_arrays {
    validate_array_shape(spec.rows, spec.cols, spec.kind == "dynamic", "setupArrays")
  }
  match rec.array {
    Some(main) => validate_array_shape(main.rows, main.cols, false, "array")
    None => ()
  }
  let layout = @facade.new_array_layout()
  for spec in rec.setup_arrays {
    if spec.kind == "cse" {
      layout.set_cse(spec.anchor, spec.formula, spec.rows, spec.cols)
    } else {
      layout.set_dynamic(spec.anchor, spec.formula)
    }
  }
  match rec.array {
    Some(main) =>
      if main.kind == "cse" {
        layout.set_cse(main.anchor, rec.formula, main.rows, main.cols)
      } else {
        layout.set_dynamic(main.anchor, rec.formula)
      }
    None =>
      match rec.anchor {
        Some(a) => rec.grid.cells[a] = @facade.Cell::Formula(rec.formula)
        None => raise CodecError("setupArrays requires anchor")
      }
  }
  let out = @facade.recalc_arrays(rec.grid, layout, { now: rec.now })
  if out.parse_errors.length() > 0 {
    raise CodecError(out.parse_errors[0].1)
  }
  match rec.array {
    Some(spec) => {
      let expected_range = match rec.expected {
        Range(_) => true
        _ => false
      }
      if expected_range || rec.property is Some(_) {
        let (sheet, text) = @value.split_key(spec.anchor)
        let host = match @value.parse_addr(text) {
          Some(a) => a
          None => raise CodecError("invalid array anchor: " + spec.anchor)
        }
        let cells : Array[Value] = []
        for dr in 0..<spec.rows {
          for dc in 0..<spec.cols {
            let a : @value.CellAddr = {
              row: host.row + dr,
              col: host.col + dc,
              abs_row: false,
              abs_col: false,
            }
            let key = @value.sheet_key(sheet, a)
            cells.push(match out.values.get(key) {
              Some(v) => v
              None => Value::Blank
            })
          }
        }
        Value::Range(@value.RangeValue::array(spec.rows, spec.cols, cells))
      } else {
        match out.cells.get(spec.anchor) {
          Some(o) => o.value
          None => Value::Blank
        }
      }
    }
    None =>
      match rec.anchor {
        Some(a) =>
          match out.cells.get(a) {
            Some(o) => o.value
            None => Value::Blank
          }
        None => raise CodecError("setupArrays requires anchor")
      }
  }
}

/// 跑语料对照：逐条求值并按比较策略归因（见 docs/semantics.md「数值对照策略」）。
/// `filter` 为 `Some(tag)` 时只跑带该标签的用例。纯计算，不做 IO。
pub fn run_bench(
  records : Array[CaseRecord],
  tol : Double,
  clock_tol : Double,
  filter : String?
) -> BenchReport {
  let results : Array[CaseResult] = []
  let by_source : Map[String, (Int, Int)] = Map::new()
  let by_tag : Map[String, (Int, Int)] = Map::new()
  let buckets : Map[String, Int] = Map::new()
  let mut passed = 0
  let mut total = 0
  for rec in records {
    if filter is Some(tag) {
      if !rec.tags.contains(tag) {
        continue
      }
    }
    let r = compare_case(rec, tol, clock_tol)
    results.push(r)
    total += 1
    if r.passed {
      passed += 1
    }
    bump(by_source, r.source, r.passed)
    for t in r.tags {
      bump(by_tag, t, r.passed)
    }
    let n = match buckets.get(r.bucket) {
      Some(v) => v
      None => 0
    }
    buckets[r.bucket] = n + 1
  }
  { total, passed, tol, clock_tol, results, by_source, by_tag, buckets }
}

fn counts_json(m : Map[String, (Int, Int)]) -> Json {
  let out : Map[String, Json] = Map::new()
  for key, (t, p) in m {
    out[key] = obj([
      ("total", Json::number(t.to_double())),
      ("passed", Json::number(p.to_double())),
      ("rate", Json::number(if t == 0 { 0.0 } else { p.to_double() / t.to_double() })),
    ])
  }
  Json::object(out)
}

/// 报告 → JSON（权威报告格式，即 corpus/reports/real.json）：总数/通过率/容差、
/// 按来源与标签聚合、桶计数，以及逐条失败明细。
pub fn report_to_json(rep : BenchReport) -> Json {
  let failures : Array[Json] = []
  for r in rep.results {
    if !r.passed {
      failures.push(obj([
        ("id", Json::string(r.id)),
        ("formula", Json::string(r.formula)),
        ("source", Json::string(r.source)),
        ("tags", Json::array(r.tags.map(Json::string))),
        ("bucket", Json::string(r.bucket)),
        ("expected", r.expected),
        ("actual", r.actual),
        ("detail", Json::string(r.detail)),
      ]))
    }
  }
  let bucket_map : Map[String, Json] = Map::new()
  for key, n in rep.buckets {
    bucket_map[key] = Json::number(n.to_double())
  }
  obj([
    ("total", Json::number(rep.total.to_double())),
    ("passed", Json::number(rep.passed.to_double())),
    (
      "rate",
      Json::number(
        if rep.total == 0 { 0.0 } else { rep.passed.to_double() / rep.total.to_double() },
      ),
    ),
    ("tol", Json::number(rep.tol)),
    ("clock_tol", Json::number(rep.clock_tol)),
    ("by_source", counts_json(rep.by_source)),
    ("by_tag", counts_json(rep.by_tag)),
    ("buckets", Json::object(bucket_map)),
    ("failures", Json::array(failures)),
  ])
}