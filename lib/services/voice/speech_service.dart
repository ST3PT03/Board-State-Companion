import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../application/app_settings_notifier.dart';
import '../../application/board_notifier.dart';
import '../../application/token_enhancers_notifier.dart';
import '../../application/voice_command_parser.dart';
import '../../domain/commands/board_command.dart';

/// Abstraction over platform speech-to-text so voice flows remain testable
/// without requiring physical microphone hardware in unit/widget tests.
abstract interface class SpeechService {
  Future<void> warmUp() async {}

  Future<bool> initialize({
    required void Function(String status) onStatus,
    required void Function(String errorMessage) onError,
  });

  Future<void> startListening({
    required void Function(String transcript, bool isFinal) onResult,
    void Function(List<String> alternates)? onAlternates,
    List<String> contextualPhrases = const [],
  });

  Future<void> stopListening();

  Future<void> cancelListening();
}

/// On-device / browser [SpeechToText] implementation of [SpeechService].
class DeviceSpeechService implements SpeechService {
  DeviceSpeechService([SpeechToText? speech]) : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  bool _initialized = false;
  void Function(String status)? _onStatus;
  void Function(String errorMessage)? _onError;

  @override
  Future<void> warmUp() async {
    if (kIsWeb || _initialized) return;
    try {
      final permitted = await _speech.hasPermission;
      if (!permitted) return;
      _initialized = await _speech.initialize(
        onStatus: (status) => _onStatus?.call(status),
        onError: (err) => _onError?.call(err.errorMsg),
        finalTimeout: const Duration(milliseconds: 1500),
      );
    } catch (_) {
      // Ignore silent warmup failures; toggleListening handles full error messaging.
    }
  }

  @override
  Future<bool> initialize({
    required void Function(String status) onStatus,
    required void Function(String errorMessage) onError,
  }) async {
    _onStatus = onStatus;
    _onError = onError;
    if (_initialized) return true;
    _initialized = await _speech.initialize(
      onStatus: (status) => _onStatus?.call(status),
      onError: (err) => _onError?.call(err.errorMsg),
      finalTimeout: const Duration(milliseconds: 1500),
    );
    return _initialized;
  }

  @override
  Future<void> startListening({
    required void Function(String transcript, bool isFinal) onResult,
    void Function(List<String> alternates)? onAlternates,
    List<String> contextualPhrases = const [],
  }) async {
    await _speech.listen(
      onResult: (result) {
        if (onAlternates != null && result.alternates.isNotEmpty) {
          onAlternates(
            result.alternates
                .map((a) => a.recognizedWords)
                .where((w) => w.trim().isNotEmpty)
                .toList(),
          );
        }
        onResult(result.recognizedWords, result.finalResult);
      },
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
        listenFor: const Duration(seconds: 20),
        pauseFor: const Duration(seconds: 3),
        contextualPhrases:
            contextualPhrases.isEmpty ? null : contextualPhrases,
      ),
    );
  }

  @override
  Future<void> stopListening() => _speech.stop();

  @override
  Future<void> cancelListening() => _speech.cancel();
}

@immutable
class VoiceSessionState {
  const VoiceSessionState({
    this.isListening = false,
    this.isHoldToTalk = false,
    this.liveTranscript = '',
    this.feedbackMessage,
    this.isError = false,
  });

  final bool isListening;
  final bool isHoldToTalk;
  final String liveTranscript;
  final String? feedbackMessage;
  final bool isError;

  VoiceSessionState copyWith({
    bool? isListening,
    bool? isHoldToTalk,
    String? liveTranscript,
    String? feedbackMessage,
    bool clearFeedback = false,
    bool? isError,
  }) {
    return VoiceSessionState(
      isListening: isListening ?? this.isListening,
      isHoldToTalk: isHoldToTalk ?? this.isHoldToTalk,
      liveTranscript: liveTranscript ?? this.liveTranscript,
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
      isError: isError ?? this.isError,
    );
  }
}

final speechServiceProvider = Provider<SpeechService>((ref) {
  return DeviceSpeechService();
});

final voiceControllerProvider =
    NotifierProvider<VoiceController, VoiceSessionState>(VoiceController.new);

class VoiceController extends Notifier<VoiceSessionState> {
  static const Duration feedbackAutoDismissDuration = Duration(seconds: 3);
  static const Duration partialAutoCommitDelay = Duration(milliseconds: 1600);

