import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/server_client.dart';
import '../data/server_sync.dart';
import '../models/study_record.dart';

/// 서버에 저장된 공부 기록을 불러와, 이탈 횟수가 이 폰의 것과 같은지 보여 준다.
class ServerRecordsPage extends StatefulWidget {
  const ServerRecordsPage({super.key, required this.sync});

  /// 서버로 보내고 불러오는 일.
  final ServerSync sync;

  @override
  State<ServerRecordsPage> createState() => _ServerRecordsPageState();
}

class _ServerRecordsPageState extends State<ServerRecordsPage> {
  List<StudyRecord>? _records;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  /// 안 보낸 것을 먼저 보낸 뒤 서버의 목록을 다시 불러온다.
  Future<void> _refresh() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    await widget.sync.sendPending();
    try {
      final records = await widget.sync.client.fetch();
      if (mounted) setState(() => _records = records);
    } on ServerException catch (error) {
      if (mounted) {
        setState(() {
          _records = null;
          _error = error.message;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.sync.store;
    return Scaffold(
      appBar: AppBar(title: const Text('서버 기록')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListenableBuilder(
              listenable: Listenable.merge([widget.sync, store]),
              builder: (context, _) {
                final pending = store.unsyncedRecords.length;
                final error = _error ?? widget.sync.lastError;
                final local = {for (final r in store.records) r.id: r};
                final records = _records;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    Text(pending == 0 ? '안 보낸 기록: 없음' : '안 보낸 기록: $pending개'),
                    if (error != null) ...[
                      const SizedBox(height: 8),
                      Text(error),
                    ],
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _loading ? null : _refresh,
                      icon: const Icon(Icons.sync),
                      label: Text(_loading ? '확인하는 중…' : '다시 보내고 불러오기'),
                    ),
                    const SizedBox(height: 12),
                    if (records != null && records.isEmpty)
                      const Text('서버에 저장된 기록이 아직 없어요.'),
                    for (final record in records ?? const <StudyRecord>[])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _ServerRecordTile(
                          server: record,
                          phone: local[record.id],
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ServerRecordTile extends StatelessWidget {
  const _ServerRecordTile({required this.server, required this.phone});

  final StudyRecord server;
  final StudyRecord? phone;

  @override
  Widget build(BuildContext context) {
    final serverCount = server.summary.confirmedCount;
    final phoneCount = phone?.summary.confirmedCount;
    final date = server.startedAt;
    return Card(
      child: ListTile(
        title: Text('${date.month}월 ${date.day}일 ${formatTimeOfDay(date)} 시작'),
        subtitle: Text(
          phoneCount == null
              ? '이탈: 서버 $serverCount번 · 폰에는 없는 기록'
              : '이탈: 서버 $serverCount번 · 폰 $phoneCount번',
        ),
        trailing: phoneCount == null
            ? null
            : Text(phoneCount == serverCount ? '같아요' : '달라요'),
      ),
    );
  }
}
