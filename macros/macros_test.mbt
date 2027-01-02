///|
fn mk_field(
  name : String,
  ty : @elab.Ty,
  attrs~ : Array[@elab.AttrView] = [],
) -> @elab.FieldView {
  {
    name,
    ty,
    mutable: false,
    vis: Pub,
    attrs,
    doc: "",
    span: @elab.Span::empty(),
  }
}

///|
fn mk_attr(pkg : String, name : String, raw~ : String = "") -> @elab.AttrView {
  @elab.AttrView::new(
    name,
    pkg~,
    is_macro=!pkg.is_empty(),
    args=@elab.Syntax::from_raw(raw, kind=AttrArgs),
    span=@elab.Span::empty(),
  )
}

///|
fn render_decl_out(out : @elab.DeclOut) -> String {
  match out {
    Items(items~, ..) => items.render_debug()
    Replace(q) => q.render_debug()
  }
}

///|
fn make_site(
  name : String,
  item_name : String,
  fields : Array[@elab.FieldView],
  raw_body~ : String = "",
  is_enum~ : Bool = false,
  item_pub~ : Bool = true,
  type_params~ : Array[String] = [],
) -> @elab.DeclSite {
  let vis : @elab.Visibility = if item_pub { Pub } else { Default }
  let target : @elab.DeclView = if is_enum {
    Enum({
      name: item_name,
      pkg: "example/app",
      vis,
      is_error: false,
      type_params,
      variants: [],
      attrs: [],
      doc: "",
      span: @elab.Span::empty(),
    })
  } else {
    Struct({
      name: item_name,
      pkg: "example/app",
      vis,
      type_params,
      fields,
      attrs: [],
      doc: "",
      span: @elab.Span::empty(),
    })
  }
  let sp = @elab.Span::new(File(0), 0, raw_body.length())
  Attr(
    macro_alias="repr",
    name~,
    target~,
    args=@elab.Syntax::from_raw(raw_body, kind=AttrArgs, span=sp),
    span=sp,
  )
}

