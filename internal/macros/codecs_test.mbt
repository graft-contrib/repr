///|
fn make_const_site(
  name : String,
  raw_body : String,
  const_name~ : String = "",
) -> @elab.DeclSite {
  ConstExpr(
    macro_alias="repr_gen",
    name~,
    const_name~,
    is_pub=false,
    delim="brace",
    args=[],
    raw_body~,
    span=@elab.Span::empty(),
  )
}

///|
fn mock_ctx() -> @elab.DeclCtx {
  @elab.DeclCtx::mock(pkg_name="graft-contrib/repr")
}

///|
fn render_decl_out(out : @elab.DeclOut) -> String {
  match out {
    Items(items~, ..) => items.render_debug()
    Replace(q) => q.render_debug()
  }
}

///|
fn assert_fails(f : () -> @elab.DeclOut raise @elab.ElabFail) -> Unit raise {
  let failed = try {
    let _ = f()
    false
  } catch {
    @elab.ElabFail::Failed(_) => true
    _ => false
  }
  assert_true(failed)
}

///|
test "internal/macros: fixed_bytes generates complete BytesN API and validates length" {
  let code = render_decl_out(
    @macros.macro_fixed_bytes(
      mock_ctx(),
      make_const_site("fixed_bytes", "16", const_name="Bytes16"),
    ),
  )
  assert_true(code.contains("#valtype"))
  assert_true(code.contains("struct Bytes16"))
  assert_true(code.contains("pub extend Bytes16 with Eq::{equal}"))
  assert_true(code.contains("pub impl Default for Bytes16"))
  assert_true(code.contains("#alias(\"_[_]\")"))
  assert_true(code.contains("LengthMismatch(expected=16, actual=len)"))
  assert_true(code.contains("pub let layout_bytes16 : Layout"))
  assert_true(code.contains("pub impl Fixed for Bytes16"))
  assert_true(code.contains("pub impl Wire for Bytes16"))
  assert_true(code.contains("pub fn ReadSlice::bytes16"))
  assert_true(code.contains("pub fn WriteSlice::bytes16"))
  assert_true(code.contains("pub fn ReadCursor::bytes16"))
  assert_true(code.contains("pub fn WriteCursor::bytes16"))

  assert_fails(() => {
    @macros.macro_fixed_bytes(
      mock_ctx(),
      make_const_site("fixed_bytes", "0", const_name="Bytes0"),
    )
  })
  assert_fails(() => {
    @macros.macro_fixed_bytes(mock_ctx(), make_const_site("fixed_bytes", "4"))
  })
}

///|
fn norm_ws(s : String) -> String {
  let sb = StringBuilder()
  let mut in_ws = false
  for ch in s {
    if ch == ' ' || ch == '\n' || ch == '\r' || ch == '\t' {
      if !in_ws {
        sb.write_char(' ')
        in_ws = true
      }
    } else {
      sb.write_char(ch)
      in_ws = false
    }
  }
  sb.to_string()
}

///|
test "internal/macros: scalar_layouts, endian codecs, fixed_wrappers, and validation" {
  let sl_code = render_decl_out(
    @macros.macro_scalar_layouts(
      mock_ctx(),
      make_const_site("scalar_layouts", "u8: 1, 1; u64: 8, 8;"),
    ),
  )
  assert_true(
    sl_code.contains("pub let layout_u8 : Layout = { size: 1, align: 1, }"),
  )
  assert_true(
    sl_code.contains("pub let layout_u64 : Layout = { size: 8, align: 8, }"),
  )
  assert_fails(() => {
    @macros.macro_scalar_layouts(
      mock_ctx(),
      make_const_site("scalar_layouts", "bad: 4, 3;"),
    )
  })

  let sec_code = render_decl_out(
    @macros.macro_slice_endian_codecs(
      mock_ctx(),
      make_const_site("slice_endian_codecs", ""),
    ),
  )
  assert_true(sec_code.contains("pub fn ReadSlice::u32_be("))
  assert_true(sec_code.contains("pub fn WriteSlice::f64_le("))
  assert_true(
    norm_ws(sec_code).contains("validate_unicode_scalar( self.u32_be(offset) )") ||
    norm_ws(sec_code).contains("validate_unicode_scalar(self.u32_be(offset))"),
  )

  let cec_code = render_decl_out(
    @macros.macro_cursor_endian_codecs(
      mock_ctx(),
      make_const_site("cursor_endian_codecs", ""),
    ),
  )
  assert_true(cec_code.contains("pub fn ReadCursor::u64_be("))
  assert_true(cec_code.contains("pub fn WriteCursor::f32_be("))
  assert_true(cec_code.contains("errdefer self.restore_pos(saved)"))

  let stec_code = render_decl_out(
    @macros.macro_stream_endian_codecs(
      mock_ctx(),
      make_const_site("stream_endian_codecs", ""),
    ),
  )
  assert_true(stec_code.contains("pub fn StreamWriter::write_u32_be("))
  assert_true(stec_code.contains("pub fn StreamReader::read_f64_be("))

  let fw_code = render_decl_out(
    @macros.macro_fixed_wrappers(
      mock_ctx(),
      make_const_site("fixed_wrappers", "Le; Transparent;"),
    ),
  )
  assert_true(fw_code.contains("pub(all) struct Le[T](T)"))
  assert_true(fw_code.contains("pub impl[T : Fixed] Fixed for Transparent[T]"))
  assert_fails(() => {
    @macros.macro_fixed_wrappers(
      mock_ctx(),
      make_const_site("fixed_wrappers", ""),
    )
  })
}

