// M10 W6 callback regressions. Expectations are pinned by corpus/cases/w6.json
// (real Excel 2611). These are black-box tests: callbacks are reached through
// the public evaluator rather than package-private engine helpers.

///|
fn w6_grid(cells : Array[(String, @value.Value)]) -> @engine.Grid {
  let g = @engine.new_grid()
  for (key, value) in cells {
    g.cells[key] = @engine.Cell::Literal(value)
  }
  g
}

///|
fn w6_eval(formula : String, grid : @engine.Grid) -> @value.Value raise {
  match @engine.eval_formula(formula, grid, { now: None, }) {
    Ok(output) => output.value
    Err(_) => panic()
  }
}

///|
fn w6_assert_num(
  value : @value.Value,
  expected : Double,
  tolerance? : Double,
) -> Unit raise {
  let tol = match tolerance {
    Some(v) => v
    None => 2.0e-11
  }
  match value {
    @value.Value::Num(actual) =>
      assert_true(
        (actual - expected).abs() <= tol,
        msg="expected ~\{expected}, got \{actual}",
      )
    _ => assert_true(false, msg="expected number ~\{expected}, got \{value}")
  }
}

///|
fn w6_assert_text(value : @value.Value, expected : String) -> Unit raise {
  assert_eq(value, @value.Value::Text(expected))
}

///|
fn w6_assert_err(value : @value.Value, expected : @value.XlError) -> Unit raise {
  assert_eq(value, @value.Value::Err(expected))
}

///|
test "W6 beta and binomial compatibility distributions" {
  let g = @engine.new_grid()
  w6_assert_num(w6_eval("=BETADIST(0.25,2,5)", g), 0.466064453125)
  w6_assert_num(w6_eval("=BETAINV(0.25,2,5)", g), 0.1611629167903265)
  w6_assert_err(w6_eval("=BETADIST(-0.01,2,3)", g), @value.XlError::Num)
  w6_assert_err(w6_eval("=BETAINV(1,2,4,1,2)", g), @value.XlError::Num)
  w6_assert_num(w6_eval("=BINOMDIST(2,10,0.25,TRUE)", g), 0.525592803955078)
  w6_assert_num(w6_eval("=BINOMDIST(2,10,0.25,FALSE)", g), 0.2815675735473634)
  w6_assert_num(w6_eval("=BINOMDIST(0,5,0,FALSE)", g), 1.0)
  w6_assert_num(w6_eval("=CRITBINOM(1000,0.01,0.99)", g), 18)
  w6_assert_num(w6_eval("=NEGBINOMDIST(2,5,0.3)", g), 0.017860500000000005)
  w6_assert_num(w6_eval("=HYPGEOMDIST(1,4,10,20)", g), 0.24767801857585137)
  w6_assert_num(w6_eval("=POISSON(2,5,TRUE)", g), 0.12465201948308113)
  w6_assert_num(w6_eval("=POISSON(2,5,FALSE)", g), 0.08422433748856833)
}

///|
test "W6 distribution tail kernels retain Excel precision" {
  let g = @engine.new_grid()
  w6_assert_num(
    w6_eval("=FINV(0.95,1,2)", g),
    0.005012531328320812,
    tolerance=1.0e-16,
  )
  let fg = w6_grid([
    ("A1", @value.Value::Num(1)),
    ("A2", @value.Value::Num(2)),
    ("A3", @value.Value::Num(3)),
    ("A4", @value.Value::Num(4)),
    ("A5", @value.Value::Num(5)),
    ("B1", @value.Value::Num(10)),
    ("B2", @value.Value::Num(20)),
    ("B3", @value.Value::Num(30)),
    ("B4", @value.Value::Num(40)),
    ("B5", @value.Value::Num(50)),
  ])
  w6_assert_num(
    w6_eval("=FTEST(A1:A5,B1:B5)", fg),
    0.0005842952690524417,
    tolerance=1.0e-17,
  )
  w6_assert_num(
    w6_eval("=NEGBINOMDIST(1,100,0.01)", g),
    9.90000000000005e-199,
    tolerance=1.0e-212,
  )
  w6_assert_num(
    w6_eval("=POISSON(10,2.5,TRUE)", g),
    0.999938373089875,
    tolerance=1.0e-15,
  )
}

