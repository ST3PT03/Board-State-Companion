import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../domain/models/pod_player.dart';

/// Discovered Pod Room announced on the local Wi-Fi network.
class DiscoveredPodRoom {
  const DiscoveredPodRoom({
    required this.roomCode,
    required this.hostIp,
    required this.port,
    required this.hostName,
  });

  final String roomCode;
  final String hostIp;
  final int port;
  final String hostName;
}

/// LAN discovery and WebSocket synchronization service for Commander Pods.
/// Works 100% offline over local Wi-Fi without cloud servers or accounts.
class PodLanService {
  static const int wsPort = 8088;
  static const int udpDiscoveryPort = 8089;

  HttpServer? _server;
  final List<WebSocket> _clientSockets = [];
  WebSocket? _outgoingSocket;
  RawDatagramSocket? _udpSocket;

  bool _isHosting = false;
  bool _lastPermissionDenied = false;
  String? _roomCode;
  String? _localIp;

  bool get isHosting => _isHosting;
  bool get isConnected => _isHosting || (_outgoingSocket != null);
  bool get lastPermissionDenied => _lastPermissionDenied;
  String? get roomCode => _roomCode;
  String? get localIp => _localIp;

  static bool _isPermissionDeniedError(SocketException e) {
    final code = e.osError?.errorCode;
    return code == 1 || code == 13;
  }

