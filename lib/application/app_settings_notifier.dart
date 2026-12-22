import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/theme/app_theme.dart';
import '../domain/commands/board_command.dart';
import '../domain/models/card_finish.dart';
import '../domain/models/player_counter_type.dart';
import '../domain/models/token_group.dart';
import '../services/device/screen_wakelock_service.dart';

const String _kAppSettingsPrefsKey = 'board_state_companion.settings.v1';

/// Maximum stored deck presets allowed on the Free tier before requiring Supporter Pass.
const int kMaxFreeDeckConfigs = 3;

/// Controls whether [AppSettingsNotifier] reads/writes `SharedPreferences`.
/// Enabled in production; can be overridden to `false` in isolated tests.
final appSettingsPersistenceEnabledProvider = Provider<bool>((ref) => true);

/// A preloaded token template shown as a quick-select button in `+ Token`.
@immutable
class TokenPresetItem {
  const TokenPresetItem({
    required this.name,
    this.isCreature = true,
    this.power = 1,
    this.toughness = 1,
    this.colors = const [MtgColor.colorless],
    this.keywords = const [],
    this.plusOneCounters = 0,
  });

  factory TokenPresetItem.fromJson(Map<String, dynamic> json) {
    final rawColors = (json['colors'] as List<dynamic>? ?? const ['C'])
        .map((c) => MtgColor.fromCode(c as String))
        .toList();
    final rawKeywords = (json['keywords'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList();
    return TokenPresetItem(
      name: (json['name'] as String? ?? 'Token').trim(),
      isCreature: json['isCreature'] as bool? ?? true,
      power: json['power'] as int? ?? 1,
      toughness: json['toughness'] as int? ?? 1,
      colors: rawColors.isEmpty ? const [MtgColor.colorless] : rawColors,
      keywords: rawKeywords,
      plusOneCounters: json['plusOneCounters'] as int? ?? 0,
    );
  }

  final String name;
  final bool isCreature;
  final int power;
  final int toughness;
  final List<MtgColor> colors;
  final List<String> keywords;
  final int plusOneCounters;

  String get chipLabel => isCreature ? '$power/$toughness $name' : name;

  CreateTokensCommand toCreateCommand({
    int count = 1,
    bool isTapped = false,
    bool? hasSummoningSickness,
  }) {
    return CreateTokensCommand(
      name: name,
      count: count,
      isCreature: isCreature,
      basePower: power,
      baseToughness: toughness,
      colors: colors,
      keywords: keywords,
      plusOneCounters: plusOneCounters,
      isTapped: isTapped,
      hasSummoningSickness: hasSummoningSickness,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'isCreature': isCreature,
      'power': power,
      'toughness': toughness,
      'colors': colors.map((c) => c.code).toList(),
      'keywords': keywords,
      'plusOneCounters': plusOneCounters,
    };
  }
}

/// Named collection of preloaded token buttons tailored to a specific deck.
@immutable
class DeckPresetConfig {
  const DeckPresetConfig({
    required this.id,
    required this.name,
    required this.presets,
    this.isBuiltIn = false,
  });

  factory DeckPresetConfig.fromJson(Map<String, dynamic> json) {
    final rawPresets = (json['presets'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(TokenPresetItem.fromJson)
        .toList();
    return DeckPresetConfig(
      id: json['id'] as String,
      name: json['name'] as String,
      presets: rawPresets,
      isBuiltIn: json['isBuiltIn'] as bool? ?? false,
    );
  }

  final String id;
  final String name;
  final List<TokenPresetItem> presets;
  final bool isBuiltIn;

  DeckPresetConfig copyWith({
    String? name,
    List<TokenPresetItem>? presets,
  }) {
    return DeckPresetConfig(
      id: id,
      name: name ?? this.name,
      presets: presets ?? this.presets,
      isBuiltIn: isBuiltIn,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'presets': presets.map((p) => p.toJson()).toList(),
      'isBuiltIn': isBuiltIn,
    };
  }
}

const List<TokenPresetItem> kDefaultStarterPresets = [
  TokenPresetItem(name: 'Treasure', isCreature: false),
  TokenPresetItem(name: 'Soldier', colors: [MtgColor.white]),
  TokenPresetItem(name: 'Goblin', colors: [MtgColor.red]),
  TokenPresetItem(
    name: 'Zombie',
    power: 2,
    toughness: 2,
    colors: [MtgColor.black],
  ),
  TokenPresetItem(
    name: 'Angel',
    power: 4,
    toughness: 4,
    colors: [MtgColor.white],
    keywords: ['Flying'],
  ),
  TokenPresetItem(
    name: 'Spirit',
    colors: [MtgColor.white],
    keywords: ['Flying'],
  ),
  TokenPresetItem(name: 'Saproling', colors: [MtgColor.green]),
  TokenPresetItem(
    name: 'Beast',
    power: 3,
    toughness: 3,
    colors: [MtgColor.green],
  ),
];

const List<DeckPresetConfig> kInitialDeckConfigs = [
  DeckPresetConfig(
    id: 'default',
    name: 'Default',
    isBuiltIn: true,
    presets: kDefaultStarterPresets,
  ),
  DeckPresetConfig(
    id: 'artifacts-utility',
    name: 'Artifacts & Clues',
    presets: [
      TokenPresetItem(name: 'Treasure', isCreature: false),
      TokenPresetItem(name: 'Clue', isCreature: false),
      TokenPresetItem(name: 'Food', isCreature: false),
      TokenPresetItem(name: 'Blood', isCreature: false),
      TokenPresetItem(name: 'Map', isCreature: false),
      TokenPresetItem(
        name: 'Thopter',
        colors: [MtgColor.colorless],
        keywords: ['Flying'],
      ),
      TokenPresetItem(name: 'Construct', colors: [MtgColor.colorless]),
      TokenPresetItem(name: 'Powerstone', isCreature: false),
    ],
  ),
  DeckPresetConfig(
    id: 'nature-swarm',
    name: 'Green Swarm',
    presets: [
      TokenPresetItem(name: 'Saproling', colors: [MtgColor.green]),
      TokenPresetItem(name: 'Squirrel', colors: [MtgColor.green]),
      TokenPresetItem(name: 'Scute Swarm', colors: [MtgColor.green]),
      TokenPresetItem(name: 'Elf Warrior', colors: [MtgColor.green]),
      TokenPresetItem(
        name: 'Wolf',
        power: 2,
        toughness: 2,
        colors: [MtgColor.green],
      ),
      TokenPresetItem(
        name: 'Pest',
        colors: [MtgColor.black, MtgColor.green],
      ),
      TokenPresetItem(name: 'Treasure', isCreature: false),
    ],
  ),
];

@immutable
class AppSettingsState {
  const AppSettingsState({
    this.themeMode = ThemeMode.dark,
    this.themePalette = AppThemePalette.gildedObsidian,
    this.soundEffectsEnabled = true,
    this.hapticFeedbackEnabled = true,
    this.keepScreenAwake = true,
    this.defaultStartingLife = 40,
    this.deckConfigs = kInitialDeckConfigs,
    this.activeDeckConfigId = 'default',
    this.cardFinish = CardFinish.matte,
    this.isSupporter = false,
    this.enabledPlayerCounters = const {
      PlayerCounterType.poison,
      PlayerCounterType.commanderTax,
      PlayerCounterType.energy,
      PlayerCounterType.rad,
    },
    this.showShieldCounterShortcut = false,
    this.animatedTokenArt = true,
    this.trackSummoningSickness = true,
    this.customVoiceAliases = const {},
  });

  factory AppSettingsState.fromJson(Map<String, dynamic> json) {
    final themeStr = json['themeMode'] as String? ?? 'dark';
    final mode = themeStr == 'light' ? ThemeMode.light : ThemeMode.dark;
    final palette = AppThemePalette.fromId(
      json['themePalette'] as String?,
      fallbackMode: mode,
    );
    final sound = json['soundEffectsEnabled'] as bool? ?? true;
    final haptics = json['hapticFeedbackEnabled'] as bool? ?? true;
    final keepAwake = json['keepScreenAwake'] as bool? ?? true;
    final rawStartingLife = json['defaultStartingLife'] as int? ?? 40;
    final startingLife = const {20, 30, 40}.contains(rawStartingLife)
        ? rawStartingLife
        : 40;
    final finish = CardFinish.fromName(json['cardFinish'] as String?);
    final supporter = json['isSupporter'] as bool? ?? false;
    final showShield = json['showShieldCounterShortcut'] as bool? ?? false;
    final animatedArt = json['animatedTokenArt'] as bool? ?? true;
    final trackSick = json['trackSummoningSickness'] as bool? ?? true;

    final rawCounters = json['enabledPlayerCounters'] as List<dynamic>?;
    final Set<PlayerCounterType> parsedCounters;
    if (rawCounters == null) {
      parsedCounters = PlayerCounterType.defaultEnabledSet;
    } else {
      parsedCounters = rawCounters
          .whereType<String>()
          .map(PlayerCounterType.fromId)
          .whereType<PlayerCounterType>()
          .toSet();
    }

    final savedDecks = (json['deckConfigs'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(DeckPresetConfig.fromJson)
        .where((d) => d.id != 'default')
        .toList();

    final mergedDecks = <DeckPresetConfig>[
      kInitialDeckConfigs.first, // Always keep 'Default' intact at index 0
      ...savedDecks,
    ];
    // If no non-default decks were persisted yet, include the starter examples:
    final effectiveDecks =
        savedDecks.isEmpty ? kInitialDeckConfigs : mergedDecks;

    final requestedActive = json['activeDeckConfigId'] as String? ?? 'default';
    final validActive = effectiveDecks.any((d) => d.id == requestedActive)
        ? requestedActive
        : 'default';

    final rawAliases = json['customVoiceAliases'] as Map<String, dynamic>?;
    final parsedAliases = <String, String>{};
    if (rawAliases != null) {
      for (final entry in rawAliases.entries) {
        if (entry.value is String &&
            entry.key.trim().isNotEmpty &&
            (entry.value as String).trim().isNotEmpty) {
          parsedAliases[entry.key.trim().toLowerCase()] =
              (entry.value as String).trim();
        }
      }
    }

    return AppSettingsState(
      themeMode: mode,
      themePalette: palette,
      soundEffectsEnabled: sound,
      hapticFeedbackEnabled: haptics,
      keepScreenAwake: keepAwake,
      defaultStartingLife: startingLife,
      deckConfigs: effectiveDecks,
      activeDeckConfigId: validActive,
      cardFinish: finish,
      isSupporter: supporter,
      enabledPlayerCounters: parsedCounters,
      showShieldCounterShortcut: showShield,
      animatedTokenArt: animatedArt,
      trackSummoningSickness: trackSick,
      customVoiceAliases: Map.unmodifiable(parsedAliases),
    );
  }

  final ThemeMode themeMode;
  final AppThemePalette themePalette;
  final bool soundEffectsEnabled;
  final bool hapticFeedbackEnabled;
  final bool keepScreenAwake;
  final int defaultStartingLife;
  final List<DeckPresetConfig> deckConfigs;
  final String activeDeckConfigId;
  final CardFinish cardFinish;
  final bool isSupporter;
  final Set<PlayerCounterType> enabledPlayerCounters;
  final bool showShieldCounterShortcut;
  final bool animatedTokenArt;
  final bool trackSummoningSickness;
  final Map<String, String> customVoiceAliases;

  /// All features — including unlimited Deck Token Configs — are 100% free with zero paywalls.
  bool get canCreateMoreDecks => true;

  /// Unlimited deck config slots for all users.
  int get remainingFreeDeckSlots => 999;

  DeckPresetConfig get activeDeckConfig {
    return deckConfigs.firstWhere(
      (c) => c.id == activeDeckConfigId,
      orElse: () => deckConfigs.first,
    );
  }

  AppSettingsState copyWith({
    ThemeMode? themeMode,
    AppThemePalette? themePalette,
    bool? soundEffectsEnabled,
    bool? hapticFeedbackEnabled,
    bool? keepScreenAwake,
    int? defaultStartingLife,
    List<DeckPresetConfig>? deckConfigs,
    String? activeDeckConfigId,
    CardFinish? cardFinish,
    bool? isSupporter,
    Set<PlayerCounterType>? enabledPlayerCounters,
    bool? showShieldCounterShortcut,
    bool? animatedTokenArt,
    bool? trackSummoningSickness,
    Map<String, String>? customVoiceAliases,
  }) {
    return AppSettingsState(
      themeMode: themeMode ?? this.themeMode,
      themePalette: themePalette ?? this.themePalette,
      soundEffectsEnabled: soundEffectsEnabled ?? this.soundEffectsEnabled,
      hapticFeedbackEnabled:
          hapticFeedbackEnabled ?? this.hapticFeedbackEnabled,
      keepScreenAwake: keepScreenAwake ?? this.keepScreenAwake,
      defaultStartingLife: defaultStartingLife ?? this.defaultStartingLife,
      deckConfigs: deckConfigs ?? this.deckConfigs,
      activeDeckConfigId: activeDeckConfigId ?? this.activeDeckConfigId,
      cardFinish: cardFinish ?? this.cardFinish,
      isSupporter: isSupporter ?? this.isSupporter,
      enabledPlayerCounters: enabledPlayerCounters ??
          Set<PlayerCounterType>.unmodifiable(this.enabledPlayerCounters),
      showShieldCounterShortcut:
          showShieldCounterShortcut ?? this.showShieldCounterShortcut,
      animatedTokenArt: animatedTokenArt ?? this.animatedTokenArt,
      trackSummoningSickness:
          trackSummoningSickness ?? this.trackSummoningSickness,
      customVoiceAliases: customVoiceAliases ??
          Map<String, String>.unmodifiable(this.customVoiceAliases),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'themeMode': themeMode == ThemeMode.light ? 'light' : 'dark',
      'themePalette': themePalette.id,
      'soundEffectsEnabled': soundEffectsEnabled,
      'hapticFeedbackEnabled': hapticFeedbackEnabled,
      'keepScreenAwake': keepScreenAwake,
      'defaultStartingLife': defaultStartingLife,
      'deckConfigs': deckConfigs.map((d) => d.toJson()).toList(),
      'activeDeckConfigId': activeDeckConfigId,
      'cardFinish': cardFinish.name,
      'isSupporter': isSupporter,
      'enabledPlayerCounters':
          enabledPlayerCounters.map((c) => c.id).toList(),
      'showShieldCounterShortcut': showShieldCounterShortcut,
      'animatedTokenArt': animatedTokenArt,
      'trackSummoningSickness': trackSummoningSickness,
      if (customVoiceAliases.isNotEmpty)
        'customVoiceAliases': customVoiceAliases,
    };
  }
}

final appSettingsProvider =
    NotifierProvider<AppSettingsNotifier, AppSettingsState>(
      AppSettingsNotifier.new,
    );

class AppSettingsNotifier extends Notifier<AppSettingsState> {
  static const _uuid = Uuid();
  bool _userModifiedBeforeHydrate = false;

  @override
  AppSettingsState build() {
    _userModifiedBeforeHydrate = false;
    const initial = AppSettingsState();
    unawaited(
      ref
          .read(screenWakelockServiceProvider)
          .setKeepScreenOn(initial.keepScreenAwake),
    );
    if (ref.watch(appSettingsPersistenceEnabledProvider)) {
      unawaited(_hydrateFromStorage());
    }
    return initial;
  }

  Future<void> _hydrateFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kAppSettingsPrefsKey);
      if (raw == null || raw.isEmpty) return;
      if (!ref.mounted || _userModifiedBeforeHydrate) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final hydrated = AppSettingsState.fromJson(decoded);
        state = hydrated;
        unawaited(
          ref
              .read(screenWakelockServiceProvider)
              .setKeepScreenOn(hydrated.keepScreenAwake),
        );
      }
    } catch (_) {
      // Ignore storage errors in headless tests or restricted environments.
    }
  }

  Future<void> _persistState(AppSettingsState snapshot) async {
    if (!ref.read(appSettingsPersistenceEnabledProvider)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kAppSettingsPrefsKey, jsonEncode(snapshot.toJson()));
    } catch (_) {
      // Ignore storage errors in headless environments.
    }
  }

  void _updateAndPersist(AppSettingsState nextState) {
    _userModifiedBeforeHydrate = true;
    state = nextState;
    unawaited(_persistState(nextState));
  }

  void setThemeMode(ThemeMode mode) {
    final nextPalette = mode == ThemeMode.light
        ? (!state.themePalette.isDark
            ? state.themePalette
            : AppThemePalette.planarDaylight)
        : (state.themePalette.isDark
            ? state.themePalette
            : AppThemePalette.gildedObsidian);
    _updateAndPersist(
      state.copyWith(themeMode: mode, themePalette: nextPalette),
    );
  }

  void setThemePalette(AppThemePalette palette) {
    final nextMode = palette.isDark ? ThemeMode.dark : ThemeMode.light;
    _updateAndPersist(
      state.copyWith(themePalette: palette, themeMode: nextMode),
    );
  }

  void setSoundEffectsEnabled(bool enabled) {
    _updateAndPersist(state.copyWith(soundEffectsEnabled: enabled));
  }

  void setHapticFeedbackEnabled(bool enabled) {
    _updateAndPersist(state.copyWith(hapticFeedbackEnabled: enabled));
  }

  void setKeepScreenAwake(bool enabled) {
    _updateAndPersist(state.copyWith(keepScreenAwake: enabled));
    unawaited(
      ref.read(screenWakelockServiceProvider).setKeepScreenOn(enabled),
    );
  }

  void setDefaultStartingLife(int startingLife) {
    if (!const {20, 30, 40}.contains(startingLife)) return;
    _updateAndPersist(state.copyWith(defaultStartingLife: startingLife));
  }

  void resetToDefaults() {
    const defaults = AppSettingsState();
    _updateAndPersist(defaults);
    unawaited(
      ref
          .read(screenWakelockServiceProvider)
          .setKeepScreenOn(defaults.keepScreenAwake),
    );
  }

  void togglePlayerCounter(PlayerCounterType type, bool enabled) {
    final next = Set<PlayerCounterType>.from(state.enabledPlayerCounters);
    if (enabled) {
      next.add(type);
    } else {
      next.remove(type);
    }
    _updateAndPersist(state.copyWith(enabledPlayerCounters: next));
  }

  void setShowShieldCounterShortcut(bool enabled) {
    _updateAndPersist(state.copyWith(showShieldCounterShortcut: enabled));
  }

  void setAnimatedTokenArt(bool enabled) {
    _updateAndPersist(state.copyWith(animatedTokenArt: enabled));
  }

  void setTrackSummoningSickness(bool enabled) {
    _updateAndPersist(state.copyWith(trackSummoningSickness: enabled));
  }

  void setCustomVoiceAlias(String misheard, String targetToken) {
    final key = misheard.trim().toLowerCase();
    final value = targetToken.trim();
    if (key.isEmpty || value.isEmpty) return;
    final next = Map<String, String>.from(state.customVoiceAliases);
    next[key] = value;
    _updateAndPersist(
      state.copyWith(customVoiceAliases: Map.unmodifiable(next)),
    );
  }

  void removeCustomVoiceAlias(String misheard) {
    final key = misheard.trim().toLowerCase();
    if (!state.customVoiceAliases.containsKey(key)) return;
    final next = Map<String, String>.from(state.customVoiceAliases)..remove(key);
    _updateAndPersist(
      state.copyWith(customVoiceAliases: Map.unmodifiable(next)),
    );
  }

  void setCardFinish(CardFinish finish) {
    _updateAndPersist(state.copyWith(cardFinish: finish));
  }

  void setSupporterStatus(bool isSupporter) {
    _updateAndPersist(state.copyWith(isSupporter: isSupporter));
  }

  void toggleSupporterPass() {
    setSupporterStatus(!state.isSupporter);
  }

  void selectDeckConfig(String configId) {
    if (state.deckConfigs.any((c) => c.id == configId)) {
      _updateAndPersist(state.copyWith(activeDeckConfigId: configId));
    }
  }

  /// Creates a new custom deck configuration and makes it active.
  ///
  /// Returns `null` if the user is on the Free tier and has already reached
  /// the [kMaxFreeDeckConfigs] limit (3 decks).
  String? createDeckConfig(
    String rawName, {
    List<TokenPresetItem>? initialPresets,
  }) {
    if (!state.canCreateMoreDecks) {
      return null;
    }

    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return state.activeDeckConfigId;
    final id = 'deck-${_uuid.v4()}';
    final created = DeckPresetConfig(
      id: id,
      name: trimmed,
      presets: initialPresets ??
          const [TokenPresetItem(name: 'Treasure', isCreature: false)],
    );
    _updateAndPersist(
      state.copyWith(
        deckConfigs: [...state.deckConfigs, created],
        activeDeckConfigId: id,
      ),
    );
    return id;
  }

  /// Deletes a non-built-in deck configuration.
  void deleteDeckConfig(String configId) {
    final target = state.deckConfigs.where((c) => c.id == configId).firstOrNull;
    if (target == null || target.isBuiltIn) return;

    final remaining = state.deckConfigs.where((c) => c.id != configId).toList();
    final nextActive = state.activeDeckConfigId == configId
        ? 'default'
        : state.activeDeckConfigId;
    _updateAndPersist(
      state.copyWith(
        deckConfigs: remaining,
        activeDeckConfigId: nextActive,
      ),
    );
  }

  /// Adds a [TokenPresetItem] to [configId] (if [configId] is `'default'`,
  /// automatically clones into a new `"My Deck"` config so `'Default'`
  /// stays pristine!).
  void addPresetToConfig(String configId, TokenPresetItem preset) {
    final idx = state.deckConfigs.indexWhere((c) => c.id == configId);
    if (idx == -1) return;

    final target = state.deckConfigs[idx];
    if (target.isBuiltIn) {
      createDeckConfig(
        'My Deck',
        initialPresets: [...target.presets, preset],
      );
      return;
    }

    final updated = target.copyWith(presets: [...target.presets, preset]);
    final nextList = List<DeckPresetConfig>.of(state.deckConfigs)
      ..[idx] = updated;
    _updateAndPersist(state.copyWith(deckConfigs: nextList));
  }

  void removePresetAt(String configId, int presetIndex) {
    final idx = state.deckConfigs.indexWhere((c) => c.id == configId);
    if (idx == -1) return;
    final target = state.deckConfigs[idx];
    if (target.isBuiltIn ||
        presetIndex < 0 ||
        presetIndex >= target.presets.length) {
      return;
    }

    final nextPresets = List<TokenPresetItem>.of(target.presets)
      ..removeAt(presetIndex);
    final nextList = List<DeckPresetConfig>.of(state.deckConfigs)
      ..[idx] = target.copyWith(presets: nextPresets);
    _updateAndPersist(state.copyWith(deckConfigs: nextList));
  }
}