  bool _commandExecutedForSession = false;
  bool _isHoldToTalkSession = false;
  String? _lastActiveTokenName;
  List<String> _latestAlternates = const [];
  Timer? _feedbackTimer;
  Timer? _partialCommitTimer;

  @override
  VoiceSessionState build() {
    ref.onDispose(() {
      _feedbackTimer?.cancel();
      _feedbackTimer = null;
      _cancelPartialCommitTimer();
    });
    return const VoiceSessionState();
  }

  void _cancelPartialCommitTimer() {
    _partialCommitTimer?.cancel();
    _partialCommitTimer = null;
  }

  /// Pre-warms platform speech recognition if mic permission is already granted.
  Future<void> warmUp() => ref.read(speechServiceProvider).warmUp();

  /// Dismisses any visible voice feedback banner immediately.
  void clearFeedback() {
    _feedbackTimer?.cancel();
    _feedbackTimer = null;
    _cancelPartialCommitTimer();
    if (state.isListening) return;
    if (state.feedbackMessage != null || state.liveTranscript.isNotEmpty) {
      state = state.copyWith(
        liveTranscript: '',
        clearFeedback: true,
        isError: false,
      );
    }
  }

  void _scheduleFeedbackAutoDismiss({
    Duration duration = feedbackAutoDismissDuration,
  }) {
    _feedbackTimer?.cancel();
    _feedbackTimer = Timer(duration, () {
      _feedbackTimer = null;
      if (!ref.mounted || state.isListening) return;
      state = state.copyWith(
        liveTranscript: '',
        clearFeedback: true,
        isError: false,
      );
    });
  }

  List<String> _buildContextualPhrases() {
    final settings = ref.read(appSettingsProvider);
    final customTargets = settings.customVoiceAliases.values
        .map((v) => v.trim())
        .where((v) => v.isNotEmpty);
    final boardNames = ref
        .read(boardNotifierProvider)
        .tokenGroups
        .map((g) => g.name.trim())
        .where((v) => v.isNotEmpty);
    final deckPresetNames = settings.activeDeckConfig.presets
        .map((p) => p.name.trim())
        .where((v) => v.isNotEmpty);
    return <String>{
      ...kMtgVoiceContextualPhrases,
      ...customTargets,
      ...boardNames,
      ...deckPresetNames,
    }.toList(growable: false);
  }

  String? _effectiveLastTokenName() {
    if (_lastActiveTokenName != null &&
        _lastActiveTokenName!.trim().isNotEmpty) {
      return _lastActiveTokenName;
    }
    final groups = ref.read(boardNotifierProvider).tokenGroups;
    if (groups.isNotEmpty) return groups.last.name;
    return null;
  }

  void _schedulePartialAutoCommit(String transcript) {
    _cancelPartialCommitTimer();
    if (_isHoldToTalkSession ||
        _commandExecutedForSession ||
        transcript.trim().isEmpty) {
      return;
    }
    _partialCommitTimer = Timer(partialAutoCommitDelay, () {
      _partialCommitTimer = null;
      if (!ref.mounted ||
          !state.isListening ||
          _isHoldToTalkSession ||
          _commandExecutedForSession) {
        return;
      }
      final current = state.liveTranscript.trim();
      if (current.isEmpty) return;
      final customAliases = ref.read(appSettingsProvider).customVoiceAliases;
      if (!_isHighConfidenceCommand(
        current,
        alternates: _latestAlternates,
        customAliases: customAliases,
      )) {
        return;
      }
      unawaited(ref.read(speechServiceProvider).stopListening());
      state = state.copyWith(isListening: false, isHoldToTalk: false);
      _executeTranscript(current, alternates: _latestAlternates);
    });
  }

  /// Starts or stops microphone capture and executes the parsed MTG command
  /// once speech completes.
  Future<void> toggleListening() async {
    final speech = ref.read(speechServiceProvider);

    if (state.isListening) {
      _cancelPartialCommitTimer();
      _isHoldToTalkSession = false;
      await speech.stopListening();
      final pending = state.liveTranscript.trim();
      state = state.copyWith(isListening: false, isHoldToTalk: false);
      if (!_commandExecutedForSession && pending.isNotEmpty) {
        _executeTranscript(pending, alternates: _latestAlternates);
      } else if (!_commandExecutedForSession && pending.isEmpty) {
        clearFeedback();
      }
      return;
    }

    await _beginListeningSession(isHoldToTalk: false);
  }

