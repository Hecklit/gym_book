/// Application version definition following Semantic Versioning (Major.Minor.Patch).
/// Incremented with features, fixes, and commits.
class AppVersion {
  static const String version = '1.0.8';
  static const int buildNumber = 9;
  static const String version = '1.0.9';
  static const int buildNumber = 10;

  static String get displayVersion => 'v$version';
}
