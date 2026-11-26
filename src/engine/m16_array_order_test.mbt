///|
test "dynamic anchors topologically order reverse and cross-sheet chains" {
  let g = @engine.new_grid()
  let layout = @engine.new_array_layout()
  layout.set_dynamic("A1", "=B1#+1")
  layout.set_dynamic("B1", "=C1#+1")
  layout.set_dynamic("C1", "=SEQUENCE(2)")
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_num(out.cells["A1"].value, 3.0)
  assert_num(out.values["A2"], 4.0)

  let cross = @engine.new_grid()
  cross.sheet_order = ["HOST", "DATA"]
  let cross_layout = @engine.new_array_layout()
  cross_layout.set_dynamic("HOST!A1", "=DATA!Z1#+1")
  cross_layout.set_dynamic("DATA!Z1", "=SEQUENCE(2)")
  let cross_out = @engine.recalc_arrays(cross, cross_layout, { now: None, })
  assert_num(cross_out.cells["HOST!A1"].value, 2.0)
  assert_num(cross_out.values["HOST!A2"], 3.0)
}

///|
test "CSE and dynamic anchors share one dependency graph" {
  let g = @engine.new_grid()
  g.cells["F1"] = @engine.Cell::Formula("=SUM(A1#)")
  let layout = @engine.new_array_layout()
  layout.set_dynamic("A1", "=SEQUENCE(2)")
  layout.set_cse("D1", "=F1+1", 1, 2)
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_num(out.values["D1"], 4.0)
  assert_num(out.values["E1"], 4.0)

  let g2 = @engine.new_grid()
  let layout2 = @engine.new_array_layout()
  layout2.set_dynamic("A1", "=SUM(D1:E1)")
  layout2.set_cse("D1", "={1,2}", 1, 2)
  let out2 = @engine.recalc_arrays(g2, layout2, { now: None, })
  assert_num(out2.cells["A1"].value, 3.0)
}

///|
test "spill followers and cycles follow Excel array defaults" {
  let follower = @engine.new_array_layout()
  follower.set_dynamic("A1", "=B2+1")
  follower.set_dynamic("B1", "=SEQUENCE(2)")
  let follower_out = @engine.recalc_arrays(@engine.new_grid(), follower, { now: None, })
  assert_num(follower_out.cells["A1"].value, 3.0)

  let cycle = @engine.new_array_layout()
  cycle.set_dynamic("A1", "=B1#+1")
  cycle.set_dynamic("B1", "=A1#+1")
  let cycle_out = @engine.recalc_arrays(@engine.new_grid(), cycle, { now: None, })
  assert_num(cycle_out.cells["A1"].value, 0.0)
  assert_eq(cycle_out.cells["A1"].circular, true)

  let soft = @engine.new_array_layout()
  soft.set_dynamic("B1", "=SUM(D1:E1)")
  soft.set_cse("D1", "=B2+1", 1, 2)
  let soft_out = @engine.recalc_arrays(@engine.new_grid(), soft, { now: None, })
  assert_num(soft_out.values["D1"], 1.0)
  assert_num(soft_out.values["E1"], 1.0)

  let metadata = @engine.new_array_layout()
  metadata.set_dynamic("A1", "=ROWS(B1)")
  metadata.set_dynamic("B1", "=A1+1")
  let metadata_out = @engine.recalc_arrays(@engine.new_grid(), metadata, { now: None, })
  assert_num(metadata_out.cells["A1"].value, 1.0)
  assert_num(metadata_out.cells["B1"].value, 2.0)

  let indirect_grid = @engine.new_grid()
  indirect_grid.cells["F1"] = @engine.Cell::Formula("=INDIRECT(\"B2\")")
  let indirect = @engine.new_array_layout()
  indirect.set_dynamic("A1", "=F1+1")
  indirect.set_dynamic("B1", "=SEQUENCE(2)")
  let indirect_out = @engine.recalc_arrays(indirect_grid, indirect, { now: None, })
  assert_num(indirect_out.cells["A1"].value, 3.0)

  let follower_cycle = @engine.new_array_layout()
  follower_cycle.set_cse("D1", "=SUM(E1)", 1, 2)
  let follower_cycle_out = @engine.recalc_arrays(
    @engine.new_grid(), follower_cycle, { now: None, },
  )
  assert_num(follower_cycle_out.cells["D1"].value, 0.0)
  assert_eq(follower_cycle_out.cells["D1"].circular, true)

  let overlap = @engine.new_array_layout()
  overlap.set_dynamic("B1", "=SEQUENCE(2,2)")
  overlap.set_dynamic("A1", "=SEQUENCE(2,2)")
  let overlap_out = @engine.recalc_arrays(@engine.new_grid(), overlap, { now: None, })
  assert_eq(overlap_out.cells["A1"].value, @value.Value::Err(@value.XlError::Spill))
}
