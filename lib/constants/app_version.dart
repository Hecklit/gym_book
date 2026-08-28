/// Application version definition following Semantic Versioning (Major.Minor.Patch).
/// Incremented with features, fixes, and commits.
class AppVersion {
  static const String version = '1.0.7';
  static const int buildNumber = 8;

  static String get displayVersion => 'v$version';
}
