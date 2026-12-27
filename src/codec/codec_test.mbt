fn jparse(s : String) -> Json {
  try @json.parse(s) catch { _ => panic() }
}

// Blackbox tests live in their own package, so mirror the private JSON
// accessors from src/codec/json_helpers.mbt here.
fn jget(j : Json, name : String) -> Json? {
  match j {
    Object(m) => m.get(name)
    _ => None
  }
}

fn json_string_opt(j : Json) -> String? {
  match j {
    String(s) => Some(s)
    _ => None
  }
}

fn json_number_opt(j : Json) -> Double? {
  match j {
    Number(d, ..) => Some(d)
    _ => None
  }
}

fn json_array_opt(j : Json) -> Array[Json]? {
  match j {
    Array(a) => Some(a)
    _ => None
  }
}

fn json_bool_opt(j : Json) -> Bool? {
  match j {
    True => Some(true)
    False => Some(false)
    _ => None
  }
}

fn fget(j : Json, name : String) -> Json {
  match jget(j, name) {
    Some(v) => v
    None => panic()
  }
}

fn fstr(j : Json) -> String {
  match json_string_opt(j) {
    Some(v) => v
    None => panic()
  }
}

fn fnum(j : Json) -> Double {
  match json_number_opt(j) {
    Some(v) => v
    None => panic()
  }
}

fn fbool(j : Json) -> Bool {
  match json_bool_opt(j) {
    Some(v) => v
    None => panic()
  }
}

fn farr(j : Json) -> Array[Json] {
  match json_array_opt(j) {
    Some(v) => v
    None => panic()
  }
}

fn ok(s : String) -> Bool {
  match jget(jparse(s), "ok") {
    Some(j) => json_bool_opt(j) == Some(true)
    None => false
  }
}

fn first_value(s : String) -> Json {
  let results = farr(fget(jparse(s), "results"))
  fget(results[0], "value")
}

test "evaluate_json addr target" {
  let resp = evaluate_json(
    "{\"grid\":{\"A1\":2,\"A2\":3,\"B1\":{\"formula\":\"=A1*A2\"}},\"addr\":\"B1\"}",
  )
  assert_true(ok(resp))
  let v = first_value(resp)
  assert_eq(fstr(fget(v, "type")), "number")
  assert_eq(fnum(fget(v, "value")), 6.0)
}

test "evaluate_json formula target with coercion" {
  let resp = evaluate_json("{\"grid\":{},\"formula\":\"=SUM(\\\"3\\\",4)\"}")
  assert_true(ok(resp))
  assert_eq(fnum(fget(first_value(resp), "value")), 7.0)
}

test "evaluate_json recalc marks circular" {
  let resp = evaluate_json(
    "{\"grid\":{\"D1\":{\"formula\":\"=D1+1\"},\"D2\":{\"formula\":\"=D1+5\"}}}",
  )
  assert_true(ok(resp))
  let results = farr(fget(jparse(resp), "results"))
  assert_eq(results.length(), 2)
  let d1 = results[0]
  assert_eq(fstr(fget(d1, "target")), "D1")
  assert_eq(fnum(fget(fget(d1, "value"), "value")), 0.0)
  assert_eq(fbool(fget(d1, "circular")), true)
  let d2 = results[1]
  assert_eq(fnum(fget(fget(d2, "value"), "value")), 5.0)
  assert_eq(fbool(fget(d2, "circular")), false)
}

test "evaluate_json rejects bad input" {
  assert_false(ok(evaluate_json("not json")))
  let empty = evaluate_json("{\"grid\":{}}")
  assert_true(ok(empty))
  assert_eq(farr(fget(jparse(empty), "results")).length(), 0)
  assert_false(ok(evaluate_json("{\"grid\":{},\"formula\":\"=1+\"}")))
  assert_false(ok(evaluate_json("{\"grid\":{\"A0\":1}}")))
  assert_false(ok(evaluate_json("{\"grid\":{\"A1\":{\"error\":\"#BOGUS\"}}}")))
}

test "evaluate_json collects grid parse errors" {
  let resp = evaluate_json(
    "{\"grid\":{\"A1\":{\"formula\":\"=1+\"},\"A2\":{\"formula\":\"=A1+1\"}}}",
  )
  assert_true(ok(resp))
  let pes = farr(fget(jparse(resp), "parse_errors"))
  assert_eq(pes.length(), 1)
  assert_eq(fstr(fget(pes[0], "addr")), "A1")
}

fn corpus(records : String) -> Array[CaseRecord] {
  let j = jparse("{\"schema\":\"mooncalc-corpus/1\",\"records\":[" + records + "]}")
  match corpus_from_json(j) {
    Ok(rs) => rs
    Err(_) => panic()
  }
}

fn rec(id : String, formula : String, expected : String, tags : String) -> String {
  "{\"id\":\"" + id + "\",\"formula\":\"" + formula + "\",\"grid\":{},\"expected\":" +
  expected + ",\"tags\":[" + tags + "],\"source\":\"manual\"}"
}