///|
test "W6 gamma chi-square F and exponential distributions" {
  let g = @engine.new_grid()
  w6_assert_num(w6_eval("=CHIDIST(3.84,2)", g), 0.14660696213035015)
  w6_assert_num(w6_eval("=CHIINV(0.05,1)", g), 3.8414588206941236)
  w6_assert_num(w6_eval("=GAMMADIST(2,2,1,TRUE)", g), 0.5939941502901619)
  w6_assert_num(
    w6_eval("=GAMMADIST(2.5,3.9,1.5,TRUE)", g),
    0.0981891562160694,
    tolerance=1.0e-14,
  )
  w6_assert_num(w6_eval("=GAMMAINV(0.5,2,1)", g), 1.6783469900166608)
  w6_assert_num(
    w6_eval("=GAMMAINV(0.25,3.9,1.5)", g),
    3.6798051686283753,
    tolerance=1.0e-14,
  )
  w6_assert_num(w6_eval("=FDIST(4.96,2,10)", g), 0.03188257056405906)
  w6_assert_num(w6_eval("=FINV(0.05,2,10)", g), 4.102821015130403)
  w6_assert_num(w6_eval("=EXPONDIST(0.5,2,TRUE)", g), 0.6321205588285577)
  w6_assert_num(w6_eval("=WEIBULL(2,2,3,TRUE)", g), 0.35881961157004544)
  w6_assert_num(w6_eval("=WEIBULL(1.5,2.5,2,FALSE)", g), 0.4988155718732642)
}

///|
test "W6 normal and lognormal distributions" {
  let g = @engine.new_grid()
  w6_assert_num(w6_eval("=NORMSDIST(1)", g), 0.841344746068543)
  w6_assert_num(w6_eval("=NORMSINV(0.975)", g), 1.9599639845400536)
  w6_assert_num(w6_eval("=NORMSINV(0.5)", g), 0, tolerance=0)
  w6_assert_num(w6_eval("=NORM.INV(0.5,0,1)", g), 0, tolerance=0)
  w6_assert_num(
    w6_eval("=NORMSINV(0.999999)", g),
    4.753424308817089,
    tolerance=5.0e-14,
  )
  w6_assert_num(
    w6_eval("=NORMSINV(0.000001)", g),
    -4.753424308822899,
    tolerance=5.0e-14,
  )
  w6_assert_num(w6_eval("=NORM.INV(0.9,100,15)", g), 119.22327348316901)
  w6_assert_num(w6_eval("=NORMDIST(110,100,15,TRUE)", g), 0.7475074624530771)
  w6_assert_num(w6_eval("=NORMDIST(3,1,2,FALSE)", g), 0.12098536225957168)
  w6_assert_num(w6_eval("=CONFIDENCE(0.05,10,100)", g), 1.9599639845400536)
  w6_assert_num(w6_eval("=LOGINV(0.9,0,1)", g), 3.6022244792791582)
  w6_assert_num(
    w6_eval("=LOGINV(0.000001,0,1)", g),
    0.00862211979347149,
    tolerance=1.0e-16,
  )
  w6_assert_num(w6_eval("=LOGNORMDIST(2,0,1)", g), 0.7558914042144174)
  let zg = w6_grid([
    ("A1", @value.Value::Num(1)),
    ("A2", @value.Value::Num(2)),
    ("A3", @value.Value::Num(3)),
    ("A4", @value.Value::Num(4)),
    ("A5", @value.Value::Num(5)),
  ])
  w6_assert_num(w6_eval("=ZTEST(A1:A5,2)", zg), 0.07864960352514257)
}

///|
test "W6 descriptive aliases ranks and population variance" {
  let g = w6_grid([
    ("A1", @value.Value::Num(1)),
    ("A2", @value.Value::Num(2)),
    ("A3", @value.Value::Num(3)),
    ("A4", @value.Value::Num(4)),
    ("A5", @value.Value::Num(5)),
  ])
  w6_assert_num(w6_eval("=MODE(1,2,2,3)", g), 2)
  w6_assert_err(w6_eval("=MODE(1,2,3,4)", g), @value.XlError::NA)
  w6_assert_num(w6_eval("=QUARTILE(A1:A5,1)", g), 2)
  w6_assert_num(w6_eval("=PERCENTRANK(A1:A5,3.5)", g), 0.625)
  w6_assert_num(w6_eval("=RANK(3,A1:A5)", g), 3)
  w6_assert_err(w6_eval("=RANK(3,A1:A5,\"0\")", g), @value.XlError::Value)
  w6_assert_num(w6_eval("=STDEVP(1,2,3)", g), 0.816496580927726)
  w6_assert_num(w6_eval("=VARP(1,2,3)", g), 0.6666666666666666)
  w6_assert_num(w6_eval("=TDIST(2,10,2)", g), 0.0733880347707404)
  w6_assert_num(w6_eval("=CRITBINOM(1,0.5,0.5)", g), 1, tolerance=0)
  let eg = w6_grid([("A1", @value.Value::Err(@value.XlError::NA))])
  w6_assert_err(w6_eval("=MODE(A1,1,1)", eg), @value.XlError::NA)
  w6_assert_num(w6_eval("=ZTEST(A1:A5,2,1)", g), 0.012673659338734138)
}

