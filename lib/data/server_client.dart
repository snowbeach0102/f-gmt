import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/study_record.dart';

/// 서버 주소와 키. 코드에 적지 않고 빌드할 때 `--dart-define`으로 넣는다.
class ServerConfig {
  /// 확인을 마친 주소와 키를 담는다. 보통은 [parse]로 만든다.
  const ServerConfig({required this.baseUrl, required this.apiKey});

  /// `SERVER_URL`과 `SERVER_KEY`로 만든다. 하나라도 비었거나 주소가 틀리면 null 이고,
  /// 그러면 앱의 서버 기능은 꺼진다.
  static ServerConfig? fromEnvironment() => parse(
    const String.fromEnvironment('SERVER_URL'),
    const String.fromEnvironment('SERVER_KEY'),
  );

  /// 글자로 받은 주소와 키를 확인한다. 쓸 수 없으면 null.
  static ServerConfig? parse(String url, String apiKey) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        apiKey.trim().isEmpty) {
      return null;
    }
    return ServerConfig(baseUrl: uri, apiKey: apiKey.trim());
  }

  /// 서버 주소.
  final Uri baseUrl;

  /// 서버와 앱이 함께 쓰는 키.
  final String apiKey;
}

/// 서버와 주고받다가 실패한 이유. [message]는 화면에 그대로 보여 줄 수 있는 글이다.
class ServerException implements Exception {
  const ServerException(this.message, {this.rejectedRecord = false});

  /// 화면에 보여 줄 실패 이유.
  final String message;

  /// 서버가 이 기록의 내용을 받지 않은 경우(400). 다른 기록은 계속 보낼 수 있다.
  final bool rejectedRecord;

  @override
  String toString() => message;
}

/// 서버의 저장·조회 주소를 부른다(`server/README.md`).
class ServerClient {
  ServerClient(this._config, {http.Client? client})
    : _client = client ?? http.Client();

  final ServerConfig _config;
  final http.Client _client;

  /// 이 시간 안에 답이 없으면 실패로 본다.
  static const _timeout = Duration(seconds: 10);

  /// 서버로 보내는 모양. 개인적인 글인 "이번에 할 일"은 빼고 보낸다.
  static Map<String, dynamic> _toServerJson(StudyRecord record) =>
      record.toJson()
        ..remove('goalText')
        ..remove('subjectId');

  /// 기록 하나를 저장한다. 같은 번호를 다시 보내면 서버가 덮어쓴다.
  Future<void> save(StudyRecord record) async {
    await _send(
      () => _client.put(
        _url(['api', 'v1', 'sessions', record.id]),
        headers: {
          'X-Api-Key': _config.apiKey,
          'Content-Type': 'application/json; charset=utf-8',
        },
        body: jsonEncode(_toServerJson(record)),
      ),
    );
  }

  /// 서버에 저장된 기록을 최근에 시작한 것부터 가져온다.
  Future<List<StudyRecord>> fetch() async {
    final response = await _send(
      () => _client.get(
        _url(['api', 'v1', 'sessions']),
        headers: {'X-Api-Key': _config.apiKey},
      ),
    );
    try {
      final list = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
      return [
        for (final item in list)
          StudyRecord.fromJson(item as Map<String, dynamic>),
      ];
    } on FormatException {
      throw const ServerException('서버의 답을 읽지 못했어요.');
    } on TypeError {
      throw const ServerException('서버의 답을 읽지 못했어요.');
    }
  }

  Uri _url(List<String> segments) => _config.baseUrl.replace(
    pathSegments: [
      ..._config.baseUrl.pathSegments.where((part) => part.isNotEmpty),
      ...segments,
    ],
  );

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    const unreachable = ServerException('서버에 연결하지 못했어요.');
    final http.Response response;
    try {
      response = await request().timeout(_timeout);
    } on TimeoutException {
      throw unreachable;
    } on http.ClientException {
      throw unreachable;
    }
    return switch (response.statusCode) {
      200 => response,
      400 => throw const ServerException(
        '서버가 기록 하나를 받지 않았어요.',
        rejectedRecord: true,
      ),
      401 => throw const ServerException('서버 키가 맞지 않아요.'),
      final code => throw ServerException('서버에서 문제가 생겼어요. ($code)'),
    };
  }
}
