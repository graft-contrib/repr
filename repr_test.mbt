///|
#valtype
#derive(Eq, Debug)
struct TaggedVal {
  tag : Byte
  val : Int32
}

///|
let tagged_val_spec : @repr.StructLayout = @repr.StructLayout::const_c([
  @repr.layout_u8, @repr.layout_i32,
])

///|
#inline
impl @repr.Fixed for TaggedVal with fn layout() {
  tagged_val_spec.layout()
}

///|
#inline
impl @repr.Fixed for TaggedVal with fn decode_fixed(r) {
  { tag: r.u8(0), val: r.i32_le(4), }
}

///|
#inline
impl @repr.Fixed for TaggedVal with fn encode_fixed(self, w) {
  w.u8(0, self.tag)
  w.zero_range(1, 3)
  w.i32_le(4, self.val)
}

///|
#valtype
#derive(Eq, Debug)
struct CursorTaggedVal {
  tag : Byte
  val : Int32
}

///|
impl @repr.Fixed for CursorTaggedVal with fn layout() {
  tagged_val_spec.layout()
}

///|
impl @repr.Fixed for CursorTaggedVal with fn decode_fixed(r) {
  let c = r.c_cursor()
  { tag: c.u8(), val: c.i32_le(), }
}

///|
impl @repr.Fixed for CursorTaggedVal with fn encode_fixed(self, w) {
  let c = w.c_cursor()
  c.u8(self.tag)
  c.i32_le(self.val)
  c.finish_pad()
}

///|
#valtype
#derive(Eq, Debug)
struct PngIhdr {
  width : UInt32
  height : UInt32
  depth : Byte
  color_type : Byte
  compression : Byte
}

///|
let png_ihdr_spec : @repr.StructLayout = @repr.StructLayout::const_packed([
  @repr.layout_u32, @repr.layout_u32, @repr.layout_u8, @repr.layout_u8, @repr.layout_u8,
])

///|
#inline
impl @repr.Fixed for PngIhdr with fn layout() {
  png_ihdr_spec.layout()
}

///|
#inline
impl @repr.Fixed for PngIhdr with fn decode_fixed(r) {
  {
    width: r.u32_be(0),
    height: r.u32_be(4),
    depth: r.u8(8),
    color_type: r.u8(9),
    compression: r.u8(10),
  }
}

///|
#inline
impl @repr.Fixed for PngIhdr with fn encode_fixed(self, w) {
  w.u32_be(0, self.width)
  w.u32_be(4, self.height)
  w.u8(8, self.depth)
  w.u8(9, self.color_type)
  w.u8(10, self.compression)
}

///|
#valtype
#derive(Eq, Debug)
struct CameraUbo {
  fov : Float
  aspect : Float
  near : Float
}

///|
let camera_ubo_spec : @repr.StructLayout = @repr.StructLayout::const_c(
  [@repr.layout_f32, @repr.layout_f32, @repr.layout_f32],
  min_align=16,
)

///|
#inline
impl @repr.Fixed for CameraUbo with fn layout() {
  camera_ubo_spec.layout()
}

///|
#inline
impl @repr.Fixed for CameraUbo with fn decode_fixed(r) {
  { fov: r.f32_le(0), aspect: r.f32_le(4), near: r.f32_le(8), }
}

///|
#inline
impl @repr.Fixed for CameraUbo with fn encode_fixed(self, w) {
  w.f32_le(0, self.fov)
  w.f32_le(4, self.aspect)
  w.f32_le(8, self.near)
  w.zero_range(12, 4)
}

///|
#valtype
#derive(Eq, Debug)
struct TailPadStruct {
  a : Int32
  b : Byte
}

///|
let tail_pad_spec : @repr.StructLayout = @repr.StructLayout::const_c([
  @repr.layout_i32, @repr.layout_u8,
])

///|
impl @repr.Fixed for TailPadStruct with fn layout() {
  tail_pad_spec.layout()
}

///|
impl @repr.Fixed for TailPadStruct with fn decode_fixed(r) {
  let c = r.c_cursor()
  { a: c.i32_le(), b: c.u8(), }
}

///|
impl @repr.Fixed for TailPadStruct with fn encode_fixed(self, w) {
  let c = w.c_cursor()
  c.i32_le(self.a)
  c.u8(self.b)
  c.finish_pad()
}

///|
struct Packet {
  name : String
  id : Int32
  tags : Array[String]
  meta : (Int64, Bool)?
}

///|
impl @repr.Wire for Packet with fn encode(self, w) {
  w.enter_depth()
  defer w.leave_depth()
  @repr.write_wire(w, self.name)
  @repr.write_wire(w, self.id)
  @repr.write_wire(w, self.tags)
  @repr.write_wire(w, self.meta)
}

///|
impl @repr.Wire for Packet with fn decode(r) {
  r.enter_depth()
  defer r.leave_depth()
  let name : String = @repr.read_wire(r)
  let id : Int32 = @repr.read_wire(r)
  let tags : Array[String] = @repr.read_wire(r)
  let meta : (Int64, Bool)? = @repr.read_wire(r)
  { name, id, tags, meta, }
}

///|
fn assert_layout_spec(
  sl : @repr.StructLayout,
  size : Int32,
  align : Int32,
  checks : Array[(Int32, Int32)],
) -> Unit raise {
  assert_eq(sl.layout(), @repr.Layout::new(size, align~))
  for pair in checks {
    assert_eq(sl.offset(pair.0), pair.1)
  }
}

///|
fn[T : @repr.Wire] try_decode_with_limits(
  data : Bytes,
  limits : @repr.DecodeLimits,
  fallback : T,
) -> T {
  @repr.decode_bytes(data, limits~) catch {
    _ => fallback
  }
}

