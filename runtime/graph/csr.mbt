///|
/// Fill CSR row offsets: each row starts where the previous one ends. Returns
/// the total edge count, or -1 if it would not fit in Int, which a real edge
/// array cannot reach. Only `starts` is written.
fn csr_offsets(
  counts : FixedArray[Int32],
  starts : FixedArray[Int32],
) -> Int32 where {
  proof_require: counts.length() == starts.length(),
  proof_require: nonnegative_counts(counts),
  proof_ensure: result => -1 <= result,
  proof_ensure: result => {
    result < 0 ||
    (
      prefix_offsets(counts, starts, counts.length()) &&
      offset_after(counts, starts, counts.length(), result)
    )
  },
} {
  let n = counts.length()
  for v = 0, offset = 0; v < n; {
    if offset > 2147483647 - counts[v] {
      continue n, -1
    }
    starts[v] = offset
    continue v + 1, offset + counts[v]
  } nobreak {
    offset
  } where {
    proof_invariant: 0 <= v && v <= n,
    proof_invariant: -1 <= offset && (offset < 0 → v == n),
    proof_invariant: offset < 0 ||
    (
      prefix_offsets(counts, starts, v) &&
      offset_after(counts, starts, v, offset)
    ),
  }
}
