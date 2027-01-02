///|
fn[T : @repr.Fixed, K] bench_fixed_roundtrip(
  b : @bench.T,
  name : String,
  buf_size : Int32,
  count : UInt32,
  value : T,
  extract : (T) -> K,
) -> Unit {
  let buf = FixedArray::make(buf_size, b'\x00')
  b.bench(name~, count~, () => {
    @repr.write_fixed(buf, 0, value) catch {
      _ => abort("write")
    }
    let out : T = @repr.read_fixed_from_array(buf) catch { _ => abort("read") }
    b.keep(extract(out))
  })
}

///|
test "bench: Fixed encode/decode TaggedVal" {
  let b : @bench.T = @bench.Bench()
  let tv = TaggedVal::{ tag: b'\x7F', val: 0x11223344, }
  bench_fixed_roundtrip(b, "repr_fixed_tagged_roundtrip", 8, 10U, tv, fn(out) {
    out.val
  })
}

///|
test "bench: Fixed encode/decode CursorTaggedVal" {
  let b : @bench.T = @bench.Bench()
  let tv = CursorTaggedVal::{ tag: b'\x7F', val: 0x11223344, }
  bench_fixed_roundtrip(b, "repr_fixed_tagged_cursor_roundtrip", 8, 10U, tv, fn(
    out,
  ) {
    out.val
  })
}

///|
test "bench: Fixed encode/decode PngIhdr (packed BE)" {
  let b : @bench.T = @bench.Bench()
  let ihdr : PngIhdr = {
    width: 1920U,
    height: 1080U,
    depth: b'\x08',
    color_type: b'\x06',
    compression: b'\x00',
  }
  bench_fixed_roundtrip(b, "repr_fixed_ihdr_roundtrip", 11, 10U, ihdr, fn(out) {
    out.width
  })
}

///|
test "bench: Fixed CameraUbo (C align 16)" {
  let b : @bench.T = @bench.Bench()
  let ubo : CameraUbo = { fov: 1.5, aspect: 1.75, near: 0.25, }
  bench_fixed_roundtrip(b, "repr_fixed_ubo_roundtrip", 16, 10U, ubo, fn(out) {
    out.fov
  })
}

///|
test "bench: Scratch::decode_array_from 64 TaggedVal" {
  let b : @bench.T = @bench.Bench()
  let elems = 64
  let stride = 8
  let count = 10U
  let src = FixedArray::make(elems * stride, b'\x00')
  for i in 0..<elems {
    @repr.write_fixed(src, i * stride, TaggedVal::{
      tag: i.to_byte(),
      val: i * 17,
    }) catch {
      _ => abort("init")
    }
  }
  let scratch = @repr.Scratch::new(capacity=elems * stride)
  b.bench(name="repr_scratch_decode_64", count~, () => {
    let arr : Array[TaggedVal] = scratch.decode_array_from(elems, (buf, len) => {
      buf.unsafe_blit(0, src, 0, len)
    }) catch {
      _ => abort("decode")
    }
    b.keep(arr[elems - 1].val)
  })
}

///|
test "bench: Wire Packet encode/decode" {
  let b : @bench.T = @bench.Bench()
  let pkt : Packet = {
    name: "hello 世界",
    id: 42,
    tags: ["alpha", "beta", "gamma"],
    meta: Some((-1234567890123L, true)),
  }
  b.bench(name="repr_wire_packet_roundtrip", count=10U, () => {
    let raw = @repr.encode_bytes(pkt) catch { _ => abort("encode") }
    let out : Packet = @repr.decode_view(raw[:]) catch { _ => abort("decode") }
    b.keep(out.id)
  })
  let writer = @repr.StreamWriter::new(capacity=128)
  b.bench(name="repr_wire_packet_reuse_writer", count=10U, () => {
    writer.reset()
    @repr.write_wire(writer, pkt) catch {
      _ => abort("encode")
    }
    let raw = writer.to_bytes()
    let out : Packet = @repr.decode_view(raw[:]) catch { _ => abort("decode") }
    b.keep(out.id)
  })
  b.bench(name="repr_wire_packet_reuse_zero_copy", count=10U, () => {
    writer.reset()
    @repr.write_wire(writer, pkt) catch {
      _ => abort("encode")
    }
    let out : Packet = @repr.decode_view(writer.as_bytes_view()) catch {
      _ => abort("decode")
    }
    b.keep(out.id)
  })
}
