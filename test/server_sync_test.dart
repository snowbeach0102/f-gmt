import 'dart:async';
import 'dart:convert';

import 'package:f_gmt_main/data/backup.dart';
import 'package:f_gmt_main/data/server_client.dart';
import 'package:f_gmt_main/data/server_scope.dart';
import 'package:f_gmt_main/data/server_sync.dart';
import 'package:f_gmt_main/data/study_store.dart';
import 'package:f_gmt_main/models/distraction_log.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/models/study_record.dart';
import 'package:f_gmt_main/ui/app_theme.dart';
import 'package:f_gmt_main/ui/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 메모리에만 저장하는 가짜 서버.
class _FakeServer {
  final saved = <String, String>{};
  final requests = <http.Request>[];

  /// null 이 아니면 저장 요청에 이 상태로 답한다.
  int? failWith;
  bool down = false;

  /// 채우면 저장 요청이 이것이 끝날 때까지 기다린다.
  Completer<void>? gate;
  int inFlight = 0;
  int maxInFlight = 0;

  late final client = ServerClient(
    ServerConfig.parse('http://localhost:8080', 'test-key')!,
    client: MockClient(_handle),
  );

  Future<http.Response> _handle(http.Request request) async {
    if (down) throw http.ClientException('down');
    requests.add(request);
    if (request.method == 'GET') {
      return http.Response.bytes(
        utf8.encode('[${saved.values.join(',')}]'),
        200,
      );
    }
    inFlight++;
    if (inFlight > maxInFlight) maxInFlight = inFlight;
    await gate?.future;
    inFlight--;
    final status = failWith ?? 200;
    if (status == 200) saved[request.url.pathSegments.last] = request.body;
    return http.Response('{}', status);
  }
}

StudyRecord _record(String id, {int hour = 9, int away = 2}) {
  final start = DateTime(2026, 12, 4, hour);
  return StudyRecord(
    id: id,
    startedAt: start,
    endedAt: start.add(const Duration(minutes: 40)),
    subjectId: 'local-subject',
    subjectName: '수학',
    goalText: '비밀 할 일',
    logs: [
      for (var i = 0; i < away; i++)
        DistractionLog(
          leftAt: start.add(Duration(minutes: 5 + i * 5)),
          returnedAt: start.add(Duration(minutes: 6 + i * 5)),
        )..reason = DistractionReason.shortForm,
    ],
  );
}

