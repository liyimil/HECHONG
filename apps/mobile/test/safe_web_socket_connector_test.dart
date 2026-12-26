import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hepet/core/sync/safe_web_socket_connector.dart';
import 'package:web_socket/web_socket.dart' as ws;

void main() {
  test('对端已关闭时重复关闭连接不会产生未处理异常', () async {
    final delegate = _FakeWebSocket(closeError: ws.WebSocketConnectionClosed());
    final socket = SafeCloseWebSocket(delegate);

    await socket.close();
    await socket.close();

    expect(delegate.closeCalls, 1);
  });

  test('非连接终态错误不会被静默吞掉', () async {
    final delegate = _FakeWebSocket(closeError: StateError('close failed'));
    final socket = SafeCloseWebSocket(delegate);

    await expectLater(socket.close(), throwsStateError);
  });
}

class _FakeWebSocket implements ws.WebSocket {
  _FakeWebSocket({this.closeError});

  final Object? closeError;
  int closeCalls = 0;

  @override
  Future<void> close([int? code, String? reason]) async {
    closeCalls += 1;
    if (closeError case final error?) throw error;
  }

  @override
  Stream<ws.WebSocketEvent> get events => const Stream.empty();

  @override
  String get protocol => '';

  @override
  void sendBytes(Uint8List bytes) {}

  @override
  void sendText(String text) {}
}
