import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/app_settings_notifier.dart';
import '../../application/token_enhancers_notifier.dart';
import '../../core/features/app_features.dart';
import '../../core/theme/app_theme.dart';
import '../../services/voice/speech_service.dart';
import 'token_enhancer_sheet.dart';

/// Docked bottom control bar providing:
/// 1. Push-to-speak voice command button with live transcript & feedback banner
/// 2. Expandable natural-language text input (for quiet play / desktop testing)
/// 3. Manual `+ Token` sheet button
class VoiceCommandBar extends ConsumerStatefulWidget {
  const VoiceCommandBar({
    super.key,
    required this.onOpenManualCreate,
  });

  final VoidCallback onOpenManualCreate;

  @override
  ConsumerState<VoiceCommandBar> createState() => _VoiceCommandBarState();
}

class _VoiceCommandBarState extends ConsumerState<VoiceCommandBar> {
  bool _showTextEntry = false;
  final TextEditingController _phraseController = TextEditingController();

  @override
  void dispose() {
    _phraseController.dispose();
    super.dispose();
  }

  void _submitTypedCommand() {
    final text = _phraseController.text.trim();
    if (text.isEmpty) return;
    final ok = ref.read(voiceControllerProvider.notifier).submitPhrase(text);
    if (ok) {
      _phraseController.clear();
    }
  }

  Future<void> _showTeachAliasDialog(String rawHeard) async {
    final result = await showDialog<(String heard, String target)>(
      context: context,
      builder: (_) => _TeachAliasDialog(initialHeard: rawHeard.trim()),
    );

    if (result != null &&
        result.$1.isNotEmpty &&
        result.$2.isNotEmpty &&
        mounted) {
      ref
          .read(appSettingsProvider.notifier)
          .setCustomVoiceAlias(result.$1, result.$2);
      ref.read(voiceControllerProvider.notifier).submitPhrase(rawHeard);
    }
  }