///|
test "C11 ABI layout parity (including 10-field, union, align256) and zeroed padding" {
  let c2 = @repr.StructLayout::c([@repr.layout_u8, @repr.layout_u16])
  assert_layout_spec(c2, 4, 2, [(1, 2)])

  let c4 = @repr.StructLayout::c([
    @repr.layout_u8, @repr.layout_u32, @repr.layout_u16, @repr.layout_u8,
  ])
  assert_layout_spec(c4, 12, 4, [(1, 4), (2, 8), (3, 10)])

  let c8 = @repr.StructLayout::c([
    @repr.layout_u8, @repr.layout_u16, @repr.layout_u8, @repr.layout_u32, @repr.layout_u8,
    @repr.layout_u64, @repr.layout_u8,
  ])
  assert_layout_spec(c8, 32, 8, [(5, 16), (6, 24)])

  // 10-field struct matching tests/c/abi_oracle.c struct c10_s
  let c10 = @repr.StructLayout::c([
    @repr.layout_u8, @repr.layout_u16, @repr.layout_u8, @repr.layout_u32, @repr.layout_u8,
    @repr.layout_u64, @repr.layout_u8, @repr.layout_u16, @repr.layout_u32, @repr.layout_u8,
  ])
  assert_eq(c10.field_count(), 10)
  assert_layout_spec(c10, 40, 8, [
    (0, 0),
    (1, 2),
    (2, 4),
    (3, 8),
    (4, 12),
    (5, 16),
    (6, 24),
    (7, 26),
    (8, 28),
    (9, 32),
  ])

  // Nested C struct
  let nested = @repr.StructLayout::c([
    @repr.layout_u8,
    c8.layout(),
    @repr.layout_u16,
  ])
  assert_layout_spec(nested, 48, 8, [(1, 8), (2, 40)])

  // Union C layout
  let u = @repr.StructLayout::union_c([
    @repr.layout_u8,
    @repr.layout_u32,
    @repr.layout_u64,
    @repr.Layout::bytes(10),
  ])
  assert_layout_spec(u, 16, 8, [(0, 0), (3, 0)])

  // Align 256 (common Vulkan UBO alignment)
  assert_eq(
    @repr.layout_u64.with_min_align(256),
    @repr.Layout::new(256, align=256),
  )

  let tv = TaggedVal::{ tag: b'\x7F', val: 0x11223344, }
  assert_eq(@repr.layout_of_val(tv), @repr.Layout::new(8, align=4))
  assert_eq(@repr.size_of_val(tv), 8)
  assert_eq(@repr.align_of_val(tv), 4)
  let bytes = @repr.encode_fixed_bytes(tv)
  assert_eq(bytes.length(), 8)
  assert_eq(bytes[0], b'\x7F')
  assert_eq(bytes[1], b'\x00')
  assert_eq(bytes[2], b'\x00')
  assert_eq(bytes[3], b'\x00')
  let back : TaggedVal = @repr.decode_fixed_bytes(bytes)
  assert_eq(back, tv)
}

///|
test "Packed big-endian PNG IHDR and Align16 CameraUbo roundtrips" {
  let ihdr : PngIhdr = {
    width: 1920U,
    height: 1080U,
    depth: b'\x08',
    color_type: b'\x06',
    compression: b'\x00',
  }
  let raw = @repr.encode_fixed_bytes(ihdr)
  assert_eq(raw.length(), 11)
  assert_eq(raw[0], b'\x00')
  assert_eq(raw[1], b'\x00')
  assert_eq(raw[2], b'\x07')
  assert_eq(raw[3], b'\x80')
  let back : PngIhdr = @repr.read_fixed_exact(raw[:])
  assert_eq(back, ihdr)

  let ubo : CameraUbo = { fov: 1.5, aspect: 1.75, near: 0.25, }
  let ubo_raw = @repr.encode_fixed_bytes(ubo)
  assert_eq(ubo_raw.length(), 16)
  assert_eq(ubo_raw[12], b'\x00')
  assert_eq(ubo_raw[15], b'\x00')
  let ubo_back : CameraUbo = @repr.decode_fixed_bytes(ubo_raw)
  assert_eq(ubo_back, ubo)
}

///|
test "Fixed rejects truncated tail padding, non-canonical Bool, and preserves dst on failed write" {
  let short_ubo = Bytes::make(12, b'\x00')
  let ubo_rejected = try {
    let _ : CameraUbo = @repr.decode_fixed_bytes(short_ubo)
    false
  } catch {
    @repr.OutOfBounds(offset=0, need=16, available=12) => true
    _ => false
  }
  assert_true(ubo_rejected)

  let short_tp = Bytes::make(5, b'\x01')
  let tp_rejected = try {
    let _ : TailPadStruct = @repr.decode_fixed_bytes(short_tp)
    false
  } catch {
    @repr.OutOfBounds(offset=0, need=8, available=5) => true
    _ => false
  }
  assert_true(tp_rejected)

  let trailing = try {
    let _ : Int32 = @repr.read_fixed_exact(b"\x01\x02\x03\x04\x05"[:])
    false
  } catch {
    @repr.TrailingBytes(1) => true
    _ => false
  }
  assert_true(trailing)

  let bad_bool = try {
    let _ : Bool = @repr.decode_fixed_bytes(b"\x02")
    false
  } catch {
    @repr.InvalidBool(b'\x02') => true
    _ => false
  }
  assert_true(bad_bool)

  let ch_be = @repr.encode_fixed_bytes(@repr.Be('好'))
  assert_eq(ch_be, b"\x00\x00\x59\x7D")
  let @repr.Be(ch_back) : @repr.Be[Char] = @repr.decode_fixed_bytes(ch_be)
  assert_eq(ch_back, '好')

  let dst = FixedArray::make(6, b'\xAA')
  let ws = @repr.WriteSlice::from_array(dst)
  let failed_w = try {
    ws.u64_le(0, 0x1122334455667788UL)
    false
  } catch {
    @repr.OutOfBounds(offset=0, need=8, available=6) => true
    _ => false
  }
  assert_true(failed_w)
  for i in 0..<6 {
    assert_eq(dst[i], b'\xAA')
  }
}

