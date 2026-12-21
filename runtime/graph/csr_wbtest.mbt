///|
test "CSR offsets start each row where the previous one ends" {
  let counts : FixedArray[Int32] = [2, 0, 3, 1]
  let starts = FixedArray::make(counts.length(), -7)
  assert_eq(csr_offsets(counts, starts), 6)
  assert_eq(starts, [0, 2, 2, 5])
  let empty : FixedArray[Int32] = []
  assert_eq(csr_offsets(empty, []), 0)
}

///|
test "CSR offsets report a total that does not fit in Int" {
  let counts : FixedArray[Int32] = [2147483647, 1]
  assert_eq(csr_offsets(counts, FixedArray::make(2, 0)), -1)
}
