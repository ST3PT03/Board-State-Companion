import 'dart:async';

import '../../domain/commands/board_command.dart';
import '../../domain/models/board_state.dart';

/// Hardware & peer communication boundary for synchronizing [BoardState].
///
/// Phase 1 uses [NoopSyncTransport].
/// Phase 2 will inject a BLE/Wi-Fi implementation for ESP32-S3 "Omni-Puck"
/// accessories and multi-phone Commander pod sync without changing domain
/// or presentation code.
abstract interface class SyncTransport {
  /// Stream of external commands arriving from bound Omni-Pucks or peer phones.
  Stream<BoardCommand> get incomingCommands;

  /// Publishes an applied [command] and the resulting [state] to connected
  /// external devices.
  ///
  /// Implementations should inspect [BoardCommand.source] (e.g., skipping echo
  /// back to the originating `CommandSource.omniPuck` peripheral).
  Future<void> publishUpdate({
    required BoardCommand command,
    required BoardState state,
  });

  /// Releases underlying BLE/socket subscriptions.
  Future<void> dispose();
}

/// Default Phase 1 standalone implementation (no active hardware transport).
class NoopSyncTransport implements SyncTransport {
  const NoopSyncTransport();

  @override
  Stream<BoardCommand> get incomingCommands => const Stream<BoardCommand>.empty();

  @override
  Future<void> publishUpdate({
    required BoardCommand command,
    required BoardState state,
  }) async {}

  @override
  Future<void> dispose() async {}
}
