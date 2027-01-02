/// What Android's section is doing (android-support AN2).
enum AndroidStep {
  downloadingEngine,
  installingEngine,
  downloadingAndroid,
  unpackingAndroid,
  installingApp,
  installingGoogle,
  removingGoogle,
  stopping,
  removing;

  /// Whether the user can cancel it: nothing has changed yet.
  bool get cancellable =>
      this == downloadingEngine ||
      this == downloadingAndroid ||
      this == installingGoogle;
}