test "grid codec preserves M11 reference contracts" {
  let input = "{\"A1\":1,\"S1!A1\":2,\"[Book.xlsx]Data!A1\":7," +
    "\"sheetOrder\":[\"S1\",\"S2\"],\"date1904\":true,\"referenceStyle\":\"r1c1\"," +
    "\"names\":{\"Rate\":\"S1!$A$1\",\"S1!Local\":\"$A$1\"}}"
  match grid_from_json(jparse(input)) {
    Ok(g) => {
      assert_eq(g.sheet_order, ["S1", "S2"])
      assert_true(g.date1904)
      assert_eq(g.reference_style, "r1c1")
      assert_eq(g.names["S1!LOCAL"], "$A$1")
      assert_true(g.cells.contains("[BOOK.XLSX]DATA!A1"))
    }
    Err(_) => panic()
  }
  let response = evaluate_json(
    "{\"grid\":{\"A1\":7,\"referenceStyle\":\"r1c1\"},\"formula\":\"=R1C1\"}",
  )
  assert_true(ok(response))
  assert_eq(fnum(fget(first_value(response), "value")), 7.0)
}

test "bench buckets classify diffs" {
  let records = corpus(
    rec("t1", "=1+1", "{\"type\":\"number\",\"value\":2}", "\"math\"") + "," +
    rec(
      "t2",
      "=0.1+0.2",
      "{\"type\":\"number\",\"value\":0.3}",
      "\"math\"",
    ) + "," +
    rec("t3", "=1+1", "{\"type\":\"text\",\"value\":\"2\"}", "\"math\"") + "," +
    rec("t4", "=1+", "{\"type\":\"number\",\"value\":0}", "\"math\""),
  )
  let rep = run_bench(records, 1.0e-9, 1.0e-6, None)
  assert_eq(rep.total, 4)
  assert_eq(rep.passed, 2)
  assert_eq(rep.buckets.get("match"), Some(1))
  // 0.1+0.2 = 0.30000000000000004 vs 0.3: within Excel's 15-digit
  // representation, so it passes in the dedicated bucket.
  assert_eq(rep.buckets.get("excel-precision"), Some(1))
  assert_eq(rep.buckets.get("type-mismatch"), Some(1))
  assert_eq(rep.buckets.get("parse-error"), Some(1))
  let report = report_to_json(rep)
  assert_eq(fnum(fget(report, "total")), 4.0)
  assert_eq(farr(fget(report, "failures")).length(), 2)
}

test "bench random property bucket checks actual spill shape" {
  let records = corpus(
    "{\"id\":\"r1\",\"formula\":\"=RANDARRAY(4)\",\"grid\":{}," +
    "\"expected\":{\"type\":\"blank\",\"value\":null},\"tags\":[\"randarray\"]," +
    "\"source\":\"manual\",\"anchor\":\"D4\"," +
    "\"array\":{\"kind\":\"dynamic\",\"anchor\":\"D4\",\"rows\":4,\"cols\":1}," +
    "\"property\":{\"kind\":\"random-range\",\"min\":0,\"max\":1," +
    "\"max_inclusive\":false,\"integer\":false,\"min_unique\":4}}" + "," +
    "{\"id\":\"r2\",\"formula\":\"=RANDARRAY(2)\",\"grid\":{}," +
    "\"expected\":{\"type\":\"blank\",\"value\":null},\"tags\":[\"randarray\"]," +
    "\"source\":\"manual\",\"anchor\":\"H4\"," +
    "\"array\":{\"kind\":\"dynamic\",\"anchor\":\"H4\",\"rows\":2,\"cols\":1}," +
    "\"property\":{\"kind\":\"random-range\",\"min\":2,\"max\":3," +
    "\"max_inclusive\":true,\"integer\":true,\"min_unique\":0}}",
  )
  let rep = run_bench(records, 1.0e-9, 1.0e-6, None)
  assert_eq(rep.total, 2)
  assert_eq(rep.passed, 1)
  assert_eq(rep.buckets.get("random-property"), Some(1))
  assert_eq(rep.buckets.get("random-property-mismatch"), Some(1))
}

test "bench rejects random properties on deterministic formulas" {
  let records = corpus(
    "{\"id\":\"fake-random\",\"formula\":\"=IF(\\\"RAND(\\\"=\\\"x\\\",0,T.INV.2T(0.05,10))\",\"grid\":{}," +
    "\"expected\":{\"type\":\"blank\",\"value\":null},\"tags\":[\"tinv\"]," +
    "\"source\":\"manual\",\"anchor\":\"J1\"," +
    "\"property\":{\"kind\":\"random-range\",\"min\":0,\"max\":1000," +
    "\"max_inclusive\":true,\"integer\":false,\"min_unique\":0}}",
  )
  let rep = run_bench(records, 1.0e-9, 1.0e-6, None)
  assert_eq(rep.total, 1)
  assert_eq(rep.passed, 0)
  assert_eq(rep.buckets.get("random-property-mismatch"), Some(1))
}

