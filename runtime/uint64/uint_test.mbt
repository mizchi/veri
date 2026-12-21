///|
test "wrapping addition at both ends" {
  assert_eq(@uint64.add(0xffffffffffffffffUL, 1UL), 0UL)
  assert_eq(
    @uint64.add(0xffffffffffffffffUL, 0xffffffffffffffffUL),
    0xffffffffffffffffUL - 1UL,
  )
  assert_eq(@uint64.add(12UL, 30UL), 42UL)
}

///|
test "wrapping subtraction at both ends" {
  assert_eq(@uint64.sub(0UL, 1UL), 0xffffffffffffffffUL)
  assert_eq(@uint64.sub(0UL, 0xffffffffffffffffUL), 1UL)
  assert_eq(@uint64.sub(42UL, 12UL), 30UL)
}

///|
test "unsigned comparison keeps the high bit positive" {
  assert_true(@uint64.less(0UL, 0xffffffffffffffffUL))
  assert_false(@uint64.less(0xffffffffffffffffUL, 0UL))
  assert_false(@uint64.less(42UL, 42UL))
}

///|
test "wrapping multiplication keeps the low bits" {
  assert_eq(@uint64.mul(0xffffffffffffffffUL, 0xffffffffffffffffUL), 1UL)
  assert_eq(@uint64.mul(0x100000000UL, 0x100000000UL), 0UL)
  assert_eq(@uint64.mul(0x8000000000000000UL, 2UL), 0UL)
  assert_eq(@uint64.mul(6UL, 7UL), 42UL)
}

///|
test "unsigned division and remainder treat the high bit as magnitude" {
  assert_eq(@uint64.div(0xffffffffffffffffUL, 2UL), 0xffffffffffffffffUL >> 1)
  assert_eq(@uint64.rem(0xffffffffffffffffUL, 2UL), 1UL)
  assert_eq(@uint64.div(0x8000000000000000UL, 0xffffffffffffffffUL), 0UL)
  assert_eq(
    @uint64.rem(0x8000000000000000UL, 0xffffffffffffffffUL),
    0x8000000000000000UL,
  )
  assert_eq(@uint64.div(42UL, 1UL), 42UL)
  assert_eq(@uint64.rem(42UL, 5UL), 2UL)
}
