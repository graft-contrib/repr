///|
/// Variable-length deterministic binary codec trait.
pub(open) trait Wire {
  fn encode(Self, StreamWriter) -> Unit raise ReprError
  fn decode(StreamReader) -> Self raise ReprError
}

///|
pub fn[T : Wire] write_wire(
  w : StreamWriter,
  value : T,
) -> Unit raise ReprError {
  Wire::encode(value, w)
}

///|
pub fn[T : Wire] read_wire(r : StreamReader) -> T raise ReprError {
  Wire::decode(r)
}

///|
/// Encodes a `Wire` value into a new `Bytes` buffer.
pub fn[T : Wire] encode_bytes(
  value : T,
  max_depth~ : Int32 = DEFAULT_MAX_DEPTH,
  max_bytes~ : Int32 = DEFAULT_MAX_BYTES,
) -> Bytes raise ReprError {
  let w = StreamWriter::new(max_depth~, max_bytes~)
  Wire::encode(value, w)
  w.into_bytes()
}

///|
/// Decodes a `Wire` value from `view`, enforcing `limits` and exact consumption.
pub fn[T : Wire] decode_view(
  view : BytesView,
  limits~ : DecodeLimits = DecodeLimits::default(),
) -> T raise ReprError {
  let r = StreamReader::from_view(view, limits~)
  let out : T = Wire::decode(r)
  let rem = r.remaining()
  guard rem == 0 else { raise TrailingBytes(rem) }
  out
}

///|
/// Decodes a `Wire` value from `bytes`, enforcing `limits` and exact consumption.
pub fn[T : Wire] decode_bytes(
  bytes : Bytes,
  limits~ : DecodeLimits = DecodeLimits::default(),
) -> T raise ReprError {
  decode_view(bytes[:], limits~)
}

///|
fn read_seq_header(r : StreamReader) -> (Int32, Int32) raise ReprError {
  let len = r.read_i32_le()
  guard len >= 0 else { raise InvalidLength(len) }
  let rem = r.remaining().max(0)
  (len, len.min(rem).min(1024))
}

///|
fn[T : Wire] encode_seq_slice(
  w : StreamWriter,
  len : Int32,
  get : (Int32) -> T,
) -> Unit raise ReprError {
  w.enter_depth()
  defer w.leave_depth()
  w.write_i32_le(len)
  for i in 0..<len {
    Wire::encode(get(i), w)
  }
}

///|
pub impl Wire for Unit with fn encode(_self, _w) {
  ()
}

///|
pub impl Wire for Unit with fn decode(_r) {
  ()
}

///|
pub impl Wire for Bool with fn encode(self, w) {
  w.write_u8(if self { b'\x01' } else { b'\x00' })
}

///|
pub impl Wire for Bool with fn decode(r) {
  let b = r.read_u8()
  match b {
    b'\x00' => false
    b'\x01' => true
    _ => raise InvalidBool(b)
  }
}

///|
pub impl Wire for Char with fn encode(self, w) {
  w.write_u32_le(self.to_int().reinterpret_as_uint())
}

///|
pub impl Wire for Char with fn decode(r) {
  validate_unicode_scalar(r.read_u32_le())
}

///|
pub impl Wire for Bytes with fn encode(self, w) {
  w.write_i32_le(self.length())
  w.write_raw_bytes(self[:])
}

///|
pub impl Wire for Bytes with fn decode(r) {
  let len = r.read_i32_le()
  guard len >= 0 else { raise InvalidLength(len) }
  r.read_raw_bytes(len)
}

///|
pub impl Wire for String with fn encode(self, w) {
  w.write_len_prefixed_utf8(self)
}

///|
pub impl Wire for String with fn decode(r) {
  let saved_pos = r.pos
  let len = r.read_i32_le()
  guard len >= 0 else {
    r.pos = saved_pos
    raise InvalidLength(len)
  }
  let rem = r.remaining()
  guard rem >= len else {
    r.pos = saved_pos
    raise UnexpectedEof(need=len, remaining=rem)
  }
  errdefer r.restore_pos(saved_pos)
  r.read_utf8(len)
}