  @override
  Widget build(BuildContext context) {
    final voiceState = ref.watch(voiceControllerProvider);
    final isListening = voiceState.isListening;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final primaryAccent = theme.colorScheme.primary;
    final primaryFg =
        primaryAccent.computeLuminance() > 0.45 ? Colors.black : Colors.white;
    final barSurface = isDark ? theme.colorScheme.surface : Colors.white;
    final inputFill =
        isDark ? AppTheme.surfaceElevated : const Color(0xFFE7ECF4);
    final showFeedbackBanner = isListening ||
        voiceState.liveTranscript.isNotEmpty ||
        voiceState.feedbackMessage != null;

    return Container(
      decoration: BoxDecoration(
        color: barSurface,
        border: Border(
          top: BorderSide(color: onSurface.withValues(alpha: 0.10)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(
        14,
        10,
        14,
        12 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          // Live transcript or last voice feedback status pill (auto-dismisses)
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: showFeedbackBanner
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GestureDetector(
                      key: const ValueKey('voice-feedback-banner'),
                      onTap: isListening
                          ? null
                          : () => ref
                              .read(voiceControllerProvider.notifier)
                              .clearFeedback(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isListening
                              ? AppTheme.accentGold.withValues(alpha: 0.16)
                              : voiceState.isError
                                  ? AppTheme.dangerCrimson
                                      .withValues(alpha: 0.14)
                                  : AppTheme.buffEmerald
                                      .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isListening
                                ? AppTheme.accentGold.withValues(alpha: 0.55)
                                : voiceState.isError
                                    ? AppTheme.dangerCrimson
                                        .withValues(alpha: 0.45)
                                    : AppTheme.buffEmerald
                                        .withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isListening
                                  ? Icons.graphic_eq_rounded
                                  : voiceState.isError
                                      ? Icons.warning_amber_rounded
                                      : Icons.check_circle_outline_rounded,
                              size: 18,
                              color: isListening
                                  ? (isDark
                                      ? AppTheme.accentGold
                                      : const Color(0xFFB45309))
                                  : voiceState.isError
                                      ? AppTheme.dangerCrimson
                                      : (isDark
                                          ? AppTheme.buffEmerald
                                          : const Color(0xFF047857)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isListening
                                    ? (voiceState.liveTranscript.isEmpty
                                        ? 'Listening… e.g. "Add 2 +1/+1 counters to Saprolings"'
                                        : '"${voiceState.liveTranscript}"')
                                    : (voiceState.feedbackMessage ??
                                        '"${voiceState.liveTranscript}"'),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: onSurface,
                                ),
                              ),
                            ),
                            if (!isListening &&
                                voiceState.isError &&
                                voiceState.liveTranscript.trim().isNotEmpty) ...[
                              const SizedBox(width: 6),
                              TextButton(
                                key: const ValueKey('voice-teach-alias-button'),
                                onPressed: () => _showTeachAliasDialog(
                                  voiceState.liveTranscript,
                                ),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  minimumSize: const Size(60, 36),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  foregroundColor: AppTheme.dangerCrimson,
                                ),
                                child: const Text(
                                  'Teach',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),

          // Optional typed command bar for silent tabletop play / testing
          if (_showTextEntry)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('voice-phrase-input'),
                      controller: _phraseController,
                      onSubmitted: (_) => _submitTypedCommand(),
                      style: TextStyle(fontSize: 14, color: onSurface),
                      decoration: InputDecoration(
                        hintText:
                            'e.g. Tap all Zombies · Add 2 +1/+1 counters to Saprolings',
                        hintStyle: TextStyle(
                          color: onSurface.withValues(alpha: 0.45),
                          fontSize: 13,
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: inputFill,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const ValueKey('voice-phrase-submit'),
                    onPressed: _submitTypedCommand,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.accentGold,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Run',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),

          // Main action bar: [+ Token]  [Voice Command Mic (flex 2)]  [Doublers (flex 1)]  [Keyboard toggle]
          Row(
            children: [
              OutlinedButton.icon(
                key: const ValueKey('open-create-token-sheet'),
                onPressed: widget.onOpenManualCreate,
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text(
                  'Token',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: onSurface,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 14,
                  ),
                  side: BorderSide(color: onSurface.withValues(alpha: 0.22)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Tooltip(
                  message: 'Tap to speak · Hold to talk & release',
                  child: GestureDetector(
                    onLongPressStart: (_) => ref
                        .read(voiceControllerProvider.notifier)
                        .startHoldToTalk(),
                    onLongPressEnd: (_) => ref
                        .read(voiceControllerProvider.notifier)
                        .finishHoldToTalk(),
                    child: FilledButton.icon(
                      key: const ValueKey('voice-mic-button'),
                      onPressed: () => ref
                          .read(voiceControllerProvider.notifier)
                          .toggleListening(),
                      icon: Icon(
                        isListening
                            ? Icons.stop_circle_outlined
                            : Icons.mic_rounded,
                        size: 20,
                      ),
                      label: Text(
                        isListening
                            ? (voiceState.isHoldToTalk
                                ? 'Release to Apply'
                                : 'Stop & Apply')
                            : 'Voice',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: isListening
                            ? AppTheme.dangerCrimson
                            : primaryAccent,
                        foregroundColor: isListening ? Colors.white : primaryFg,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (AppFeatures.enableTokenEnhancers) ...[
                const SizedBox(width: 8),
                Expanded(
                  flex: 1,
                  child: Consumer(
                    builder: (context, ref, _) {
                      final enhancers = ref.watch(tokenEnhancersProvider);
                      final mult = enhancers.effectiveMultiplier;
                      final isActive = mult > 1;
                      return FilledButton.tonal(
                        key: const ValueKey('doublers-bar-button'),
                        onPressed: () => TokenEnhancerSheet.show(context),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            vertical: 14,
                            horizontal: 4,
                          ),
                          backgroundColor: isActive
                              ? AppTheme.accentGold.withValues(alpha: 0.20)
                              : onSurface.withValues(alpha: 0.08),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: isActive
                                ? const BorderSide(
                                    color: AppTheme.accentGold, width: 1.2)
                                : BorderSide(
                                    color: onSurface.withValues(alpha: 0.16)),
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isActive
                                    ? Icons.auto_awesome
                                    : Icons.copy_all_rounded,
                                size: 16,
                                color:
                                    isActive ? AppTheme.accentGold : onSurface,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isActive ? 'x$mult' : 'Doublers',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: isActive
                                      ? AppTheme.accentGold
                                      : onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(width: 8),
              IconButton.outlined(
                key: const ValueKey('toggle-phrase-input'),
                tooltip: 'Type a command phrase',
                onPressed: () =>
                    setState(() => _showTextEntry = !_showTextEntry),
                icon: Icon(
                  _showTextEntry
                      ? Icons.keyboard_hide_rounded
                      : Icons.keyboard_alt_outlined,
                ),
                style: IconButton.styleFrom(
                  foregroundColor: _showTextEntry
                      ? (isDark ? AppTheme.accentGold : const Color(0xFFB45309))
                      : onSurface.withValues(alpha: 0.85),
                  side: BorderSide(
                    color: _showTextEntry
                        ? AppTheme.accentGold
                        : onSurface.withValues(alpha: 0.22),
                  ),
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
        ),
      ),
    );
  }
}

class _TeachAliasDialog extends StatefulWidget {
  const _TeachAliasDialog({required this.initialHeard});

  final String initialHeard;

  @override
  State<_TeachAliasDialog> createState() => _TeachAliasDialogState();
}

class _TeachAliasDialogState extends State<_TeachAliasDialog> {
  late final TextEditingController _heardController;
  final TextEditingController _targetController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _heardController = TextEditingController(text: widget.initialHeard);
  }

  @override
  void dispose() {
    _heardController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.of(context).pop((
      _heardController.text.trim(),
      _targetController.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Teach Voice Alias'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const ValueKey('teach-alias-heard-input'),
            controller: _heardController,
            decoration: const InputDecoration(
              labelText: 'What was heard',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('teach-alias-target-input'),
            controller: _targetController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Replace with',
              hintText: 'e.g. Marit Lage',
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('teach-alias-save-button'),
          onPressed: _submit,
          child: const Text('Save & Run'),
        ),
      ],
    );
  }
}
