// Named public constructor arguments are mapped to private dependencies here.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import '../api/api_client.dart';
import '../auth/session_store.dart';
import '../database/app_database.dart';
import 'safe_web_socket_connector.dart';

class SyncCoordinator {
  SyncCoordinator({
    required ApiClient api,
    required AppDatabase database,
    required FutureOr<void> Function() onDataChanged,
    required FutureOr<void> Function(String householdId) onAccessRevoked,
  }) : _api = api,
       _database = database,
       _onDataChanged = onDataChanged,
       _onAccessRevoked = onAccessRevoked;

  final ApiClient _api;
  final AppDatabase _database;
  final FutureOr<void> Function() _onDataChanged;
  final FutureOr<void> Function(String householdId) _onAccessRevoked;
  io.Socket? _socket;
  Session? _session;
  String? _bindingKey;
  Future<void>? _pulling;

  Future<void> bind(Session? session) async {
    final key = session == null
        ? null
        : '${session.userId}:${session.householdId}:${session.accessToken}';
    if (key == _bindingKey) return;
    _bindingKey = key;
    _session = session;
    _socket?.dispose();
    _socket = null;
    if (session?.householdId == null) return;
    await pull();
    _connect(session!);
  }

  Future<void> pull() {
    if (_pulling != null) return _pulling!;
    final operation = _pull();
    _pulling = operation.whenComplete(() => _pulling = null);
    return _pulling!;
  }

  Future<void> _pull() async {
    final householdId = _session?.householdId;
    if (householdId == null) return;
    var cursor = await _database.readCursor(householdId);
    var changed = false;
    try {
      while (true) {
        final response = await _api.dio.get<Map<String, dynamic>>(
          '/households/$householdId/sync/changes',
          queryParameters: {'after': cursor, 'limit': 200},
        );
        final data = response.data!;
        changed = changed || (data['events']! as List<dynamic>).isNotEmpty;
        cursor = data['nextCursor']! as String;
        await _database.writeCursor(householdId, cursor);
        if (data['hasMore'] != true) break;
      }
      if (changed) await _onDataChanged();
    } catch (error) {
      final mapped = _api.mapError(error);
      if (mapped.statusCode == 410 || mapped.code == 'SYNC_CURSOR_EXPIRED') {
        await _snapshot(householdId);
      } else if (mapped.statusCode == 404) {
        await _onAccessRevoked(householdId);
      }
    }
  }

  Future<void> _snapshot(String householdId) async {
    final response = await _api.dio.get<Map<String, dynamic>>(
      '/households/$householdId/sync/snapshot',
    );
    await _database.writeCursor(
      householdId,
      response.data!['cursor']! as String,
    );
    await _onDataChanged();
  }

  void _connect(Session session) {
    final uri = Uri.parse(_api.dio.options.baseUrl);
    final origin = uri
        .replace(path: '', query: null, fragment: null)
        .toString()
        .replaceAll(RegExp(r'/$'), '');
    final socket = io.io(
      '$origin/sync',
      io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .enableReconnection()
          .setAuth({'token': session.accessToken})
          .setWebSocketConnector(connectSafeWebSocket)
          .build(),
    );
    _socket = socket;
    socket.onConnect((_) {
      socket.emitWithAck('subscribe_household', {
        'householdId': session.householdId,
      });
    });
    socket.on('household_changed', (_) => unawaited(pull()));
    socket.on('household_access_revoked', (data) {
      final householdId = data is Map ? data['householdId'] as String? : null;
      if (householdId != null) {
        unawaited(Future<void>.sync(() => _onAccessRevoked(householdId)));
      }
    });
    socket.connect();
  }

  void dispose() {
    _socket?.dispose();
    _socket = null;
  }
}