test "bench tolerances require matching formulas and unshadowed random calls" {
  let records = corpus(
    "{\"id\":\"fake-rate\",\"formula\":\"=SUM(A1:A2)\",\"grid\":{\"A1\":1,\"A2\":2}," +
    "\"expected\":{\"type\":\"number\",\"value\":3.000000005},\"tags\":[\"RATE\"],\"source\":\"manual\"}," +
    "{\"id\":\"fake-clock\",\"formula\":\"=SUM(A1:A2)\",\"grid\":{\"A1\":1,\"A2\":2}," +
    "\"expected\":{\"type\":\"number\",\"value\":3.0000005},\"tags\":[\"clock\"],\"source\":\"manual\"}," +
    "{\"id\":\"shadow-random\",\"formula\":\"=RAND()+SUM(A1:A2)\",\"grid\":{\"A1\":1,\"A2\":2}," +
    "\"names\":{\"RAND\":\"=0.4\"},\"expected\":{\"type\":\"blank\",\"value\":null}," +
    "\"property\":{\"kind\":\"random-range\",\"min\":0,\"max\":4,\"max_inclusive\":false," +
    "\"integer\":false,\"min_unique\":0},\"source\":\"manual\"}",
  )
  let rep = run_bench(records, 1.0e-9, 1.0e-6, None)
  assert_eq(rep.total, 3)
  assert_eq(rep.passed, 0)
  assert_eq(rep.buckets.get("financial-solver-tolerance"), None)
  assert_eq(rep.buckets.get("clock-tolerance"), None)
  assert_eq(rep.buckets.get("random-property"), None)
}

test "bench clock tolerance and filter" {
  let records = corpus(
    "{\"id\":\"c1\",\"formula\":\"=NOW()\",\"grid\":{},\"now\":46340.5," +
    "\"expected\":{\"type\":\"number\",\"value\":46340.5000001}," +
    "\"tags\":[\"clock\"],\"source\":\"manual\"}" + "," +
    rec("m1", "=1+1", "{\"type\":\"number\",\"value\":2}", "\"math\""),
  )
  let rep = run_bench(records, 1.0e-9, 1.0e-6, None)
  assert_eq(rep.passed, 2)
  assert_eq(rep.buckets.get("clock-tolerance"), Some(1))
  let filtered = run_bench(records, 1.0e-9, 1.0e-6, Some("math"))
  assert_eq(filtered.total, 1)
}

test "bench value-mismatch, error match, and source split" {
  let records = corpus(
    rec("v1", "=1+1", "{\"type\":\"number\",\"value\":3}", "\"math\"") + "," +
    rec("e1", "=1/0", "{\"type\":\"error\",\"value\":\"#DIV/0!\"}", "\"error\"") + "," +
    "{\"id\":\"x1\",\"formula\":\"=2*3\",\"grid\":{},\"expected\":{\"type\":\"number\",\"value\":6}," +
    "\"tags\":[\"math\"],\"source\":\"excel-desktop\"}",
  )
  let rep = run_bench(records, 1.0e-9, 1.0e-6, None)
  assert_eq(rep.total, 3)
  assert_eq(rep.passed, 2)
  assert_eq(rep.buckets.get("value-mismatch"), Some(1))
  assert_eq(rep.buckets.get("match"), Some(2))
  match rep.by_source.get("manual") {
    Some((t, p)) => {
      assert_eq(t, 2)
      assert_eq(p, 1)
    }
    None => panic()
  }
  match rep.by_source.get("excel-desktop") {
    Some((t, p)) => {
      assert_eq(t, 1)
      assert_eq(p, 1)
    }
    None => panic()
  }
}

test "bench financial solver bucket is whitelisted and absolutely bounded" {
  let tags = ["RATE", "IRR", "XIRR", "YIELD", "ODDFYIELD", "CUMIPMT", "CUMPRINC"]
  let args = [
    "RATE(1,0,1)", "IRR({-1,1})", "XIRR({-1,1},{0,365})",
    "YIELD(1,2,0.1,100,100)", "ODDFYIELD(1,2,1,3,0.1,99,100)",
    "CUMIPMT(0.1,1,1,1)", "CUMPRINC(0.1,1,1,1)",
  ]
  let mut records_text = ""
  for index, tag in tags {
    if records_text != "" {
      records_text += ","
    }
    records_text += rec("fin-" + tag, "=1+IFERROR(" + args[index] + ",0)*0", "{\"type\":\"number\",\"value\":1.000000005}", "\"" + tag + "\"")
  }
  records_text += "," +
    rec("fin-outside", "=1", "{\"type\":\"number\",\"value\":1.00000002}", "\"RATE\"") + "," +
    rec("fin-nonlist", "=1", "{\"type\":\"number\",\"value\":1.000000005}", "\"PMT\"")
  let rep = run_bench(corpus(records_text), 1.0e-9, 1.0e-6, None)
  assert_eq(rep.total, 9)
  assert_eq(rep.passed, 0)
  assert_eq(rep.buckets.get("financial-solver-tolerance"), None)
  assert_eq(rep.buckets.get("value-mismatch"), Some(9))
}

test "bench financial tolerance requires a sole solver call" {
  let records = corpus(
    rec("fin-direct", "=RATE(10,-100,1000,0,0,0)", "{\"type\":\"number\",\"value\":0.000000004803664829270744}", "\"rate\""),
  )
  let rep = run_bench(records, 1.0e-9, 1.0e-6, None)
  assert_eq(rep.passed, 1)
  assert_eq(rep.buckets.get("financial-solver-tolerance"), Some(1))
}

