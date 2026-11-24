fn ref_ident_char(c : Char) -> Bool {
  @value.is_ascii_letter(c) || @value.is_ascii_digit(c) || c == '_' || c == '$'
}

fn ref_col_letters(col : Int) -> String {
  let labels = [
    "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N",
    "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z",
  ]
  let mut c = col
  let mut out = ""
  while c > 0 {
    out = labels[(c - 1) % 26] + out
    c = (c - 1) / 26
  }
  out
}

fn preprocess_external(input : String) -> String {
  let chars : Array[Char] = Array::from_iter(input.iter())
  let out : Array[Char] = []
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    if c == '"' {
      out.push(c)
      i += 1
      while i < chars.length() {
        let ch = chars[i]
        out.push(ch)
        i += 1
        if ch == '"' {
          if i < chars.length() && chars[i] == '"' {
            out.push(chars[i])
            i += 1
          } else {
            break
          }
        }
      }
      continue
    }
    if c == '\'' {
      out.push(c)
      i += 1
      while i < chars.length() {
        let ch = chars[i]
        out.push(ch)
        i += 1
        if ch == '\'' {
          if i < chars.length() && chars[i] == '\'' {
            out.push(chars[i])
            i += 1
          } else {
            break
          }
        }
      }
      continue
    }
    if c == '[' {
      let mut close = i + 1
      while close < chars.length() && chars[close] != ']' {
        close += 1
      }
      if close < chars.length() {
        let book = String::from_array(chars[i + 1:close])
        let mut bang = close + 1
        while bang < chars.length() && chars[bang] != '!' {
          bang += 1
        }
        if book.contains(".") && bang > close + 1 && bang < chars.length() {
          let sheet = String::from_array(chars[close + 1:bang])
          let text = "'[" + @value.ascii_upper(book) + "]" +
            @value.ascii_upper(sheet) + "'!"
          for ch in text {
            out.push(ch)
          }
          i = bang + 1
          continue
        }
      }
    }
    out.push(c)
    i += 1
  }
  String::from_array(out[:])
}

struct R1Component {
  relative : Bool
  value : Int
}

fn parse_r1_component(
  chars : Array[Char],
  start : Int,
  host : Int
) -> (R1Component?, Int)? {
  if start >= chars.length() {
    return Some((None, start))
  }
  if chars[start] == '[' {
    let mut end = start + 1
    while end < chars.length() && chars[end] != ']' {
      end += 1
    }
    if end >= chars.length() {
      return None
    }
    let mut pos = start + 1
    let mut sign = 1
    if pos < end && (chars[pos] == '+' || chars[pos] == '-') {
      if chars[pos] == '-' {
        sign = -1
      }
      pos += 1
    }
    if pos == end {
      return None
    }
    let mut offset = 0
    while pos < end {
      if !@value.is_ascii_digit(chars[pos]) {
        return None
      }
      offset = offset * 10 + chars[pos].to_int() - 48
      pos += 1
    }
    Some((Some({ relative: true, value: host + sign * offset }), end + 1))
  } else if @value.is_ascii_digit(chars[start]) {
    let mut end = start
    let mut value = 0
    while end < chars.length() && @value.is_ascii_digit(chars[end]) {
      value = value * 10 + chars[end].to_int() - 48
      end += 1
    }
    Some((Some({ relative: false, value }), end))
  } else {
    Some((Some({ relative: false, value: host }), start))
  }
}

fn r1c1_to_a1(input : String, host_row : Int, host_col : Int) -> String raise ParseError {
  if host_row < 1 || host_col < 1 {
    raise ParseError("R1C1 references require a host cell")
  }
  let chars : Array[Char] = Array::from_iter(input.iter())
  let out : Array[Char] = []
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    if c == '"' {
      out.push(c)
      i += 1
      while i < chars.length() {
        let ch = chars[i]
        out.push(ch)
        i += 1
        if ch == '"' {
          if i < chars.length() && chars[i] == '"' {
            out.push(chars[i])
            i += 1
          } else {
            break
          }
        }
      }
      continue
    }
    if c == '\'' {
      out.push(c)
      i += 1
      while i < chars.length() {
        let ch = chars[i]
        out.push(ch)
        i += 1
        if ch == '\'' {
          if i < chars.length() && chars[i] == '\'' {
            out.push(chars[i])
            i += 1
          } else {
            break
          }
        }
      }
      continue
    }
    let is_r = c == 'r' || c == 'R'
    let is_c = c == 'c' || c == 'C'
    let boundary = i == 0 || !ref_ident_char(chars[i - 1])
    if boundary && (is_r || is_c) {
      let row_seen = is_r
      let mut row_comp : R1Component? = None
      let mut j = i + 1
      if row_seen {
        let parsed = match parse_r1_component(chars, j, host_row) {
          Some(v) => v
          None => {
            out.push(c)
            i += 1
            continue
          }
        }
        row_comp = parsed.0
        j = parsed.1
      }
      let col_seen = is_c || (j < chars.length() && (chars[j] == 'c' || chars[j] == 'C'))
      let mut col_comp : R1Component? = None
      if col_seen {
        let col_start = if is_c { i + 1 } else { j + 1 }
        let parsed = match parse_r1_component(chars, col_start, host_col) {
          Some(v) => v
          None => {
            out.push(c)
            i += 1
            continue
          }
        }
        col_comp = parsed.0
        j = parsed.1
      }
      let token_end = j >= chars.length() || !ref_ident_char(chars[j])
      if (row_seen || col_seen) && token_end {
        let row = match row_comp {
          Some(v) => v.value
          None => host_row
        }
        let col = match col_comp {
          Some(v) => v.value
          None => host_col
        }
        if row < 1 || row > @value.max_row || col < 1 || col > @value.max_col {
          raise ParseError("R1C1 reference outside grid bounds")
        }
        let text = if row_seen && col_seen {
          ref_col_letters(col) + row.to_string()
        } else if row_seen {
          row.to_string() + ":" + row.to_string()
        } else {
          let letters = ref_col_letters(col)
          letters + ":" + letters
        }
        for ch in text {
          out.push(ch)
        }
        i = j
        continue
      }
    }
    if @value.is_ascii_letter(c) {
      let mut j = i
      while j < chars.length() && @value.is_ascii_letter(chars[j]) && j - i < 3 {
        j += 1
      }
      if j > i && j < chars.length() && chars[j] == '$' {
        j += 1
      }
      let digits = j
      while j < chars.length() && @value.is_ascii_digit(chars[j]) {
        j += 1
      }
      let next = match chars.get(j) {
        Some(ch) => ch
        None => ' '
      }
      if j > digits && (next == '!' || next == '(' || ref_ident_char(next)) {
        for k in i..<j {
          out.push(chars[k])
        }
        i = j
        continue
      }
      if j > digits {
        for ch in "_XL_A1_REF" {
          out.push(ch)
        }
        i = j
        continue
      }
    }
    out.push(c)
    i += 1
  }
  String::from_array(out[:])
}