///|
test "Layout overflow checks and Scratch zero-alloc encode/decode" {
  let align_ovf = try {
    let _ = @repr.align_up(0x7FFF_FFF1, 16)
    false
  } catch {
    @repr.Overflow => true
    _ => false
  }
  assert_true(align_ovf)

  let pad_ovf = try {
    let l = @repr.Layout::new(0x7FFF_FFFE, align=16)
    let _ = l.pad_to_align()
    false
  } catch {
    @repr.Overflow => true
    _ => false
  }
  assert_true(pad_ovf)

  let app_c_ovf = try {
    let l = @repr.Layout::new(0x7FFF_FFFC, align=4)
    let _ = l.append_c(@repr.layout_u64)
    false
  } catch {
    @repr.Overflow => true
    _ => false
  }
  assert_true(app_c_ovf)

  let app_p_ovf = try {
    let l = @repr.Layout::new(0x7FFF_FFFE, align=1)
    let _ = l.append_packed(@repr.layout_u32)
    false
  } catch {
    @repr.Overflow => true
    _ => false
  }
  assert_true(app_p_ovf)

  let arr_ovf = try {
    let l = @repr.Layout::new(1024, align=8)
    let _ = l.array(0x0100_0000)
    false
  } catch {
    @repr.Overflow => true
    _ => false
  }
  assert_true(arr_ovf)

  let scratch = @repr.Scratch::new(capacity=16)
  let wire = FixedArray::make(24, b'\x00')
  let tvs = [
    TaggedVal::{ tag: b'\x01', val: 10, },
    TaggedVal::{ tag: b'\x02', val: 20, },
    TaggedVal::{ tag: b'\x03', val: 30, },
  ]
  for i in 0..<tvs.length() {
    scratch.encode_into(tvs[i], fn(buf, len) {
      for j in 0..<len {
        wire[i * 8 + j] = buf[j]
      }
    })
  }
  let one : TaggedVal = scratch.decode_from(fn(buf, len) {
    for j in 0..<len {
      buf[j] = wire[8 + j]
    }
  })
  assert_eq(one, tvs[1])

  let all : Array[TaggedVal] = scratch.decode_array_from(3, fn(buf, len) {
    for j in 0..<len {
      buf[j] = wire[j]
    }
  })
  assert_eq(all, tvs)

  let direct : TaggedVal = @repr.read_fixed_from_array(wire, offset=16)
  assert_eq(direct, tvs[2])
}

///|
test "Bytes4/Bytes8/Bytes16/Bytes32/Bytes64 Fixed & raw Wire roundtrips" {
  let b4 = @repr.Bytes4::from_bytes(b"\xCA\xFE\xBA\xBE")
  let b8 = @repr.Bytes8::from_bytes(b"\x01\x02\x03\x04\x05\x06\x07\x08")
  let b16 = @repr.Bytes16::from_bytes(Bytes::makei(16, fn(i) { i.to_byte() }))
  let b32 = @repr.Bytes32::from_bytes(
    Bytes::makei(32, fn(i) { (i * 3).to_byte() }),
  )
  let b64 = @repr.Bytes64::from_bytes(
    Bytes::makei(64, fn(i) { (i * 7).to_byte() }),
  )
  assert_eq(b4.get(0), Some(b'\xCA'))
  assert_eq(b4.get(4), None)
  assert_eq(b64[63], ((63 * 7) & 0xFF).to_byte())

  let w = @repr.encode_bytes((b4, b8, b16, b32, b64))
  assert_eq(w.length(), 4 + 8 + 16 + 32 + 64)
  let (r4, r8, r16, r32, r64) : (
    @repr.Bytes4,
    @repr.Bytes8,
    @repr.Bytes16,
    @repr.Bytes32,
    @repr.Bytes64,
  ) = @repr.decode_bytes(w)
  assert_eq((r4, r8, r16, r32, r64), (b4, b8, b16, b32, b64))

  let bad_len = try {
    let _ = @repr.Bytes16::from_bytes(b"\x01\x02")
    false
  } catch {
    @repr.LengthMismatch(expected=16, actual=2) => true
    _ => false
  }
  assert_true(bad_len)

  let short_b4 = try {
    let _ : @repr.Bytes4 = @repr.decode_bytes(b"\x01\x02\x03")
    false
  } catch {
    @repr.UnexpectedEof(need=4, remaining=3) => true
    _ => false
  }
  assert_true(short_b4)
}

