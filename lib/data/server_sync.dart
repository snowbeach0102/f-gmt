import 'package:flutter/foundation.dart';

import 'server_client.dart';
import 'study_store.dart';

/// 아직 안 보낸 기록을 서버로 보낸다. 폰에 먼저 저장하고 그다음에 보내므로,
/// 서버가 꺼져 있어도 앱은 그대로 동작한다.
///
/// 한 번에 하나씩 차례로 보낸다.
class ServerSync extends ChangeNotifier {
  ServerSync({required this.store, required this.client})
    : _seenRevision = store.unsyncedRevision {
    store.addListener(_onStoreChanged);
  }

  /// 안 보낸 기록을 들고 있는 저장소.
  final StudyStore store;

  /// 서버를 부르는 통로.
  final ServerClient client;

  int _seenRevision;
  Future<void>? _running;
  bool _again = false;
  String? _lastError;

  /// 마지막으로 보낼 때 실패한 이유. 모두 보냈으면 null.
  String? get lastError => _lastError;

  void _onStoreChanged() {
    // 설정 변경처럼 보낼 것이 새로 생기지 않은 알림에는 다시 시도하지 않는다.
    if (store.unsyncedRevision == _seenRevision) return;
    _seenRevision = store.unsyncedRevision;
    sendPending();
  }

  /// 안 보낸 기록을 모두 보낸다. 이미 보내는 중이면 끝난 뒤 한 번 더 확인한다.
  Future<void> sendPending() {
    _again = true;
    return _running ??= _drain();
  }

  Future<void> _drain() async {
    // `_running`이 채워진 뒤에 일을 시작해야 아래 finally 가 올바르게 비운다.
    await null;
    notifyListeners();
    try {
      while (_again) {
        _again = false;
        _lastError = null;
        await _sendOnce();
      }
    } finally {
      _running = null;
      notifyListeners();
    }
  }

  Future<void> _sendOnce() async {
    for (final record in store.unsyncedRecords) {
      try {
        await client.save(record);
        store.markSynced(record);
      } on ServerException catch (error) {
        _lastError = error.message;
        // 서버에 닿지 않거나 키가 틀리면 나머지도 실패하므로 멈춘다.
        if (!error.rejectedRecord) return;
      }
    }
  }

  @override
  void dispose() {
    store.removeListener(_onStoreChanged);
    super.dispose();
  }
}