///|
test "W6 paired tests honor reference filtering and unequal sample sizes" {
  let g = w6_grid([
    ("A1", @value.Value::Num(1)),
    ("A2", @value.Value::Num(2)),
    ("A3", @value.Value::Num(4)),
    ("A4", @value.Value::Num(8)),
    ("A5", @value.Value::Num(16)),
    ("B1", @value.Value::Num(2)),
    ("B2", @value.Value::Num(3)),
    ("B3", @value.Value::Num(5)),
    ("B4", @value.Value::Num(7)),
    ("B5", @value.Value::Num(11)),
  ])
  w6_assert_num(w6_eval("=COVAR(A1:A5,B1:B5)", g), 17.28)
  w6_assert_num(w6_eval("=FTEST({1,2,3,4},{2,4,6,8})", g), 0.28475697986529414)
  w6_assert_num(w6_eval("=TTEST(A1:A5,B1:B5,2,2)", g), 0.8542412435747972)
  w6_assert_num(w6_eval("=TTEST(A1:A5,B1:B5,2,3)", g), 0.8553371161484855)
  let pg = w6_grid([
    ("A1", @value.Value::Num(1)),
    ("A2", @value.Value::Text("x")),
    ("A3", @value.Value::Num(3)),
    ("A4", @value.Value::Num(5)),
    ("B1", @value.Value::Num(2)),
    ("B2", @value.Value::Num(4)),
    ("B3", @value.Value::Num(6)),
    ("B4", @value.Value::Num(8)),
  ])
  w6_assert_num(
    w6_eval("=TTEST(A1:A4,B1:B4,2,1)", pg),
    0.07282735005446928,
    tolerance=1.0e-14,
  )
}

///|
test "W6 chi-square test uses observed and expected contingency totals" {
  let g = @engine.new_grid()
  w6_assert_num(
    w6_eval("=CHITEST({12,18;27,43},{10,20;30,40})", g),
    0.2888443663464848,
  )
  w6_assert_num(
    w6_eval("=CHITEST({0,0;1,1},{10,20;30,40})", g),
    1.1154789151242314e-22,
    tolerance=1.0e-36,
  )
  w6_assert_num(
    w6_eval("=CHITEST({0,0},{1,1})", g),
    0.15729920705028513,
    tolerance=1.0e-15,
  )
  w6_assert_num(
    w6_eval("=CHITEST({1,2,3},{2,2,2})", g),
    0.6065306597126334,
    tolerance=1.0e-14,
  )
  w6_assert_num(
    w6_eval("=CHITEST({1;2;3},{3;2;1})", g),
    0.06948345122280154,
    tolerance=1.0e-14,
  )
}

///|
fn w6_database_grid() -> @engine.Grid {
  w6_grid([
    ("A1", @value.Value::Text("Region")),
    ("B1", @value.Value::Text("Product")),
    ("C1", @value.Value::Text("Sales")),
    ("D1", @value.Value::Text("Active")),
    ("A2", @value.Value::Text("East")),
    ("B2", @value.Value::Text("Apple")),
    ("C2", @value.Value::Num(10)),
    ("D2", @value.Value::Bool(true)),
    ("A3", @value.Value::Text("East")),
    ("B3", @value.Value::Text("Pear")),
    ("C3", @value.Value::Num(20)),
    ("D3", @value.Value::Bool(false)),
    ("A4", @value.Value::Text("West")),
    ("B4", @value.Value::Text("Apple")),
    ("C4", @value.Value::Num(30)),
    ("D4", @value.Value::Bool(true)),
    ("A5", @value.Value::Text("West")),
    ("B5", @value.Value::Text("Pear")),
    ("C5", @value.Value::Num(40)),
    ("D5", @value.Value::Bool(false)),
    ("A6", @value.Value::Text("North")),
    ("B6", @value.Value::Text("Apple")),
    ("C6", @value.Value::Num(50)),
    ("D6", @value.Value::Bool(true)),
    ("A7", @value.Value::Text("South")),
    ("B7", @value.Value::Text("Fig")),
    ("C7", @value.Value::Text("Pending")),
    ("D7", @value.Value::Bool(true)),
    ("E1", @value.Value::Text("Region")),
    ("E2", @value.Value::Text("East")),
  ])
}