///|
test "Wire roundtrip, budgets, and adversarial DoS defenses (incl. 4-byte ZST bomb)" {
  let pkt : Packet = {
    name: "hello 世界",
    id: 42,
    tags: ["alpha", "beta", "gamma"],
    meta: Some((-1234567890123L, true)),
  }
  let raw = @repr.encode_bytes(pkt)
  let back : Packet = @repr.decode_view(raw[:])
  assert_eq(back.name, pkt.name)
  assert_eq(back.id, pkt.id)
  assert_eq(back.tags, pkt.tags)
  assert_eq(back.meta, pkt.meta)

  let bomb_u32 = b"\xFF\xFF\xFF\x7F"
  let zst_arr = try {
    let _ : Array[Unit] = @repr.decode_bytes(bomb_u32)
    false
  } catch {
    @repr.LimitExceeded(@repr.ZeroSizedSeq) => true
    _ => false
  }
  assert_true(zst_arr)

  let zst_farr = try {
    let _ : FixedArray[Unit] = @repr.decode_bytes(bomb_u32)
    false
  } catch {
    @repr.LimitExceeded(@repr.ZeroSizedSeq) => true
    _ => false
  }
  assert_true(zst_farr)

  let zst_tuple = try {
    let _ : Array[(Unit, Unit)] = @repr.decode_bytes(bomb_u32)
    false
  } catch {
    @repr.LimitExceeded(@repr.ZeroSizedSeq) => true
    _ => false
  }
  assert_true(zst_tuple)

  let elem_bytes = @repr.encode_bytes([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11])
  let tight_elems = @repr.DecodeLimits::new(max_elements=10)
  let elem_hit = try {
    let _ : Array[Int32] = @repr.decode_bytes(elem_bytes, limits=tight_elems)
    false
  } catch {
    @repr.LimitExceeded(@repr.MaxElements) => true
    _ => false
  }
  assert_true(elem_hit)

  let w_over = try {
    let _ = @repr.encode_bytes("0123456789ABCDEF", max_bytes=8)
    false
  } catch {
    @repr.LimitExceeded(@repr.MaxBytes) => true
    _ => false
  }
  assert_true(w_over)

  let big_str = @repr.encode_bytes("0123456789ABCDEF")
  let tight_bytes = @repr.DecodeLimits::new(max_bytes=8)
  let r_over = try {
    let _ : String = @repr.decode_bytes(big_str, limits=tight_bytes)
    false
  } catch {
    @repr.LimitExceeded(@repr.MaxBytes) => true
    _ => false
  }
  assert_true(r_over)

  let sr = @repr.StreamReader::from_bytes(b"\x01\x02\x03\x04\x05")
  let u64_eof = try {
    let _ = sr.read_u64_le()
    false
  } catch {
    @repr.UnexpectedEof(need=8, remaining=5) => true
    _ => false
  }
  assert_true(u64_eof)
  assert_eq(sr.position(), 0)

  let neg_len = try {
    let _ : Array[Int32] = @repr.decode_bytes(b"\xFF\xFF\xFF\xFF")
    false
  } catch {
    @repr.InvalidLength(-1) => true
    _ => false
  }
  assert_true(neg_len)

  let utf8_err = try {
    let _ : String = @repr.decode_bytes(b"\x02\x00\x00\x00\xFF\xFE")
    false
  } catch {
    @repr.InvalidUtf8 => true
    _ => false
  }
  assert_true(utf8_err)

  let bad_char = try {
    let _ : Char = @repr.decode_bytes(b"\x00\xD8\x00\x00")
    false
  } catch {
    @repr.InvalidChar(0xD800U) => true
    _ => false
  }
  assert_true(bad_char)

  let bad_bool = try {
    let _ : Bool = @repr.decode_bytes(b"\x02")
    false
  } catch {
    @repr.InvalidBool(b'\x02') => true
    _ => false
  }
  assert_true(bad_bool)

  let deep : Int32??? = Some(Some(Some(7)))
  let hit_depth = try {
    let _ = @repr.encode_bytes(deep, max_depth=2)
    false
  } catch {
    @repr.LimitExceeded(@repr.MaxDepth) => true
    _ => false
  }
  assert_true(hit_depth)

  let trailing = try {
    let _ : Int32 = @repr.decode_bytes(@repr.encode_bytes(42) + b"\x99")
    false
  } catch {
    @repr.TrailingBytes(1) => true
    _ => false
  }
  assert_true(trailing)
}

///|
test "Wire truncated-prefix fuzzing rejects every strict prefix" {
  let complex : (
    String,
    Array[Int32],
    Result[FixedArray[Int64], String],
    (Bool, Char, Double)?,
  ) = (
    "bincode-🦀-fuzz",
    [1, -2, 300000, -2147483648],
    Ok(FixedArray::from_array([0L, 123456789012345L, -999999999999L])),
    Some((true, '好', 3.141592653589793)),
  )
  let encoded = @repr.encode_bytes(complex)
  let ok : (
    String,
    Array[Int32],
    Result[FixedArray[Int64], String],
    (Bool, Char, Double)?,
  ) = @repr.decode_bytes(encoded)
  assert_eq(ok.0, complex.0)
  assert_eq(ok.1, complex.1)
  assert_eq(ok.3, complex.3)
  for n in 0..<encoded.length() {
    let prefix = encoded[:n]
    let rejected = try {
      let _ : (
        String,
        Array[Int32],
        Result[FixedArray[Int64], String],
        (Bool, Char, Double)?,
      ) = @repr.decode_view(prefix)
      false
    } catch {
      _ => true
    }
    assert_true(rejected)
  }
}

///|
#valtype
#derive(Eq, Debug)
struct UnpaddedPair {
  a : Int32
  b : Byte
}

///|
impl @repr.Fixed for UnpaddedPair with fn layout() {
  @repr.Layout::const_new(5, align=4)
}

///|
impl @repr.Fixed for UnpaddedPair with fn decode_fixed(r) {
  { a: r.i32_le(0), b: r.u8(4), }
}

///|
impl @repr.Fixed for UnpaddedPair with fn encode_fixed(self, w) {
  w.i32_le(0, self.a)
  w.u8(4, self.b)
}

///|
#valtype
struct ZeroSizedFixed {}

///|
impl @repr.Fixed for ZeroSizedFixed with fn layout() {
  @repr.Layout::const_new(0, align=1)
}

///|
impl @repr.Fixed for ZeroSizedFixed with fn decode_fixed(_r) {
  ZeroSizedFixed::{ }
}

///|
impl @repr.Fixed for ZeroSizedFixed with fn encode_fixed(_self, _w) {
  ()
}

