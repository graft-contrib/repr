///|
/// Limit category reported when a `Wire` encode or decode exceeds a budget.
#derive(Eq, Debug)
pub(all) enum LimitKind {
  MaxDepth
  MaxBytes
  MaxElements
  ZeroSizedSeq
}

///|
pub extend LimitKind with Eq::{equal}

///|
pub impl Show for LimitKind with fn output(self, logger) {
  let label = match self {
    MaxDepth => "MaxDepth"
    MaxBytes => "MaxBytes"
    MaxElements => "MaxElements"
    ZeroSizedSeq => "ZeroSizedSeq"
  }
  logger.write_string(label)
}

///|
/// Errors raised by binary layout calculation and codec operations.
#non_exhaustive
#derive(Eq, Debug)
pub(all) suberror ReprError {
  OutOfBounds(offset~ : Int32, need~ : Int32, available~ : Int32)
  InvalidLayout(size~ : Int32, align~ : Int32)
  InvalidLength(Int32)
  Overflow
  UnexpectedEof(need~ : Int32, remaining~ : Int32)
  TrailingBytes(Int32)
  LengthMismatch(expected~ : Int32, actual~ : Int32)
  LimitExceeded(LimitKind)
  InvalidBool(Byte)
  InvalidChar(UInt32)
  InvalidDiscriminant(Int32)
  InvalidUtf8
}

///|
pub extend ReprError with Eq::{equal}

///|
pub impl Show for ReprError with fn output(self, logger) {
  let text = match self {
    OutOfBounds(offset~, need~, available~) =>
      "ReprError::OutOfBounds(offset=\{offset}, need=\{need}, available=\{available})"
    InvalidLayout(size~, align~) =>
      "ReprError::InvalidLayout(size=\{size}, align=\{align})"
    InvalidLength(len) => "ReprError::InvalidLength(\{len})"
    Overflow => "ReprError::Overflow"
    UnexpectedEof(need~, remaining~) =>
      "ReprError::UnexpectedEof(need=\{need}, remaining=\{remaining})"
    TrailingBytes(n) => "ReprError::TrailingBytes(\{n})"
    LengthMismatch(expected~, actual~) =>
      "ReprError::LengthMismatch(expected=\{expected}, actual=\{actual})"
    LimitExceeded(kind) => "ReprError::LimitExceeded(\{kind})"
    InvalidBool(b) => "ReprError::InvalidBool(\{b})"
    InvalidChar(code) => "ReprError::InvalidChar(\{code})"
    InvalidDiscriminant(tag) => "ReprError::InvalidDiscriminant(\{tag})"
    InvalidUtf8 => "ReprError::InvalidUtf8"
  }
  logger.write_string(text)
}

///|
pub extend ReprError with Show::{to_string}
