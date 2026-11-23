import 'dart:convert';

import '../models/study_memo.dart';
import '../models/study_record.dart';
import '../models/subject.dart';

/// 백업 파일에 적는 앱 표시. 다른 JSON 파일을 잘못 불러오지 않게 확인하는 데 쓴다.
const backupAppId = 'f_gmt';

/// 백업 파일의 형식 번호. 파일 모양을 바꿀 때만 올린다.
/// 이보다 큰 번호의 파일은 더 새로운 앱이 만든 것이라 읽지 않는다.
const backupFormat = 1;

/// 백업 파일을 읽을 수 없을 때. [message]는 사용자에게 그대로 보여 줄 수 있는 쉬운 말이다.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 백업 파일에서 읽어 낸 내용.
class BackupContents {
  const BackupContents({
    this.records = const [],
    this.subjects = const [],
    this.memos = const [],
    this.exportedAt,
    this.skipped = 0,
  });

  final List<StudyRecord> records;
  final List<Subject> subjects;
  final List<StudyMemo> memos;

  /// 파일을 만든 시각. 없거나 읽을 수 없으면 null.
  final DateTime? exportedAt;

  /// 깨져서 읽을 수 없어 건너뛴 항목의 수.
  final int skipped;

  bool get isEmpty => records.isEmpty && subjects.isEmpty && memos.isEmpty;
}

/// 백업을 합친 결과(또는 합치면 어떻게 되는지 미리 본 결과).
class BackupMergeResult {
  const BackupMergeResult({
    this.records = 0,
    this.subjects = 0,
    this.memos = 0,
    this.alreadyHad = 0,
  });

  /// 새로 더해지는 기록·과목·메모의 수.
  final int records;
  final int subjects;
  final int memos;

  /// 이 폰에 이미 있어서 그대로 둔 항목의 수(기록·과목·메모를 모두 합친 값).
  final int alreadyHad;

  int get added => records + subjects + memos;

  bool get nothingNew => added == 0;
}

/// 내보낼 백업 파일의 이름. 날짜와 시각이 들어가서 여러 번 내보내도 구분된다.
/// 파일 앱마다 한글 이름을 다르게 다룰 수 있어서 영문으로 정했다.
String backupFileName(DateTime now) {
  String two(int n) => n.toString().padLeft(2, '0');
  return 'focus_recovery_backup_${now.year}-${two(now.month)}-${two(now.day)}'
      '_${two(now.hour)}${two(now.minute)}.json';
}

/// 백업 파일의 글자를 만든다. 기록·과목·질문 메모를 담고, 설정과 진행 중인 세션은 담지 않는다.
String encodeBackup({
  required List<StudyRecord> records,
  required List<Subject> subjects,
  required List<StudyMemo> memos,
  DateTime? now,
}) {
  return jsonEncode({
    'app': backupAppId,
    'format': backupFormat,
    'exportedAt': (now ?? DateTime.now()).toIso8601String(),
    'records': [for (final r in records) r.toJson()],
    'subjects': [for (final s in subjects) s.toJson()],
    'memos': [for (final m in memos) m.toJson()],
  });
}

/// 파일에서 읽은 바이트를 백업 내용으로 바꾼다. 글자로 읽을 수 없으면 [BackupFormatException].
BackupContents parseBackupBytes(List<int> bytes) {
  final String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    throw _notBackup;
  }
  return parseBackup(text);
}

const _notBackup = BackupFormatException('집중 회복에서 만든 백업 파일이 아닌 것 같아요.');

/// 백업 파일의 글자를 읽는다.
///
/// 이 앱이 만든 파일이 아니면 [BackupFormatException]을 던진다. 파일은 맞지만 항목 몇 개가
/// 깨져 있으면 그 항목만 건너뛰고(수는 [BackupContents.skipped]) 나머지를 읽는다.
BackupContents parseBackup(String text) {
  // 윈도우 메모장 등이 붙이는 맨 앞의 보이지 않는 표시를 떼고 읽는다.
  final cleaned = text.startsWith('﻿') ? text.substring(1) : text;
  final Object? decoded;
  try {
    decoded = jsonDecode(cleaned);
  } on FormatException {
    throw _notBackup;
  }
  if (decoded is! Map<String, dynamic> || decoded['app'] != backupAppId) {
    throw _notBackup;
  }
  final format = decoded['format'];
  if (format is! int) throw _notBackup;
  if (format > backupFormat) {
    throw const BackupFormatException(
      '더 새로운 버전의 앱에서 만든 백업이에요. 앱을 새로 받은 뒤 다시 불러와 주세요.',
    );
  }

  var skipped = 0;
  List<T> readList<T>(Object? raw, T Function(Map<String, dynamic>) fromJson) {
    if (raw is! List) return [];
    final items = <T>[];
    for (final item in raw) {
      try {
        items.add(fromJson(item as Map<String, dynamic>));
      } catch (_) {
        skipped++;
      }
    }
    return items;
  }

  final exported = decoded['exportedAt'];
  return BackupContents(
    records: readList(decoded['records'], StudyRecord.fromJson),
    subjects: readList(decoded['subjects'], Subject.fromJson),
    memos: readList(decoded['memos'], StudyMemo.fromJson),
    exportedAt: exported is String ? DateTime.tryParse(exported) : null,
    skipped: skipped,
  );
}