test "bench eligibility rejects quoted names dead random branches and unrelated clocks" {
  let records = corpus(
    "{\"id\":\"quoted-rate\",\"formula\":\"='RATE('!A1\",\"grid\":{\"'RATE('!A1\":0.000000005}," +
    "\"expected\":{\"type\":\"number\",\"value\":0},\"tags\":[\"RATE\"],\"source\":\"manual\"}," +
    "{\"id\":\"dead-random\",\"formula\":\"=IF(RAND()<0,0,SUM(A1:A2))\",\"grid\":{\"A1\":1,\"A2\":2}," +
    "\"expected\":{\"type\":\"blank\",\"value\":null},\"tags\":[\"rand\"],\"source\":\"manual\"," +
    "\"property\":{\"kind\":\"random-range\",\"min\":0,\"max\":100,\"max_inclusive\":true," +
    "\"integer\":false,\"min_unique\":0}}," +
    "{\"id\":\"unrelated-clock\",\"formula\":\"=SUM(B1:B2)\",\"grid\":{\"B1\":1,\"B2\":2.0000005," +
    "\"Z1\":{\"formula\":\"=NOW()\"}},\"now\":46000,\"expected\":{\"type\":\"number\",\"value\":3}," +
    "\"tags\":[\"clock\"],\"source\":\"manual\"}," +
    "{\"id\":\"dead-clock\",\"formula\":\"=NOW()*0+SUM(A1:A2)\",\"grid\":{\"A1\":1,\"A2\":2}," +
    "\"now\":46000,\"expected\":{\"type\":\"number\",\"value\":3.0000005}," +
    "\"tags\":[\"clock\"],\"source\":\"manual\"}," +
    "{\"id\":\"ifna-random\",\"formula\":\"=IFNA(SUM(A1:A2),RAND())\",\"grid\":{\"A1\":1,\"A2\":2}," +
    "\"expected\":{\"type\":\"blank\",\"value\":null},\"tags\":[\"rand\"],\"source\":\"manual\"," +
    "\"property\":{\"kind\":\"random-range\",\"min\":3,\"max\":3,\"max_inclusive\":true," +
    "\"integer\":false,\"min_unique\":0}}," +
    "{\"id\":\"imfake\",\"formula\":\"=IMFAKE\",\"grid\":{\"names\":{\"IMFAKE\":\"\\\"1+2i\\\"\"}}," +
    "\"expected\":{\"type\":\"text\",\"value\":\"1.0000000000001+2i\"},\"tags\":[],\"source\":\"manual\"}," +
    "{\"id\":\"cancelled-clock\",\"formula\":\"=(NOW()-NOW())+SUM(A1:A2)\",\"grid\":{\"A1\":1,\"A2\":2}," +
    "\"now\":46000,\"expected\":{\"type\":\"number\",\"value\":3.0000005}," +
    "\"tags\":[\"clock\"],\"source\":\"manual\"}," +
    "{\"id\":\"zero-random\",\"formula\":\"=RAND()*0+SUM(A1:A2)\",\"grid\":{\"A1\":1,\"A2\":2}," +
    "\"expected\":{\"type\":\"blank\",\"value\":null},\"tags\":[\"rand\"],\"source\":\"manual\"," +
    "\"property\":{\"kind\":\"random-range\",\"min\":3,\"max\":3,\"max_inclusive\":true," +
    "\"integer\":false,\"min_unique\":0}}," +
    "{\"id\":\"wrapped-zero-random\",\"formula\":\"=SUM(A1:A2)+RAND()*N(\\\"0\\\")\",\"grid\":{\"A1\":1,\"A2\":2}," +
    "\"expected\":{\"type\":\"blank\",\"value\":null},\"tags\":[\"rand\"],\"source\":\"manual\"," +
    "\"property\":{\"kind\":\"random-range\",\"min\":0,\"max\":100,\"max_inclusive\":true," +
    "\"integer\":false,\"min_unique\":0}}," +
    "{\"id\":\"wrapped-zero-clock\",\"formula\":\"=SUM(A1:A2)+NOW()*N(\\\"0\\\")\",\"grid\":{\"A1\":1,\"A2\":2}," +
    "\"now\":46000,\"expected\":{\"type\":\"number\",\"value\":3.0000005},\"tags\":[\"clock\"],\"source\":\"manual\"}," +
    "{\"id\":\"unary-clock-cancel\",\"formula\":\"=SUM(A1:A2)+NOW()-+NOW()\",\"grid\":{\"A1\":1,\"A2\":2}," +
    "\"now\":46000,\"expected\":{\"type\":\"number\",\"value\":3.0000005},\"tags\":[\"clock\"],\"source\":\"manual\"}," +
    "{\"id\":\"projected-random\",\"formula\":\"=TYPE(RAND())+SUM(A1:A2)\",\"grid\":{\"A1\":1,\"A2\":2}," +
    "\"expected\":{\"type\":\"blank\",\"value\":null},\"tags\":[\"rand\"],\"source\":\"manual\"," +
    "\"property\":{\"kind\":\"random-range\",\"min\":0,\"max\":100,\"max_inclusive\":true," +
    "\"integer\":false,\"min_unique\":0}}," +
    "{\"id\":\"count-random\",\"formula\":\"=COUNT(RAND())\",\"grid\":{}," +
    "\"expected\":{\"type\":\"blank\",\"value\":null},\"tags\":[\"rand\"],\"source\":\"manual\"," +
    "\"property\":{\"kind\":\"random-range\",\"min\":0,\"max\":1,\"max_inclusive\":true," +
    "\"integer\":false,\"min_unique\":0}}," +
    "{\"id\":\"count-clock\",\"formula\":\"=COUNT(NOW())\",\"grid\":{},\"now\":46000," +
    "\"expected\":{\"type\":\"number\",\"value\":1.0000005},\"tags\":[\"clock\"],\"source\":\"manual\"}," +
    "{\"id\":\"len-t-random\",\"formula\":\"=SUM(A1:A2)+LEN(T(RAND()))\",\"grid\":{\"A1\":1,\"A2\":2}," +
    "\"expected\":{\"type\":\"blank\",\"value\":null},\"tags\":[\"rand\"],\"source\":\"manual\"," +
    "\"property\":{\"kind\":\"random-range\",\"min\":3,\"max\":3,\"max_inclusive\":true," +
    "\"integer\":false,\"min_unique\":0}}," +
    "{\"id\":\"len-t-clock\",\"formula\":\"=SUM(A1:A2)+LEN(T(NOW()))\",\"grid\":{\"A1\":1,\"A2\":2},\"now\":46000," +
    "\"expected\":{\"type\":\"number\",\"value\":3.0000005},\"tags\":[\"clock\"],\"source\":\"manual\"}," +
    "{\"id\":\"let-random-unused\",\"formula\":\"=LET(x,RAND(),1+2)\",\"grid\":{}," +
    "\"expected\":{\"type\":\"blank\",\"value\":null},\"tags\":[\"rand\"],\"source\":\"manual\"," +
    "\"property\":{\"kind\":\"random-range\",\"min\":-100,\"max\":100,\"max_inclusive\":true," +
    "\"integer\":false,\"min_unique\":0}}," +
    "{\"id\":\"let-random-used\",\"formula\":\"=LET(x,RAND(),x)\",\"grid\":{}," +
    "\"expected\":{\"type\":\"blank\",\"value\":null},\"tags\":[\"rand\"],\"source\":\"manual\"," +
    "\"property\":{\"kind\":\"random-range\",\"min\":0,\"max\":1,\"max_inclusive\":false," +
    "\"integer\":false,\"min_unique\":0}}," +
    "{\"id\":\"let-clock-unused\",\"formula\":\"=LET(x,NOW(),1+2)\",\"grid\":{},\"now\":46000," +
    "\"expected\":{\"type\":\"number\",\"value\":3.0000005},\"tags\":[\"clock\"],\"source\":\"manual\"}," +
    "{\"id\":\"isomitted-random\",\"formula\":\"=SUM(--ISOMITTED(RAND()),1)\",\"grid\":{}," +
    "\"expected\":{\"type\":\"blank\",\"value\":null},\"tags\":[\"rand\"],\"source\":\"manual\"," +
    "\"property\":{\"kind\":\"random-range\",\"min\":0,\"max\":100,\"max_inclusive\":true," +
    "\"integer\":false,\"min_unique\":0}}," +
    "{\"id\":\"isomitted-clock\",\"formula\":\"=--ISOMITTED(NOW())\",\"grid\":{},\"now\":45000," +
    "\"expected\":{\"type\":\"number\",\"value\":0.0000000001},\"tags\":[\"clock\"],\"source\":\"manual\"}," +
    "{\"id\":\"one-power-random\",\"formula\":\"=SUM(1^RAND(),1)\",\"grid\":{}," +
    "\"expected\":{\"type\":\"blank\",\"value\":null},\"tags\":[\"rand\"],\"source\":\"manual\"," +
    "\"property\":{\"kind\":\"random-range\",\"min\":0,\"max\":100,\"max_inclusive\":true," +
    "\"integer\":false,\"min_unique\":0}}," +
    "{\"id\":\"power-one-clock\",\"formula\":\"=POWER(1,NOW())\",\"grid\":{},\"now\":45000," +
    "\"expected\":{\"type\":\"number\",\"value\":1.0000001},\"tags\":[\"clock\"],\"source\":\"manual\"}",
  )
  let rep = run_bench(records, 1.0e-9, 1.0e-6, None)
  assert_eq(rep.total, 23)
  assert_eq(rep.passed, 0)
  assert_eq(rep.buckets.get("financial-solver-tolerance"), None)
  assert_eq(rep.buckets.get("clock-tolerance"), None)
  assert_eq(rep.buckets.get("complex-precision"), None)
  assert_eq(rep.buckets.get("random-property"), None)
  assert_eq(rep.buckets.get("random-property-mismatch"), Some(11))
}

