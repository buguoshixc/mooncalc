///|
test "grid codec decodes web and pivot host-service side contracts" {
  let input = "{\"A1\":{\"formula\":\"=WEBSERVICE(\\\"u\\\")\"},\"webResponses\":{\"u\":\"ok\"},\"pivotCaches\":[{\"anchor\":\"E1\",\"rows\":4,\"cols\":2,\"source\":[[\"Region\",\"Sales\"],[\"East\",10],[\"West\",20]],\"fields\":[{\"name\":\"Region\",\"role\":\"row\"},{\"name\":\"Sales\",\"role\":\"data\"}],\"data_field\":\"Sales\",\"caption\":\"Sum of Sales\",\"aggregation\":\"sum\"}]}"
  let json = jparse(input)
  let grid = match @codec.grid_from_json(json) {
    Ok(grid) => grid
    Err(_) => panic()
  }
  let services = grid.host_services.unwrap()
  assert_eq(services.web_responses.get("u"), Some("ok"))
  assert_eq(services.pivot_caches.length(), 1)
  assert_eq(services.pivot_caches[0].caption, "Sum of Sales")
  let output = @facade.eval_at_key("A1", grid, { now: None, })
  assert_eq(output.value, @value.Value::Text("ok"))
}

///|
test "pivot source dimensions obey the shared array cell guard" {
  try {
    @codec.validate_array_shape(4098, 4097, false, "pivot source")
    panic()
  } catch {
    _ => ()
  }
}

///|
test "grid codec rejects malformed pivot cache metadata" {
  let input = "{\"pivotCaches\":[{\"anchor\":\"E1\",\"rows\":0,\"cols\":2,\"source\":[[\"Sales\"],[1]],\"fields\":[{\"name\":\"Sales\",\"role\":\"data\"}],\"data_field\":\"Sales\",\"aggregation\":\"sum\"}]}"
  let json = jparse(input)
  assert_true(match @codec.grid_from_json(json) {
    Err(_) => true
    Ok(_) => false
  })
}
