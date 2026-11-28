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
fn lambda_let_units(expr : @syntax.Expr, _depth : Int32) -> Int32 {
  let stack : Array[(@syntax.Expr, Int32)] = [(expr, 0)]
  let mut maximum = 0
  while stack.length() > 0 {
    let (current, depth) = stack.pop().unwrap()
    match current {
      Lit(_) | Ref(_) | Range(_, _) | Sheet3D(_, _, _) | WholeCols(_, _) |
      WholeRows(_, _) | Name(_) => ()
      Sheet(_, inner) | Unary(_, inner) | Implicit(inner) | Spill(inner) =>
        stack.push((inner, depth))
      Binary(_, left, right) | Intersect(left, right) | Union(left, right) => {
        stack.push((left, depth))
        stack.push((right, depth))
      }
      Call(name, args) => {
        let nested = if name == "LET" { depth + 1 } else { depth }
        if nested > maximum {
          maximum = nested
        }
        for arg in args {
          stack.push((arg, nested))
        }
      }
      Invoke(callee, args) => {
        stack.push((callee, depth))
        for arg in args {
          stack.push((arg, depth))
        }
      }
      ArrayLit(rows) => {
        for row in rows {
          for cell in row {
            stack.push((cell, depth))
          }
        }
      }
    }
  }
  maximum
}

///|
fn lambda_depth_limit(def : LambdaDef) -> Int32 {
  let units = def.params.length() + def.let_units
  match units {
    0 | 1 => 8190
    2 => 5459
    3 => 4094
    4 => 3275
    5 => 2728
    6 => 2338
    _ => 16380 / (units + 1) - 2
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
  ctx.lambdas[id] = { params, body, let_units: lambda_let_units(body, 0), captured_env: captured, }
  Value::Callable(id)
}

struct LambdaActive {
  id : Int32
  values : Array[Value]
}

struct LambdaLetState {
  args : Array[@syntax.Expr]
  index : Int32
  scope : Map[String, Value]
  saved_env : Array[Map[String, Value]]
}

enum LambdaTask {
  Eval(@syntax.Expr)
  ApplyUnary(@syntax.UnOp)
  ApplyBinary(@syntax.BinOp)
  InvokeValues(Int32, Bool, Bool)
  CallValues(String, Int32)
  IfValues(Array[@syntax.Expr], @syntax.Expr)
  LetBind(LambdaLetState)
  LetStore(String, LambdaLetState)
  EnvRestore(Array[Map[String, Value]])
  LambdaRestore(Array[Map[String, Value]])
  LetRestore(Array[Map[String, Value]])
}

fn pop_lambda_value(values : Array[Value]) -> Value {
  match values.pop() {
    Some(value) => value
    None => Value::Blank
  }
}

fn pop_lambda_values(values : Array[Value], count : Int32) -> Array[Value] {
  let reversed : Array[Value] = []
  for _ in 0..<count {
    reversed.push(pop_lambda_value(values))
  }
  let ordered : Array[Value] = []
  for i in 0..<count {
    ordered.push(reversed[count - 1 - i])
  }
  ordered
}

fn same_lambda_args(a : Array[Value], b : Array[Value]) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i in 0..<a.length() {
    if a[i] != b[i] {
      return false
    }
  }
  true
}

fn schedule_lambda(
  ctx : Ctx,
  callable : Value,
  values : Array[Value],
  allow_omitted : Bool,
  named : Bool,
  tasks : Array[LambdaTask],
  active : Array[LambdaActive],
  depth : Int32,
) -> Result[Int32, Value] {
  let id = match callable {
    Callable(id) => id
    _ => return Err(Value::Err(XlError::Value))
  }
  let def = match ctx.lambdas.get(id) {
    Some(def) => def
    None => return Err(Value::Err(XlError::Value))
  }
  if values.length() != def.params.length() {
    if named || allow_omitted || values.length() == 0 {
      return Err(Value::Err(XlError::Value))
    }
    return Err(Value::Err(XlError::NA))
  }
  let base_limit = lambda_depth_limit(def)
  let outer_let_depth = ctx.let_depth - (depth + 1) * def.let_units
  if depth >= base_limit - outer_let_depth {
    return Err(Value::Err(XlError::Num))
  }
  let mut start = active.length() - 16
  if start < 0 {
    start = 0
  }
  for i in start..<active.length() {
    if active[i].id == id && same_lambda_args(active[i].values, values) {
      return Err(Value::Err(XlError::Num))
    }
  }
  let bindings : Map[String, Value] = Map::new()
  for i in 0..<def.params.length() {
    bindings[def.params[i]] = if i < values.length() {
      values[i]
    } else if allow_omitted {
      Value::Omitted
    } else {
      return Err(Value::Err(XlError::Value))
    }
  }
  let saved_env = ctx.env
  let next_env = def.captured_env.copy()
  next_env.push(bindings)
  ctx.env = next_env
  active.push({ id, values, })
  tasks.push(LambdaRestore(saved_env))
  tasks.push(Eval(def.body))
  Ok(depth + 1)
}