void main() {
  late _FakeServer server;

  setUp(() => server = _FakeServer());

  group('설정값', () {
    test('주소나 키가 비었거나 틀리면 서버 기능을 끈다', () {
      expect(ServerConfig.parse('', 'k'), isNull);
      expect(ServerConfig.parse('http://localhost:8080', ' '), isNull);
      expect(ServerConfig.parse('localhost:8080', 'k'), isNull);
      expect(ServerConfig.parse('http://localhost:8080', 'k'), isNotNull);
      expect(ServerConfig.fromEnvironment(), isNull);
    });
  });

  group('보내기', () {
    test('키를 붙이고 "이번에 할 일"과 과목 번호는 빼고 보낸다', () async {
      final store = StudyStore(null, true);
      final sync = ServerSync(store: store, client: server.client);
      store.upsertRecord(_record('1'));
      await sync.sendPending();

      final request = server.requests.first;
      expect(request.method, 'PUT');
      expect(request.url.path, '/api/v1/sessions/1');
      expect(request.headers['X-Api-Key'], 'test-key');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body.keys, isNot(contains('goalText')));
      expect(body.keys, isNot(contains('subjectId')));
      expect(body['subjectName'], '수학');
      expect(store.unsyncedRecords, isEmpty);
    });

    test('서버 기능이 꺼져 있으면 안 보낸 목록에 넣지 않는다', () {
      final store = StudyStore()..upsertRecord(_record('1'));
      expect(store.unsyncedRecords, isEmpty);
    });

    test('한 번에 하나씩, 먼저 공부한 것부터 보낸다', () async {
      final store = StudyStore(null, true)
        ..upsertRecord(_record('late', hour: 11))
        ..upsertRecord(_record('early', hour: 8));
      final sync = ServerSync(store: store, client: server.client);
      server.gate = Completer<void>();
      final first = sync.sendPending();
      final second = sync.sendPending();
      server.gate!.complete();
      await Future.wait([first, second]);

      expect(server.maxInFlight, 1);
      expect(
        [for (final r in server.requests) r.url.pathSegments.last],
        ['early', 'late'],
      );
    });

    test('서버가 꺼져 있으면 남겨 두었다가 다시 보내고, 두 번 저장되지 않는다', () async {
      final store = StudyStore(null, true);
      final sync = ServerSync(store: store, client: server.client);
      server.down = true;
      store.upsertRecord(_record('1'));
      await sync.sendPending();
      expect(store.unsyncedRecords, hasLength(1));
      expect(sync.lastError, '서버에 연결하지 못했어요.');

      server.down = false;
      await sync.sendPending();
      await sync.sendPending();
      expect(store.unsyncedRecords, isEmpty);
      expect(sync.lastError, isNull);
      expect(server.saved, hasLength(1));
      expect(server.requests, hasLength(1));
    });

    test('키가 틀리면 알려 주고 남겨 둔다', () async {
      final store = StudyStore(null, true)..upsertRecord(_record('1'));
      final sync = ServerSync(store: store, client: server.client);
      server.failWith = 401;
      await sync.sendPending();
      expect(sync.lastError, '서버 키가 맞지 않아요.');
      expect(store.unsyncedRecords, hasLength(1));
    });

    test('서버가 한 기록을 받지 않아도 다음 기록은 보낸다', () async {
      final store = StudyStore(null, true)
        ..upsertRecord(_record('1', hour: 8))
        ..upsertRecord(_record('2'));
      final sync = ServerSync(store: store, client: server.client);
      server.failWith = 400;
      await sync.sendPending();
      expect(server.requests, hasLength(2));
      expect(store.unsyncedRecords, hasLength(2));
    });

    test('보내는 사이에 고친 기록은 다시 보낸다', () async {
      final store = StudyStore(null, true)..upsertRecord(_record('1'));
      final sync = ServerSync(store: store, client: server.client);
      server.gate = Completer<void>();
      final sending = sync.sendPending();
      await pumpEventQueue();
      store.updateRecordLogs('1', const []);
      server.gate!.complete();
      await sending;

      expect(server.requests, hasLength(2));
      expect(
        (jsonDecode(server.saved['1']!) as Map<String, dynamic>)['logs'],
        isEmpty,
      );
      expect(store.unsyncedRecords, isEmpty);
    });

    test('지운 기록과 백업으로 불러온 기록은 보내지 않는다', () {
      final source = StudyStore()..upsertRecord(_record('old'));
      final store = StudyStore(null, true)
        ..upsertRecord(_record('1'))
        ..deleteRecord('1');
      expect(store.unsyncedRecords, isEmpty);

      store.mergeBackup(parseBackup(source.exportBackup()));
      expect(store.records, hasLength(1));
      expect(store.unsyncedRecords, isEmpty);
    });

    test('안 보낸 목록은 앱을 다시 켜도 남는다', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = StudyStore(prefs, true)..upsertRecord(_record('1'));
      await store.saved;

      expect(StudyStore(prefs, true).unsyncedRecords.single.id, '1');
    });
  });

  group('화면', () {
    Future<void> pumpSettings(
      WidgetTester tester,
      StudyStore store,
      ServerSync? sync,
    ) async {
      tester.view.physicalSize = const Size(800, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = MaterialApp(
        theme: AppTheme.light(),
        home: SettingsPage(store: store),
      );
      await tester.pumpWidget(
        sync == null ? app : ServerScope(sync: sync, child: app),
      );
    }

    testWidgets('서버 기능이 꺼져 있으면 버튼이 없다', (tester) async {
      await pumpSettings(tester, StudyStore(), null);
      expect(find.text('서버 기록'), findsNothing);
    });

    testWidgets('서버 기록 화면에서 서버와 폰의 이탈 횟수를 비교한다', (tester) async {
      final store = StudyStore(null, true)..upsertRecord(_record('1'));
      final sync = ServerSync(store: store, client: server.client);
      await pumpSettings(tester, store, sync);

      await tester.tap(find.text('서버 기록'));
      await tester.pumpAndSettle();

      expect(find.text('안 보낸 기록: 없음'), findsOneWidget);
      expect(find.text('이탈: 서버 2번 · 폰 2번'), findsOneWidget);
      expect(find.text('같아요'), findsOneWidget);
    });

    testWidgets('서버 기록 화면의 카드는 서로 붙지 않는다', (tester) async {
      final store = StudyStore(null, true)
        ..upsertRecord(_record('1', hour: 8))
        ..upsertRecord(_record('2'));
      final sync = ServerSync(store: store, client: server.client);
      await pumpSettings(tester, store, sync);

      await tester.tap(find.text('서버 기록'));
      await tester.pumpAndSettle();

      // 카드에서 실제로 색이 칠해지는 부분끼리의 간격을 잰다.
      Rect painted(int index) => tester.getRect(
        find
            .descendant(
              of: find.byType(Card).at(index),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(find.byType(Card), findsNWidgets(2));
      expect(painted(1).top - painted(0).bottom, 8);
    });

    testWidgets('서버에 닿지 않으면 알려 주고 안 보낸 개수를 보여 준다', (tester) async {
      server.down = true;
      final store = StudyStore(null, true)..upsertRecord(_record('1'));
      final sync = ServerSync(store: store, client: server.client);
      await pumpSettings(tester, store, sync);

      await tester.tap(find.text('서버 기록'));
      await tester.pumpAndSettle();

      expect(find.text('안 보낸 기록: 1개'), findsOneWidget);
      expect(find.text('서버에 연결하지 못했어요.'), findsOneWidget);
    });
  });
}