///|
pub impl[T : Wire] Wire for T? with fn encode(self, w) {
  w.enter_depth()
  defer w.leave_depth()
  match self {
    None => w.write_u8(b'\x00')
    Some(v) => {
      w.write_u8(b'\x01')
      Wire::encode(v, w)
    }
  }
}

///|
pub impl[T : Wire] Wire for T? with fn decode(r) {
  r.enter_depth()
  defer r.leave_depth()
  let tag = r.read_u8()
  match tag {
    b'\x00' => None
    b'\x01' => Some(Wire::decode(r))
    _ => raise InvalidDiscriminant(tag.to_int())
  }
}

///|
pub impl[T : Wire, E : Wire] Wire for Result[T, E] with fn encode(self, w) {
  w.enter_depth()
  defer w.leave_depth()
  match self {
    Ok(v) => {
      w.write_u8(b'\x00')
      Wire::encode(v, w)
    }
    Err(e) => {
      w.write_u8(b'\x01')
      Wire::encode(e, w)
    }
  }
}

///|
pub impl[T : Wire, E : Wire] Wire for Result[T, E] with fn decode(r) {
  r.enter_depth()
  defer r.leave_depth()
  let tag = r.read_u8()
  match tag {
    b'\x00' => Ok(Wire::decode(r))
    b'\x01' => Err(Wire::decode(r))
    _ => raise InvalidDiscriminant(tag.to_int())
  }
}

///|
fn[T : Wire] decode_seq(r : StreamReader) -> Array[T] raise ReprError {
  r.enter_depth()
  defer r.leave_depth()
  let (len, cap) = read_seq_header(r)
  let out : Array[T] = Array(capacity=cap)
  for _ in 0..<len {
    r.consume_element()
    let before = r.position()
    let item : T = Wire::decode(r)
    if r.position() == before {
      r.consume_zero_sized()
    }
    out.push(item)
  }
  out
}

///|
pub impl[T : Wire] Wire for Array[T] with fn encode(self, w) {
  encode_seq_slice(w, self.length(), fn(i) { self[i] })
}

///|
pub impl[T : Wire] Wire for Array[T] with fn decode(r) {
  decode_seq(r)
}

///|
pub impl[T : Wire] Wire for FixedArray[T] with fn encode(self, w) {
  encode_seq_slice(w, self.length(), fn(i) { self[i] })
}

///|
pub impl[T : Wire] Wire for FixedArray[T] with fn decode(r) {
  FixedArray::from_array(decode_seq(r))
}

///|
pub impl[T : Wire] Wire for ReadOnlyArray[T] with fn encode(self, w) {
  encode_seq_slice(w, self.length(), fn(i) { self[i] })
}

///|
pub impl[T : Wire] Wire for ReadOnlyArray[T] with fn decode(r) {
  ReadOnlyArray::from_array(decode_seq(r))
}

///|
pub impl[K : Wire + Eq + Hash, V : Wire] Wire for Map[K, V] with fn encode(
  self,
  w,
) {
  w.enter_depth()
  defer w.leave_depth()
  w.write_i32_le(self.length())
  for entry in self {
    let (k, v) = entry
    Wire::encode(k, w)
    Wire::encode(v, w)
  }
}

///|
pub impl[K : Wire + Eq + Hash, V : Wire] Wire for Map[K, V] with fn decode(r) {
  r.enter_depth()
  defer r.leave_depth()
  let (len, cap) = read_seq_header(r)
  let out : Map[K, V] = Map([], capacity=cap)
  for _ in 0..<len {
    r.consume_element()
    let before = r.position()
    let k : K = Wire::decode(r)
    let v : V = Wire::decode(r)
    if r.position() == before {
      r.consume_zero_sized()
    }
    out[k] = v
  }
  out
}