fn lambda_builtin_values(ctx : Ctx, name : String, values : Array[Value]) -> Value {
  let lookup_name = if name.starts_with("_XLFN.") || name.starts_with("_XLWS.") {
    name.substring(start=6, end=name.length())
  } else {
    name
  }
  match lookup_fn(lookup_name) {
    None => eval_name(ctx, name)
    Some(spec) => {
      if values.length() < spec.min || values.length() > spec.max {
        return Value::Err(XlError::Value)
      }
      ctx.function_names.push(lookup_name)
      let saved_reference_only = ctx.reference_only
      ctx.reference_only = if saved_reference_only {
        reference_metadata_call(lookup_name) || reference_producing_call(lookup_name)
      } else {
        reference_metadata_call(lookup_name)
      }
      let thunks : Array[Thunk] = []
      for value in values {
        thunks.push(() => value)
      }
      let result = (spec.call)(ctx, thunks)
      ctx.reference_only = saved_reference_only
      let _ = ctx.function_names.pop()
      result
    }
  }
}

fn eval_lambda_body(ctx : Ctx, body : @syntax.Expr) -> Value {
  let tasks : Array[LambdaTask] = [Eval(body)]
  let values : Array[Value] = []
  let active : Array[LambdaActive] = []
  let mut depth = 0
  while tasks.length() > 0 {
    let task = tasks.pop().unwrap()
    match task {
      Eval(e) =>
        match e {
          Lit(_) | Ref(_) | Range(_, _) | Sheet(_, _) | Sheet3D(_, _, _) |
          WholeCols(_, _) | WholeRows(_, _) | Name(_) | ArrayLit(_) |
          Intersect(_, _) | Union(_, _) | Implicit(_) | Spill(_) => {
            values.push(eval_expr(ctx, e))
          }
          Unary(op, sub) => {
            tasks.push(ApplyUnary(op))
            tasks.push(Eval(sub))
          }
          Binary(op, left, right) => {
            tasks.push(ApplyBinary(op))
            tasks.push(Eval(right))
            tasks.push(Eval(left))
          }
          Call(name, args) => {
            let lookup_name = if name.starts_with("_XLFN.") || name.starts_with("_XLWS.") {
              name.substring(start=6, end=name.length())
            } else {
              name
            }
            if lookup_name == "LAMBDA" {
              values.push(make_lambda(ctx, args))
            } else if lookup_name == "LET" {
              if args.length() < 3 || args.length() % 2 == 0 {
                values.push(Value::Err(XlError::Value))
              } else {
                let saved_env = ctx.env
                let scope : Map[String, Value] = Map::new()
                ctx.env = saved_env.copy()
                ctx.env.push(scope)
                ctx.let_depth += 1
                let state = { args, index: 0, scope, saved_env, }
                tasks.push(LetRestore(saved_env))
                tasks.push(LetBind(state))
              }
            } else if lookup_name == "IF" {
              if args.length() < 2 || args.length() > 3 {
                values.push(Value::Err(XlError::Value))
              } else {
                tasks.push(IfValues(args, e))
                tasks.push(Eval(args[0]))
              }
            } else {
              tasks.push(CallValues(name, args.length()))
              let mut i = args.length() - 1
              while i >= 0 {
                tasks.push(Eval(args[i]))
                i -= 1
              }
            }
          }
          Invoke(callee, args) => {
            tasks.push(InvokeValues(args.length(), true, false))
            let mut i = args.length() - 1
            while i >= 0 {
              tasks.push(Eval(args[i]))
              i -= 1
            }
            tasks.push(Eval(callee))
          }
        }
      ApplyUnary(op) => {
        let value = pop_lambda_value(values)
        values.push(apply_unary(ctx, op, to_array_operand(ctx, value)))
      }
      ApplyBinary(op) => {
        let right = pop_lambda_value(values)
        let left = pop_lambda_value(values)
        values.push(apply_binary_any(op, left, right, ctx.grid.date1904))
      }
      InvokeValues(count, allow_omitted, named) => {
        let args = pop_lambda_values(values, count)
        let callable = pop_lambda_value(values)
        let next_depth = schedule_lambda(
          ctx, callable, args, allow_omitted, named, tasks, active, depth,
        )
        match next_depth {
          Ok(next) => depth = next
          Err(error) => values.push(error)
        }
      }
      CallValues(name, count) => {
        let args = pop_lambda_values(values, count)
        let lookup_name = if name.starts_with("_XLFN.") || name.starts_with("_XLWS.") {
          name.substring(start=6, end=name.length())
        } else {
          name
        }
        match lookup_fn(lookup_name) {
          None => {
            let callable = eval_name(ctx, name)
            match callable {
              Callable(_) => {
                let next_depth = schedule_lambda(
                  ctx, callable, args, false, true, tasks, active, depth,
                )
                match next_depth {
                  Ok(next) => depth = next
                  Err(error) => values.push(error)
                }
              }
              Err(error) => values.push(Value::Err(error))
              _ => values.push(Value::Err(XlError::Value))
            }
          }
          Some(_) => values.push(lambda_builtin_values(ctx, name, args))
        }
      }
      IfValues(args, original) => {
        let cond = pop_lambda_value(values)
        match cond {
          Range(range) if range.rows > 1 || range.cols > 1 => {
            values.push(eval_expr(ctx, original))
          }
          _ =>
            match to_bool(scalarize(cond)) {
              Err(error) => values.push(Value::Err(error))
              Ok(true) => tasks.push(Eval(args[1]))
              Ok(false) =>
                if args.length() == 3 {
                  tasks.push(Eval(args[2]))
                } else {
                  values.push(Value::Bool(false))
                }
            }
        }
      }
      LetBind(state) => {
        if state.index >= state.args.length() - 1 {
          tasks.push(Eval(state.args[state.args.length() - 1]))
        } else {
          let name = match state.args[state.index] {
            Name(name) => name
            _ => {
              values.push(Value::Err(XlError::Value))
              continue
            }
          }
          let value_scope = state.scope.copy()
          let outer_env = ctx.env
          ctx.env = state.saved_env.copy()
          ctx.env.push(value_scope)
          let next_state = { ..state, index: state.index + 2, }
          if state.args[state.index + 1] is Lit(Blank) {
            values.push(Value::Omitted)
            ctx.env = outer_env
            tasks.push(LetStore(name, next_state))
          } else {
            tasks.push(LetStore(name, next_state))
            tasks.push(EnvRestore(outer_env))
            tasks.push(Eval(state.args[state.index + 1]))
          }
        }
      }
      LetStore(name, state) => {
        state.scope[name] = pop_lambda_value(values)
        tasks.push(LetBind(state))
      }
      EnvRestore(saved_env) => ctx.env = saved_env
      LambdaRestore(saved_env) => {
        ctx.env = saved_env
        depth -= 1
        let _ = active.pop()
      }
      LetRestore(saved_env) => {
        ctx.env = saved_env
        ctx.let_depth -= 1
      }
    }
  }
  pop_lambda_value(values)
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
  let bindings : Map[String, Value] = Map::new()
  for i in 0..<def.params.length() {
    bindings[def.params[i]] = if i >= values.length() {
      if !allow_omitted {
        return Value::Err(XlError::Value)
      }
      Value::Omitted
    } else {
      values[i]
    }
  }
  let saved_env = ctx.env
  let next_env = def.captured_env.copy()
  next_env.push(bindings)
  ctx.env = next_env
  let result = eval_lambda_body(ctx, def.body)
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
  ctx.let_depth += 1
  let mut i = 0
  while i < args.length() - 1 {
    let name = match args[i] {
      Name(name) => name
      _ => {
        ctx.env = saved_env
        ctx.let_depth -= 1
        return Value::Err(XlError::Value)
      }
    }
    let value_scope = scope.copy()
    let outer_env = ctx.env
    ctx.env = saved_env.copy()
    ctx.env.push(value_scope)
    let value = if args[i + 1] is Lit(Blank) {
      Value::Omitted
    } else {
      eval_expr(ctx, args[i + 1])
    }
    ctx.env = outer_env
    scope[name] = value
    i += 2
  }
  let result = eval_expr(ctx, args[args.length() - 1])
  ctx.env = saved_env
  ctx.let_depth -= 1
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
  let mut shared_rows = arrays[0].rows
  let mut shared_cols = arrays[0].cols
  for r in arrays {
    if r.rows > out_rows {
      out_rows = r.rows
    }
    if r.cols > out_cols {
      out_cols = r.cols
    }
    if r.rows < shared_rows {
      shared_rows = r.rows
    }
    if r.cols < shared_cols {
      shared_cols = r.cols
    }
  }
  if out_rows <= 0 || out_cols <= 0 || out_rows > sequence_max_cells / out_cols {
    return Value::Err(XlError::Value)
  }
  let cells : Array[Value] = []
  for row in 0..<out_rows {
    for col in 0..<out_cols {
      let values : Array[Value] = []
      let mut valid = true
      for r in arrays {
        if row >= shared_rows || col >= shared_cols || r.cells.length() == 0 {
          values.push(Value::Err(XlError::NA))
          valid = false
        } else {
          let index = row * out_cols + col
          let cell = if index < r.cells.length() {
            r.cells[index]
          } else {
            r.cells[r.cells.length() - 1]
          }
          values.push(cell)
        }
      }
      cells.push(
        if valid {
          callback_scalar(invoke_values(ctx, callable, values, false, false))
        } else {
          Value::Err(XlError::NA)
        },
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