///|
test "W6 database aggregates share criteria rows and columns" {
  let g = w6_database_grid()
  w6_assert_num(w6_eval("=DAVERAGE(A1:D7,\"Sales\",E1:E2)", g), 15)
  w6_assert_num(w6_eval("=DCOUNT(A1:D7,\"Sales\",E1:E2)", g), 2)
  w6_assert_num(w6_eval("=DCOUNTA(A1:D7,\"Sales\",E1:E2)", g), 2)
  w6_assert_num(w6_eval("=DMAX(A1:D7,\"Sales\",E1:E2)", g), 20)
  w6_assert_num(w6_eval("=DMIN(A1:D7,\"Sales\",E1:E2)", g), 10)
  w6_assert_num(w6_eval("=DPRODUCT(A1:D7,\"Sales\",E1:E2)", g), 200)
  w6_assert_num(w6_eval("=DSUM(A1:D7,\"Sales\",E1:E2)", g), 30)
  w6_assert_num(
    w6_eval("=DSTDEV(A1:D7,\"Sales\",E1:E2)", g),
    7.0710678118654755,
  )
  w6_assert_num(w6_eval("=DSTDEVP(A1:D7,\"Sales\",E1:E2)", g), 5)
  w6_assert_num(w6_eval("=DVAR(A1:D7,\"Sales\",E1:E2)", g), 50)
  w6_assert_num(w6_eval("=DVARP(A1:D7,\"Sales\",E1:E2)", g), 25)
  let dg = w6_database_grid()
  dg.cells["F1"] = @engine.Cell::Literal(@value.Value::Text("Product"))
  dg.cells["F2"] = @engine.Cell::Literal(@value.Value::Text("Apple"))
  w6_assert_num(w6_eval("=DGET(A1:D7,\"Sales\",E1:F2)", dg), 10)
  w6_assert_err(w6_eval("=DGET(A1:D7,\"Sales\",E1:E2)", g), @value.XlError::Num)
  g.cells["E2"] = @engine.Cell::Literal(@value.Value::Text("Nowhere"))
  w6_assert_err(
    w6_eval("=DGET(A1:D7,\"Sales\",E1:E3)", g),
    @value.XlError::Value,
  )
  g.cells["E2"] = @engine.Cell::Literal(@value.Value::Text("East"))
  g.cells["E3"] = @engine.Cell::Literal(@value.Value::Text("West"))
  w6_assert_err(w6_eval("=DGET(A1:D7,\"Sales\",E1:E3)", g), @value.XlError::Num)
  w6_assert_num(w6_eval("=DSUM(A1:D7,\"Sales\",E1:E3)", g), 100)
  let ng = w6_grid([
    ("A1", @value.Value::Text("Sales")),
    ("A2", @value.Value::Num(10)),
    ("A3", @value.Value::Num(40)),
    ("A4", @value.Value::Num(50)),
    ("C1", @value.Value::Text("Sales")),
    ("C2", @value.Value::Text(">40")),
  ])
  w6_assert_num(w6_eval("=DGET(A1:A4,\"Sales\",C1:D2)", ng), 50, tolerance=0)
}

