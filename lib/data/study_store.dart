import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';
import '../models/distraction_log.dart';
import '../models/study_memo.dart';
import '../models/study_record.dart';
import '../models/subject.dart';
import 'backup.dart';

/// 기록·과목·메모·설정을 한 곳에서 들고 있고, 바뀔 때마다 기기에 저장한다.
///
/// `SharedPreferences`에 JSON 글자로 저장한다. [prefs]가 null 이면 메모리에만 두고
/// 저장하지 않는다(테스트나 저장이 필요 없는 화면용).
class StudyStore extends ChangeNotifier {
  StudyStore([SharedPreferences? prefs, this._trackUnsynced = false])
    : _prefs = prefs {
    if (prefs != null) _load(prefs);
  }

  static const _recordsKey = 'records_v1';
  static const _subjectsKey = 'subjects_v1';
  static const _memosKey = 'memos_v1';
  static const _settingsKey = 'settings_v1';
  static const _activeKey = 'active_session_v1';
  static const _unsyncedKey = 'unsynced_v1';

  final SharedPreferences? _prefs;

  /// 서버 기능이 켜졌는지. 켜졌을 때만 새로 생기거나 고친 기록을 안 보낸 목록에 넣는다.
  final bool _trackUnsynced;

  /// 아직 서버에 보내지 못한 기록의 번호.
  final Set<String> _unsynced = {};
  int _unsyncedRevision = 0;

  /// 지금 진행 중인 세션의 스냅샷. 앱이 꺼졌다 켜져도 이어 가려고 따로 둔다.
  Map<String, dynamic>? _active;
  List<StudyRecord> _records = [];
  List<Subject> _subjects = [];
  List<StudyMemo> _memos = [];
  AppSettings _settings = const AppSettings();
  Future<void> _lastWrite = Future.value();
  int _seq = 0;

  /// 최근 공부가 먼저 오는 순서.
  List<StudyRecord> get records => List.unmodifiable(_records);
  List<Subject> get subjects => List.unmodifiable(_subjects);

  /// 최근에 적은 메모가 먼저 오는 순서.
  List<StudyMemo> get memos => List.unmodifiable(_memos);
  AppSettings get settings => _settings;

  /// 지금까지 요청한 저장이 모두 끝나면 완료되는 Future.
  Future<void> get saved => _lastWrite;

  /// 보낼 것이 새로 생길 때마다 커진다.
  int get unsyncedRevision => _unsyncedRevision;

  /// 아직 서버에 보내지 못한 기록. 먼저 공부한 것부터.
  List<StudyRecord> get unsyncedRecords => [
    for (final record in _records.reversed)
      if (_unsynced.contains(record.id)) record,
  ];

  /// [sent]를 서버에 저장했다. 보내는 사이에 기록이 바뀌었으면 목록에 남겨 다시 보낸다.
  void markSynced(StudyRecord sent) {
    if (!_records.any((record) => identical(record, sent))) return;
    if (!_unsynced.remove(sent.id)) return;
    _writeUnsynced();
    notifyListeners();
  }

  void _markUnsynced(String id) {
    if (!_trackUnsynced) return;
    _unsynced.add(id);
    _unsyncedRevision++;
    _writeUnsynced();
  }

  void _writeUnsynced() {
    final prefs = _prefs;
    if (prefs == null) return;
    final text = jsonEncode(_unsynced.toList());
    _lastWrite = _lastWrite.catchError((_) {}).then((_) async {
      await prefs.setString(_unsyncedKey, text);
    });
  }

  /// 앱이 꺼질 때 진행 중이던 세션의 스냅샷. 없으면 null.
  Map<String, dynamic>? get activeSession => _active;

  /// 진행 중인 세션을 저장한다. 화면 전체를 다시 그리게 하지 않으려고 알림은 보내지 않는다.
  void saveActiveSession(Map<String, dynamic> snapshot) {
    _active = snapshot;
    _writeActive();
  }

  /// 세션이 끝났거나 복구할 수 없을 때 스냅샷을 지운다.
  void clearActiveSession() {
    if (_active == null) return;
    _active = null;
    _writeActive();
  }

