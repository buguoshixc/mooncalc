// LAMBDA/LET and callback array functions (M10 W5).

///|
fn lambda_params(args : Array[@syntax.Expr]) -> Array[String]? {
  let params : Array[String] = []
  for i in 0..<(args.length() - 1) {
    match args[i] {
      Name(name) => params.push(name)
      _ => return None
    }
  }
  if params.length() > 253 {
    None
  } else {
    Some(params)
  }
}

///|
fn make_lambda(ctx : Ctx, args : Array[@syntax.Expr]) -> Value {
  if args.length() < 1 {
    return Value::Err(XlError::Value)
  }
  let params = match lambda_params(args) {
    Some(p) => p
    None => return Value::Err(XlError::Value)
  }
  let body = args[args.length() - 1]
  let captured : Array[Map[String, Value]] = []
  for scope in ctx.env {
    captured.push(scope)
  }
  let id = ctx.lambdas.length()
  ctx.lambdas[id] = { params, body, captured_env: captured, }
  Value::Callable(id)
}

///|
fn invoke_values(
  ctx : Ctx,
  callable : Value,
  values : Array[Value],
  allow_omitted : Bool,
  named : Bool,
) -> Value {
  let id = match callable {
    Callable(id) => id
    _ => return Value::Err(XlError::Value)
  }
  let def = match ctx.lambdas.get(id) {
    Some(d) => d
    None => return Value::Err(XlError::Value)
  }
  if values.length() != def.params.length() {
    if named || allow_omitted || values.length() == 0 {
      return Value::Err(XlError::Value)
    }
    return Value::Err(XlError::NA)
  }
  // Native recursion beyond this guard can exhaust the process stack.
  if ctx.call_depth >= 512 {
    return Value::Err(XlError::Num)
  }
  let bindings : Map[String, Value] = Map::new()
  for i in 0..<def.params.length() {
    let value = if i >= values.length() {
      if !allow_omitted {
        return Value::Err(XlError::Value)
      }
      Value::Omitted
    } else {
      values[i]
    }
    bindings[def.params[i]] = value
  }
  let saved_env = ctx.env
  let next_env = def.captured_env.copy()
  next_env.push(bindings)
  ctx.env = next_env
  ctx.call_depth += 1
  let result = eval_expr(ctx, def.body)
  ctx.call_depth -= 1
  ctx.env = saved_env
  result
}

///|
fn invoke_callable(
  ctx : Ctx,
  callable : Value,
  args : Array[@syntax.Expr],
  allow_omitted : Bool,
) -> Value {
  let params : Array[String] = match callable {
    Callable(id) =>
      match ctx.lambdas.get(id) {
        Some(def) => def.params
        None => []
      }
    _ => []
  }
  let values : Array[Value] = []
  for arg in args {
    let shadowed_ref = match arg {
      Ref(addr) => params.contains(addr.key())
      _ => false
    }
    if shadowed_ref {
      return Value::Err(XlError::Name)
    }
    if arg is Lit(Blank) {
      if !allow_omitted {
        return Value::Err(XlError::Value)
      }
      values.push(Value::Omitted)
    } else {
      values.push(eval_expr(ctx, arg))
    }
  }
  invoke_values(ctx, callable, values, allow_omitted, !allow_omitted)
}

///|
fn eval_let(ctx : Ctx, args : Array[@syntax.Expr]) -> Value {
  if args.length() < 3 || args.length() % 2 == 0 {
    return Value::Err(XlError::Value)
  }
  let saved_env = ctx.env
  let scope : Map[String, Value] = Map::new()
  ctx.env = saved_env.copy()
  ctx.env.push(scope)
  let mut i = 0
  while i < args.length() - 1 {
    let name = match args[i] {
      Name(name) => name
      _ => {
        ctx.env = saved_env
        return Value::Err(XlError::Value)
      }
    }
    scope[name] = if args[i + 1] is Lit(Blank) {
      Value::Omitted
    } else {
      eval_expr(ctx, args[i + 1])
    }
    i += 2
  }
  let result = eval_expr(ctx, args[args.length() - 1])
  ctx.env = saved_env
  result
}

///|
fn fn_lambda_stub(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::Value)
}

///|
fn fn_let_stub(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::Value)
}

///|
fn fn_isomitted(_ctx : Ctx, args : Array[Thunk]) -> Value {
  Value::Bool(args[0]() is Omitted)
}

///|
fn callback_inputs(ctx : Ctx, args : Array[Thunk]) -> (Value, Array[Value])? {
  let saved = ctx.mode
  ctx.mode = Array
  let vals = eager(args)
  ctx.mode = saved
  let callable = match vals.pop() {
    Some(value) => value
    None => return None
  }
  Some((callable, vals))
}

///|
fn callback_scalar(value : Value) -> Value {
  match scalarize(value) {
    Range(_) | Callable(_) | Omitted => Value::Err(XlError::Calc)
    Blank => Value::Num(0.0)
    v => v
  }
}

///|
fn callback_defined(ctx : Ctx, callable : Value) -> Bool {
  match callable {
    Callable(id) => ctx.lambdas.get(id) is Some(_)
    _ => false
  }
}