///|
fn assert_macro_err(
  f : () -> @elab.DeclOut raise @elab.ElabFail,
  needle : String,
) -> Unit raise {
  let msg = try {
    let _ = f()
    fail("expected macro to fail")
  } catch {
    @elab.ElabFail::Failed(diag) => diag.message
    _ => fail("unexpected ElabFail variant")
  }
  if !needle.is_empty() {
    assert_true(msg.contains(needle))
  }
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
test "macros: #@repr.fixed emits @repr. prefix for external consumers and validates options" {
  let site = make_site(
    "fixed",
    "Header",
    [
      mk_field("magic", Prim(UInt), attrs=[mk_attr("repr", "be")]),
      mk_field("flags", Prim(Byte)),
      mk_field("len", Prim(UInt16)),
    ],
    raw_body="C, align=16",
  )
  let out = @macros.macro_fixed(
    @elab.DeclCtx::mock(pkg_name="example/app"),
    site,
  )
  let code = norm_ws(render_decl_out(out))
  assert_true(code.contains("pub impl @repr.Fixed for Header"))
  assert_true(
    code.contains("@repr.Layout::const_new( 16, align=16, )") ||
    code.contains("@repr.Layout::const_new(16, align=16)"),
  )
  assert_true(code.contains("r.u32_be(0)"))
  assert_true(code.contains("w.u8(5, b'\\x00')"))
  assert_true(code.contains("w.zero_range(8, 8)"))

  assert_macro_err(
    () => {
      @macros.macro_fixed(
        @elab.DeclCtx::mock(pkg_name="example/app"),
        make_site(
          "fixed",
          "BadAlign",
          [mk_field("x", Prim(UInt))],
          raw_body="C, align=3",
        ),
      )
    },
    "power of two",
  )

  assert_macro_err(
    () => {
      @macros.macro_fixed(
        @elab.DeclCtx::mock(pkg_name="example/app"),
        make_site(
          "fixed",
          "BadTrans",
          [mk_field("a", Prim(UInt)), mk_field("b", Prim(UInt))],
          raw_body="transparent",
        ),
      )
    },
    "exactly 1 field",
  )

  assert_macro_err(
    () => {
      @macros.macro_fixed(
        @elab.DeclCtx::mock(pkg_name="example/app"),
        make_site(
          "fixed",
          "NotStruct",
          [mk_field("a", Prim(UInt))],
          is_enum=true,
        ),
      )
    },
    "",
  )
}

///|
test "macros: #@repr.bitfield validates widths, carrier overflow, and generates Fixed" {
  let ok_site = make_site(
    "bitfield",
    "PktFlags",
    [
      mk_field("fin", Prim(Bool)),
      mk_field("kind", Prim(Byte), attrs=[mk_attr("repr", "bits", raw="3")]),
      mk_field("seq", Prim(UInt), attrs=[mk_attr("repr", "bits", raw="28")]),
    ],
    raw_body="u32",
  )
  let out = @macros.macro_bitfield(
    @elab.DeclCtx::mock(pkg_name="example/app"),
    ok_site,
  )
  let code = norm_ws(render_decl_out(out))
  assert_true(code.contains("pub struct PktFlagsBits(UInt32)"))
  assert_true(
    code.contains("pub impl @repr.Fixed for PktFlagsBits"),
  )

  assert_macro_err(
    () => {
      @macros.macro_bitfield(
        @elab.DeclCtx::mock(pkg_name="example/app"),
        make_site(
          "bitfield",
          "TooWide",
          [
            mk_field("a", Prim(UInt), attrs=[mk_attr("repr", "bits", raw="20")]),
            mk_field("b", Prim(UInt), attrs=[mk_attr("repr", "bits", raw="13")]),
          ],
          raw_body="u32",
        ),
      )
    },
    "exceeds u32",
  )

  assert_macro_err(
    () => {
      @macros.macro_bitfield(
        @elab.DeclCtx::mock(pkg_name="example/app"),
        make_site(
          "bitfield",
          "BadBool",
          [
            mk_field("flag", Prim(Bool), attrs=[
              mk_attr("repr", "bits", raw="2"),
            ]),
          ],
          raw_body="u32",
        ),
      )
    },
    "exceeds Bool capacity",
  )

  assert_macro_err(
    () => {
      @macros.macro_fixed(
        @elab.DeclCtx::mock(pkg_name="example/app"),
        make_site(
          "fixed",
          "BadEndian",
          [
            mk_field("x", Prim(UInt), attrs=[
              mk_attr("repr", "be"),
              mk_attr("repr", "le"),
            ]),
          ],
          raw_body="C",
        ),
      )
    },
    "both #@repr.be and #@repr.le",
  )

  let be_u16 = @elab.Ty::Named(@elab.TypeRef::new("", "Be"), [Prim(UInt16)])
  let le_u32 = @elab.Ty::Named(@elab.TypeRef::new("graft-contrib/repr", "Le"), [
    Prim(UInt),
  ])
  let wr_out = @macros.macro_fixed(
    @elab.DeclCtx::mock(pkg_name="example/app"),
    make_site(
      "fixed",
      "NetHdr",
      [mk_field("port", be_u16), mk_field("seq", le_u32)],
      raw_body="C",
    ),
  )
  let wr_code = norm_ws(render_decl_out(wr_out))
  assert_true(
    wr_code.contains("@repr.Layout::const_new( 8, align=4, )") ||
    wr_code.contains("@repr.Layout::const_new(8, align=4)"),
  )
  assert_true(wr_code.contains("r.sub(0, 2)"))
  assert_true(wr_code.contains("r.sub(4, 4)"))

  let sb_out = @macros.macro_bitfield(
    @elab.DeclCtx::mock(pkg_name="example/app"),
    make_site(
      "bitfield",
      "DeltaWord",
      [
        mk_field("dx", Prim(Int16), attrs=[mk_attr("repr", "bits", raw="5")]),
        mk_field("dy", Prim(Int), attrs=[mk_attr("repr", "bits", raw="12")]),
        mk_field("dz", Prim(Int64), attrs=[mk_attr("repr", "bits", raw="15")]),
      ],
      raw_body="u32, be",
    ),
  )
  let sb_code = render_decl_out(sb_out)
  assert_true(sb_code.contains("r.u32_be(0)"))
  assert_true(sb_code.contains("<< 27) >> 27"))
  assert_true(sb_code.contains("<< 20) >> 20"))
  assert_true(sb_code.contains("<< 49) >> 49"))

  assert_macro_err(
    () => {
      @macros.macro_bitfield(
        @elab.DeclCtx::mock(pkg_name="example/app"),
        make_site(
          "bitfield",
          "BadOpt",
          [mk_field("x", Prim(Byte))],
          raw_body="u32, bogus",
        ),
      )
    },
    "",
  )

  assert_macro_err(
    () => {
      @macros.macro_bitfield(
        @elab.DeclCtx::mock(pkg_name="example/app"),
        make_site(
          "bitfield",
          "BadOverride",
          [mk_field("flags", Prim(Byte))],
          raw_body="u32, flgas=4",
        ),
      )
    },
    "unknown field override 'flgas'",
  )

  let dr_out = @macros.macro_fixed(
    @elab.DeclCtx::mock(pkg_name="myorg/app/repr"),
    make_site(
      "fixed",
      "DownstreamHdr",
      [mk_field("x", Prim(UInt))],
      raw_body="C",
    ),
  )
  assert_true(
    norm_ws(render_decl_out(dr_out)).contains(
      "pub impl @repr.Fixed for DownstreamHdr",
    ),
  )

  assert_macro_err(
    () => {
      @macros.macro_fixed(
        @elab.DeclCtx::mock(pkg_name="example/app"),
        make_site(
          "fixed",
          "BadPacked",
          [mk_field("x", Prim(UInt))],
          raw_body="packed, align=16",
        ),
      )
    },
    "cannot be combined",
  )

  assert_macro_err(
    () => {
      @macros.macro_fixed(
        @elab.DeclCtx::mock(pkg_name="example/app"),
        make_site(
          "fixed",
          "BadTransOpt",
          [mk_field("x", Prim(UInt))],
          raw_body="transparent, bogus",
        ),
      )
    },
    "unsupported option",
  )

  assert_macro_err(
    () => {
      @macros.macro_fixed(
        @elab.DeclCtx::mock(pkg_name="example/app"),
        make_site(
          "fixed",
          "BadPackedC",
          [mk_field("x", Prim(UInt))],
          raw_body="packed, C",
        ),
      )
    },
    "cannot combine",
  )

  assert_macro_err(
    () => {
      @macros.macro_fixed(
        @elab.DeclCtx::mock(pkg_name="example/app"),
        make_site(
          "fixed",
          "BadPackedTrans",
          [mk_field("x", Prim(UInt))],
          raw_body="packed, transparent",
        ),
      )
    },
    "cannot be combined",
  )

  let semtoks : Array[@elab.SemanticToken] = []
  let hovers : Array[@elab.HoverTip] = []
  let ca_out = @macros.macro_fixed(
    @elab.DeclCtx::mock(pkg_name="example/app", semtoks~, hovers~),
    make_site(
      "fixed",
      "CallAlignHdr",
      [mk_field("x", Prim(UInt))],
      raw_body="C, align(8)",
    ),
  )
  assert_true(render_decl_out(ca_out).contains("align=8"))
  assert_true(semtoks.length() >= 1)
  assert_true(hovers.length() >= 1)

  assert_macro_err(
    () => {
      @macros.macro_bitfield(
        @elab.DeclCtx::mock(pkg_name="example/app"),
        make_site(
          "bitfield",
          "DupOverride",
          [mk_field("flags", Prim(Byte))],
          raw_body="u32, flags=4, flags=2",
        ),
      )
    },
    "duplicate field override",
  )
}