  /// Begins a hold-to-talk capture session that stays open until [finishHoldToTalk].
  Future<void> startHoldToTalk() async {
    if (state.isListening) return;
    await _beginListeningSession(isHoldToTalk: true);
  }

  /// Stops a hold-to-talk capture session and executes any captured transcript immediately.
  Future<void> finishHoldToTalk() async {
    if (!state.isListening || !_isHoldToTalkSession) return;
    _cancelPartialCommitTimer();
    _isHoldToTalkSession = false;
    await ref.read(speechServiceProvider).stopListening();
    final pending = state.liveTranscript.trim();
    state = state.copyWith(isListening: false, isHoldToTalk: false);
    if (!_commandExecutedForSession && pending.isNotEmpty) {
      _executeTranscript(pending, alternates: _latestAlternates);
    } else if (!_commandExecutedForSession && pending.isEmpty) {
      clearFeedback();
    }
  }

  Future<void> _beginListeningSession({required bool isHoldToTalk}) async {
    final speech = ref.read(speechServiceProvider);
    _feedbackTimer?.cancel();
    _feedbackTimer = null;
    _cancelPartialCommitTimer();
    _commandExecutedForSession = false;
    _isHoldToTalkSession = isHoldToTalk;
    _latestAlternates = const [];

    final available = await speech.initialize(
      onStatus: (status) {
        if (status == SpeechToText.doneStatus ||
            status == SpeechToText.notListeningStatus) {
          _cancelPartialCommitTimer();
          _isHoldToTalkSession = false;
          final pending = state.liveTranscript.trim();
          if (state.isListening || state.isHoldToTalk) {
            state = state.copyWith(isListening: false, isHoldToTalk: false);
          }
          if (!_commandExecutedForSession && pending.isNotEmpty) {
            _executeTranscript(pending, alternates: _latestAlternates);
          } else if (!_commandExecutedForSession &&
              pending.isEmpty &&
              state.liveTranscript.isNotEmpty) {
            state = state.copyWith(liveTranscript: '');
          }
        }
      },
      onError: (errorMsg) {
        _cancelPartialCommitTimer();
        _isHoldToTalkSession = false;
        state = state.copyWith(
          isListening: false,
          isHoldToTalk: false,
          feedbackMessage: 'Mic error: $errorMsg',
          isError: true,
        );
        _scheduleFeedbackAutoDismiss();
      },
    );

    if (!available) {
      _isHoldToTalkSession = false;
      state = state.copyWith(
        isListening: false,
        isHoldToTalk: false,
        feedbackMessage:
            'Speech recognition unavailable or microphone permission denied.',
        isError: true,
      );
      _scheduleFeedbackAutoDismiss();
      return;
    }

    state = state.copyWith(
      isListening: true,
      isHoldToTalk: isHoldToTalk,
      liveTranscript: '',
      clearFeedback: true,
      isError: false,
    );

    await speech.startListening(
      contextualPhrases: _buildContextualPhrases(),
      onAlternates: (alts) {
        _latestAlternates = alts;
      },
      onResult: (transcript, isFinal) {
        state = state.copyWith(liveTranscript: transcript);
        if (isFinal &&
            !_commandExecutedForSession &&
            transcript.trim().isNotEmpty) {
          _cancelPartialCommitTimer();
          _isHoldToTalkSession = false;
          state = state.copyWith(isListening: false, isHoldToTalk: false);
          _executeTranscript(transcript, alternates: _latestAlternates);
        } else if (!isFinal &&
            !_isHoldToTalkSession &&
            !_commandExecutedForSession &&
            transcript.trim().isNotEmpty) {
          _schedulePartialAutoCommit(transcript);
        }
      },
    );
  }

  /// Allows submitting a natural-language phrase directly (useful for testing
  /// or quiet tabletop play).
  bool submitPhrase(String phrase, {List<String> alternates = const []}) {
    return _executeTranscript(phrase, alternates: alternates);
  }

