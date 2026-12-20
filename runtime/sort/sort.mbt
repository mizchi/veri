///|
/// A sorted copy of a source array and the source index of every element.
/// `values[i] == source[order[i]]`, and `order` lists each source index once.
pub(all) struct SortCertificate {
  values : FixedArray[Int32]
  order : FixedArray[Int32]
}

///|
/// Stable sort of `source` returning a certificate; `source` is not modified.
/// O(n log n) time and O(n) space. The producer uses core's stable sort and is
/// differential-tested; `check_sort` validates its actual returned arrays.
pub fn sort_with_certificate(source : FixedArray[Int32]) -> SortCertificate {
  let n = source.length()
  let order = FixedArray::make(n, 0)
  for i = 0; i < n; i = i + 1 {
    order[i] = i
  }
  order.stable_sort_by((a, b) => source[a].compare(source[b]))
  let values = FixedArray::make(n, 0)
  for i = 0; i < n; i = i + 1 {
    values[i] = source[order[i]]
  }
  { values, order, }
}

///|
fn check_positions(
  order : FixedArray[Int32],
  positions : FixedArray[Int32],
) -> Bool where {
  proof_ensure: accepted => {
    accepted → position_entries(order, positions, positions.length())
  },
} {
  let mut accepted = true
  for index = 0; index < positions.length(); index = index + 1 {
    let position = positions[index]
    if position < 0 || position >= order.length() {
      accepted = false
    } else if order[position] != index {
      accepted = false
    }
  } where {
    proof_invariant: 0 <= index && index <= positions.length(),
    proof_invariant: accepted → position_entries(order, positions, index),
  }
  accepted
}

///|
fn check_gathered(
  source : FixedArray[Int32],
  values : FixedArray[Int32],
  order : FixedArray[Int32],
) -> Bool where {
  proof_require: values.length() == order.length(),
  proof_ensure: accepted => {
    accepted → gathered_prefix(source, values, order, order.length())
  },
} {
  let mut accepted = true
  for i = 0; i < order.length(); i = i + 1 {
    let index = order[i]
    if index < 0 || index >= source.length() {
      accepted = false
    } else if values[i] != source[index] {
      accepted = false
    }
  } where {
    proof_invariant: 0 <= i && i <= order.length(),
    proof_invariant: accepted → gathered_prefix(source, values, order, i),
  }
  accepted
}

///|
/// Validate that `values` is `source` sorted in ascending order and reordered by
/// the index permutation `order`. No preconditions; any arrays may be passed.
/// O(n) time and O(n) auxiliary space.
pub fn check_sorted_permutation(
  source : FixedArray[Int32],
  values : FixedArray[Int32],
  order : FixedArray[Int32],
) -> Bool where {
  proof_ensure: accepted => {
    accepted → sorted_permutation(source, values, order)
  },
} {
  let n = source.length()
  if values.length() != n || order.length() != n {
    false
  } else {
    let positions = FixedArray::make(n, -1)
    let mut accepted = true
    for i = 0; i < n; i = i + 1 {
      if accepted {
        let index = order[i]
        if index < 0 || index >= n {
          accepted = false
        } else if positions[index] != -1 {
          accepted = false
        } else {
          positions[index] = i
        }
      }
    } where {
      proof_invariant: 0 <= i && i <= n,
      proof_invariant: accepted → inverse_prefix(order, positions, i),
    }
    accepted &&
    check_positions(order, positions) &&
    check_gathered(source, values, order) &&
    @search.is_sorted(values)
  }
}

///|
/// Check a certificate against its source; acceptance proves `certified`.
pub fn check_sort(
  source : FixedArray[Int32],
  certificate : SortCertificate,
) -> Bool where {
  proof_ensure: accepted => accepted → certified(source, certificate),
} {
  check_sorted_permutation(source, certificate.values, certificate.order)
}
