// Named public constructor arguments are mapped to private dependencies here.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:drift/drift.dart' show BooleanExpressionOperators;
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
    required Future<void> Function(String householdId) flushPending,
    this.enableRealtime = true,
  }) : _api = api,
       _database = database,
       _flushPending = flushPending,
       _onDataChanged = onDataChanged,
       _onAccessRevoked = onAccessRevoked;

  final ApiClient _api;
  final AppDatabase _database;
  final Future<void> Function(String) _flushPending;
  final bool enableRealtime;
  final FutureOr<void> Function() _onDataChanged;
  final FutureOr<void> Function(String householdId) _onAccessRevoked;
  io.Socket? _socket;
  Session? _session;
  String? _bindingKey;
  Future<void>? _pulling;
  bool _requested = false;
  bool _disposed = false;
  int _generation = 0;

  Future<void> bind(Session? session) async {
    final key = session == null
        ? null
        : '${session.userId}:${session.householdId}:${session.accessToken}';
    if (_disposed || key == _bindingKey) return;
    final generation = ++_generation;
    _pulling = null;
    _requested = false;
    _bindingKey = key;
    _session = session;
    _socket?.dispose();
    _socket = null;
    if (session?.householdId == null) return;
    await pull();
    if (enableRealtime && generation == _generation) _connect(session!);
  }

  Future<void> pull() {
    if (_disposed || _session?.householdId == null) return Future.value();
    _requested = true;
    final generation = _generation;
    _pulling ??= _drain(generation);
    return _pulling!;
  }

  Future<void> _drain(int generation) async {
    try {
      while (_requested && generation == _generation) {
        _requested = false;
        await _pull(_session!.householdId!, generation);
      }
    } finally {
      if (generation == _generation) _pulling = null;
    }
  }

  Future<void> _pull(String householdId, int generation) async {
    var changed = false;
    try {
      var cursor = await _database.readCursor(householdId);
      final initial = cursor;
      while (true) {
        if (generation != _generation) return;
        final response = await _api.dio.get<Map<String, dynamic>>(
          '/households/$householdId/sync/changes',
          queryParameters: {'after': cursor, 'limit': 200},
        );
        if (generation != _generation) return;
        final data = response.data!;
        changed = changed || (data['events']! as List<dynamic>).isNotEmpty;
        final next = data['nextCursor']! as String;
        if (data['hasMore'] == true &&
            BigInt.parse(next) <= BigInt.parse(cursor)) {
          await _snapshot(householdId, generation);
          return;
        }
        cursor = next;
        if (data['hasMore'] != true) break;
      }
      if (cursor != initial) await _database.writeCursor(householdId, cursor);
      await _reconcile(householdId, generation, changed);
    } catch (error) {
      if (generation != _generation) return;
      final mapped = _api.mapError(error);
      if (mapped.code == 'SYNC_CURSOR_EXPIRED' ||
          mapped.code == 'SYNC_CURSOR_AHEAD') {
        await _snapshot(householdId, generation);
      } else if (mapped.code == 'HOUSEHOLD_NOT_VISIBLE') {
        await bind(null);
        await _onAccessRevoked(householdId);
      }
    }
  }

  Future<bool> _hasPending(String householdId) async {
    final pending =
        await (_database.select(_database.localMutations)
              ..where(
                (row) =>
                    row.householdId.equals(householdId) &
                    row.state.isIn(['PENDING', 'SYNCING']),
              )
              ..limit(1))
            .getSingleOrNull();
    return pending != null;
  }

  // Connectivity events may precede request timeouts. Only poll the local
  // queue unless there is actually work for the current household.
  Future<void> retryPending() async {
    final householdId = _session?.householdId;
    final generation = _generation;
    if (_disposed || householdId == null || _pulling != null) return;
    if (await _hasPending(householdId) && generation == _generation) {
      await pull();
    }
  }

  Future<void> _reconcile(
    String householdId,
    int generation,
    bool changed,
  ) async {
    if (generation != _generation) return;
    final pending = await _hasPending(householdId);
    if (generation != _generation) return;
    if (pending) await _flushPending(householdId);
    if (generation == _generation && (changed || pending)) {
      await _onDataChanged();
    }
  }

  Future<void> _snapshot(String householdId, int generation) async {
    try {
      final response = await _api.dio.get<Map<String, dynamic>>(
        '/households/$householdId/sync/snapshot',
      );
      if (generation != _generation) return;
      await _database.writeCursor(
        householdId,
        response.data!['cursor']! as String,
      );
      await _reconcile(householdId, generation, true);
    } catch (error) {
      if (generation == _generation &&
          _api.mapError(error).code == 'HOUSEHOLD_NOT_VISIBLE') {
        await bind(null);
        await _onAccessRevoked(householdId);
      }
    }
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
      if (_socket != socket) return;
      socket.emitWithAck('subscribe_household', {
        'householdId': session.householdId,
      });
      unawaited(pull());
    });
    socket.on('household_changed', (_) => unawaited(pull()));
    socket.on('household_access_revoked', (data) {
      final householdId = data is Map ? data['householdId'] as String? : null;
      if (_socket == socket &&
          householdId != null &&
          householdId == session.householdId) {
        unawaited(bind(null));
        unawaited(Future<void>.sync(() => _onAccessRevoked(householdId)));
      }
    });
    socket.connect();
  }

  void dispose() {
    _disposed = true;
    _generation++;
    _socket?.dispose();
    _socket = null;
  }
}
