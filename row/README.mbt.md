# repr/row

Compile-time C-ABI and packed layouts, structural `Fixed` and `Wire` codecs, and contextual byte-order helpers for named tuples and public structs.

## Layouts

```gmbt
#derive(Eq, Debug)
pub(all) struct TelemetryPoint {
  tag : Byte
  value : UInt32
}

let c_size = @row.size[TelemetryPoint]()                         // 8
let p_size = @row.packed_size[TelemetryPoint]()                  // 5
let off = @row.struct_field_offset[TelemetryPoint, "value"]()    // 4
@row.check_size[TelemetryPoint, 8]()
```

## Codecs

```gmbt
let pt : TelemetryPoint = { tag: b'\x2A', value: 0x1234_5678U }

let c_bytes = @row.encode_c_struct(pt)                           // 8 bytes
let value = @row.read_struct_field[TelemetryPoint, "value"](c_bytes)
let from_c : TelemetryPoint = @row.decode_c_struct(c_bytes)

let packed = @row.encode_packed_struct(pt)                       // 5 bytes
let from_packed : TelemetryPoint = @row.decode_packed_struct(packed)

let wire = @row.encode_wire_struct(pt)
let from_wire : TelemetryPoint = @row.decode_wire_struct(wire)
```

## Byte Order

```gmbt
given _endian : @row.ByteOrder = .Big
let be_bytes = @row.encode_endian_c_struct(pt)
let back : TelemetryPoint = @row.decode_endian_c_struct(be_bytes)
```