///|
test "W6 local web text helpers encode URL XML and hyperlink labels" {
  let g = @engine.new_grid()
  w6_assert_text(
    w6_eval("=ENCODEURL(\"folder/100% ready#月相\")", g),
    "folder%2F100%25%20ready%23%E6%9C%88%E7%9B%B8",
  )
  w6_assert_text(
    w6_eval(
      "=FILTERXML(\"<root><item>alpha</item><item>beta</item></root>\",\"/root/item[2]\")",
      g,
    ),
    "beta",
  )
  w6_assert_num(
    w6_eval("=FILTERXML(\"<r><a>1</a><a>2</a></r>\",\"/r/a[2]\")", g),
    2,
  )
  w6_assert_text(
    w6_eval("=FILTERXML(\"<r><a><b>nested</b></a></r>\",\"/r/a/b\")", g),
    "nested",
  )
  w6_assert_text(
    w6_eval("=FILTERXML(\"<r><r>child</r></r>\",\"/r/r\")", g),
    "child",
  )
  w6_assert_err(
    w6_eval("=FILTERXML(\"<root><item>broken</root>\",\"/root/item\")", g),
    @value.XlError::Value,
  )
  w6_assert_text(
    w6_eval("=HYPERLINK(\"https://example.invalid/report\",\"Open report\")", g),
    "Open report",
  )
  w6_assert_err(
    w6_eval("=HYPERLINK(1/0,\"Broken target\")", g),
    @value.XlError::Div0,
  )
}

///|
test "TINV compatibility alias follows real Excel two-argument semantics" {
  let g = @engine.new_grid()
  w6_assert_num(
    w6_eval("=TINV(0.5,10)", g),
    0.6998120613124317,
    tolerance=1.0e-14,
  )
  w6_assert_num(
    w6_eval("=TINV(0.05,10)", g),
    2.2281388519862744,
    tolerance=1.0e-14,
  )
  w6_assert_num(w6_eval("=TINV(0.5,1)", g), 1.0, tolerance=1.0e-15)
  w6_assert_num(w6_eval("=TINV(1,10)", g), 0.0, tolerance=0.0)
  w6_assert_num(
    w6_eval("=TINV(1.1,10)", g),
    -0.12889018929327162,
    tolerance=1.0e-14,
  )
  w6_assert_num(
    w6_eval("=TINV(0.1,12.9)", g),
    1.7822875556493194,
    tolerance=1.0e-14,
  )
  w6_assert_err(w6_eval("=TINV(0,10)", g), @value.XlError::Num)
  w6_assert_err(w6_eval("=TINV(-0.1,10)", g), @value.XlError::Num)
  w6_assert_err(w6_eval("=TINV(0.05,0)", g), @value.XlError::Num)
  w6_assert_err(w6_eval("=TINV(\"abc\",10)", g), @value.XlError::Value)
}

///|
test "W6 host-dependent callbacks fail deterministically offline" {
  let g = @engine.new_grid()
  w6_assert_err(
    w6_eval("=CUBEKPIMEMBER(\"x\",\"y\",\"z\")", g),
    @value.XlError::Value,
  )
  w6_assert_err(w6_eval("=CUBEMEMBER(\"x\",\"y\")", g), @value.XlError::NA)
  w6_assert_err(
    w6_eval("=CUBERANKEDMEMBER(\"x\",\"y\",\"z\")", g),
    @value.XlError::NA,
  )
  w6_assert_err(w6_eval("=CUBESET(\"x\",\"y\")", g), @value.XlError::NA)
  w6_assert_err(w6_eval("=CUBESETCOUNT(\"x\")", g), @value.XlError::NA)
  w6_assert_err(w6_eval("=CUBEVALUE(\"x\")", g), @value.XlError::NA)
  w6_assert_err(w6_eval("=CALL(\"x\")", g), @value.XlError::Value)
  w6_assert_err(w6_eval("=REGISTER.ID(\"x\")", g), @value.XlError::Value)
  w6_assert_err(
    w6_eval("=CUBEMEMBERPROPERTY(CUBEMEMBER(\"x\",\"y\"),\"Name\")", g),
    @value.XlError::Value,
  )
  w6_assert_err(w6_eval("=RTD(\"x\",\"y\",\"z\")", g), @value.XlError::NA)
  w6_assert_err(w6_eval("=WEBSERVICE(\"x\")", g), @value.XlError::Value)
  w6_assert_err(w6_eval("=STOCKHISTORY(\"x\",\"y\")", g), @value.XlError::Value)
  w6_assert_err(
    w6_eval("=STOCKHISTORY(\"MSFT\",DATE(2024,1,2),DATE(2024,1,5))", g),
    @value.XlError::GettingData,
  )
  w6_assert_err(w6_eval("=IMAGE(\"x\")", g), @value.XlError::Value)
  w6_assert_err(
    w6_eval("=IMAGE(\"https://example.invalid/w6.png\")", g),
    @value.XlError::Blocked,
  )
  w6_assert_err(w6_eval("=GETPIVOTDATA(\"x\",\"y\")", g), @value.XlError::Ref)
}
