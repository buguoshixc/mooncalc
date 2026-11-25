///|
type Value = @value.Value

///|
type XlError = @value.XlError

///|
type CellAddr = @value.CellAddr

///|
type RangeValue = @value.RangeValue

///|
type RangeArea = @value.RangeArea

///|
type Thunk = () -> Value

///|
#derive(Show, Debug, Eq)
pub(all) struct PivotFieldDef {
  name : String
  role : String
}

///|
#derive(Show, Debug, Eq)
pub(all) struct PivotCacheDef {
  sheet : String
  anchor : CellAddr
  rows : Int32
  cols : Int32
  source : Array[Array[Value]]
  fields : Array[PivotFieldDef]
  data_field : String
  caption : String
  aggregation : String
}

///|
#derive(Show, Debug, Eq)
pub(all) struct HostServices {
  web_responses : Map[String, String]
  pivot_caches : Array[PivotCacheDef]
}

///|
pub fn new_host_services() -> HostServices {
  { web_responses: Map::new(), pivot_caches: [], }
}

///|
pub fn copy_host_services(services : HostServices?) -> HostServices? {
  match services {
    None => None
    Some(source) => {
      let responses = source.web_responses.copy()
      let caches : Array[PivotCacheDef] = []
      for cache in source.pivot_caches {
        let rows : Array[Array[Value]] = []
        for row in cache.source {
          rows.push(row.copy())
        }
        caches.push({ ..cache, source: rows, fields: cache.fields.copy(), })
      }
      Some({ web_responses: responses, pivot_caches: caches, })
    }
  }
}
