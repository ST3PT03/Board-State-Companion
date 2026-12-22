import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/pod_room_notifier.dart';
import '../../core/theme/app_theme.dart';
import '../../services/pod_sync/pod_lan_service.dart';

/// Modal dialog for hosting or joining a multiplayer Commander Pod room over local Wi-Fi,
/// complete with 1-tap auto-discovery and a step-by-step connection guide.
class PodRoomDialog extends ConsumerStatefulWidget {
  const PodRoomDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const PodRoomDialog(),
    );
  }

  @override
  ConsumerState<PodRoomDialog> createState() => _PodRoomDialogState();
}

class _PodRoomDialogState extends ConsumerState<PodRoomDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _nameController =
      TextEditingController(text: 'Player');
  final TextEditingController _cmdrController =
      TextEditingController(text: 'Commander');
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _ipController = TextEditingController();

  bool _isBusy = false;
  bool _isScanning = false;
  bool _showHowItWorks = false;
  List<DiscoveredPodRoom> _discoveredPods = const [];
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index == 1 &&
          !_tabController.indexIsChanging &&
          _discoveredPods.isEmpty &&
          !_isScanning) {
        _scanForNearbyPods();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nameController.dispose();
    _cmdrController.dispose();
    _codeController.dispose();
    _ipController.dispose();
    super.dispose();
  }

  Future<void> _scanForNearbyPods() async {
    if (_isScanning) return;
    setState(() {
      _isScanning = true;
      _errorMessage = null;
    });

    final notifier = ref.read(podRoomProvider.notifier);
    final pods = await notifier.scanNearbyPods();
    if (mounted) {
      setState(() {
        _discoveredPods = pods;
        _isScanning = false;
        if (pods.isEmpty && notifier.lastLanPermissionDenied) {
          _errorMessage =
              'Local network access was denied. Enable Nearby Devices / Local Network permissions in system settings, or enter the Host IP directly.';
        }
      });
    }
  }

  Future<void> _handleHost() async {
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    final notifier = ref.read(podRoomProvider.notifier);
    final ok = await notifier.hostRoom(
      name: _nameController.text.trim(),
      commanderName: _cmdrController.text.trim(),
    );

    if (mounted) {
      setState(() => _isBusy = false);
      if (!ok) {
        setState(
          () => _errorMessage = notifier.lastLanPermissionDenied
              ? 'Local network permission denied. Enable Nearby Devices / Local Network permissions in system settings.'
              : 'Failed to bind local Wi-Fi port.',
        );
      } else if (notifier.lastLanPermissionDenied) {
        setState(
          () => _errorMessage =
              'Room opened, but UDP auto-discovery was blocked by system permissions. Share your 4-letter code and Host IP directly.',
        );
      }
      // Stay open on the Connected view so the Host can immediately see their
      // 4-letter Room Code and Host IP to share with the table!
    }
  }

  Future<void> _handleJoinDiscovered(DiscoveredPodRoom pod) async {
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    final notifier = ref.read(podRoomProvider.notifier);
    final ok = await notifier.joinRoom(
      roomCode: pod.roomCode,
      name: _nameController.text.trim(),
      commanderName: _cmdrController.text.trim(),
      directIp: pod.hostIp,
    );

    if (mounted) {
      setState(() => _isBusy = false);
      if (ok) {
        Navigator.of(context).pop();
      } else {
        setState(
          () => _errorMessage = notifier.lastLanPermissionDenied
              ? 'Local network permission denied. Enable Nearby Devices / Local Network access in system settings.'
              : 'Could not connect to ${pod.roomCode} (${pod.hostIp}).',
        );
      }
    }
  }

  Future<void> _handleJoin() async {
    final code = _codeController.text.trim();
    if (code.isEmpty && _ipController.text.trim().isEmpty) {
      setState(
        () => _errorMessage =
            'Tap "Scan Wi-Fi for Pods" above, or enter a 4-letter Room Code / Host IP.',
      );
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    final notifier = ref.read(podRoomProvider.notifier);
    final ok = await notifier.joinRoom(
      roomCode: code.isNotEmpty ? code : 'ANY',
      name: _nameController.text.trim(),
      commanderName: _cmdrController.text.trim(),
      directIp: _ipController.text.trim().isNotEmpty
          ? _ipController.text.trim()
          : null,
    );

    if (mounted) {
      setState(() => _isBusy = false);
      if (ok) {
        Navigator.of(context).pop();
      } else {
        setState(
          () => _errorMessage = notifier.lastLanPermissionDenied
              ? 'Local network permission denied. Allow Nearby Devices / Local Network permissions in system settings and try again.'
              : 'Could not connect. Check that all phones are on the same private Wi-Fi or Hotspot, or enter the Host IP shown on the host phone.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final podState = ref.watch(podRoomProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: podState.isConnected
              ? _buildConnectedView(context, podState, onSurface, isDark)
              : _buildConnectOptionsView(context, onSurface, isDark),
        ),
      ),
    );
  }

  Widget _buildConnectedView(
    BuildContext context,
    PodRoomState state,
    Color onSurface,
    bool isDark,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.buffEmerald.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.wifi_tethering_rounded,
                color: AppTheme.buffEmerald,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.isHost ? 'Hosting Pod Room' : 'Connected to Pod',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    state.isHost
                        ? 'Other players can now 1-tap join on Wi-Fi!'
                        : 'Synced live with the table',
                    style: TextStyle(
                      fontSize: 12,
                      color: onSurface.withValues(alpha: 0.68),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Prominent Shareable Room Code + IP Banner
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.accentGold.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppTheme.accentGold.withValues(alpha: 0.6),
              width: 1.4,
            ),
          ),
          child: Column(
            children: [
              Text(
                'ROOM CODE',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                  color: onSurface.withValues(alpha: 0.65),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                state.roomCode ?? 'ACTIVE',
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 4,
                  color: AppTheme.accentGold,
                ),
              ),
              if (state.hostIp != null) ...[
                const SizedBox(height: 6),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: state.hostIp!));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Copied Host IP to clipboard'),
                        behavior: SnackBarBehavior.floating,
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.copy_rounded,
                          size: 13,
                          color: onSurface.withValues(alpha: 0.65),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Fallback Host IP: ${state.hostIp}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'monospace',
                            color: onSurface.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        Text(
          'Players at the Table (${state.players.length}):',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        for (final p in state.players.values)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: onSurface.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: p.id == state.localPlayerId
                    ? AppTheme.accentGold.withValues(alpha: 0.4)
                    : onSurface.withValues(alpha: 0.08),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  p.isHost ? Icons.star_rounded : Icons.person_rounded,
                  size: 18,
                  color: p.isHost ? AppTheme.accentGold : onSurface,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${p.name} (${p.commanderName})',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: p.id == state.localPlayerId
                          ? FontWeight.w900
                          : FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '${p.life} HP',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.dangerCrimson,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton.icon(
              onPressed: () {
                ref.read(podRoomProvider.notifier).leaveRoom();
                Navigator.of(context).pop();
              },
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.dangerCrimson,
              ),
              icon: const Icon(Icons.logout_rounded, size: 16),
              label: const Text('Leave Pod'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Done (Back to Battlefield)',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildConnectOptionsView(
    BuildContext context,
    Color onSurface,
    bool isDark,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(
              Icons.hub_outlined,
              color: AppTheme.accentGold,
              size: 26,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Multiplayer Pod Table',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
              ),
            ),
            TextButton.icon(
              key: const ValueKey('pod-how-it-works-toggle'),
              onPressed: () =>
                  setState(() => _showHowItWorks = !_showHowItWorks),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              icon: Icon(
                _showHowItWorks
                    ? Icons.expand_less_rounded
                    : Icons.help_outline_rounded,
                size: 16,
              ),
              label: Text(
                _showHowItWorks ? 'Hide Guide' : 'How to Connect',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.close_rounded, size: 20),
              visualDensity: VisualDensity.compact,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),

        // Expandable Built-in Connection Instructions Guide
        if (_showHowItWorks) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: onSurface.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppTheme.lotusCyan.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.wifi_find_rounded,
                      size: 16,
                      color: AppTheme.lotusCyan,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'How Pod Sync Works (No Account Needed)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.lotusCyan,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '1. Same Wi-Fi or Hotspot: Connect all phones to the same home Wi-Fi—or at a game store (LGS), have 1 player turn on their phone\'s Personal Wi-Fi Hotspot.\n'
                  '2. One Player Hosts: Player 1 taps "Create Pod Room" under Host Pod.\n'
                  '3. Others Join in 1 Tap: Other players switch to "Join Pod" and tap the discovered room (or enter the 4-letter Room Code).\n'
                  '• Single-Phone Option: Playing with only your phone? Close this dialog and tap "+ Add Opponent" directly in the HUD to track everyone\'s life & Commander Damage on your screen!',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.40,
                    color: onSurface.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 12),

        // Name & Commander Inputs:
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Your Name',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _cmdrController,
                decoration: const InputDecoration(
                  labelText: 'Commander',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TabBar(
          controller: _tabController,
          labelColor: AppTheme.accentGold,
          indicatorColor: AppTheme.accentGold,
          tabs: const [
            Tab(text: 'Host Pod (Player 1)'),
            Tab(text: 'Join Pod (Others)'),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 225,
          child: TabBarView(
            controller: _tabController,
            children: [
              // Host tab:
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: onSurface.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Step 1: Make sure all phones are on the same Wi-Fi (or your phone\'s Hotspot).\n'
                      'Step 2: Tap below to open a room. Your 4-letter code will appear on screen and broadcast automatically to nearby phones.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.38,
                        color: onSurface.withValues(alpha: 0.80),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Requires a private Wi-Fi network or mobile hotspot (public guest Wi-Fi often isolates devices).',
                    style: TextStyle(
                      fontSize: 11,
                      color: onSurface.withValues(alpha: 0.62),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const ValueKey('host-pod-button'),
                    onPressed: _isBusy ? null : _handleHost,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.accentGold,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    icon: _isBusy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.wifi_tethering_rounded),
                    label: const Text(
                      'Create Pod Room',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),

              // Join tab:
               SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1-Tap Auto-Discovery Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'NEARBY WI-FI PODS',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                            color: onSurface.withValues(alpha: 0.65),
                          ),
                        ),
                        TextButton.icon(
                          key: const ValueKey('scan-pods-button'),
                          onPressed: _isScanning ? null : _scanForNearbyPods,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          icon: _isScanning
                              ? const SizedBox(
                                  width: 12,
                                  height: 12,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.radar_rounded, size: 15),
                          label: Text(
                            _isScanning ? 'Scanning…' : 'Scan Wi-Fi',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_discoveredPods.isNotEmpty) ...[
                      for (final pod in _discoveredPods)
                        Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            color: AppTheme.buffEmerald.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color:
                                  AppTheme.buffEmerald.withValues(alpha: 0.55),
                            ),
                          ),
                          child: ListTile(
                            dense: true,
                            visualDensity: VisualDensity.compact,
                            title: Text(
                              'Room ${pod.roomCode} • ${pod.hostName}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                              ),
                            ),
                            subtitle: Text(
                              'Tap to join (${pod.hostIp})',
                              style: const TextStyle(fontSize: 11),
                            ),
                            trailing: const Icon(
                              Icons.login_rounded,
                              color: AppTheme.buffEmerald,
                            ),
                            onTap: _isBusy
                                ? null
                                : () => _handleJoinDiscovered(pod),
                          ),
                        ),
                    ] else if (!_isScanning)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          'No open pods detected yet — make sure devices share private Wi-Fi or a hotspot, or enter Code + Host IP below:',
                          style: TextStyle(
                            fontSize: 11,
                            color: onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          flex: 1,
                          child: TextField(
                            controller: _codeController,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              labelText: '4-Letter Code',
                              hintText: 'e.g. POD1',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _ipController,
                            decoration: const InputDecoration(
                              labelText: 'Host IP (If Needed)',
                              hintText: 'e.g. 192.168.1.25',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      key: const ValueKey('join-pod-button'),
                      onPressed: _isBusy ? null : _handleJoin,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.buffEmerald,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                      icon: _isBusy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.login_rounded),
                      label: const Text(
                        'Connect to Pod',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_errorMessage != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _errorMessage!,
              style: const TextStyle(
                color: AppTheme.dangerCrimson,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}