///|
test "Scratch::decode_array_from aligned stride, ZST rejection, and String/Bytes error parity" {
  let raw = FixedArray::make(16, b'\x00')
  @repr.write_fixed(raw, 0, UnpaddedPair::{ a: 111, b: b'\x01', })
  @repr.write_fixed(raw, 8, UnpaddedPair::{ a: 222, b: b'\x02', })
  let scratch = @repr.Scratch::new(capacity=32)
  let items : Array[UnpaddedPair] = scratch.decode_array_from(2, (buf, len) => {
    assert_eq(len, 16)
    for i in 0..<len {
      buf[i] = raw[i]
    }
  })
  assert_eq(items.length(), 2)
  assert_eq(items[0], UnpaddedPair::{ a: 111, b: b'\x01', })
  assert_eq(items[1], UnpaddedPair::{ a: 222, b: b'\x02', })

  let zst_err = try {
    let _ : Array[ZeroSizedFixed] = scratch.decode_array_from(0x7FFF_FFFF, fn(
      _b,
      _l,
    ) {
      ()
    })
    false
  } catch {
    @repr.LimitExceeded(@repr.ZeroSizedSeq) => true
    _ => false
  }
  assert_true(zst_err)

  let bomb = b"\xFF\xFF\xFF\x7F"
  let str_eof = try {
    let _ : String = @repr.decode_bytes(bomb)
    false
  } catch {
    @repr.UnexpectedEof(need=0x7FFF_FFFF, remaining=0) => true
    _ => false
  }
  let bytes_eof = try {
    let _ : Bytes = @repr.decode_bytes(bomb)
    false
  } catch {
    @repr.UnexpectedEof(need=0x7FFF_FFFF, remaining=0) => true
    _ => false
  }
  assert_true(str_eof)
  assert_true(bytes_eof)
}

///|
fn xorshift64(state : Ref[UInt64]) -> UInt64 {
  let mut x = state.val
  x = x ^ (x << 13)
  x = x ^ (x >> 7)
  x = x ^ (x << 17)
  state.val = x
  x
}

///|
test "PRNG fuzz: 2500 random & mutated payloads never panic" {
  let rng : Ref[UInt64] = { val: 0x9E37_79B9_7F4A_7C15UL, }
  let limits = @repr.DecodeLimits::untrusted()
  for _ in 0..<2500 {
    let len = (xorshift64(rng) % 64UL).to_int()
    let data = Bytes::makei(len, fn(_i) { (xorshift64(rng) & 0xFFUL).to_byte() })
    ignore(
      try_decode_with_limits(data, limits, Packet::{
        name: "",
        id: 0,
        tags: [],
        meta: None,
      }),
    )
    ignore(try_decode_with_limits(data, limits, ([] : Array[Unit])))
    ignore(try_decode_with_limits(data, limits, ([] : Array[String])))
    ignore(
      try_decode_with_limits(
        data,
        limits,
        (0, false, 'a', @repr.Bytes4::zero()),
      ),
    )
    ignore(
      (@repr.decode_fixed_bytes(data) : TaggedVal) catch {
        _ => TaggedVal::{ tag: b'\x00', val: 0, }
      },
    )
    ignore(
      (@repr.decode_fixed_bytes(data) : PngIhdr) catch {
        _ =>
          PngIhdr::{
            width: 0U,
            height: 0U,
            depth: b'\x00',
            color_type: b'\x00',
            compression: b'\x00',
          }
      },
    )
    ignore(
      (@repr.decode_fixed_bytes(data) : CameraUbo) catch {
        _ => CameraUbo::{ fov: 0.0, aspect: 0.0, near: 0.0, }
      },
    )
    ignore(
      (@repr.decode_fixed_bytes(data) : TailPadStruct) catch {
        _ => TailPadStruct::{ a: 0, b: b'\x00', }
      },
    )
  }
}

///|
test "StreamWriter::reset reuse, direct bytes4..64/fixed, is_zero_range, UTF-8 surrogate rejection" {
  let w = @repr.StreamWriter::new(capacity=16)
  @repr.write_wire(w, "hello")
  let b1 = w.to_bytes()
  w.reset()
  assert_eq(w.length(), 0)
  @repr.write_wire(w, "世界🚀")
  let b2 = w.to_bytes()
  assert_eq((@repr.decode_bytes(b1) : String), "hello")
  assert_eq((@repr.decode_bytes(b2) : String), "世界🚀")

  let mixed = "abcé中🚀!"
  let raw_mixed = @repr.encode_bytes(mixed)
  assert_eq((@repr.decode_bytes(raw_mixed) : String), mixed)

  let lone_lead = Bytes::from_array([b'\x00', b'\xD8']).to_unchecked_string()
  let lead_err = try {
    ignore(@repr.encode_bytes(lone_lead))
    false
  } catch {
    @repr.InvalidUtf8 => true
    _ => false
  }
  assert_true(lead_err)
  let lone_trail = Bytes::from_array([b'\x00', b'\xDC']).to_unchecked_string()
  let trail_err = try {
    ignore(@repr.encode_bytes(lone_trail))
    false
  } catch {
    @repr.InvalidUtf8 => true
    _ => false
  }
  assert_true(trail_err)

  let buf = FixedArray::make(128, b'\x00')
  let ws = @repr.WriteSlice::from_array(buf)
  let b4 = @repr.Bytes4::from_bytes(b"ABCD")
  let b8 = @repr.Bytes8::from_bytes(b"01234567")
  let b16 = @repr.Bytes16::from_bytes(b"0123456789ABCDEF")
  let b32 = @repr.Bytes32::from_bytes(Bytes::makei(32, i => i.to_byte()))
  let b64 = @repr.Bytes64::from_bytes(Bytes::makei(64, i => (64 - i).to_byte()))
  ws.bytes4(0, b4)
  ws.bytes8(4, b8)
  ws.bytes16(12, b16)
  ws.bytes32(28, b32)
  ws.bytes64(60, b64)
  let rs = @repr.ReadSlice::from_array(buf)
  assert_eq(rs.bytes4(0), b4)
  assert_eq(rs.bytes8(4), b8)
  assert_eq(rs.bytes16(12), b16)
  assert_eq(rs.bytes32(28), b32)
  assert_eq(rs.bytes64(60), b64)

  let tv = TaggedVal::{ tag: b'\x5A', val: -42, }
  let buf2 = FixedArray::make(16, b'\xAA')
  let ws2 = @repr.WriteSlice::from_array(buf2)
  ws2.fixed(4, tv)
  let rs2 = @repr.ReadSlice::from_array(buf2)
  assert_eq((rs2.fixed(4) : TaggedVal), tv)
  assert_eq(buf2[5], b'\x00')
  assert_eq(buf2[6], b'\x00')
  assert_eq(buf2[7], b'\x00')

  let zbuf = FixedArray::make(48, b'\x00')
  let zrs = @repr.ReadSlice::from_array(zbuf)
  for len in 0..<=33 {
    assert_true(zrs.is_zero_range(0, len))
    assert_true(zrs.is_zero_range(3, len))
  }
  for pos in 0..<33 {
    zbuf[pos] = b'\x01'
    let check_rs = @repr.ReadSlice::from_array(zbuf)
    assert_true(!check_rs.is_zero_range(0, pos + 1))
    if pos > 0 {
      assert_true(check_rs.is_zero_range(0, pos))
    }
    zbuf[pos] = b'\x00'
  }
}

