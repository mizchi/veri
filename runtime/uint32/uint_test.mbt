///|
test "wrapping addition at both ends" {
  assert_eq(@uint32.add(0xffffffffU, 1U), 0U)
  assert_eq(@uint32.add(0xffffffffU, 0xffffffffU), 0xffffffffU - 1U)
  assert_eq(@uint32.add(12U, 30U), 42U)
}

///|
test "wrapping subtraction at both ends" {
  assert_eq(@uint32.sub(0U, 1U), 0xffffffffU)
  assert_eq(@uint32.sub(0U, 0xffffffffU), 1U)
  assert_eq(@uint32.sub(42U, 12U), 30U)
}

///|
test "unsigned comparison keeps the high bit positive" {
  assert_true(@uint32.less(0U, 0xffffffffU))
  assert_false(@uint32.less(0xffffffffU, 0U))
  assert_false(@uint32.less(42U, 42U))
}

///|
test "wrapping multiplication keeps the low bits" {
  assert_eq(@uint32.mul(0xffffffffU, 0xffffffffU), 1U)
  assert_eq(@uint32.mul(0x10000U, 0x10000U), 0U)
  assert_eq(@uint32.mul(0x80000000U, 2U), 0U)
  assert_eq(@uint32.mul(6U, 7U), 42U)
}

///|
test "unsigned division and remainder treat the high bit as magnitude" {
  assert_eq(@uint32.div(0xffffffffU, 2U), 0xffffffffU >> 1)
  assert_eq(@uint32.rem(0xffffffffU, 2U), 1U)
  assert_eq(@uint32.div(0x80000000U, 0xffffffffU), 0U)
  assert_eq(@uint32.rem(0x80000000U, 0xffffffffU), 0x80000000U)
  assert_eq(@uint32.div(42U, 1U), 42U)
  assert_eq(@uint32.rem(42U, 5U), 2U)
}
