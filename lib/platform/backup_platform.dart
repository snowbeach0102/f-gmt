import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../data/backup.dart';

/// 백업 파일을 폰 밖으로 내보내고 다시 가져오는 일을 맡는 통로.
///
/// 실제 구현은 폰의 파일 창을 열고, 테스트는 가짜를 끼워 넣는다.
abstract class BackupPlatform {
  /// 저장 위치를 고르는 창을 열어 [bytes]를 [fileName] 파일로 저장한다.
  /// 저장했으면 true, 사용자가 창을 닫았으면 false. 저장하지 못하면 예외를 던진다.
  Future<bool> saveFile({required String fileName, required Uint8List bytes});

  /// 파일을 고르는 창을 열어 고른 파일의 내용을 읽는다. 사용자가 창을 닫았으면 null.
  /// 너무 큰 파일이면 [BackupFormatException]을 던진다.
  Future<Uint8List?> pickFile();
}

/// `file_picker`로 폰의 파일 창을 여는 실제 구현.
class FilePickerBackupPlatform implements BackupPlatform {
  const FilePickerBackupPlatform();

  /// 이보다 큰 파일은 백업 파일일 리 없다고 보고 읽지 않는다(몇 년 치 기록도 1MB 안쪽이다).
  static const maxBytes = 20 * 1024 * 1024;

  @override
  Future<bool> saveFile({
    required String fileName,
    required Uint8List bytes,
  }) async {
    final saved = await FilePicker.saveFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: 'application/json',
      dialogTitle: '백업 파일 저장',
    );
    return saved != null;
  }

  @override
  Future<Uint8List?> pickFile() async {
    // 일부 파일 앱은 .json 을 JSON 형식으로 알려 주지 않아서, 종류로 거르지 않고 내용으로 확인한다.
    final file = await FilePicker.pickFile(dialogTitle: '백업 파일 고르기');
    if (file == null) return null;
    final length = file.lengthSync() ?? await file.length();
    if (length != null && length > maxBytes) {
      throw const BackupFormatException(
        '파일이 너무 커서 불러올 수 없어요. 백업 파일이 맞는지 확인해 주세요.',
      );
    }
    return file.readAsBytes();
  }
}
