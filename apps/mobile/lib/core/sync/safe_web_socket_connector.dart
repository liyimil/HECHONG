import 'dart:io' as io;
import 'dart:typed_data';

import 'package:web_socket/io_web_socket.dart' show IOWebSocket;
import 'package:web_socket/web_socket.dart' as ws;

Future<ws.WebSocket> connectSafeWebSocket(
  Uri uri, {
  Iterable<String>? protocols,
  Map<String, String>? headers,
}) async {
  final io.WebSocket socket;
  try {
    socket = await io.WebSocket.connect(
      uri.toString(),
      protocols: protocols,
      headers: headers,
    );
  } on io.WebSocketException catch (error) {
    throw ws.WebSocketException(error.message);
  }
  return SafeCloseWebSocket(IOWebSocket.fromWebSocket(socket));
}

/// Makes closing a peer-closed socket harmless.
///
/// socket_io_client 3.1.6 invokes WebSocket.close without awaiting its Future.
/// package:web_socket throws when the peer already closed, which would otherwise
/// become an unhandled asynchronous exception during normal reconnection.
class SafeCloseWebSocket implements ws.WebSocket {
  SafeCloseWebSocket(this._delegate);

  final ws.WebSocket _delegate;
  bool _closeStarted = false;

  @override
  Future<void> close([int? code, String? reason]) async {
    if (_closeStarted) return;
    _closeStarted = true;
    try {
      await _delegate.close(code, reason);
    } on ws.WebSocketConnectionClosed {
      // A peer-initiated close is already the desired final state.
    }
  }

  @override
  Stream<ws.WebSocketEvent> get events => _delegate.events;

  @override
  String get protocol => _delegate.protocol;

  @override
  void sendBytes(Uint8List bytes) => _delegate.sendBytes(bytes);

  @override
  void sendText(String text) => _delegate.sendText(text);
}