test "registry arity errors do not panic and scoped clocks stay deterministic" {
  for formula in ["=BINOM.DIST(0,1,0.5)", "=PROB({0},{1})"] {
    let value = first_value(evaluate_json("{\"grid\":{},\"formula\":\"" + formula + "\"}"))
    assert_eq(fstr(fget(value, "type")), "error")
    assert_eq(fstr(fget(value, "value")), "#VALUE!")
  }
  let records = corpus(
    rec("binom-arity", "=BINOM.DIST(0,1,0.5)", "{\"type\":\"error\",\"value\":\"#VALUE!\"}", "\"binom\"") + "," +
    rec("prob-arity", "=PROB({0},{1})", "{\"type\":\"error\",\"value\":\"#VALUE!\"}", "\"prob\"") + "," +
    "{\"id\":\"scoped-clock\",\"formula\":\"=S1!CLOCK\",\"grid\":{\"names\":{\"CLOCK\":\"=NOW()\",\"S1!CLOCK\":\"=2\"}},\"now\":46000,\"expected\":{\"type\":\"number\",\"value\":2.0000005},\"tags\":[\"clock\"],\"source\":\"manual\"}," +
    "{\"id\":\"cross-sheet-clock\",\"formula\":\"=S1!A1\",\"grid\":{\"S1!A1\":{\"formula\":\"=A1\"},\"A1\":{\"formula\":\"=NOW()\"}},\"now\":46000,\"expected\":{\"type\":\"number\",\"value\":0.0000005},\"tags\":[\"clock\"],\"source\":\"manual\"}",
  )
  let rep = run_bench(records, 1.0e-9, 1.0e-6, None)
  assert_eq(rep.total, 4)
  assert_eq(rep.passed, 2)
  assert_eq(rep.buckets.get("clock-tolerance"), None)
}

