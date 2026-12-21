///|
test "the proved loops compute what their contracts say" {
  assert_eq(@loops.count_inclusive(0), 1)
  assert_eq(@loops.count_inclusive(9), 10)
  let xs : FixedArray[Int32] = [4, 8, 15, 16, 23, 42]
  assert_eq(@loops.index_of(xs, 15), 2)
  assert_eq(@loops.index_of(xs, 7), -1)
  assert_eq(@loops.isqrt(0), 0)
  assert_eq(@loops.isqrt(15), 3)
  assert_eq(@loops.isqrt(16), 4)
  assert_eq(@loops.total64(3, 5L), 15L)
  assert_eq(@loops.steps(3, 10), 7)
  assert_eq(@loops.half(0xffffffffffffffffUL), 0x7fffffffffffffffUL)
}
