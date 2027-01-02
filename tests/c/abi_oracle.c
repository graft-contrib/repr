#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

// Must match graft-contrib/repr StructLayout::c, packed, union_c, and align rules.
struct c2_s {
  uint8_t a;
  uint16_t b;
};

struct c4_s {
  uint8_t a;
  uint32_t b;
  uint16_t c;
  uint8_t d;
};

struct c8_s {
  uint8_t a;
  uint16_t b;
  uint8_t c;
  uint32_t d;
  uint8_t e;
  uint64_t f;
  uint8_t g;
};

struct c10_s {
  uint8_t f0;
  uint16_t f1;
  uint8_t f2;
  uint32_t f3;
  uint8_t f4;
  uint64_t f5;
  uint8_t f6;
  uint16_t f7;
  uint32_t f8;
  uint8_t f9;
};

struct nested_c_s {
  uint8_t tag;
  struct c8_s inner;
  uint16_t tail;
};

struct __attribute__((packed)) packed4_s {
  uint8_t a;
  uint32_t b;
  uint16_t c;
};

union union_c_s {
  uint8_t b;
  uint32_t u;
  uint64_t q;
  uint8_t raw[10];
};

struct align16_s {
  _Alignas(16) uint32_t x;
};

struct align32_s {
  _Alignas(32) uint64_t x;
};

struct align64_s {
  _Alignas(64) uint64_t x;
};

struct align128_s {
  _Alignas(128) uint64_t x;
};

struct align256_s {
  _Alignas(256) uint64_t x;
};

struct fixed_bytes_hdr_s {
  uint8_t b4[4];
  uint32_t u;
  uint8_t b16[16];
  uint8_t b32[32];
  uint8_t b64[64];
};

static void check_eq(const char *label, size_t got, size_t exp) {
  if (got != exp) {
    fprintf(stderr, "ABI MISMATCH %s: got=%zu exp=%zu\n", label, got, exp);
    exit(1);
  }
}

int main(void) {
  check_eq("c2 sizeof", sizeof(struct c2_s), 4);
  check_eq("c2 alignof", _Alignof(struct c2_s), 2);
  check_eq("c2 offsetof(b)", offsetof(struct c2_s, b), 2);

  check_eq("c4 sizeof", sizeof(struct c4_s), 12);
  check_eq("c4 alignof", _Alignof(struct c4_s), 4);
  check_eq("c4 offsetof(b)", offsetof(struct c4_s, b), 4);
  check_eq("c4 offsetof(c)", offsetof(struct c4_s, c), 8);
  check_eq("c4 offsetof(d)", offsetof(struct c4_s, d), 10);

  check_eq("c8 sizeof", sizeof(struct c8_s), 32);
  check_eq("c8 alignof", _Alignof(struct c8_s), 8);
  check_eq("c8 offsetof(a)", offsetof(struct c8_s, a), 0);
  check_eq("c8 offsetof(b)", offsetof(struct c8_s, b), 2);
  check_eq("c8 offsetof(c)", offsetof(struct c8_s, c), 4);
  check_eq("c8 offsetof(d)", offsetof(struct c8_s, d), 8);
  check_eq("c8 offsetof(e)", offsetof(struct c8_s, e), 12);
  check_eq("c8 offsetof(f)", offsetof(struct c8_s, f), 16);
  check_eq("c8 offsetof(g)", offsetof(struct c8_s, g), 24);

  check_eq("c10 sizeof", sizeof(struct c10_s), 40);
  check_eq("c10 alignof", _Alignof(struct c10_s), 8);
  check_eq("c10 offsetof(f0)", offsetof(struct c10_s, f0), 0);
  check_eq("c10 offsetof(f1)", offsetof(struct c10_s, f1), 2);
  check_eq("c10 offsetof(f2)", offsetof(struct c10_s, f2), 4);
  check_eq("c10 offsetof(f3)", offsetof(struct c10_s, f3), 8);
  check_eq("c10 offsetof(f4)", offsetof(struct c10_s, f4), 12);
  check_eq("c10 offsetof(f5)", offsetof(struct c10_s, f5), 16);
  check_eq("c10 offsetof(f6)", offsetof(struct c10_s, f6), 24);
  check_eq("c10 offsetof(f7)", offsetof(struct c10_s, f7), 26);
  check_eq("c10 offsetof(f8)", offsetof(struct c10_s, f8), 28);
  check_eq("c10 offsetof(f9)", offsetof(struct c10_s, f9), 32);

  check_eq("nested_c sizeof", sizeof(struct nested_c_s), 48);
  check_eq("nested_c alignof", _Alignof(struct nested_c_s), 8);
  check_eq("nested_c offsetof(inner)", offsetof(struct nested_c_s, inner), 8);
  check_eq("nested_c offsetof(tail)", offsetof(struct nested_c_s, tail), 40);

  check_eq("packed4 sizeof", sizeof(struct packed4_s), 7);
  check_eq("packed4 offsetof(b)", offsetof(struct packed4_s, b), 1);
  check_eq("packed4 offsetof(c)", offsetof(struct packed4_s, c), 5);

  check_eq("union_c sizeof", sizeof(union union_c_s), 16);
  check_eq("union_c alignof", _Alignof(union union_c_s), 8);

  check_eq("align16 sizeof", sizeof(struct align16_s), 16);
  check_eq("align16 alignof", _Alignof(struct align16_s), 16);
  check_eq("align32 sizeof", sizeof(struct align32_s), 32);
  check_eq("align32 alignof", _Alignof(struct align32_s), 32);
  check_eq("align64 sizeof", sizeof(struct align64_s), 64);
  check_eq("align64 alignof", _Alignof(struct align64_s), 64);
  check_eq("align128 sizeof", sizeof(struct align128_s), 128);
  check_eq("align128 alignof", _Alignof(struct align128_s), 128);
  check_eq("align256 sizeof", sizeof(struct align256_s), 256);
  check_eq("align256 alignof", _Alignof(struct align256_s), 256);

  check_eq("fixed_bytes_hdr sizeof", sizeof(struct fixed_bytes_hdr_s), 120);
  check_eq("fixed_bytes_hdr alignof", _Alignof(struct fixed_bytes_hdr_s), 4);
  check_eq("fixed_bytes_hdr offsetof(b4)", offsetof(struct fixed_bytes_hdr_s, b4), 0);
  check_eq("fixed_bytes_hdr offsetof(u)", offsetof(struct fixed_bytes_hdr_s, u), 4);
  check_eq("fixed_bytes_hdr offsetof(b16)", offsetof(struct fixed_bytes_hdr_s, b16), 8);
  check_eq("fixed_bytes_hdr offsetof(b32)", offsetof(struct fixed_bytes_hdr_s, b32), 24);
  check_eq("fixed_bytes_hdr offsetof(b64)", offsetof(struct fixed_bytes_hdr_s, b64), 56);

  printf("ALL REPR C11 ABI ORACLE CHECKS PASSED\n");
  return 0;
}
