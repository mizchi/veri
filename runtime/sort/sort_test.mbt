///|
/// Independent O(n^2) reference for the checker's verdict.
fn reference_check(
  source : FixedArray[Int32],
  values : FixedArray[Int32],
  order : FixedArray[Int32],
) -> Bool {
  let n = source.length()
  if values.length() != n || order.length() != n {
    return false
  }
  for i in 0..<n {
    let index = order[i]
    if index < 0 || index >= n || values[i] != source[index] {
      return false
    }
    if i > 0 && values[i - 1] > values[i] {
      return false
    }
    for j in 0..<i {
      if order[j] == index {
        return false
      }
    }
  }
  true
}

///|
/// Apply one of several corruptions to copies of a certificate.
fn corrupt(
  certificate : @sort.SortCertificate,
  kind : Int32,
  a : Int32,
  b : Int32,
) -> (FixedArray[Int32], FixedArray[Int32]) {
  let values = certificate.values.copy()
  let order = certificate.order.copy()
  let n = values.length()
  if n == 0 {
    return (values, order)
  }
  let i = (a % n + n) % n
  let j = (b % n + n) % n
  match (kind % 6 + 6) % 6 {
    1 => values[i] = b
    2 => order[i] = b
    3 => {
      let t = order[i]
      order[i] = order[j]
      order[j] = t
    }
    4 => {
      let t = values[i]
      values[i] = values[j]
      values[j] = t
    }
    5 => return (FixedArray::makei(n - 1, k => values[k]), order)
    _ => ()
  }
  (values, order)
}

///|
test "certified sort accepts its own certificate and leaves the source intact" {
  let source : FixedArray[Int32] = [3, -2147483648, 2147483647, 3, 0, -1]
  let before = source.copy()
  let certificate = @sort.sort_with_certificate(source)
  assert_eq(source, before)
  assert_eq(certificate.values, [-2147483648, -1, 0, 3, 3, 2147483647])
  // Stable: the first 3 (index 0) precedes the second (index 3).
  assert_eq(certificate.order, [1, 5, 4, 0, 3, 2])
  assert_true(@sort.check_sort(source, certificate))
  let empty : FixedArray[Int32] = []
  assert_true(@sort.check_sort(empty, @sort.sort_with_certificate(empty)))
}

///|
test "checker rejects corrupted certificates" {
  let source : FixedArray[Int32] = [2, 1, 2]
  assert_true(@sort.check_sorted_permutation(source, [1, 2, 2], [1, 0, 2]))
  assert_true(@sort.check_sorted_permutation(source, [1, 2, 2], [1, 2, 0]))
  // Duplicated index, even though every value matches.
  assert_false(@sort.check_sorted_permutation(source, [1, 2, 2], [1, 0, 0]))
  // Out-of-range indices.
  assert_false(@sort.check_sorted_permutation(source, [1, 2, 2], [1, 0, 3]))
  assert_false(@sort.check_sorted_permutation(source, [1, 2, 2], [-1, 0, 2]))
  // A value that does not match its source index.
  assert_false(@sort.check_sorted_permutation(source, [1, 2, 3], [1, 0, 2]))
  // Not ascending.
  assert_false(@sort.check_sorted_permutation(source, [2, 1, 2], [0, 1, 2]))
  // Length mismatches.
  assert_false(@sort.check_sorted_permutation(source, [1, 2], [1, 0, 2]))
  assert_false(@sort.check_sorted_permutation(source, [1, 2, 2], [1, 0]))
  assert_false(@sort.check_sorted_permutation([], [], [0]))
}

///|
test "quickcheck: the producer is accepted and agrees with core sort" {
  @quickcheck.check(
    (input : Array[Int32]) => {
      let source = FixedArray::from_array(input)
      let certificate = @sort.sort_with_certificate(source)
      let expected = input.copy()
      expected.sort()
      @sort.check_sort(source, certificate) &&
      certificate.values == FixedArray::from_array(expected) &&
      @search.check_sort(input[:], expected[:])
    },
    count=500,
    max_size=64,
    max_shrinks=1000,
    seed=20261220,
  )
}

///|
test "quickcheck: checker verdict matches the reference on corrupted certificates" {
  @quickcheck.check(
    (input : ((Array[Int32], Int32), (Int32, Int32))) => {
      let ((items, kind), (a, b)) = input
      let source = FixedArray::from_array(items)
      let (values, order) = corrupt(
        @sort.sort_with_certificate(source),
        kind,
        a,
        b,
      )
      @sort.check_sorted_permutation(source, values, order) ==
      reference_check(source, values, order)
    },
    count=1000,
    max_size=32,
    max_shrinks=1000,
    seed=20261221,
  )
}
