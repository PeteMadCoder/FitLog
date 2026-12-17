/// Compile-time developer flags.
///
/// They are read with `bool.fromEnvironment`, so they are constants fixed at
/// build time and cost nothing in a normal build. To build a developer APK:
///
///     flutter build apk --dart-define=FITLOG_DEV_MODE=true
class DevFlags {
  /// Enables developer-only features, such as the live GPS diagnostics
  /// panel on the active workout screen. Off by default.
  static const bool devMode = bool.fromEnvironment('FITLOG_DEV_MODE');
}
