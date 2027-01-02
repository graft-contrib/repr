///|
/// Zero-copy, stack-allocated (`#valtype`) read-only slice of contiguous
/// C-aligned `Fixed` records backed by an immutable `BytesView`.
#valtype
struct FixedSlice[T] {
  data : Bytes
  base : Int32
  count : Int32
  elem_size : Int32
  stride : Int32
  _phantom : T?
}

///|
fn fixed_slice_geom(
  l : Layout,
  byte_len : Int32,
) -> (Int32, Int32, Int32) raise ReprError {
  let stride = align_up(l.size(), l.align())
  if stride <= 0 {
    raise_limit(LimitKind::ZeroSizedSeq)
  }
  guard byte_len % stride == 0 else {
    raise LengthMismatch(expected=byte_len / stride * stride, actual=byte_len)
  }
  (byte_len / stride, l.size(), stride)
}

///|
fn validate_sub_span(
  count : Int32,
  start : Int32,
  len : Int32,
) -> Unit raise ReprError {
  guard len >= 0 else { raise InvalidLength(len) }
  guard start >= 0 && start <= count - len else {
    raise OutOfBounds(offset=start, need=len, available=count)
  }
}

///|
fn validate_elem_index(count : Int32, index : Int32) -> Unit raise ReprError {
  guard index >= 0 && index < count else {
    raise OutOfBounds(offset=index, need=1, available=count)
  }
}

///|
/// Validates once that `T` is non-zero-sized and `view.length()` is an exact
/// multiple of `T::layout().stride()`, returning a zero-copy `FixedSlice[T]`.
pub fn[T : Fixed] FixedSlice::from_view(
  view : BytesView,
) -> FixedSlice[T] raise ReprError {
  let (count, elem_size, stride) = fixed_slice_geom(T::layout(), view.length())
  {
    data: view.data(),
    base: view.start_offset(),
    count,
    elem_size,
    stride,
    _phantom: None,
  }
}

///|
#inline
pub fn[T] FixedSlice::length(self : FixedSlice[T]) -> Int32 {
  self.count
}

///|
#inline
pub fn[T] FixedSlice::is_empty(self : FixedSlice[T]) -> Bool {
  self.count == 0
}

///|
/// Returns the underlying immutable `BytesView`.
#inline
pub fn[T] FixedSlice::as_bytes_view(self : FixedSlice[T]) -> BytesView {
  let bytes_len = self.count * self.stride
  self.data[self.base:self.base + bytes_len]
}

///|
/// Decodes element `index`, returning `None` if out of range.
pub fn[T : Fixed] FixedSlice::get(
  self : FixedSlice[T],
  index : Int32,
) -> T? raise ReprError {
  if index < 0 || index >= self.count {
    return None
  }
  let off = self.base + index * self.stride
  Some(
    T::decode_fixed(ReadSlice::{
      data: self.data,
      base: off,
      len: self.elem_size,
    }),
  )
}

///|
/// Decodes element `index`, raising `ReprError::OutOfBounds` if out of range.
#alias("_[_]")
pub fn[T : Fixed] FixedSlice::at(
  self : FixedSlice[T],
  index : Int32,
) -> T raise ReprError {
  validate_elem_index(self.count, index)
  let off = self.base + index * self.stride
  T::decode_fixed(ReadSlice::{
    data: self.data,
    base: off,
    len: self.elem_size,
  })
}

///|
/// Returns a zero-copy sub-slice covering `[start, start + len)`.
pub fn[T] FixedSlice::sub(
  self : FixedSlice[T],
  start : Int32,
  len : Int32,
) -> FixedSlice[T] raise ReprError {
  validate_sub_span(self.count, start, len)
  {
    data: self.data,
    base: self.base + start * self.stride,
    count: len,
    elem_size: self.elem_size,
    stride: self.stride,
    _phantom: None,
  }
}

///|
/// Decodes every element into a fresh `Array[T]`.
pub fn[T : Fixed] FixedSlice::to_array(
  self : FixedSlice[T],
) -> Array[T] raise ReprError {
  let out : Array[T] = Array(capacity=self.count.min(1024))
  for i in 0..<self.count {
    let off = self.base + i * self.stride
    out.push(
      T::decode_fixed(ReadSlice::{
        data: self.data,
        base: off,
        len: self.elem_size,
      }),
    )
  }
  out
}

///|
/// Zero-copy, stack-allocated (`#valtype`) mutable slice of contiguous C-aligned
/// `Fixed` records backed by a `FixedArray[Byte]`.
#valtype
struct MutFixedSlice[T] {
  data : FixedArray[Byte]
  base : Int32
  count : Int32
  elem_size : Int32
  stride : Int32
  _phantom : T?
}

///|
/// Creates a validated mutable slice over `data[offset..offset+length]`.
pub fn[T : Fixed] MutFixedSlice::from_array(
  data : FixedArray[Byte],
  offset~ : Int32 = 0,
  length? : Int32,
) -> MutFixedSlice[T] raise ReprError {
  let avail = data.length()
  guard offset >= 0 && offset <= avail else {
    raise OutOfBounds(offset~, need=0, available=avail)
  }
  let len = match length {
    None => avail - offset
    Some(n) => {
      guard n >= 0 else { raise InvalidLength(n) }
      guard n <= avail - offset else {
        raise OutOfBounds(offset~, need=n, available=avail)
      }
      n
    }
  }
  let (count, elem_size, stride) = fixed_slice_geom(T::layout(), len)
  { data, base: offset, count, elem_size, stride, _phantom: None, }
}

///|
#inline
pub fn[T] MutFixedSlice::length(self : MutFixedSlice[T]) -> Int32 {
  self.count
}

///|
#inline
pub fn[T] MutFixedSlice::is_empty(self : MutFixedSlice[T]) -> Bool {
  self.count == 0
}

///|
/// Reads element `index`.
pub fn[T : Fixed] MutFixedSlice::get(
  self : MutFixedSlice[T],
  index : Int32,
) -> T raise ReprError {
  validate_elem_index(self.count, index)
  let off = self.base + index * self.stride
  T::decode_fixed(ReadSlice::{
    data: self.data.unsafe_reinterpret_as_bytes(),
    base: off,
    len: self.elem_size,
  })
}

///|
/// Writes `value` to element `index`, zeroing trailing stride padding if any.
pub fn[T : Fixed] MutFixedSlice::set(
  self : MutFixedSlice[T],
  index : Int32,
  value : T,
) -> Unit raise ReprError {
  validate_elem_index(self.count, index)
  let off = self.base + index * self.stride
  let ws = WriteSlice::{ data: self.data, base: off, len: self.elem_size, }
  T::encode_fixed(value, ws)
  if self.stride > self.elem_size {
    let pad_ws = WriteSlice::{
      data: self.data,
      base: off + self.elem_size,
      len: self.stride - self.elem_size,
    }
    pad_ws.zero_all()
  }
}

///|
/// Returns a mutable sub-slice covering `[start, start + len)`.
pub fn[T] MutFixedSlice::sub(
  self : MutFixedSlice[T],
  start : Int32,
  len : Int32,
) -> MutFixedSlice[T] raise ReprError {
  validate_sub_span(self.count, start, len)
  {
    data: self.data,
    base: self.base + start * self.stride,
    count: len,
    elem_size: self.elem_size,
    stride: self.stride,
    _phantom: None,
  }
}
