/// Why Android did not take an app (android-support AN5), or [other].
enum AndroidProblem {
  damaged,
  encrypted,

  /// Only for 32-bit phones, or for Intel devices.
  only32,
  onlyX86,
  newerAndroid,
  noSpace,
  other,

  /// An app was dropped with no Android here.
  notInstalled,
}