///|
fn fn_map(ctx : Ctx, args : Array[Thunk]) -> Value {
  if args.length() < 2 {
    return Value::Err(XlError::Value)
  }
  let (callable, inputs) = match callback_inputs(ctx, args) {
    Some(v) => v
    None => return Value::Err(XlError::Value)
  }
  if inputs[0] is Blank || inputs[0] is Omitted {
    return Value::Err(XlError::Value)
  }
  for i in 1..<inputs.length() {
    if !(inputs[i] is Range(_)) {
      return Value::Err(XlError::Value)
    }
  }
  let arrays = inputs.map(as_range)
  let mut out_rows = 1
  let mut out_cols = 1
  for r in arrays {
    if r.rows > out_rows {
      out_rows = r.rows
    }
    if r.cols > out_cols {
      out_cols = r.cols
    }
  }
  if out_rows <= 0 || out_cols <= 0 || out_rows > sequence_max_cells / out_cols {
    return Value::Err(XlError::Value)
  }
  let cells : Array[Value] = []
  for row in 0..<out_rows {
    for col in 0..<out_cols {
      let values : Array[Value] = []
      for r in arrays {
        if row < r.rows && col < r.cols {
          values.push(r.cells[row * r.cols + col])
        } else {
          values.push(Value::Err(XlError::NA))
        }
      }
      cells.push(
        callback_scalar(invoke_values(ctx, callable, values, false, false)),
      )
    }
  }
  Value::Range(RangeValue::array(out_rows, out_cols, cells))
}

///|
fn fn_reduce(ctx : Ctx, args : Array[Thunk]) -> Value {
  if args.length() != 3 {
    return Value::Err(XlError::Value)
  }
  let (callable, inputs) = match callback_inputs(ctx, args) {
    Some(v) => v
    None => return Value::Err(XlError::Value)
  }
  let array = as_range(inputs[1])
  let mut start = 0
  let mut acc = inputs[0]
  if acc is Blank {
    if !callback_defined(ctx, callable) {
      return Value::Err(XlError::Value)
    }
    if array.cells.length() == 0 {
      return Value::Err(XlError::Calc)
    }
    acc = array.cells[0]
    start = 1
  }
  for i in start..<array.cells.length() {
    acc = callback_scalar(invoke_values(ctx, callable, [acc, array.cells[i]], false, false))
  }
  acc
}

///|
fn fn_scan(ctx : Ctx, args : Array[Thunk]) -> Value {
  if args.length() != 3 {
    return Value::Err(XlError::Value)
  }
  let (callable, inputs) = match callback_inputs(ctx, args) {
    Some(v) => v
    None => return Value::Err(XlError::Value)
  }
  let array = as_range(inputs[1])
  let cells : Array[Value] = []
  let mut start = 0
  let mut acc = inputs[0]
  if acc is Blank {
    if !callback_defined(ctx, callable) {
      return Value::Err(XlError::Value)
    }
    if array.cells.length() == 0 {
      return Value::Err(XlError::Calc)
    }
    acc = array.cells[0]
    cells.push(acc)
    start = 1
  }
  for i in start..<array.cells.length() {
    acc = callback_scalar(invoke_values(ctx, callable, [acc, array.cells[i]], false, false))
    cells.push(acc)
  }
  Value::Range(RangeValue::array(array.rows, array.cols, cells))
}

///|
fn makearray_dim(v : Value) -> Result[Int32, XlError] {
  match to_number(scalarize(v)) {
    Ok(d) =>
      if !d.is_finite() || d < 1.0 || d.trunc() != d || d > sequence_max_cells.to_double() {
        Err(XlError::Value)
      } else {
        Ok(d.to_int())
      }
    Err(e) => Err(e)
  }
}

///|
fn fn_makearray(ctx : Ctx, args : Array[Thunk]) -> Value {
  if args.length() != 3 {
    return Value::Err(XlError::Value)
  }
  let (callable, inputs) = match callback_inputs(ctx, args) {
    Some(v) => v
    None => return Value::Err(XlError::Value)
  }
  let rows = match makearray_dim(inputs[0]) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let cols = match makearray_dim(inputs[1]) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  if rows <= 0 || cols <= 0 || rows > sequence_max_cells / cols {
    return Value::Err(XlError::Value)
  }
  let cells : Array[Value] = []
  for row in 1..<=rows {
    for col in 1..<=cols {
      cells.push(
        callback_scalar(
          invoke_values(
            ctx,
            callable,
            [Value::Num(row.to_double()), Value::Num(col.to_double())],
            false,
            false,
          ),
        ),
      )
    }
  }
  Value::Range(RangeValue::array(rows, cols, cells))
}

///|
fn fn_byrow(ctx : Ctx, args : Array[Thunk]) -> Value {
  if args.length() != 2 {
    return Value::Err(XlError::Value)
  }
  let (callable, inputs) = match callback_inputs(ctx, args) {
    Some(v) => v
    None => return Value::Err(XlError::Value)
  }
  let array = as_range(inputs[0])
  let cells : Array[Value] = []
  for row in 0..<array.rows {
    let line : Array[Value] = []
    for col in 0..<array.cols {
      line.push(array.cells[row * array.cols + col])
    }
    cells.push(
      callback_scalar(
        invoke_values(
          ctx,
          callable,
          [Value::Range(RangeValue::array(1, array.cols, line))],
          false,
          false,
        ),
      ),
    )
  }
  Value::Range(RangeValue::array(array.rows, 1, cells))
}

///|
fn fn_bycol(ctx : Ctx, args : Array[Thunk]) -> Value {
  if args.length() != 2 {
    return Value::Err(XlError::Value)
  }
  let (callable, inputs) = match callback_inputs(ctx, args) {
    Some(v) => v
    None => return Value::Err(XlError::Value)
  }
  let array = as_range(inputs[0])
  let cells : Array[Value] = []
  for col in 0..<array.cols {
    let line : Array[Value] = []
    for row in 0..<array.rows {
      line.push(array.cells[row * array.cols + col])
    }
    cells.push(
      callback_scalar(
        invoke_values(
          ctx,
          callable,
          [Value::Range(RangeValue::array(array.rows, 1, line))],
          false,
          false,
        ),
      ),
    )
  }
  Value::Range(RangeValue::array(1, array.cols, cells))
}
