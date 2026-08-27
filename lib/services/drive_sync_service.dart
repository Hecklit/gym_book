import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/db_helper.dart';

class SyncResult {
  final bool isSuccess;
  final String? errorMessage;

  const SyncResult.success() : isSuccess = true, errorMessage = null;
  const SyncResult.failure(this.errorMessage) : isSuccess = false;
}

class DriveSyncService {
  static const String _prefLastSyncKey = 'last_google_drive_sync';

  Future<String?> getLastSyncTime() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefLastSyncKey);
  }

  Future<void> _setLastSyncTime(DateTime time) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefLastSyncKey, time.toIso8601String());
  }

  /// Backup database to Google Drive / Share Sheet with ISO timestamp for chronological sorting
  Future<bool> backupToGoogleDrive() async {
    try {
      final now = DateTime.now();
      final timestampPrefix = DateFormat('yyyy-MM-dd_HH-mm-ss').format(now);
      final humanDateStr = DateFormat('yyyy-MM-dd HH:mm').format(now);

      final data = await DBHelper.instance.exportAllToJson();
      final jsonString = const JsonEncoder.withIndent('  ').convert(data);

      final tempDir = await getTemporaryDirectory();

      // Clean up any stale previous backup files in temp directory to prevent storage accumulation
      try {
        final existingFiles = tempDir.listSync();
        for (final f in existingFiles) {
          if (f is File && f.path.endsWith('_gym_book_backup.json')) {
            f.deleteSync();
          }
        }
      } catch (_) {}

      // Leading ISO-8601 timestamp enables natural alphabetical/chronological sorting in Google Drive
      final file = File('${tempDir.path}/${timestampPrefix}_gym_book_backup.json');
      await file.writeAsString(jsonString);

      // Launch native share sheet with Google Drive / Files support
      final result = await Share.shareXFiles(
        [XFile(file.path)],
        text: 'GymBook Database Backup ($humanDateStr)',
        subject: 'GymBook Google Drive Backup ($timestampPrefix)',
      );

      if (result.status == ShareResultStatus.success || result.status == ShareResultStatus.dismissed) {
        await _setLastSyncTime(now);
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Restore database from Google Drive or local storage with safety validation
  Future<SyncResult> restoreFromGoogleDrive({bool overwrite = true}) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        dialogTitle: 'Select GymBook Backup from Google Drive or Storage',
      );

      if (result == null || result.files.single.path == null) {
        return const SyncResult.failure(null); // User simply cancelled the picker
      }

      final file = File(result.files.single.path!);
      final content = await file.readAsString();
      final decoded = jsonDecode(content);
      if (decoded is! Map<String, dynamic>) {
        return const SyncResult.failure('Selected file is not a valid GymBook JSON backup.');
      }

      await DBHelper.instance.importFromJson(decoded, overwrite: overwrite);
      await _setLastSyncTime(DateTime.now());
      return const SyncResult.success();
    } on FormatException catch (fe) {
      return SyncResult.failure(fe.message);
    } catch (e) {
      return SyncResult.failure(e.toString());
    }
  }
}