  static String _sanitizeLabel(String value, {required String fallback}) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return fallback;
    return trimmed.length <= 40 ? trimmed : trimmed.substring(0, 40);
  }

  static PodPlayer _sanitizePlayer(PodPlayer player) {
    return player.copyWith(
      name: _sanitizeLabel(player.name, fallback: 'Player'),
      commanderName: _sanitizeLabel(
        player.commanderName,
        fallback: 'Commander',
      ),
    );
  }

  void Function(Map<String, PodPlayer> players)? onPodStateUpdated;
  void Function(String message)? onStatusLog;

  /// Retrieves the active local Wi-Fi / IPv4 address for display to other players.
  Future<String> findLocalIp() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback && !addr.address.startsWith('127.')) {
            _localIp = addr.address;
            return addr.address;
          }
        }
      }
    } catch (_) {}
    _localIp = '127.0.0.1';
    return _localIp!;
  }

  /// Starts hosting a Pod Room as the table server.
  Future<bool> startHost({
    required String roomCode,
    required PodPlayer hostPlayer,
    required Map<String, PodPlayer> playerRoster,
  }) async {
    await stop();
    _lastPermissionDenied = false;
    _roomCode = roomCode.toUpperCase().trim();
    await findLocalIp();

    try {
      _server = await HttpServer.bind(InternetAddress.anyIPv4, wsPort, shared: true);
      _isHosting = true;
      onStatusLog?.call('Hosting room $_roomCode on $_localIp:$wsPort');

      _server!.listen((HttpRequest request) async {
        if (request.uri.path == '/ws') {
          try {
            final ws = await WebSocketTransformer.upgrade(request);
            _clientSockets.add(ws);
            onStatusLog?.call('Player connected to Pod (${_clientSockets.length} remote players)');

            // Send current full roster to newly connected player:
            _sendStateTo(ws, playerRoster);

            ws.listen(
              (data) {
                _handleIncomingMessage(data, isHost: true);
              },
              onDone: () {
                _clientSockets.remove(ws);
                onStatusLog?.call('Player disconnected');
              },
              onError: (_) {
                _clientSockets.remove(ws);
              },
            );
          } catch (e) {
            request.response.statusCode = HttpStatus.internalServerError;
            request.response.close();
          }
        } else {
          request.response.statusCode = HttpStatus.notFound;
          request.response.close();
        }
      });

      // Bind UDP socket for auto-discovery across local Wi-Fi:
      try {
        _udpSocket = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          udpDiscoveryPort,
          reuseAddress: true,
          reusePort: !kIsWeb && defaultTargetPlatform != TargetPlatform.android,
        );
        _udpSocket!.broadcastEnabled = true;
        _udpSocket!.listen((RawSocketEvent event) {
          if (event == RawSocketEvent.read) {
            final datagram = _udpSocket?.receive();
            if (datagram != null) {
              final msg = utf8.decode(datagram.data);
              if (msg.startsWith('BSB_DISCOVER:')) {
                final targetCode = msg.substring('BSB_DISCOVER:'.length).trim().toUpperCase();
                if (targetCode == _roomCode || targetCode == 'ANY') {
                  final safeHostName = hostPlayer.name.replaceAll(':', ' ');
                  final reply = 'BSB_HOST:$_roomCode:$_localIp:$wsPort:$safeHostName';
                  _udpSocket?.send(
                    utf8.encode(reply),
                    datagram.address,
                    datagram.port,
                  );
                }
              }
            }
          }
        });
      } on SocketException catch (e) {
        if (_isPermissionDeniedError(e)) {
          _lastPermissionDenied = true;
          onStatusLog?.call(
            'Local network discovery blocked by device permissions. Share Host IP directly.',
          );
        }
      } catch (_) {
        // UDP broadcast is optional; direct IP connection remains fully functional.
      }

      return true;
    } on SocketException catch (e) {
      if (_isPermissionDeniedError(e)) {
        _lastPermissionDenied = true;
        onStatusLog?.call(
          'Local network permission denied. Allow Nearby Devices / Local Network access in system settings.',
        );
      } else {
        onStatusLog?.call('Failed to host room: $e');
      }
      await stop();
      return false;
    } catch (e) {
      onStatusLog?.call('Failed to host room: $e');
      await stop();
      return false;
    }
  }

  /// Broadcasts full player roster update from host to all connected clients.
  void broadcastRoster(Map<String, PodPlayer> roster) {
    if (_isHosting) {
      final jsonPayload = jsonEncode({
        'type': 'SYNC_ROSTER',
        'players': roster.map((k, v) => MapEntry(k, v.toJson())),
      });
      for (final ws in List<WebSocket>.from(_clientSockets)) {
        try {
          ws.add(jsonPayload);
        } catch (_) {}
      }
    } else if (_outgoingSocket != null) {
      // Client sends its local player updates to host:
      final jsonPayload = jsonEncode({
        'type': 'CLIENT_UPDATE',
        'players': roster.map((k, v) => MapEntry(k, v.toJson())),
      });
      try {
        _outgoingSocket?.add(jsonPayload);
      } catch (_) {}
    }
  }

  void _sendStateTo(WebSocket ws, Map<String, PodPlayer> roster) {
    try {
      ws.add(jsonEncode({
        'type': 'SYNC_ROSTER',
        'players': roster.map((k, v) => MapEntry(k, v.toJson())),
      }));
    } catch (_) {}
  }

  /// Joins an existing Pod Room via direct IP or UDP auto-discovery.
  Future<bool> joinRoom({
    required String roomCode,
    required PodPlayer localPlayer,
    String? directIp,
  }) async {
    await stop();
    _lastPermissionDenied = false;
    _roomCode = roomCode.toUpperCase().trim();
    String? hostIp = directIp?.trim();

    if (hostIp == null || hostIp.isEmpty) {
      // Attempt UDP auto-discovery:
      onStatusLog?.call('Searching for Pod $_roomCode on Wi-Fi...');
      hostIp = await _discoverHostIp(_roomCode!);
    }

    if (hostIp == null) {
      onStatusLog?.call('Could not find host on Wi-Fi. Enter host IP directly.');
      return false;
    }

    // Strip any protocol scheme or port suffixes:
    var cleanIp = hostIp.trim();
    if (cleanIp.startsWith('http://')) cleanIp = cleanIp.substring(7);
    if (cleanIp.startsWith('https://')) cleanIp = cleanIp.substring(8);
    if (cleanIp.startsWith('ws://')) cleanIp = cleanIp.substring(5);
    if (cleanIp.startsWith('wss://')) cleanIp = cleanIp.substring(6);
    if (cleanIp.contains(':')) cleanIp = cleanIp.split(':').first;

    try {
      final wsUri = 'ws://$cleanIp:$wsPort/ws';
      onStatusLog?.call('Connecting to $wsUri...');
      _outgoingSocket = await WebSocket.connect(wsUri).timeout(
        const Duration(seconds: 8),
      );

      // Send local player announcement:
      _outgoingSocket!.add(jsonEncode({
        'type': 'JOIN_ROOM',
        'roomCode': _roomCode,
        'player': localPlayer.toJson(),
      }));

      _outgoingSocket!.listen(
        (data) {
          _handleIncomingMessage(data, isHost: false);
        },
        onDone: () {
          onStatusLog?.call('Disconnected from Pod Host');
          stop();
        },
        onError: (err) {
          onStatusLog?.call('Connection error: $err');
          stop();
        },
      );

      return true;
    } on SocketException catch (e) {
      if (_isPermissionDeniedError(e)) {
        _lastPermissionDenied = true;
        onStatusLog?.call(
          'Local network permission denied. Allow Nearby Devices / Local Network access in system settings.',
        );
      } else {
        onStatusLog?.call('Failed to connect to host: $e');
      }
      await stop();
      return false;
    } catch (e) {
      onStatusLog?.call('Failed to connect to host: $e');
      await stop();
      return false;
    }
  }

  /// Scans the local Wi-Fi network for any active Pod Rooms (`BSB_DISCOVER:ANY`).
  Future<List<DiscoveredPodRoom>> scanForActivePods({
    Duration timeout = const Duration(milliseconds: 1400),
  }) async {
    _lastPermissionDenied = false;
    final discovered = <String, DiscoveredPodRoom>{};
    RawDatagramSocket? socket;

    try {
      socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        0,
        reuseAddress: true,
      );
      socket.broadcastEnabled = true;

      socket.listen((event) {
        if (event == RawSocketEvent.read) {
          final datagram = socket?.receive();
          if (datagram != null) {
            final msg = utf8.decode(datagram.data);
            if (msg.startsWith('BSB_HOST:')) {
              final parts = msg.split(':');
              if (parts.length >= 4) {
                final code = parts[1];
                final ip = parts[2];
                final port = int.tryParse(parts[3]) ?? wsPort;
                final hostName = parts.length >= 5 ? parts[4] : 'Host';
                discovered['$code@$ip'] = DiscoveredPodRoom(
                  roomCode: code,
                  hostIp: ip,
                  port: port,
                  hostName: hostName,
                );
              }
            }
          }
        }
      });

      final probe = utf8.encode('BSB_DISCOVER:ANY');
      socket.send(probe, InternetAddress('255.255.255.255'), udpDiscoveryPort);

      await Future<void>.delayed(timeout);
      socket.close();
      return discovered.values.toList();
    } on SocketException catch (e) {
      if (_isPermissionDeniedError(e)) {
        _lastPermissionDenied = true;
      }
      socket?.close();
      return const [];
    } catch (_) {
      socket?.close();
      return const [];
    }
  }

  Future<String?> _discoverHostIp(String code) async {
    final completer = Completer<String?>();
    RawDatagramSocket? socket;

    try {
      socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        0,
        reuseAddress: true,
      );
      socket.broadcastEnabled = true;

      socket.listen((event) {
        if (event == RawSocketEvent.read) {
          final datagram = socket?.receive();
          if (datagram != null) {
            final msg = utf8.decode(datagram.data);
            if (msg.startsWith('BSB_HOST:')) {
              final parts = msg.split(':');
              if (parts.length >= 4) {
                final offeredCode = parts[1];
                final ip = parts[2];
                if (offeredCode == code || code == 'ANY') {
                  if (!completer.isCompleted) {
                    completer.complete(ip);
                  }
                }
              }
            }
          }
        }
      });

      // Broadcast search probe:
      final probe = utf8.encode('BSB_DISCOVER:$code');
      socket.send(probe, InternetAddress('255.255.255.255'), udpDiscoveryPort);

      // Wait up to 2 seconds for response:
      Future.delayed(const Duration(seconds: 2), () {
        if (!completer.isCompleted) completer.complete(null);
      });

      final result = await completer.future;
      socket.close();
      return result;
    } on SocketException catch (e) {
      if (_isPermissionDeniedError(e)) {
        _lastPermissionDenied = true;
      }
      socket?.close();
      return null;
    } catch (_) {
      socket?.close();
      return null;
    }
  }

  void _handleIncomingMessage(dynamic data, {required bool isHost}) {
    try {
      final raw = data.toString();
      if (raw.length > 65536) return;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final type = json['type'] as String?;

      if (type == 'SYNC_ROSTER') {
        final playersJson = json['players'] as Map<String, dynamic>? ?? {};
        final roster = <String, PodPlayer>{};
        for (final entry in playersJson.entries) {
          roster[entry.key] = _sanitizePlayer(
            PodPlayer.fromJson(entry.value as Map<String, dynamic>),
          );
        }
        onPodStateUpdated?.call(roster);
      } else if (type == 'JOIN_ROOM' && isHost) {
        final playerJson = json['player'] as Map<String, dynamic>?;
        if (playerJson != null) {
          final newPlayer = _sanitizePlayer(PodPlayer.fromJson(playerJson));
          onStatusLog?.call('${newPlayer.name} entered the room');
          // Callback notifies notifier to add to roster and broadcast back:
          onPodStateUpdated?.call({newPlayer.id: newPlayer});
        }
      } else if (type == 'CLIENT_UPDATE' && isHost) {
        final playersJson = json['players'] as Map<String, dynamic>? ?? {};
        final roster = <String, PodPlayer>{};
        for (final entry in playersJson.entries) {
          roster[entry.key] = _sanitizePlayer(
            PodPlayer.fromJson(entry.value as Map<String, dynamic>),
          );
        }
        onPodStateUpdated?.call(roster);
      }
    } catch (_) {}
  }

  /// Shuts down all active server, client, and UDP sockets.
  Future<void> stop() async {
    _isHosting = false;
    _roomCode = null;

    for (final ws in _clientSockets) {
      try {
        await ws.close();
      } catch (_) {}
    }
    _clientSockets.clear();

    try {
      await _outgoingSocket?.close();
    } catch (_) {}
    _outgoingSocket = null;

    try {
      await _server?.close(force: true);
    } catch (_) {}
    _server = null;

    try {
      _udpSocket?.close();
    } catch (_) {}
    _udpSocket = null;
  }
}