  bool _isHighConfidenceCommand(
    String transcript, {
    required List<String> alternates,
    required Map<String, String> customAliases,
  }) {
    final candidates = <String>[
      transcript,
      for (final alt in alternates)
        if (alt.trim() != transcript.trim()) alt,
    ];
    final lastToken = _effectiveLastTokenName();
    for (final candidate in candidates) {
      if (parseVoiceEnhancerToggle(candidate) != null) return true;
      final cmds = parseVoiceCommands(
        candidate,
        customAliases: customAliases,
        lastTokenName: lastToken,
      );
      if (cmds.isEmpty) continue;
      final allHighConfidence = cmds.every((cmd) {
        if (cmd is UntapAllCommand || cmd is ClearBoardCommand) return true;
        if (cmd is CreateTokensCommand &&
            !RegExp(r'\d').hasMatch(cmd.name) &&
            isKnownTokenPresetName(cmd.name)) {
          return true;
        }
        final targetInfo = switch (cmd) {
          ModifyCountersCommand(:final allCreatures, :final tokenName) => (
              allCreatures,
              tokenName
            ),
          SetTappedCommand(:final allCreatures, :final tokenName) => (
              allCreatures,
              tokenName
            ),
          RemoveTokensCommand(:final tokenName) => (false, tokenName),
          UpdateTokenGroupCommand(:final allCreatures, :final tokenName) => (
              allCreatures,
              tokenName
            ),
          _ => (false, null),
        };
        if (targetInfo.$1) return true;
        final name = targetInfo.$2;
        return name != null &&
            !RegExp(r'\d').hasMatch(name) &&
            isKnownTokenPresetName(name);
      });
      if (allHighConfidence) return true;
    }
    return false;
  }

  int _scoreCommand(BoardCommand command, {required int rankIndex}) {
    var score = 100 - (rankIndex * 2);
    switch (command) {
      case CreateTokensCommand(:final name):
        if (isKnownTokenPresetName(name)) score += 40;
        if (RegExp(r'\d').hasMatch(name)) score -= 60;
      case ModifyCountersCommand(:final allCreatures, :final tokenName):
        if (allCreatures ||
            (tokenName != null && isKnownTokenPresetName(tokenName))) {
          score += 35;
        }
        if (tokenName != null && RegExp(r'\d').hasMatch(tokenName)) {
          score -= 50;
        }
      case SetTappedCommand(:final allCreatures, :final tokenName):
        if (allCreatures ||
            (tokenName != null && isKnownTokenPresetName(tokenName))) {
          score += 35;
        }
        if (tokenName != null && RegExp(r'\d').hasMatch(tokenName)) {
          score -= 50;
        }
      case RemoveTokensCommand(:final tokenName):
        if (tokenName != null && isKnownTokenPresetName(tokenName)) {
          score += 35;
        }
        if (tokenName != null && RegExp(r'\d').hasMatch(tokenName)) {
          score -= 50;
        }
      case UpdateTokenGroupCommand(:final allCreatures, :final tokenName):
        if (allCreatures ||
            (tokenName != null && isKnownTokenPresetName(tokenName))) {
          score += 35;
        }
        if (tokenName != null && RegExp(r'\d').hasMatch(tokenName)) {
          score -= 50;
        }
      case UntapAllCommand() || ClearBoardCommand():
        break;
    }
    return score;
  }