///|
test "StreamWriter::as_bytes_view zero-copy and atomic UTF-8 fast/slow paths" {
  let w = @repr.StreamWriter::new(capacity=16, max_bytes=20)
  @repr.write_wire(w, "")
  assert_eq((@repr.decode_view(w.as_bytes_view()) : String), "")
  w.reset()
  @repr.write_wire(w, "ascii_123")
  assert_eq((@repr.decode_view(w.as_bytes_view()) : String), "ascii_123")
  let saved_len = w.length()
  let lone = Bytes::from_array([b'\x61', b'\x00', b'\x00', b'\xD8']).to_unchecked_string()
  let err_lone = try {
    @repr.write_wire(w, lone)
    false
  } catch {
    @repr.InvalidUtf8 => true
    _ => false
  }
  assert_true(err_lone)
  assert_eq(w.length(), saved_len)
  let err_budget = try {
    @repr.write_wire(w, "世界世界")
    false
  } catch {
    @repr.LimitExceeded(@repr.MaxBytes) => true
    _ => false
  }
  assert_true(err_budget)
  assert_eq(w.length(), saved_len)
  let w2 = @repr.StreamWriter::new(capacity=16)
  let long_ascii = "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_!@#$%^&*()-+=[]{}|;:,.<>?"
  @repr.write_wire(w2, long_ascii)
  assert_eq((@repr.decode_view(w2.as_bytes_view()) : String), long_ascii)
  w2.reset()
  @repr.write_wire(w2, "prefix-中🚀-suffix")
  assert_eq(
    (@repr.decode_view(w2.as_bytes_view()) : String),
    "prefix-中🚀-suffix",
  )
}

///|
test "StreamWriter::grow non-pow2 max_bytes, with_bytes_view, write_utf8 surrogates, varints, framed" {
  let w = @repr.StreamWriter::new(capacity=4, max_bytes=10)
  let bytes_8 = b"12345678"
  w.write_raw_bytes(bytes_8[:])
  assert_eq(w.length(), 8)
  let err_over = try {
    w.write_raw_bytes(b"901"[:])
    false
  } catch {
    @repr.LimitExceeded(@repr.MaxBytes) => true
    _ => false
  }
  assert_true(err_over)
  assert_eq(w.length(), 8)

  let got = w.with_bytes_view(fn(v) { v.to_owned() })
  assert_eq(got, bytes_8)

  let wu = @repr.StreamWriter::new(capacity=8)
  wu.write_utf8("abé中🚀!")
  assert_eq(wu.to_bytes(), b"ab\xC3\xA9\xE4\xB8\xAD\xF0\x9F\x9A\x80!")
  let saved = wu.length()
  let bad_s = Bytes::from_array([b'\x61', b'\x00', b'\x00', b'\xD8']).to_unchecked_string()
  let bad_err = try {
    wu.write_utf8(bad_s)
    false
  } catch {
    @repr.InvalidUtf8 => true
    _ => false
  }
  assert_true(bad_err)
  assert_eq(wu.length(), saved)

  let wv = @repr.StreamWriter::new(capacity=16)
  @repr.write_wire(wv, @repr.VarUInt32(0U))
  @repr.write_wire(wv, @repr.VarUInt32(127U))
  @repr.write_wire(wv, @repr.VarUInt32(128U))
  @repr.write_wire(wv, @repr.VarUInt32(0xFFFF_FFFFU))
  @repr.write_wire(wv, @repr.VarUInt64(0x1234_5678_9ABC_DEF0UL))
  @repr.write_wire(wv, @repr.VarInt32(0))
  @repr.write_wire(wv, @repr.VarInt32(-1))
  @repr.write_wire(wv, @repr.VarInt32(-2147483648))
  @repr.write_wire(wv, @repr.VarInt64(-9223372036854775808L))

  let rv = @repr.StreamReader::from_bytes(wv.to_bytes())
  assert_eq((@repr.read_wire(rv) : @repr.VarUInt32), @repr.VarUInt32(0U))
  assert_eq((@repr.read_wire(rv) : @repr.VarUInt32), @repr.VarUInt32(127U))
  assert_eq((@repr.read_wire(rv) : @repr.VarUInt32), @repr.VarUInt32(128U))
  assert_eq(
    (@repr.read_wire(rv) : @repr.VarUInt32),
    @repr.VarUInt32(0xFFFF_FFFFU),
  )
  assert_eq(
    (@repr.read_wire(rv) : @repr.VarUInt64),
    @repr.VarUInt64(0x1234_5678_9ABC_DEF0UL),
  )
  assert_eq((@repr.read_wire(rv) : @repr.VarInt32), @repr.VarInt32(0))
  assert_eq((@repr.read_wire(rv) : @repr.VarInt32), @repr.VarInt32(-1))
  assert_eq((@repr.read_wire(rv) : @repr.VarInt32), @repr.VarInt32(-2147483648))
  assert_eq(
    (@repr.read_wire(rv) : @repr.VarInt64),
    @repr.VarInt64(-9223372036854775808L),
  )

  let bad_u32 = Bytes::from_array([b'\x80', b'\x80', b'\x80', b'\x80', b'\x10'])
  let over_u32 = try {
    ignore(@repr.StreamReader::from_bytes(bad_u32).read_var_u32())
    false
  } catch {
    @repr.Overflow => true
    _ => false
  }
  assert_true(over_u32)

  let wf = @repr.StreamWriter::new(capacity=8)
  wf.write_framed(fw => {
    fw.write_u16_be(0x1234)
    fw.write_bool(true)
  })
  let saved_wf = wf.length()
  let wf_err = try {
    wf.write_framed(fn(fw) raise @repr.ReprError {
      fw.write_u32_le(0xDEAD_BEEFU)
      raise @repr.InvalidUtf8
    })
    false
  } catch {
    @repr.InvalidUtf8 => true
    _ => false
  }
  assert_true(wf_err)
  assert_eq(wf.length(), saved_wf)
  let rf = @repr.StreamReader::from_bytes(wf.to_bytes())
  let (h, flag) = rf.read_framed(sr => (sr.read_u16_be(), sr.read_bool()))
  assert_eq(h, (0x1234 : UInt16))
  assert_true(flag)
  assert_eq(rf.remaining(), 0)
  let rf2 = @repr.StreamReader::from_bytes(wf.to_bytes())
  let trail_err = try {
    ignore(rf2.read_framed(sr => sr.read_u16_be()))
    false
  } catch {
    @repr.TrailingBytes(1) => true
    _ => false
  }
  assert_true(trail_err)
  assert_eq(rf2.position(), 0)
}