  void _writeActive() {
    final prefs = _prefs;
    if (prefs == null) return;
    final snapshot = _active;
    _lastWrite = _lastWrite.catchError((_) {}).then((_) async {
      if (snapshot == null) {
        await prefs.remove(_activeKey);
      } else {
        await prefs.setString(_activeKey, jsonEncode(snapshot));
      }
    });
  }

  void _load(SharedPreferences prefs) {
    final rawUnsynced = prefs.getString(_unsyncedKey);
    if (rawUnsynced != null) {
      try {
        _unsynced.addAll(
          (jsonDecode(rawUnsynced) as List<dynamic>).whereType<String>(),
        );
      } on FormatException {
        _unsynced.clear();
      } on TypeError {
        _unsynced.clear();
      }
    }
    final rawActive = prefs.getString(_activeKey);
    if (rawActive != null) {
      try {
        _active = jsonDecode(rawActive) as Map<String, dynamic>;
      } catch (_) {
        _active = null;
      }
    }
    _records = _decodeList(prefs.getString(_recordsKey), StudyRecord.fromJson)
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    _subjects = _decodeList(prefs.getString(_subjectsKey), Subject.fromJson);
    _memos = _decodeList(prefs.getString(_memosKey), StudyMemo.fromJson)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final rawSettings = prefs.getString(_settingsKey);
    if (rawSettings != null) {
      try {
        _settings = AppSettings.fromJson(
          jsonDecode(rawSettings) as Map<String, dynamic>,
        );
      } catch (_) {
        _settings = const AppSettings();
      }
    }
  }

