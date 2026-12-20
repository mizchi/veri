///|
/// A verified caller of the certified sort. An accepted certificate discharges
/// the `ordered` precondition of the verified lower bound, so the producer is not
/// trusted. Returns -1 when the certificate is rejected.
pub fn certified_lower_bound(
  source : FixedArray[Int32],
  certificate : @sort.SortCertificate,
  key : Int32,
) -> Int32 where {
  proof_ensure: index => {
    index == -1 || @search.lower_partition(certificate.values, key, index)
  },
} {
  if @sort.check_sort(source, certificate) {
    @search.lower_bound(certificate.values, key)
  } else {
    -1
  }
}
