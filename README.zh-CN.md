# repr

[English](README.md) | 简体中文

覆盖 `native`、`wasm-gc` 与 `js` 的二进制布局计算、定长内存 `Fixed` codec 与带预算限制的 `Wire` codec。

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

在 `moon.pkg` 中导入 `graft-contrib/repr` 后，会自动导出编译期 macro（`#@repr.fixed` 与 `#@repr.bitfield`，由 `export_macros = "./macros"` 提供）。

## Packages

| Package | Targets | Contents |
|---|---|---|
| `graft-contrib/repr` | all | `Layout` / `StructLayout`、`ReadSlice` / `WriteSlice`、`Fixed` codec、带预算限制的 `Wire` codec |
| `repr/macros` | all | `#@repr.fixed` 与 `#@repr.bitfield` 编译期 macro |
| `repr/row` | all | 零 macro 结构化 C-ABI / packed `Fixed` 与 `Wire` codec、静态 size/offset 校验、上下文 `ByteOrder` |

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
let raw = @repr.encode_fixed_bytes(hdr)                   // 8 字节，length 位于偏移 4
let back : FrameHeader = @repr.decode_fixed_bytes_exact(raw)

let flags : PacketFlags = { urgent: true, kind: b'\x05', seq: 42U }
let packed = flags.pack()                                 // PacketFlagsBits（4 字节）
let unpacked = packed.unpack()                            // flags
```

## Row Codecs

`repr/row` 在编译期计算布局，无需 macro 即可对 NamedTuple 与公开 struct 做编解码：

```gmbt
#derive(Eq, Debug)
pub(all) struct TelemetryPoint {
  tag : Byte
  value : UInt32
}

@row.check_size[TelemetryPoint, 8]()
let pt : TelemetryPoint = { tag: b'\x2A', value: 0x1234_5678U }

let c_bytes = @row.encode_c_struct(pt)                             // 8 字节（C ABI）
let value = @row.read_struct_field[TelemetryPoint, "value"](c_bytes)
let packed = @row.encode_packed_struct(pt)                         // 5 字节（packed）
let wire = @row.encode_wire_struct(pt)                             // Wire 字节流

given _endian : @row.ByteOrder = .Big
let be_bytes = @row.encode_endian_c_struct(pt)
let decoded : TelemetryPoint = @row.decode_endian_c_struct(be_bytes)
```

## Pure MoonBit

根包 `graft-contrib/repr` 启用了 `mbt_compat = "strict"`，可直接在标准 `.mbt` 中使用，零 Graft 依赖：

```mbt
let layout = @repr.StructLayout::c([@repr.layout_u8, @repr.layout_i32])
let total = layout.layout()          // size = 8, align = 4
let second_off = layout.offset(1)    // 4

let magic = @repr.Bytes4::from_bytes(b"\xCA\xFE\xBA\xBE")
let raw = @repr.encode_fixed_bytes(magic)
let back : @repr.Bytes4 = @repr.decode_fixed_bytes_exact(raw)

let encoded = @repr.encode_bytes((7U, "hello"))
let limits = @repr.DecodeLimits::new(max_bytes=64, max_depth=8)
let decoded : (UInt32, String) = @repr.decode_bytes(encoded, limits~)
```
