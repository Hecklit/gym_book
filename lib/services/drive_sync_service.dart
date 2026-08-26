import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/db_helper.dart';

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

  /// Backup database to Google Drive / Share Sheet
  Future<bool> backupToGoogleDrive() async {
    try {
      final data = await DBHelper.instance.exportAllToJson();
      final jsonString = const JsonEncoder.withIndent('  ').convert(data);

      final tempDir = await getTemporaryDirectory();
      final dateStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final file = File('${tempDir.path}/gym_book_backup_$dateStr.json');
      await file.writeAsString(jsonString);

      // Launch native share sheet with Google Drive / Files support
      final result = await Share.shareXFiles(
        [XFile(file.path)],
        text: 'GymBook Database Backup ($dateStr)',
        subject: 'GymBook Google Drive Backup',
      );

      if (result.status == ShareResultStatus.success || result.status == ShareResultStatus.dismissed) {
        await _setLastSyncTime(DateTime.now());
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Restore database from Google Drive or local storage
  Future<bool> restoreFromGoogleDrive({bool overwrite = true}) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        dialogTitle: 'Select GymBook Backup from Google Drive or Storage',
      );

      if (result == null || result.files.single.path == null) {
        return false;
      }

      final file = File(result.files.single.path!);
      final content = await file.readAsString();
      final Map<String, dynamic> jsonMap = jsonDecode(content);

      await DBHelper.instance.importFromJson(jsonMap, overwrite: overwrite);
      await _setLastSyncTime(DateTime.now());
      return true;
    } catch (e) {
      return false;
    }
  }
}
