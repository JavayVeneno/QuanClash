abstract mixin class WindowExtListener {
  void onTaskbarCreated() {}

  void onShouldTerminate() {}

  void onWindowKeyStateChanged(bool isKeyWindow) {}

  void onReduceTransparencyChanged(bool reduceTransparency) {}
}
