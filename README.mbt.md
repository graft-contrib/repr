# repr

English | [简体中文](README.zh-CN.md)

Binary layout calculation, fixed-size memory codecs, and budget-guarded wire codecs across `native`, `wasm-gc`, and `js`.

## Contents

- [Install](#install)
- [Packages](#packages)
- [Macros](#macros)
- [Row Codecs](#row-codecs)
- [Pure MoonBit](#pure-moonbit)

## Install

```bash
moon add graft-contrib/repr
```

Importing `graft-contrib/repr` in `moon.pkg` automatically exports its compile-time macros (`#@repr.fixed` and `#@repr.bitfield`) via `export_macros = "./macros"`.

## Packages

| Package | Targets | Contents |
|---|---|---|
| `graft-contrib/repr` | all | `Layout` / `StructLayout`, `ReadSlice` / `WriteSlice`, `Fixed` codecs, budget-guarded `Wire` codecs |
| `repr/macros` | all | `#@repr.fixed` and `#@repr.bitfield` compile-time macros |
| `repr/row` | all | Zero-macro structural C-ABI/packed `Fixed` and `Wire` codecs, static size/offset checks, contextual `ByteOrder` |

## Macros

```gmbt
#derive(Eq, Debug)
#@repr.fixed(C)
priv struct FrameHeader {
  tag : Byte
  length : UInt32
}

#derive(Eq, Debug)
#@repr.bitfield(u32, urgent=1, kind=3, seq=28)
priv struct PacketFlags {
  urgent : Bool
  kind : Byte
  seq : UInt32
}

let hdr : FrameHeader = { tag: b'\x7F', length: 0x0102_0304U }
let raw = @repr.encode_fixed_bytes(hdr)                   // 8 bytes, length at offset 4
let back : FrameHeader = @repr.decode_fixed_bytes_exact(raw)

let flags : PacketFlags = { urgent: true, kind: b'\x05', seq: 42U }
let packed = flags.pack()                                 // PacketFlagsBits (4 bytes)
let unpacked = packed.unpack()                            // flags
```

## Row Codecs

`repr/row` computes layouts at compile time and encodes/decodes named tuples and public structs without macros:

```gmbt
#derive(Eq, Debug)
pub(all) struct TelemetryPoint {
  tag : Byte
  value : UInt32
}

@row.check_size[TelemetryPoint, 8]()
let pt : TelemetryPoint = { tag: b'\x2A', value: 0x1234_5678U }

let c_bytes = @row.encode_c_struct(pt)                             // 8 bytes (C ABI)
let value = @row.read_struct_field[TelemetryPoint, "value"](c_bytes)
let packed = @row.encode_packed_struct(pt)                         // 5 bytes (packed)
let wire = @row.encode_wire_struct(pt)                             // framed wire bytes

given _endian : @row.ByteOrder = .Big
let be_bytes = @row.encode_endian_c_struct(pt)
let decoded : TelemetryPoint = @row.decode_endian_c_struct(be_bytes)
```

## Pure MoonBit

The root `graft-contrib/repr` package enforces `mbt_compat = "strict"` and works directly in standard `.mbt` with zero Graft dependency:

```mbt nocheck
///|
let layout = @repr.StructLayout::c([@repr.layout_u8, @repr.layout_i32])

///|
let total = layout.layout() // size = 8, align = 4

///|
let second_off = layout.offset(1) // 4

///|
let magic = @repr.Bytes4::from_bytes(b"\xCA\xFE\xBA\xBE")

///|
let raw = @repr.encode_fixed_bytes(magic)

///|
let back : @repr.Bytes4 = @repr.decode_fixed_bytes_exact(raw)

///|
let encoded = @repr.encode_bytes((7U, "hello"))

///|
let limits = @repr.DecodeLimits::new(max_bytes=64, max_depth=8)

///|
let decoded : (UInt32, String) = @repr.decode_bytes(encoded, limits~)
```