test "clock tolerance rejects dead branches and mixed arrays" {
  let records = corpus(
    "{\"id\":\"if-dead\",\"formula\":\"=IF(TRUE,SUM(A1:A2),NOW())\",\"grid\":{\"A1\":1,\"A2\":2},\"now\":46000,\"expected\":{\"type\":\"number\",\"value\":3.0000005},\"tags\":[\"clock\"],\"source\":\"manual\"}," +
    "{\"id\":\"ifs-dead\",\"formula\":\"=IFS(TRUE,SUM(A1:A2),TRUE,TODAY())\",\"grid\":{\"A1\":1,\"A2\":2},\"now\":46000,\"expected\":{\"type\":\"number\",\"value\":3.0000005},\"tags\":[\"clock\"],\"source\":\"manual\"}," +
    "{\"id\":\"choose-dead\",\"formula\":\"=CHOOSE(1,SUM(A1:A2),NOW())\",\"grid\":{\"A1\":1,\"A2\":2},\"now\":46000,\"expected\":{\"type\":\"number\",\"value\":3.0000005},\"tags\":[\"clock\"],\"source\":\"manual\"}," +
    "{\"id\":\"switch-dead\",\"formula\":\"=SWITCH(1,1,SUM(A1:A2),NOW())\",\"grid\":{\"A1\":1,\"A2\":2},\"now\":46000,\"expected\":{\"type\":\"number\",\"value\":3.0000005},\"tags\":[\"clock\"],\"source\":\"manual\"}," +
    "{\"id\":\"mixed-array\",\"formula\":\"={1,NOW()}\",\"grid\":{},\"now\":46000,\"expected\":{\"type\":\"range\",\"rows\":1,\"cols\":2,\"values\":[{\"type\":\"number\",\"value\":1.0000005},{\"type\":\"number\",\"value\":46000}]},\"tags\":[\"clock\"],\"source\":\"manual\",\"array\":{\"kind\":\"dynamic\",\"anchor\":\"A1\",\"rows\":1,\"cols\":2}}",
  )
  let rep = run_bench(records, 1.0e-9, 1.0e-6, None)
  assert_eq(rep.total, 5)
  assert_eq(rep.passed, 0)
  assert_eq(rep.buckets.get("clock-tolerance"), None)
}

test "complex tolerance preserves pure imaginary components" {
  let records = corpus(
    rec("imaginary-as-real", "=IMSUM(\\\"2i\\\",\\\"2i\\\")", "{\"type\":\"text\",\"value\":\"4\"}", "\"imsum\"") + "," +
    rec("imaginary-equivalent", "=IMSUM(\\\"2j\\\",\\\"2j\\\")", "{\"type\":\"text\",\"value\":\"0+4j\"}", "\"imsum\""),
  )
  let rep = run_bench(records, 1.0e-9, 1.0e-6, None)
  assert_eq(rep.total, 2)
  assert_eq(rep.passed, 1)
  assert_eq(rep.buckets.get("complex-precision"), Some(1))
  assert_eq(rep.buckets.get("value-mismatch"), Some(1))
}

test "bench bessel legacy bucket is whitelisted and relatively bounded" {
  let records = corpus(
    rec("bessel-i", "=BESSELI(1,0)", "{\"type\":\"number\",\"value\":1.2660658480342601}", "\"besseli\"") + "," +
    rec("bessel-j", "=BESSELJ(0,0)", "{\"type\":\"number\",\"value\":1.00000000283141}", "\"besselj\"") + "," +
    rec("bessel-k", "=BESSELK(1,2)", "{\"type\":\"number\",\"value\":1.6248388844172295}", "\"besselk\"") + "," +
    rec("bessel-y", "=BESSELY(0.5,0)", "{\"type\":\"number\",\"value\":-0.44451873376270784}", "\"bessely\"") + "," +
    rec("bessel-outside", "=BESSELJ(0,0)", "{\"type\":\"number\",\"value\":1.00001}", "\"besselj\"") + "," +
    rec("bessel-nested", "=1+BESSELJ(0,0)*0", "{\"type\":\"number\",\"value\":1.00001}", "\"besselj\"") + "," +
    rec("bessel-unrelated", "=1", "{\"type\":\"number\",\"value\":1.00001}", "\"besselj\""),
  )
  let rep = run_bench(records, 1.0e-9, 1.0e-6, None)
  assert_eq(rep.total, 7)
  assert_eq(rep.passed, 4)
  assert_eq(rep.buckets.get("bessel-legacy-approximation"), Some(4))
  assert_eq(rep.buckets.get("value-mismatch"), Some(3))
}