///|
test "ReadCursor/WriteCursor packed array, ZST rejection, atomic failure rollback" {
  let buf = FixedArray::make(32, b'\x00')
  let wc = @repr.WriteSlice::from_array(buf).packed_cursor()
  wc.u8(b'\x7F')
  let items = [
    TaggedVal::{ tag: b'\x01', val: 11, },
    TaggedVal::{ tag: b'\x02', val: -22, },
  ]
  wc.array(items[:])
  let rc = @repr.ReadSlice::from_array(buf).packed_cursor()
  assert_eq(rc.u8(), b'\x7F')
  assert_eq((rc.array(2) : Array[TaggedVal]), items)

  let bad = Bytes::from_array([b'\x02', b'\x00', b'\xD8', b'\x00', b'\x00'])
  let rc_bad = @repr.ReadSlice::from_bytes(bad).c_cursor()
  let bad_bool = try {
    ignore(rc_bad.bool())
    false
  } catch {
    @repr.InvalidBool(b'\x02') => true
    _ => false
  }
  assert_true(bad_bool)
  assert_eq(rc_bad.position(), 0)
  let rc_char = @repr.ReadSlice::from_bytes(
    Bytes::from_array([b'\x00', b'\xD8', b'\x00', b'\x00']),
  ).c_cursor()
  let bad_char = try {
    ignore(rc_char.char_le())
    false
  } catch {
    @repr.InvalidChar(0xD800U) => true
    _ => false
  }
  assert_true(bad_char)
  assert_eq(rc_char.position(), 0)

  let sc = @repr.Scratch::new()
  let out_arr = FixedArray::make(16, b'\x00')
  sc.encode_array_into(items[:], (buf, n) => out_arr.unsafe_blit(0, buf, 0, n))
  let rs_out = @repr.ReadSlice::from_array(out_arr)
  assert_eq(rs_out.fixed_array(0, 2), items)
}

///|
test "FixedSlice, MutFixedSlice, FAM, TaggedUnionLayout, validate_fixed, decode_fixed_bytes_exact" {
  let hdr = TaggedVal::{ tag: b'\x09', val: 3, }
  let elems = [100, -200, 300]
  let fam_bytes = @repr.encode_fam(hdr, elems[:])
  let (got_hdr, got_slice) : (TaggedVal, @repr.FixedSlice[Int32]) = @repr.split_fam(
    fam_bytes[:],
    3,
  )
  assert_eq(got_hdr, hdr)
  assert_eq(got_slice.length(), 3)
  assert_eq(got_slice[0], 100)
  assert_eq(got_slice[1], -200)
  assert_eq(got_slice[2], 300)
  assert_eq(got_slice.sub(1, 2).to_array(), [-200, 300])

  let raw = FixedArray::make(16, b'\xAA')
  let ms : @repr.MutFixedSlice[Int32] = @repr.MutFixedSlice::from_array(raw)
  assert_eq(ms.length(), 4)
  ms.set(0, 10)
  ms.set(2, -30)
  assert_eq(ms.get(0), 10)
  assert_eq(ms.sub(2, 1).get(0), -30)

  let tv = TaggedVal::{ tag: b'\x03', val: 77, }
  let tv_bytes = @repr.encode_fixed_bytes(tv)
  @repr.validate_fixed((@repr.Type : @repr.Type[TaggedVal]), tv_bytes[:])
  assert_eq((@repr.decode_fixed_bytes_exact(tv_bytes) : TaggedVal), tv)
  let trailing = Bytes::from_array([
    b'\x03', b'\x00', b'\x00', b'\x00', b'\x4D', b'\x00', b'\x00', b'\x00', b'\xFF',
  ])
  let err_trail = try {
    ignore((@repr.decode_fixed_bytes_exact(trailing) : TaggedVal))
    false
  } catch {
    @repr.TrailingBytes(_) => true
    _ => false
  }
  assert_true(err_trail)

  let tu = @repr.TaggedUnionLayout::c(@repr.layout_u8, [
    @repr.layout_u16, @repr.layout_i64,
  ])
  assert_eq(tu.payload_offset(), 8)
  assert_eq(tu.payload_size(), 8)
  assert_eq(tu.layout().size(), 16)
  let ubuf = FixedArray::make(16, b'\xEE')
  let uws = @repr.WriteSlice::from_array(ubuf)
  uws.u8(0, b'\x02')
  uws.zero_range(1, 7)
  uws.write_union_variant(tu.payload_offset(), tu.payload_size(), 42L)
  assert_eq(ubuf[0], b'\x02')
  for i in 1..<8 {
    assert_eq(ubuf[i], b'\x00')
  }
  assert_eq(@repr.ReadSlice::from_array(ubuf).i64_le(8), 42L)
}