  bool _executeTranscript(
    String transcript, {
    List<String> alternates = const [],
  }) {
    _cancelPartialCommitTimer();
    _commandExecutedForSession = true;
    final customAliases = ref.read(appSettingsProvider).customVoiceAliases;

    final candidates = <String>[
      transcript,
      for (final alt in alternates)
        if (alt.trim() != transcript.trim()) alt,
    ];

    for (final candidate in candidates) {
      final enhancerToggle = parseVoiceEnhancerToggle(candidate);
      if (enhancerToggle != null) {
        final enhancersNotifier = ref.read(tokenEnhancersProvider.notifier);
        if (enhancerToggle.resetAll) {
          enhancersNotifier.reset();
          state = state.copyWith(
            feedbackMessage: 'Reset all token & P/T multipliers',
            isError: false,
          );
          _scheduleFeedbackAutoDismiss();
          return true;
        }
        final cardId = enhancerToggle.cardId;
        if (cardId != null) {
          if (enhancerToggle.isPtMultiplier) {
            final currentGroups = ref.read(boardNotifierProvider).tokenGroups;
            enhancersNotifier.setPtCardEnabled(
              cardId,
              enhancerToggle.enable,
              currentGroups: currentGroups,
            );
          } else {
            enhancersNotifier.setCardEnabled(cardId, enhancerToggle.enable);
          }
          state = state.copyWith(
            feedbackMessage:
                '${enhancerToggle.enable ? 'Enabled' : 'Disabled'} ${enhancerToggle.cardName}',
            isError: false,
          );
          _scheduleFeedbackAutoDismiss();
          return true;
        }
      }
    }

    final lastToken = _effectiveLastTokenName();
    List<BoardCommand> commands = const [];
    var bestScore = -999999;
    for (var i = 0; i < candidates.length; i++) {
      final parsedList = parseVoiceCommands(
        candidates[i],
        customAliases: customAliases,
        lastTokenName: lastToken,
      );
      if (parsedList.isEmpty) continue;
      final totalScore = parsedList
          .map((c) => _scoreCommand(c, rankIndex: i))
          .reduce((a, b) => a + b);
      final avgScore = totalScore ~/ parsedList.length +
          (parsedList.length > 1 ? 5 : 0);
      if (commands.isEmpty || avgScore > bestScore) {
        commands = parsedList;
        bestScore = avgScore;
      }
    }

    if (commands.isEmpty) {
      state = state.copyWith(
        liveTranscript: transcript,
        feedbackMessage: 'Could not understand: "$transcript"',
        isError: true,
      );
      _scheduleFeedbackAutoDismiss();
      return false;
    }

    final boardNotifier = ref.read(boardNotifierProvider.notifier);
    final descriptions = <String>[];
    for (final cmd in commands) {
      boardNotifier.dispatch(cmd);
      descriptions.add(_describeCommand(cmd));
      final targetName = switch (cmd) {
        CreateTokensCommand(:final name) => name,
        ModifyCountersCommand(:final tokenName) => tokenName,
        SetTappedCommand(:final tokenName) => tokenName,
        RemoveTokensCommand(:final tokenName) => tokenName,
        UpdateTokenGroupCommand(:final tokenName) => tokenName,
        UntapAllCommand() || ClearBoardCommand() => null,
      };
      if (targetName != null && targetName.trim().isNotEmpty) {
        _lastActiveTokenName = targetName.trim();
      }
    }

    state = state.copyWith(
      liveTranscript: transcript,
      feedbackMessage: descriptions.join(' · '),
      isError: false,
    );
    _scheduleFeedbackAutoDismiss();
    return true;
  }

  String _describeCommand(BoardCommand command) {
    return switch (command) {
      CreateTokensCommand() => () {
          final pt = command.isCreature
              ? '${command.basePower}/${command.baseToughness} '
              : '';
          final kw = command.keywords.isNotEmpty
              ? ' [${command.keywords.join(', ')}]'
              : '';
          final counters = command.plusOneCounters > 0
              ? ' with ${command.plusOneCounters} +1/+1 counter${command.plusOneCounters == 1 ? '' : 's'}'
              : command.plusOneCounters < 0
                  ? ' with ${command.plusOneCounters.abs()} -1/-1 counter${command.plusOneCounters.abs() == 1 ? '' : 's'}'
                  : '';
          final tapped = command.isTapped ? ' (tapped)' : '';
          return 'Created ${command.count}x $pt${command.name}$kw$counters$tapped';
        }(),
      RemoveTokensCommand() => command.count == null
          ? 'Removed all ${command.tokenName ?? 'selected'} tokens'
          : 'Removed ${command.count}x ${command.tokenName ?? 'selected'}',
      UntapAllCommand() => 'Untapped all tokens',
      ClearBoardCommand() => 'Cleared the battlefield',
      SetTappedCommand() => () {
          final verb = command.isTapped ? 'Tapped' : 'Untapped';
          if (command.allCreatures) return '$verb all creatures';
          if (command.tokenName != null) {
            final qty = command.count != null ? '${command.count}x ' : 'all ';
            return '$verb $qty${command.tokenName}';
          }
          return '$verb tokens';
        }(),
      ModifyCountersCommand() => () {
          final abs = command.delta.abs();
          final kind = command.delta >= 0 ? '+1/+1' : '-1/-1';
          final target = command.allCreatures
              ? 'all creatures'
              : (command.tokenName ?? 'selected stack');
          return 'Added $abs $kind counter${abs == 1 ? '' : 's'} on $target';
        }(),
      UpdateTokenGroupCommand() => 'Updated tokens',
    };
  }
}