///|
test "internal/macros: scalar_fixed, scalar_wire, varint_wire, and tuple_wire validation" {
  let sf_code = render_decl_out(
    @macros.macro_scalar_fixed(
      mock_ctx(),
      make_const_site(
        "scalar_fixed", "Byte: layout_u8, u8, u8; UInt32: layout_u32, u32_le, u32_be;",
      ),
    ),
  )
  let sf_norm = norm_ws(sf_code)
  assert_true(sf_norm.contains("#inline pub impl Fixed for Byte"))
  assert_true(
    sf_norm.contains(
      "#inline pub impl EndianFixed for UInt32 with fn decode_be_fixed",
    ),
  )
  assert_fails(() => {
    @macros.macro_scalar_fixed(
      mock_ctx(),
      make_const_site("scalar_fixed", "BadEntry"),
    )
  })

  let sw_code = render_decl_out(
    @macros.macro_scalar_wire(
      mock_ctx(),
      make_const_site("scalar_wire", "Int32: i32_le; Double: f64_le;"),
    ),
  )
  assert_true(sw_code.contains("w.write_i32_le(self)"))
  assert_true(sw_code.contains("r.read_f64_le()"))
  assert_fails(() => {
    @macros.macro_scalar_wire(mock_ctx(), make_const_site("scalar_wire", ""))
  })

  let vw_code = render_decl_out(
    @macros.macro_varint_wire(
      mock_ctx(),
      make_const_site("varint_wire", "UInt32, var_u32", const_name="VarUInt32"),
    ),
  )
  assert_true(vw_code.contains("pub(all) struct VarUInt32(UInt32)"))
  assert_true(vw_code.contains("pub extend VarUInt32 with Eq::{equal}"))
  assert_true(vw_code.contains("w.write_var_u32(v)"))
  assert_fails(() => {
    @macros.macro_varint_wire(
      mock_ctx(),
      make_const_site("varint_wire", "UInt32", const_name="VarUInt32"),
    )
  })

  let tw_code = norm_ws(
    render_decl_out(
      @macros.macro_tuple_wire(
        mock_ctx(),
        make_const_site("tuple_wire", "2..=3"),
      ),
    ),
  )
  assert_true(
    tw_code.contains("pub impl[ A : Wire , B : Wire ] Wire for (A, B)") ||
    tw_code.contains("pub impl[A : Wire, B : Wire] Wire for (A, B)"),
  )
  assert_true(
    tw_code.contains(
      "pub impl[ A : Wire , B : Wire , C : Wire ] Wire for (A, B, C)",
    ) ||
    tw_code.contains(
      "pub impl[A : Wire, B : Wire, C : Wire] Wire for (A, B, C)",
    ),
  )
  assert_true(tw_code.contains("defer w.leave_depth()"))
  assert_true(tw_code.contains("defer r.leave_depth()"))

  assert_fails(() => {
    @macros.macro_tuple_wire(mock_ctx(), make_const_site("tuple_wire", "1..=4"))
  })
  assert_fails(() => {
    @macros.macro_tuple_wire(mock_ctx(), make_const_site("tuple_wire", "5..=2"))
  })
  assert_fails(() => {
    @macros.macro_tuple_wire(
      mock_ctx(),
      make_const_site("tuple_wire", "2..=20"),
    )
  })
}
