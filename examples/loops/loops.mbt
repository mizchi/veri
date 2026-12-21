///|
/// Guard `j < n + 1`, not `j <= n`: only a strict linear bound gets a measure.
pub fn count_inclusive(
  n : Int32,
) -> Int32 where {
  proof_require: 0 <= n && n < 2147483647,
  proof_ensure: result => result == n + 1,
} {
  for j = 0, count = 0; j < n + 1; {
    continue j + 1, count + 1
  } nobreak {
    count
  } where {
    proof_invariant: 0 <= j && j <= n + 1,
    proof_invariant: count == j,
  }
}

///|
/// Linear search without `i < n && xs[i] != key`: the guard keeps only the
/// bound, and a match leaves through `continue n, i`, carrying the answer.
pub fn index_of(
  xs : FixedArray[Int32],
  key : Int32,
) -> Int32 where {
  proof_ensure: result => -1 <= result && result < xs.length(),
  proof_ensure: result => result < 0 || xs[result] == key,
} {
  let n = xs.length()
  for i = 0, found = -1; i < n; {
    if xs[i] == key {
      continue n, i
    }
    continue i + 1, found
  } nobreak {
    found
  } where {
    proof_invariant: 0 <= i && i <= n,
    proof_invariant: -1 <= found && found < n,
    proof_invariant: found < 0 || xs[found] == key,
  }
}

///|
/// Integer square root without the guard `(r + 1) * (r + 1) <= m`: count with
/// a linear bound and leave through `continue` once the next square is too big.
pub fn isqrt(
  m : Int32,
) -> Int32 where {
  proof_require: 0 <= m && m < 2147395600,
  proof_ensure: result => 0 <= result && result * result <= m,
  proof_ensure: result => m < (result + 1) * (result + 1),
} {
  for i = 0, r = 0; i < m + 1; {
    if (r + 1) * (r + 1) > m {
      continue m + 1, r
    }
    continue i + 1, r + 1
  } nobreak {
    r
  } where {
    proof_invariant: 0 <= r && r < 46340 && r * r <= m,
    proof_invariant: 0 <= i && i <= m + 1,
    proof_invariant: i == m + 1 || r == i,
    proof_invariant: i < m + 1 || m < (r + 1) * (r + 1),
  }
}

///|
/// An `Int64` accumulator is fine; keep the counter itself an `Int`.
pub fn count64(
  n : Int32,
) -> Int64 where {
  proof_require: 0 <= n,
  proof_ensure: result => {
    @integer.eq(@integer.from_int64(result), @integer.from_int(n))
  },
} {
  for i = 0, count = 0L; i < n; {
    continue i + 1, count + 1L
  } nobreak {
    count
  } where {
    proof_invariant: 0 <= i && i <= n,
    proof_invariant: @integer.eq(
      @integer.from_int64(count),
      @integer.from_int(i),
    ),
  }
}

///|
/// Recursion takes its measure from the function's `proof_decrease`.
pub fn steps(
  lo : Int32,
  hi : Int32,
) -> Int32 where {
  proof_require: 0 <= lo && lo <= hi,
  proof_decrease: span(lo, hi),
  proof_ensure: result => result == hi - lo,
} {
  if lo < hi {
    1 + steps(lo + 1, hi)
  } else {
    0
  }
}

///|
/// Under the default prelude `UInt64` is unbounded, so state its range.
pub fn half(
  x : UInt64,
) -> UInt64 where {
  proof_require: 0UL <= x && x <= 0xffffffffffffffffUL,
  proof_ensure: result => result <= x,
} {
  x / 2UL
}