///|
test "corpus decode validates schema and fields" {
  match corpus_from_json(jparse("{\"schema\":\"other/1\",\"records\":[]}")) {
    Err(_) => ()
    Ok(_) => panic()
  }
  match corpus_from_json(
    jparse("{\"schema\":\"mooncalc-corpus/1\",\"records\":[{\"id\":\"x\"}]}"),
  ) {
    Err(_) => ()
    Ok(_) => panic()
  }
}
test "codec rejects overflowing and oversized array shapes" {
  let inputs = [
    "{\"schema\":\"mooncalc-corpus/1\",\"records\":[{\"id\":\"range-overflow\",\"formula\":\"=1\",\"grid\":{},\"expected\":{\"type\":\"range\",\"rows\":65536,\"cols\":65536,\"values\":[]},\"tags\":[],\"source\":\"manual\"}]}",
    "{\"schema\":\"mooncalc-corpus/1\",\"records\":[{\"id\":\"array-overflow\",\"formula\":\"=1\",\"grid\":{},\"expected\":{\"type\":\"number\",\"value\":1},\"tags\":[],\"source\":\"manual\",\"array\":{\"kind\":\"dynamic\",\"anchor\":\"A1\",\"rows\":65536,\"cols\":65536}}]}",
    "{\"schema\":\"mooncalc-corpus/1\",\"records\":[{\"id\":\"setup-overflow\",\"formula\":\"=1\",\"grid\":{},\"expected\":{\"type\":\"number\",\"value\":1},\"tags\":[],\"source\":\"manual\",\"setupArrays\":[{\"kind\":\"cse\",\"anchor\":\"A1\",\"formula\":\"=1\",\"rows\":65536,\"cols\":65536}]}]}",
  ]
  for input in inputs {
    match corpus_from_json(jparse(input)) {
      Err(_) => ()
      Ok(_) => panic()
    }
  }
}

test "corpus rejects invalid iteration resource bounds" {
  let settings = ["{\"max_iterations\":0,\"max_change\":0.001}",
    "{\"max_iterations\":32768,\"max_change\":0.001}",
    "{\"max_iterations\":100,\"max_change\":0}",
    "{\"max_iterations\":100,\"max_change\":-1}"]
  for iter in settings {
    let input = "{\"schema\":\"mooncalc-corpus/1\",\"records\":[{\"id\":\"bad-iter\",\"formula\":\"=1\",\"grid\":{},\"expected\":{\"type\":\"number\",\"value\":1},\"tags\":[],\"source\":\"manual\",\"iter\":" + iter + "}]}"
    match corpus_from_json(jparse(input)) {
      Err(_) => ()
      Ok(_) => panic()
    }
  }
}

test "non-finite numbers serialize as Excel errors" {
  let value = @codec.value_to_json(@value.Value::Num(0.0 / 0.0))
  assert_eq(fstr(fget(value, "type")), "error")
  assert_eq(fstr(fget(value, "value")), "#NUM!")
}

test "strip_utf8_bom accepts Excel BOM and plain text" {
  let plain = "{\"schema\":\"mooncalc-corpus/1\",\"records\":[]}"
  assert_eq(strip_utf8_bom("\u{FEFF}" + plain), plain)
  assert_eq(strip_utf8_bom(plain), plain)
  assert_eq(strip_utf8_bom(""), "")
}

test "corpus: iter field decode" {
  let text = "{\"schema\":\"mooncalc-corpus/1\",\"records\":[{\"id\":\"x\",\"formula\":\"=A1\",\"grid\":{},\"expected\":{\"type\":\"number\",\"value\":1},\"tags\":[],\"source\":\"excel-desktop\",\"notes\":\"\",\"iter\":{\"max_iterations\":100,\"max_change\":0.001}}]}"
  let j = jparse(text)
  match corpus_from_json(j) {
    Ok(rs) => {
      match rs[0].iter {
        Some(it) => {
          assert_eq(it.max_iterations, 100)
          assert_eq(it.max_change, 0.001)
        }
        None => panic()
      }
    }
    Err(_) => panic()
  }
}