  /// 저장된 글자가 깨졌더라도 앱이 멈추지 않도록, 읽을 수 없는 항목은 건너뛴다.
  static List<T> _decodeList<T>(
    String? raw,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      final items = <T>[];
      for (final item in list) {
        try {
          items.add(fromJson(item as Map<String, dynamic>));
        } catch (_) {
          // 이 항목만 건너뛴다.
        }
      }
      return items;
    } catch (_) {
      return [];
    }
  }

  void _changed() {
    notifyListeners();
    final prefs = _prefs;
    if (prefs == null) return;
    // 마지막 상태를 이어서 쓴다. 앞선 저장이 실패해도 다음 저장은 계속한다.
    _lastWrite = _lastWrite.catchError((_) {}).then((_) async {
      await prefs.setString(
        _recordsKey,
        jsonEncode([for (final r in _records) r.toJson()]),
      );
      await prefs.setString(
        _subjectsKey,
        jsonEncode([for (final s in _subjects) s.toJson()]),
      );
      await prefs.setString(
        _memosKey,
        jsonEncode([for (final m in _memos) m.toJson()]),
      );
      await prefs.setString(_settingsKey, jsonEncode(_settings.toJson()));
    });
  }

  String _newId() => '${DateTime.now().microsecondsSinceEpoch}-${_seq++}';

  // ── 기록 ──────────────────────────────────────────

  /// 같은 번호의 기록이 있으면 바꾸고, 없으면 새로 넣는다.
  void upsertRecord(StudyRecord record) {
    final index = _records.indexWhere((r) => r.id == record.id);
    final next = [..._records];
    if (index >= 0) {
      next[index] = record;
    } else {
      next.add(record);
    }
    next.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    _records = next;
    _markUnsynced(record.id);
    _changed();
  }

  void deleteRecord(String id) {
    final before = _records.length;
    _records = _records.where((r) => r.id != id).toList();
    // 삭제는 서버로 보내지 않는다. 안 보낸 목록에서만 뺀다.
    if (_unsynced.remove(id)) _writeUnsynced();
    if (_records.length != before) _changed();
  }

  bool hasRecord(String id) => _records.any((r) => r.id == id);

  /// 저장된 기록의 이탈 목록만 바꾼다(사유 변경·이탈 삭제). 기록이 없으면 아무것도 하지 않는다.
  ///
  /// 기록 전체를 다시 저장하지 않으므로, 그 사이 바뀐 과목 같은 다른 값은 그대로 남는다.
  void updateRecordLogs(String recordId, List<DistractionLog> logs) {
    final index = _records.indexWhere((r) => r.id == recordId);
    if (index < 0) return;
    final old = _records[index];
    final next = [..._records];
    next[index] = StudyRecord(
      id: old.id,
      startedAt: old.startedAt,
      endedAt: old.endedAt,
      goal: old.goal,
      logs: List.of(logs),
      breaks: old.breaks,
      subjectId: old.subjectId,
      subjectName: old.subjectName,
      goalText: old.goalText,
    );
    _records = next;
    _markUnsynced(recordId);
    _changed();
  }

  /// 기록의 과목을 바꾼다. null 이면 과목 없음.
  void changeRecordSubject(String recordId, Subject? subject) {
    final index = _records.indexWhere((r) => r.id == recordId);
    if (index < 0) return;
    final old = _records[index];
    final next = [..._records];
    next[index] = StudyRecord(
      id: old.id,
      startedAt: old.startedAt,
      endedAt: old.endedAt,
      goal: old.goal,
      logs: old.logs,
      breaks: old.breaks,
      subjectId: subject?.id,
      subjectName: subject?.name,
      goalText: old.goalText,
    );
    _records = next;
    _markUnsynced(recordId);
    _changed();
  }

  // ── 과목 ──────────────────────────────────────────

  /// 과목을 만든다. 이름이 비었거나 이미 있으면 null.
  Subject? addSubject(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || _hasSubjectName(trimmed)) return null;
    final subject = Subject(
      id: _newId(),
      name: trimmed,
      colorIndex: _subjects.length % 6,
    );
    _subjects = [..._subjects, subject];
    _changed();
    return subject;
  }

  bool _hasSubjectName(String name, {String? exceptId}) => _subjects.any(
    (s) => s.id != exceptId && s.name.toLowerCase() == name.toLowerCase(),
  );

  /// 과목 이름을 바꾼다. 비었거나 다른 과목과 겹치면 false.
  bool renameSubject(String id, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || _hasSubjectName(trimmed, exceptId: id)) return false;
    final index = _subjects.indexWhere((s) => s.id == id);
    if (index < 0) return false;
    final next = [..._subjects];
    next[index] = next[index].copyWith(name: trimmed);
    _subjects = next;
    _changed();
    return true;
  }

  void deleteSubject(String id) {
    _subjects = _subjects.where((s) => s.id != id).toList();
    if (_settings.lastSubjectId == id) {
      _settings = _settings.copyWith(clearLastSubject: true);
    }
    _changed();
  }

  Subject? subjectById(String? id) {
    if (id == null) return null;
    for (final subject in _subjects) {
      if (subject.id == id) return subject;
    }
    return null;
  }

  /// 기록에 보여 줄 과목 이름. 과목이 살아 있으면 현재 이름, 지워졌으면 기록에 남은 이름.
  String? subjectNameOf(StudyRecord record) =>
      subjectById(record.subjectId)?.name ?? record.subjectName;

  // ── 메모 ──────────────────────────────────────────

  /// 질문 메모를 적는다. 내용이 비었으면 null.
  StudyMemo? addMemo(
    String text, {
    DateTime? at,
    String? sessionId,
    String? subjectName,
  }) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    final memo = StudyMemo(
      id: _newId(),
      text: trimmed,
      createdAt: at ?? DateTime.now(),
      sessionId: sessionId,
      subjectName: subjectName,
    );
    _memos = [memo, ..._memos]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _changed();
    return memo;
  }

  void setMemoResolved(String id, bool resolved) {
    final index = _memos.indexWhere((m) => m.id == id);
    if (index < 0) return;
    final next = [..._memos];
    next[index] = next[index].copyWith(resolved: resolved);
    _memos = next;
    _changed();
  }

  void deleteMemo(String id) {
    final before = _memos.length;
    _memos = _memos.where((m) => m.id != id).toList();
    if (_memos.length != before) _changed();
  }

  // ── 설정 ──────────────────────────────────────────

  void updateSettings(AppSettings settings) {
    _settings = settings;
    _changed();
  }

  /// 기록·과목·메모를 모두 지운다. 설정은 그대로 둔다.
  void clearData() {
    _records = [];
    _subjects = [];
    _memos = [];
    _unsynced.clear();
    _writeUnsynced();
    _settings = _settings.copyWith(clearLastSubject: true);
    _changed();
  }

  // ── 백업 ──────────────────────────────────────────

  /// 지금 폰의 기록·과목·메모를 백업 파일의 글자로 만든다. 설정은 담지 않는다.
  String exportBackup({DateTime? now}) => encodeBackup(
    records: _records,
    subjects: _subjects,
    memos: _memos,
    now: now,
  );

  /// 백업을 합치면 무엇이 더해지는지 미리 본다. 아무것도 바꾸지 않는다.
  BackupMergeResult previewMerge(BackupContents contents) =>
      _planMerge(contents).result;

  /// 백업을 지금 폰의 기록에 합친다. 이 폰에 없는 것만 더하고, 같은 번호가 있으면
  /// 이 폰의 것을 그대로 둔다. 같은 파일을 여러 번 합쳐도 두 번째부터는 아무것도 바뀌지 않는다.
  BackupMergeResult mergeBackup(BackupContents contents) {
    final plan = _planMerge(contents);
    if (plan.result.nothingNew) return plan.result;
    _subjects = [..._subjects, ...plan.subjects];
    _records = [..._records, ...plan.records]
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    _memos = [..._memos, ...plan.memos]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _changed();
    return plan.result;
  }

  _MergePlan _planMerge(BackupContents contents) {
    // 과목: 번호가 같으면 이 폰의 것을 둔다. 번호는 다른데 이름이 같으면(대소문자 무시) 같은 과목으로
    // 보고, 백업 기록이 이 폰의 과목을 가리키게 한다. 과목 이름이 겹치지 않는 앱의 규칙을 지키려는 것이다.
    final subjectIds = {for (final s in _subjects) s.id};
    final idByName = {for (final s in _subjects) s.name.toLowerCase(): s.id};
    final remap = <String, String>{};
    final newSubjects = <Subject>[];
    var alreadyHad = 0;
    for (final subject in contents.subjects) {
      final name = subject.name.trim();
      if (name.isEmpty) continue;
      if (subjectIds.contains(subject.id)) {
        alreadyHad++;
        continue;
      }
      final sameName = idByName[name.toLowerCase()];
      if (sameName != null) {
        remap[subject.id] = sameName;
        alreadyHad++;
        continue;
      }
      newSubjects.add(subject);
      subjectIds.add(subject.id);
      idByName[name.toLowerCase()] = subject.id;
    }

    final recordIds = {for (final r in _records) r.id};
    final newRecords = <StudyRecord>[];
    for (final record in contents.records) {
      if (!recordIds.add(record.id)) {
        alreadyHad++;
        continue;
      }
      final mapped = remap[record.subjectId];
      newRecords.add(
        mapped == null
            ? record
            : StudyRecord(
                id: record.id,
                startedAt: record.startedAt,
                endedAt: record.endedAt,
                goal: record.goal,
                logs: record.logs,
                breaks: record.breaks,
                subjectId: mapped,
                subjectName: record.subjectName,
                goalText: record.goalText,
              ),
      );
    }

    final memoIds = {for (final m in _memos) m.id};
    final newMemos = <StudyMemo>[];
    for (final memo in contents.memos) {
      if (memoIds.add(memo.id)) {
        newMemos.add(memo);
      } else {
        alreadyHad++;
      }
    }

    return _MergePlan(
      records: newRecords,
      subjects: newSubjects,
      memos: newMemos,
      alreadyHad: alreadyHad,
    );
  }
}

/// 백업을 합칠 때 새로 더할 것들. 아직 저장소에는 넣지 않은 계산 결과다.
class _MergePlan {
  const _MergePlan({
    required this.records,
    required this.subjects,
    required this.memos,
    required this.alreadyHad,
  });

  final List<StudyRecord> records;
  final List<Subject> subjects;
  final List<StudyMemo> memos;
  final int alreadyHad;

  BackupMergeResult get result => BackupMergeResult(
    records: records.length,
    subjects: subjects.length,
    memos: memos.length,
    alreadyHad: alreadyHad,
  );
}
