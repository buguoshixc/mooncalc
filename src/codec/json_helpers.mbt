// Helpers for the JSON value model.
//
// moonc 1.0.0-rc3 removed the convenience accessors on `Json`
// (`value` / `as_string` / `as_number` / `as_array` / `as_bool` /
// `as_object`). These small functions restore the exact same
// "optional result on shape mismatch" behavior used by the codec.

/// Field lookup on a JSON object; returns `None` for missing keys and non-objects.
fn jget(j : Json, name : String) -> Json? {
  match j {
    Object(m) => m.get(name)
    _ => None
  }
}

/// String payload, or `None` when the JSON value is not a string.
fn json_string_opt(j : Json) -> String? {
  match j {
    String(s) => Some(s)
    _ => None
  }
}

/// Number payload, or `None` when the JSON value is not a number.
fn json_number_opt(j : Json) -> Double? {
  match j {
    Number(d, ..) => Some(d)
    _ => None
  }
}

/// Array payload, or `None` when the JSON value is not an array.
fn json_array_opt(j : Json) -> Array[Json]? {
  match j {
    Array(a) => Some(a)
    _ => None
  }
}

/// Boolean payload, or `None` when the JSON value is not a boolean.
fn json_bool_opt(j : Json) -> Bool? {
  match j {
    True => Some(true)
    False => Some(false)
    _ => None
  }
}

/// Object payload, or `None` when the JSON value is not an object.
fn json_object_opt(j : Json) -> Map[String, Json]? {
  match j {
    Object(m) => Some(m)
    _ => None
  }
}