///|
test "BitReader/BitWriter Lsb0/Msb0 and bitfield helpers" {
  let w32 = @repr.set_bits_u32(0x1234_5678U, 4, 8, 0xABU)
  assert_eq(@repr.get_bits_u32(w32, 4, 8), 0xABU)
  assert_eq(@repr.get_signed_bits_i32(0xF0U, 4, 4), -1)
  let w64 = @repr.set_bits_u64(0UL, 30, 12, 0xABCUL)
  assert_eq(@repr.get_bits_u64(w64, 30, 12), 0xABCUL)
  assert_eq(@repr.get_signed_bits_i64(0x18UL, 0, 5), -8L)
  @repr.check_reserved_bits_u32(0x0FU, 0xFFU)
  let bad_rsv = try {
    @repr.check_reserved_bits_u32(0x10U, 0x0FU)
    false
  } catch {
    @repr.InvalidDiscriminant(_) => true
    _ => false
  }
  assert_true(bad_rsv)
  @repr.check_reserved_bits_u64(0x0FUL, 0xFFFF_FFFFUL)
  let bad_rsv64_hi = try {
    @repr.check_reserved_bits_u64(1UL << 40, 0xFFFF_FFFFUL)
    false
  } catch {
    @repr.InvalidDiscriminant(code) => code == 1 << 8
    _ => false
  }
  assert_true(bad_rsv64_hi)

  let lsb : @repr.BitOrder = @repr.Lsb0
  let bw_l = @repr.BitWriter::new(order=lsb)
  bw_l.write_bit(true)
  bw_l.write_u32(0b10110U, 5)
  bw_l.write_i32(-5, 6)
  bw_l.align_to_byte()
  bw_l.write_u64(0xDEAD_BEEFUL, 32)
  let br_l = @repr.BitReader::from_view(bw_l.to_bytes()[:], order=lsb)
  assert_true(br_l.read_bit())
  assert_eq(br_l.read_u32(5), 0b10110U)
  assert_eq(br_l.read_i32(6), -5)
  br_l.align_to_byte()
  assert_eq(br_l.read_u64(32), 0xDEAD_BEEFUL)

  let msb : @repr.BitOrder = @repr.Msb0
  let bw_m = @repr.BitWriter::new(order=msb)
  bw_m.write_u32(0b101U, 3)
  bw_m.write_u32(0b11001U, 5)
  bw_m.write_i64(-123L, 12)
  let br_m = @repr.BitReader::from_view(bw_m.to_bytes()[:], order=msb)
  assert_eq(br_m.read_u32(3), 0b101U)
  assert_eq(br_m.read_u32(5), 0b11001U)
  assert_eq(br_m.read_i64(12), -123L)
}

///|
test "Map and ReadOnlyArray Wire, Bytes4..64 Compare/Hash/Default" {
  let m : Map[String, Int32] = { "alpha": 1, "beta": -2 }
  let mb = @repr.encode_bytes(m)
  let m2 : Map[String, Int32] = @repr.decode_bytes(mb)
  assert_eq(m2, m)

  let roa : ReadOnlyArray[Int32] = [10, 20, 30]
  let rb = @repr.encode_bytes(roa)
  let roa2 : ReadOnlyArray[Int32] = @repr.decode_bytes(rb)
  assert_eq(roa2, roa)

  let z4 : @repr.Bytes4 = Default::default()
  let a4 = @repr.Bytes4::from_bytes(b"ABCD")
  assert_eq(z4.length(), 4)
  assert_true(z4 < a4)
  let hm : Map[@repr.Bytes4, Int32] = Map::from_array([(a4, 7), (z4, 0)])
  assert_eq(hm[a4], 7)
}

///|
test "bitfield shift+width signed overflow rejected" {
  let caught_get32 = try {
    ignore(@repr.get_bits_u32(0x8000_0000U, 0x7FFF_FFFF, 1))
    false
  } catch {
    @repr.InvalidLayout(..) => true
    _ => false
  }
  assert_true(caught_get32)

  let caught_set32 = try {
    ignore(@repr.set_bits_u32(0U, 0x7FFF_FFFF, 1, 1U))
    false
  } catch {
    @repr.InvalidLayout(..) => true
    _ => false
  }
  assert_true(caught_set32)

  let caught_get64 = try {
    ignore(@repr.get_bits_u64(0x8000_0000_0000_0000UL, 0x7FFF_FFFF, 1))
    false
  } catch {
    @repr.InvalidLayout(..) => true
    _ => false
  }
  assert_true(caught_get64)

  let caught_set64 = try {
    ignore(@repr.set_bits_u64(0UL, 0x7FFF_FFFF, 1, 1UL))
    false
  } catch {
    @repr.InvalidLayout(..) => true
    _ => false
  }
  assert_true(caught_set64)

  let caught_s32 = try {
    ignore(@repr.get_signed_bits_i32(0x8000_0000U, 0x7FFF_FFFF, 1))
    false
  } catch {
    @repr.InvalidLayout(..) => true
    _ => false
  }
  assert_true(caught_s32)

  let caught_s64 = try {
    ignore(@repr.get_signed_bits_i64(0x8000_0000_0000_0000UL, 0x7FFF_FFFF, 1))
    false
  } catch {
    @repr.InvalidLayout(..) => true
    _ => false
  }
  assert_true(caught_s64)
}