test "recalc_incremental_json: init, dirty closure, reset" {
  let init_req = "{\"grid\":{\"A1\":1,\"B1\":{\"formula\":\"=A1*2\"},\"C1\":{\"formula\":\"=B1+1\"},\"E1\":{\"formula\":\"=7*7\"}},\"reset\":true}"
  let (resp1, state1) = recalc_incremental_json(init_req, None)
  assert_true(ok(resp1))
  let inc1 = fget(jparse(resp1), "incremental")
  assert_eq(fbool(fget(inc1, "full")), true)
  assert_eq(farr(fget(inc1, "recomputed")).length(), 3)
  let edit_req = "{\"grid\":{\"A1\":5,\"B1\":{\"formula\":\"=A1*2\"},\"C1\":{\"formula\":\"=B1+1\"},\"E1\":{\"formula\":\"=7*7\"}},\"changed\":[\"A1\"]}"
  let (resp2, state2) = recalc_incremental_json(edit_req, state1)
  assert_true(ok(resp2))
  let inc2 = fget(jparse(resp2), "incremental")
  assert_eq(fbool(fget(inc2, "full")), false)
  let rec2 = farr(fget(inc2, "recomputed"))
  assert_eq(rec2.length(), 2)
  assert_eq(fstr(rec2[0]), "B1")
  assert_eq(fstr(rec2[1]), "C1")
  let full = evaluate_json(
    "{\"grid\":{\"A1\":5,\"B1\":{\"formula\":\"=A1*2\"},\"C1\":{\"formula\":\"=B1+1\"},\"E1\":{\"formula\":\"=7*7\"}}}",
  )
  assert_eq(
    fget(jparse(resp2), "results").stringify(),
    fget(jparse(full), "results").stringify(),
  )
  let (resp3, _) = recalc_incremental_json(init_req, state2)
  assert_eq(
    fbool(fget(fget(jparse(resp3), "incremental"), "full")),
    true,
  )
  let (resp4, _) = recalc_incremental_json(
    "{\"grid\":{\"A1\":1,\"B1\":{\"formula\":\"=A1\"}}}",
    None,
  )
  assert_true(ok(resp4))
  assert_eq(
    fbool(fget(fget(jparse(resp4), "incremental"), "full")),
    true,
  )
}

test "recalc_incremental_json: cycle fallback and bad input" {
  let (_, state) = recalc_incremental_json(
    "{\"grid\":{\"A1\":1,\"B1\":{\"formula\":\"=A1\"}},\"reset\":true}",
    None,
  )
  let (resp, state2) = recalc_incremental_json(
    "{\"grid\":{\"A1\":1,\"B1\":{\"formula\":\"=B1\"}},\"changed\":[\"B1\"]}",
    state,
  )
  assert_true(ok(resp))
  assert_eq(
    fbool(fget(fget(jparse(resp), "incremental"), "full")),
    true,
  )
  let (bad, state3) = recalc_incremental_json("not json", state2)
  assert_false(ok(bad))
  assert_true(state3 is Some(_))
  let (bad2, _) = recalc_incremental_json(
    "{\"grid\":{\"A1\":1},\"changed\":[\"A0\"]}",
    state3,
  )
  assert_false(ok(bad2))
}

test "m8: qualified grid keys, cross-sheet addr and record names" {
  let resp = evaluate_json(
    "{\"grid\":{\"DATA!A1\":5,\"DATA!B1\":{\"formula\":\"=A1*2\"}},\"addr\":\"Data!B1\"}",
  )
  assert_true(ok(resp))
  assert_eq(fnum(fget(first_value(resp), "value")), 10.0)
  let named = evaluate_json(
    "{\"grid\":{\"DATA!A1\":0.07,\"names\":{\"Rate\":\"Data!$A$1\"}},\"formula\":\"=Rate\"}",
  )
  assert_true(ok(named))
  assert_eq(fnum(fget(first_value(named), "value")), 0.07)
  let rec = record_from_json(jparse(
    "{\"id\":\"refs-names-0001\",\"formula\":\"=Rate\",\"grid\":{\"DATA!A1\":0.07},\"names\":{\"Rate\":\"Data!$A$1\"},\"expected\":{\"type\":\"number\",\"value\":0.07},\"tags\":[\"names\"],\"source\":\"excel-desktop\"}",
  ))
  match rec {
    Ok(r) => {
      assert_eq(r.names["RATE"], "Data!$A$1")
      assert_eq(r.grid.names["RATE"], "Data!$A$1")
      inspect(r.grid.cells["DATA!A1"], content="Literal(Num(0.07))")
    }
    Err(_) => panic()
  }
}

test "m8: explain and incremental accept qualified addresses" {
  let ex = explain_json(
    "{\"grid\":{\"DATA!A1\":{\"formula\":\"=1/0\"},\"B1\":{\"formula\":\"=Data!A1+1\"}},\"addr\":\"B1\"}",
  )
  assert_true(ok(ex))
  assert_true(farr(fget(jparse(ex), "sources")).length() > 0)
  let (inc, _) = recalc_incremental_json(
    "{\"grid\":{\"DATA!A1\":2,\"B1\":{\"formula\":\"=Data!A1+1\"}}}",
    None,
  )
  assert_true(ok(inc))
  let (inc2, st) = recalc_incremental_json(
    "{\"grid\":{\"DATA!A1\":3,\"B1\":{\"formula\":\"=Data!A1+1\"}},\"changed\":[\"data!a1\"]}",
    None,
  )
  assert_true(ok(inc2))
  let (inc3, _) = recalc_incremental_json(
    "{\"grid\":{\"DATA!A1\":4,\"B1\":{\"formula\":\"=Data!A1+1\"}},\"changed\":[\"DATA!A1\"]}",
    st,
  )
  assert_true(ok(inc3))
  assert_eq(
    fbool(fget(fget(jparse(inc3), "incremental"), "full")),
    false,
  )
  assert_false(ok(explain_json(
    "{\"grid\":{},\"addr\":\"Data!SUM(A1)\"}",
  )))
}
