///|
fn host_eval(formula : String, grid : @engine.Grid) -> @value.Value {
  match @engine.eval_formula(formula, grid, { now: None, }) {
    Ok(out) => out.value
    Err(_) => panic()
  }
}

///|
fn host_pivot_services() -> @engine.HostServices {
  let services = @engine.new_host_services()
  services.pivot_caches.push({
    sheet: "",
    anchor: { row: 1, col: 5, abs_row: false, abs_col: false, },
    rows: 4,
    cols: 2,
    source: [
      [
        @value.Value::Text("Region"),
        @value.Value::Text("Product"),
        @value.Value::Text("Sales"),
      ],
      [
        @value.Value::Text("East"),
        @value.Value::Text("Apple"),
        @value.Value::Num(10),
      ],
      [
        @value.Value::Text("East"),
        @value.Value::Text("Pear"),
        @value.Value::Num(20),
      ],
      [
        @value.Value::Text("West"),
        @value.Value::Text("Apple"),
        @value.Value::Num(30),
      ],
      [
        @value.Value::Text("West"),
        @value.Value::Text("Pear"),
        @value.Value::Num(40),
      ],
      [
        @value.Value::Text("North"),
        @value.Value::Text("Apple"),
        @value.Value::Num(50),
      ],
    ],
    fields: [
      { name: "Region", role: "row", },
      { name: "Product", role: "source", },
      { name: "Sales", role: "data", },
    ],
    data_field: "Sales",
    caption: "Sum of Sales",
    aggregation: "sum",
  })
  services
}

///|
test "WEBSERVICE uses only injected responses and preserves offline errors" {
  let grid = @engine.new_grid()
  assert_eq(
    host_eval("=WEBSERVICE(\"u\")", grid),
    @value.Value::Err(XlError::Value),
  )
  let services = @engine.new_host_services()
  services.web_responses["u"] = "<moon/>"
  grid.host_services = Some(services)
  assert_eq(
    host_eval("=WEBSERVICE(\"u\")", grid),
    @value.Value::Text("<moon/>"),
  )
  assert_eq(
    host_eval("=WEBSERVICE(\"missing\")", grid),
    @value.Value::Err(XlError::Value),
  )
  assert_eq(
    host_eval("=WEBSERVICE(1/0)", grid),
    @value.Value::Err(XlError::Div0),
  )
}

///|
test "GETPIVOTDATA computes from an injected cache with Excel matching rules" {
  let grid = @engine.new_grid()
  grid.host_services = Some(host_pivot_services())
  assert_eq(
    host_eval("=GETPIVOTDATA(\"Sum of Sales\",$E$1,\"Region\",\"East\")", grid),
    @value.Value::Num(30.0),
  )
  assert_eq(
    host_eval("=GETPIVOTDATA(\"sales\",$F$1,\"region\",\"east\")", grid),
    @value.Value::Num(30.0),
  )
  assert_eq(
    host_eval("=GETPIVOTDATA(\"Sales\",$E$1)", grid),
    @value.Value::Num(150.0),
  )
  assert_eq(
    host_eval("=GETPIVOTDATA(\"Sales\",$A$1,\"Region\",\"East\")", grid),
    @value.Value::Err(XlError::Ref),
  )
  assert_eq(
    host_eval("=GETPIVOTDATA(\"Sales\",$E$1,\"Region\",\"Nowhere\")", grid),
    @value.Value::Err(XlError::Ref),
  )
  assert_eq(
    host_eval("=GETPIVOTDATA(\"Sales\",$E$1,\"Product\",\"Apple\")", grid),
    @value.Value::Err(XlError::Ref),
  )
  assert_eq(
    host_eval("=GETPIVOTDATA(1/0,$E$1,\"Region\",\"East\")", grid),
    @value.Value::Err(XlError::Div0),
  )
  assert_eq(
    host_eval("=GETPIVOTDATA(\"Sales\",$E$1,\"Region\",1/0)", grid),
    @value.Value::Err(XlError::Ref),
  )
}

///|
test "incremental recalculation invalidates cached host-service results" {
  let grid = @engine.new_grid()
  grid.cells["A1"] = Formula("=WEBSERVICE(\"u\")")
  let services = @engine.new_host_services()
  services.web_responses["u"] = "one"
  grid.host_services = Some(services)
  let options : @engine.EvalOptions = { now: None, }
  let (state, first) = @engine.recalc_init(grid, options)
  assert_eq(first.cells["A1"].value, @value.Value::Text("one"))
  services.web_responses["u"] = "two"
  let second = @engine.recalc_update(state, grid, [], options)
  assert_eq(second.cells["A1"].value, @value.Value::Text("two"))
}
