import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../application/board_reducer.dart' show canonicalizeTokenNoun;
import '../../domain/models/token_group.dart';

const String _kArtPrefsKey = 'board_state_companion.art_prefs.v1';
const String _kArtBytesKey = 'board_state_companion.art_bytes.v1';
const int _kMaxCachedArtImages = 25;

/// A single Scryfall printing / art variant for a token.
@immutable
class ScryfallArtVariant {
  const ScryfallArtVariant({
    required this.id,
    required this.setCode,
    required this.setName,
    required this.collectorNumber,
    required this.artist,
    required this.imageUrl,
  });

  final String id;
  final String setCode;
  final String setName;
  final String collectorNumber;
  final String artist;
  final String imageUrl;
}

/// Provider for [ScryfallArtService].
///
/// Can be overridden in tests to avoid live network calls or inject deterministic
/// mock responses.
final scryfallArtServiceProvider = Provider<ScryfallArtService>((ref) {
  final service = ScryfallArtService();
  ref.onDispose(service.dispose);
  return service;
});

/// Known MTG keyword abilities mapped to safe Scryfall Oracle (`o:...`) filters.
const Map<String, String> _kScryfallKeywordClauses = {
  'flying': 'o:flying',
  'hexproof': 'o:hexproof',
  'vigilance': 'o:vigilance',
  'haste': 'o:haste',
  'trample': 'o:trample',
  'lifelink': 'o:lifelink',
  'deathtouch': 'o:deathtouch',
  'first strike': 'o:"first strike"',
  'double strike': 'o:"double strike"',
  'menace': 'o:menace',
  'reach': 'o:reach',
  'indestructible': 'o:indestructible',
  'defender': 'o:defender',
  'prowess': 'o:prowess',
  'ward': 'o:ward',
  'shroud': 'o:shroud',
  'infect': 'o:infect',
  'toxic': 'o:toxic',
  'wither': 'o:wither',
  'undying': 'o:undying',
  'persist': 'o:persist',
  'decayed': 'o:decayed',
  'shadow': 'o:shadow',
  'skulk': 'o:skulk',
  'fear': 'o:fear',
  'intimidate': 'o:intimidate',
  'flanking': 'o:flanking',
  'exalted': 'o:exalted',
  'changeling': 'o:changeling',
};

/// Creature types that naturally fly or hover in MTG art (so we do NOT append
/// `-o:flying` when the user omits explicit keywords).
const Set<String> _kNaturallyAirborneTypes = {
  'angel',
  'archon',
  'bat',
  'bird',
  'demon',
  'djinn',
  'dragon',
  'drake',
  'eye',
  'faerie',
  'gargoyle',
  'griffin',
  'harpy',
  'hippogriff',
  'illusion',
  'imp',
  'inkling',
  'insect',
  'jellyfish',
  'kirin',
  'marit lage',
  'nightmare',
  'owl',
  'pegasus',
  'pest',
  'phoenix',
  'pterosaur',
  'roc',
  'seraph',
  'shade',
  'specter',
  'sphinx',
  'spirit',
  'thopter',
  'vampire',
  'weird',
  'wraith',
  'wyvern',
};

/// Fetches and caches high-resolution `art_crop` background URLs for MTG tokens
/// from the public Scryfall REST API (`https://api.scryfall.com`).
class ScryfallArtService {
  ScryfallArtService({
    http.Client? client,
    this.enabled = true,
    this.minRequestSpacing = const Duration(milliseconds: 90),
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;

  /// Allows disabling live HTTP fetches in unit/widget tests when desired.
  final bool enabled;

  /// Polite spacing between Scryfall API calls (~10 req/s guideline).
  final Duration minRequestSpacing;

  final Map<String, String?> _cache = {};
  final Map<String, Future<String?>> _inFlight = {};
  final Map<String, String> _preferredUrls = {};
  final Map<String, Uint8List> _cachedBytes = {};
  Future<void>? _hydrateFuture;
  Future<void> _rateLimitQueue = Future<void>.value();
  DateTime _lastRequestTime = DateTime.fromMillisecondsSinceEpoch(0);

  /// Stable signature for art caching based on name, P/T, color identity & keywords.
  String artSignature(TokenGroup group) => _cacheKey(group);

  /// Current preferred variant URLs keyed by canonical token noun.
  Map<String, String> get preferredArtUrls => Map.unmodifiable(_preferredUrls);

  /// Number of artwork images currently cached offline on device.
  int get cachedImageCount => _cachedBytes.length;

  /// Total bytes of cached offline artwork images.
  int get cachedTotalBytes =>
      _cachedBytes.values.fold<int>(0, (sum, bytes) => sum + bytes.length);

  /// Hydrates saved variant preferences and cached image bytes from local storage.
  Future<void> ensureCacheLoaded() {
    if (!enabled) return Future<void>.value();
    return _hydrateFuture ??= _hydrateFromPrefs();
  }

  Future<void> _hydrateFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawPrefs = prefs.getString(_kArtPrefsKey);
      if (rawPrefs != null && rawPrefs.isNotEmpty) {
        final decoded = jsonDecode(rawPrefs);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            if (entry.value is String && (entry.value as String).isNotEmpty) {
              _preferredUrls[entry.key] = entry.value as String;
            }
          }
        }
      }
      final rawBytes = prefs.getString(_kArtBytesKey);
      if (rawBytes != null && rawBytes.isNotEmpty) {
        final decoded = jsonDecode(rawBytes);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            if (entry.value is String && (entry.value as String).isNotEmpty) {
              try {
                _cachedBytes[entry.key] = base64Decode(entry.value as String);
              } catch (_) {}
            }
          }
        }
      }
    } catch (_) {
      // Ignore storage failures in headless tests.
    }
  }

  Future<void> _persistCache() async {
    if (!enabled) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kArtPrefsKey, jsonEncode(_preferredUrls));
      final encodedBytes = <String, String>{
        for (final entry in _cachedBytes.entries)
          entry.key: base64Encode(entry.value),
      };
      await prefs.setString(_kArtBytesKey, jsonEncode(encodedBytes));
    } catch (_) {
      // Ignore storage failures in headless tests.
    }
  }

  /// Returns cached image bytes synchronously for instant offline rendering.
  Uint8List? peekCachedBytes(String? url) {
    if (url == null || url.isEmpty) return null;
    return _cachedBytes[url];
  }

  /// Returns a cached art URL immediately if this token signature or preferred
  /// variant was already resolved.
  String? peekCached(TokenGroup group) {
    final canonical = canonicalizeTokenNoun(group.name.trim()).toLowerCase();
    final preferred = _preferredUrls[canonical];
    if (preferred != null && preferred.isNotEmpty) return preferred;
    return _cache[_cacheKey(group)];
  }

  /// Resolves a Scryfall `art_crop` image URL for [group], prioritizing:
  /// 1. Single-faced official tokens (`layout:token`) matching exact name, P/T,
  ///    exact color identity (`c=...`), and Oracle keywords (`o:...`)
  /// 2. Subtype tokens & real MTG creature cards matching the token's exact
  ///    color identity + keywords (avoiding double-faced token front-face mixups
  ///    like Goblin // Soldier, Bird // Soldier, or Dinosaur // Treasure)
  /// 3. Exact card/face fallbacks when needed.
  Future<String?> resolveArtUrl(TokenGroup group) async {
    if (!enabled) return null;
    await ensureCacheLoaded();

    final canonical = canonicalizeTokenNoun(group.name.trim()).toLowerCase();
    final preferred = _preferredUrls[canonical];
    if (preferred != null && preferred.isNotEmpty) {
      return preferred;
    }

    final key = _cacheKey(group);
    final cached = _cache[key];
    if (cached != null) {
      return cached;
    }
    if (_cache.containsKey(key) && cached == null) {
      return null;
    }

    final existingFlight = _inFlight[key];
    if (existingFlight != null) {
      return existingFlight;
    }

    final future = _lookupWithFallbacks(group).then((result) {
      // Only cache permanent misses (all 404s) or resolved URLs; never cache
      // transient network/rate-limit errors so subsequent dispatches can retry.
      if (result.url != null || !result.hadTransientError) {
        _cache[key] = result.url;
      }
      _inFlight.remove(key);
      return result.url;
    }).catchError((Object _) {
      _inFlight.remove(key);
      return null;
    });

    _inFlight[key] = future;
    return future;
  }

  /// Fetches available Scryfall set printings / art variants for [tokenName].
  Future<List<ScryfallArtVariant>> fetchArtVariants(String tokenName) async {
    if (!enabled) return const [];
    final rawClean = tokenName.replaceAll('"', '').trim();
    if (rawClean.isEmpty) return const [];
    final canonical = canonicalizeTokenNoun(rawClean);
    final cleanName = _toTitleWords(canonical.isEmpty ? rawClean : canonical);

    final candidateQueries = [
      'layout:token !"$cleanName"',
      'is:token "$cleanName"',
      '"$cleanName" -layout:art_series',
    ];

    final headers = kIsWeb
        ? const {'Accept': 'application/json'}
        : const {
            'Accept': 'application/json',
            'User-Agent': 'BoardStateCompanion/1.0 (JSBoardStateBuilders)',
          };

    final variants = <ScryfallArtVariant>[];
    final seenUrls = <String>{};

    for (final q in candidateQueries) {
      final uri = Uri.https('api.scryfall.com', '/cards/search', {
        'q': q,
        'include_extras': 'true',
        'unique': 'art',
      });

      http.Response response;
      try {
        await _acquireRateLimitSlot();
        response = await _client
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 8));
      } catch (_) {
        continue;
      }

      if (response.statusCode != 200) continue;

      final Object? decoded;
      try {
        decoded = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        continue;
      }
      if (decoded is! Map<String, dynamic>) continue;
      final data = decoded['data'];
      if (data is! List) continue;

      for (final rawCard in data) {
        if (rawCard is! Map<String, dynamic>) continue;
        final status = rawCard['image_status'] as String?;
        if (status == 'placeholder' || status == 'missing') continue;
        final url = _extractArtFromCard(
          rawCard,
          targetName: cleanName,
          allowFirstFaceFallback: q.contains('-layout:art_series'),
        );
        if (url == null || !seenUrls.add(url)) continue;
        variants.add(
          ScryfallArtVariant(
            id: (rawCard['id'] as String?) ?? url,
            setCode: ((rawCard['set'] as String?) ?? 'UNK').toUpperCase(),
            setName: (rawCard['set_name'] as String?) ?? 'Unknown Set',
            collectorNumber: (rawCard['collector_number'] as String?) ?? '',
            artist: (rawCard['artist'] as String?) ?? 'Unknown Artist',
            imageUrl: url,
          ),
        );
      }

      if (variants.isNotEmpty) break;
    }

    return variants;
  }

  /// Downloads [imageUrl], caches its bytes offline, and sets it as the
  /// preferred variant for [tokenName].
  Future<bool> downloadAndCacheVariant({
    required String tokenName,
    required String imageUrl,
  }) async {
    await ensureCacheLoaded();
    final canonical = canonicalizeTokenNoun(tokenName.trim()).toLowerCase();
    if (canonical.isEmpty || imageUrl.isEmpty) return false;

    if (_cachedBytes.containsKey(imageUrl)) {
      _preferredUrls[canonical] = imageUrl;
      await _persistCache();
      return true;
    }

    if (!enabled) {
      _preferredUrls[canonical] = imageUrl;
      return true;
    }

    try {
      final response = await _client
          .get(Uri.parse(imageUrl))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        return false;
      }
      if (_cachedBytes.length >= _kMaxCachedArtImages) {
        _cachedBytes.remove(_cachedBytes.keys.first);
      }
      _cachedBytes[imageUrl] = response.bodyBytes;
      _preferredUrls[canonical] = imageUrl;
      await _persistCache();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Clears all cached offline artwork bytes and preferred set variants.
  Future<void> clearArtCache() async {
    _cachedBytes.clear();
    _preferredUrls.clear();
    _cache.clear();
    if (!enabled) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kArtPrefsKey);
      await prefs.remove(_kArtBytesKey);
    } catch (_) {}
  }

  Future<_LookupOutcome> _lookupWithFallbacks(TokenGroup group) async {
    final rawClean = group.name.replaceAll('"', '').trim();
    if (rawClean.isEmpty) {
      return const _LookupOutcome(url: null, hadTransientError: false);
    }

    // Canonicalize simple plural token names ("Treasures" -> "Treasure",
    // "Soldiers" -> "Soldier") so manual plural entries still find official art.
    final canonical = canonicalizeTokenNoun(rawClean);
    final cleanName = _toTitleWords(canonical.isEmpty ? rawClean : canonical);

    final queries = _buildCandidateQueries(group, cleanName);
    var sawTransientFailure = false;

    final seenQueries = <String>{};
    for (final spec in queries) {
      if (!seenQueries.add('${spec.query}|${spec.order ?? ''}')) continue;
      final res = await _searchFirstArtCrop(
        spec.query,
        targetName: cleanName,
        requiredColors: spec.enforceFaceColors ? group.colors : null,
        allowFirstFaceFallback: spec.allowFirstFaceFallback,
        order: spec.order,
      );
      if (res.url != null) {
        return _LookupOutcome(url: res.url, hadTransientError: false);
      }
      if (res.transientError) {
        sawTransientFailure = true;
      }
    }

    return _LookupOutcome(url: null, hadTransientError: sawTransientFailure);
  }

  List<_QuerySpec> _buildCandidateQueries(TokenGroup group, String cleanName) {
    if (!group.isCreature) {
      final subtype = _extractPrimarySubtypeWord(cleanName);
      return [
        // 1. Strictly single-sided official token (e.g. Treasure, Clue, Food)
        //    -> avoids Dinosaur // Treasure or Goblin // Treasure mixups!
        _QuerySpec('layout:token !"$cleanName"'),
        // 2. Double-faced token fallback (extracting ONLY the face named cleanName)
        _QuerySpec('is:token !"$cleanName"'),
        if (subtype != null) _QuerySpec('layout:token t:$subtype'),
        // 3. Exact card match (for copy/emblem/artifact tokens)
        _QuerySpec(
          '!"$cleanName" -layout:art_series',
          allowFirstFaceFallback: true,
        ),
      ];
    }

    final exactColors = _exactColorClause(group.colors);
    final kwClause = _keywordClause(group.keywords);
    final subtype = _extractPrimarySubtypeWord(cleanName);
    final groundGuard = _groundCreatureGuard(cleanName, group.keywords);

    return [
      // 1. Exact single-faced MTG token matching Name + P/T + Exact Colors + Keywords
      _QuerySpec(
        'layout:token !"$cleanName" pow=${group.basePower} tou=${group.baseToughness}$exactColors$kwClause$groundGuard',
      ),
      // 2. Single-faced MTG token matching Subtype (e.g. Human Soldier for "Soldier") + P/T + Exact Colors + Keywords
      if (subtype != null)
        _QuerySpec(
          'layout:token t:$subtype pow=${group.basePower} tou=${group.baseToughness}$exactColors$kwClause$groundGuard',
        ),
      // 3. Double-faced token where the MATCHING FACE itself has the right Name + Colors
      _QuerySpec(
        'is:token !"$cleanName" pow=${group.basePower} tou=${group.baseToughness}$exactColors$kwClause',
        enforceFaceColors: true,
      ),
      // 4. Real MTG creature card matching Subtype + Exact Colors + Keywords (sorted by Commander popularity!)
      //    e.g. "White/Blue Soldier" -> actual Azorius Soldier art (never a Bird or Red Goblin!),
      //    "Angel with Hexproof and Flying" -> Shalai / Sigarda!
      if (subtype != null)
        _QuerySpec(
          't:creature t:$subtype$exactColors$kwClause$groundGuard -is:funny -layout:art_series',
          enforceFaceColors: true,
          allowFirstFaceFallback: true,
          order: 'edhrec',
        ),
      // 5. Relax keywords if custom combination isn't on a single card, keeping Exact Colors + Subtype/Name:
      if (kwClause.isNotEmpty) ...[
        _QuerySpec(
          'layout:token !"$cleanName" pow=${group.basePower} tou=${group.baseToughness}$exactColors$groundGuard',
        ),
        if (subtype != null)
          _QuerySpec(
            't:creature t:$subtype$exactColors$groundGuard -is:funny -layout:art_series',
            enforceFaceColors: true,
            allowFirstFaceFallback: true,
            order: 'edhrec',
          ),
      ],
      // 6. Exact card name match (great for token copies of named creatures like "Scute Swarm")
      _QuerySpec(
        '!"$cleanName" -layout:art_series',
        allowFirstFaceFallback: true,
      ),
      // 7. Broad single-faced token fallback by exact name, then loose name
      _QuerySpec('layout:token !"$cleanName"'),
      _QuerySpec('is:token "$cleanName"', allowFirstFaceFallback: true),
      _QuerySpec('"$cleanName" -layout:art_series', allowFirstFaceFallback: true),
    ];
  }

  Future<_SearchResult> _searchFirstArtCrop(
    String scryfallQuery, {
    required String targetName,
    List<MtgColor>? requiredColors,
    bool allowFirstFaceFallback = false,
    String? order,
  }) async {
    final queryParams = <String, String>{
      'q': scryfallQuery,
      'include_extras': 'true',
      'unique': 'art',
      'order': ?order,
    };
    final uri = Uri.https('api.scryfall.com', '/cards/search', queryParams);

    final headers = kIsWeb
        ? const {'Accept': 'application/json'}
        : const {
            'Accept': 'application/json',
            'User-Agent': 'BoardStateCompanion/1.0 (JSBoardStateBuilders)',
          };

    http.Response response;
    try {
      await _acquireRateLimitSlot();
      response = await _client
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 6));

      // Polite single retry if Scryfall returns 429 Too Many Requests:
      if (response.statusCode == 429) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
        await _acquireRateLimitSlot();
        response = await _client
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 6));
      }
    } catch (_) {
      return const _SearchResult(url: null, transientError: true);
    }

    if (response.statusCode == 404 || response.statusCode == 400) {
      return const _SearchResult(url: null, transientError: false);
    }
    if (response.statusCode != 200) {
      return const _SearchResult(url: null, transientError: true);
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      return const _SearchResult(url: null, transientError: true);
    }

    if (decoded is! Map<String, dynamic>) {
      return const _SearchResult(url: null, transientError: false);
    }
    final data = decoded['data'];
    if (data is! List || data.isEmpty) {
      return const _SearchResult(url: null, transientError: false);
    }

    // Pass 1: Prefer highres_scan images
    for (final rawCard in data) {
      if (rawCard is! Map<String, dynamic>) continue;
      if (rawCard['image_status'] != 'highres_scan') continue;
      final extracted = _extractArtFromCard(
        rawCard,
        targetName: targetName,
        requiredColors: requiredColors,
        allowFirstFaceFallback: allowFirstFaceFallback,
      );
      if (extracted != null) {
        return _SearchResult(url: extracted, transientError: false);
      }
    }

    // Pass 2: Any non-placeholder, non-missing scan
    for (final rawCard in data) {
      if (rawCard is! Map<String, dynamic>) continue;
      final status = rawCard['image_status'] as String?;
      if (status == 'placeholder' || status == 'missing') continue;
      final extracted = _extractArtFromCard(
        rawCard,
        targetName: targetName,
        requiredColors: requiredColors,
        allowFirstFaceFallback: allowFirstFaceFallback,
      );
      if (extracted != null) {
        return _SearchResult(url: extracted, transientError: false);
      }
    }

    return const _SearchResult(url: null, transientError: false);
  }

  String? _extractArtFromCard(
    Map<String, dynamic> card, {
    required String targetName,
    List<MtgColor>? requiredColors,
    required bool allowFirstFaceFallback,
  }) {
    final lowerTarget = targetName.trim().toLowerCase();
    final layout = (card['layout'] as String?) ?? '';

    // 1. Standard single-faced cards & single-faced tokens (`layout: "token"`)
    final imageUris = card['image_uris'];
    if (imageUris is Map<String, dynamic> && layout != 'double_faced_token') {
      final url = _pickArtUri(imageUris);
      if (url != null) return url;
    }

    // 2. Multi-faced cards / `double_faced_token`:
    //    CRITICAL: Match the specific face whose name/type matches [targetName]
    //    (and [requiredColors] when specified) so "Goblin // Soldier",
    //    "Bird // Soldier", and "Dinosaur // Treasure" NEVER return the wrong face!
    final faces = card['card_faces'];
    if (faces is List && faces.isNotEmpty) {
      // 2a. Exact face name match (e.g. face.name == "Treasure" or "Soldier")
      for (final rawFace in faces) {
        if (rawFace is! Map<String, dynamic>) continue;
        final faceName = (rawFace['name'] as String? ?? '').trim().toLowerCase();
        if (faceName == lowerTarget &&
            _faceMatchesColors(rawFace, requiredColors)) {
          final url = _pickArtUri(rawFace['image_uris']);
          if (url != null) return url;
        }
      }

      // 2b. Face name or type_line whole-word match (e.g. "Human Soldier" for "Soldier")
      final wordPattern = RegExp(r'\b' + RegExp.escape(lowerTarget) + r'\b');
      for (final rawFace in faces) {
        if (rawFace is! Map<String, dynamic>) continue;
        final faceName = (rawFace['name'] as String? ?? '').toLowerCase();
        final typeLine = (rawFace['type_line'] as String? ?? '').toLowerCase();
        if ((wordPattern.hasMatch(faceName) ||
                wordPattern.hasMatch(typeLine)) &&
            _faceMatchesColors(rawFace, requiredColors)) {
          final url = _pickArtUri(rawFace['image_uris']);
          if (url != null) return url;
        }
      }

      // 2c. Only fall back to faces.first on non-`double_faced_token` cards
      //     when explicitly permitted (e.g. custom/transform card fallback).
      if (allowFirstFaceFallback && layout != 'double_faced_token') {
        final firstFace = faces.first;
        if (firstFace is Map<String, dynamic>) {
          final url = _pickArtUri(firstFace['image_uris']);
          if (url != null) return url;
        }
      }
    }

    // Final check on top-level image_uris if present:
    if (imageUris is Map<String, dynamic>) {
      return _pickArtUri(imageUris);
    }

    return null;
  }

  bool _faceMatchesColors(
    Map<String, dynamic> face,
    List<MtgColor>? requiredColors,
  ) {
    if (requiredColors == null || requiredColors.isEmpty) return true;
    final rawFaceColors = face['colors'];
    if (rawFaceColors is! List) return true;

    final wantedCodes = requiredColors
        .where((c) => c != MtgColor.colorless)
        .map((c) => c.code.toUpperCase())
        .toSet();
    final actualCodes = rawFaceColors
        .whereType<String>()
        .map((s) => s.toUpperCase())
        .toSet();

    if (wantedCodes.isEmpty) {
      return actualCodes.isEmpty;
    }
    return wantedCodes.length == actualCodes.length &&
        actualCodes.containsAll(wantedCodes);
  }

  String? _pickArtUri(Object? rawUris) {
    if (rawUris is! Map<String, dynamic>) return null;
    final artCrop = rawUris['art_crop'] as String?;
    if (artCrop != null && artCrop.isNotEmpty) return artCrop;
    final normal = rawUris['normal'] as String?;
    if (normal != null && normal.isNotEmpty) return normal;
    return null;
  }

  /// Serializes outgoing HTTP requests so concurrent token creations never
  /// fire in the same millisecond and trigger Scryfall 429 burst limits.
  Future<void> _acquireRateLimitSlot() {
    final nextSlot = _rateLimitQueue.then((_) async {
      if (minRequestSpacing > Duration.zero) {
        final now = DateTime.now();
        final elapsed = now.difference(_lastRequestTime);
        if (elapsed < minRequestSpacing) {
          await Future<void>.delayed(minRequestSpacing - elapsed);
        }
      }
      _lastRequestTime = DateTime.now();
    });
    _rateLimitQueue = nextSlot.catchError((Object _) {});
    return nextSlot;
  }

  String _cacheKey(TokenGroup group) {
    final normalizedName =
        canonicalizeTokenNoun(group.name.trim()).toLowerCase();
    final pt = group.isCreature
        ? '${group.basePower}/${group.baseToughness}'
        : 'non-creature';
    final colors = (group.colors.map((c) => c.code).toList()..sort()).join(',');
    final kws =
        (group.keywords.map((k) => k.trim().toLowerCase()).toList()..sort())
            .join(',');
    return '$normalizedName|$pt|$colors|$kws';
  }

  /// Exact Scryfall color filter (`c=w`, `c=wu`, `c=c`) instead of `c:` (`>=`).
  String _exactColorClause(List<MtgColor> colors) {
    if (colors.isEmpty ||
        (colors.length == 1 && colors.first == MtgColor.colorless)) {
      return ' c=c';
    }
    final letters = colors
        .where((c) => c != MtgColor.colorless)
        .map((c) => c.code.toLowerCase())
        .join();
    return letters.isEmpty ? ' c=c' : ' c=$letters';
  }

  String _keywordClause(List<String> keywords) {
    if (keywords.isEmpty) return '';
    final parts = <String>[];
    for (final raw in keywords) {
      final norm = raw.trim().toLowerCase();
      if (norm.isEmpty) continue;
      final direct = _kScryfallKeywordClauses[norm];
      if (direct != null) {
        parts.add(direct);
      } else if (norm.startsWith('ward')) {
        parts.add('o:ward');
      } else if (RegExp(r'^[a-z]+$').hasMatch(norm)) {
        parts.add('o:$norm');
      }
    }
    return parts.isEmpty ? '' : ' ${parts.join(' ')}';
  }

  /// Prevents ground creature tokens (e.g. a White/Blue Soldier without Flying)
  /// from pulling Bird / winged creature art on broader subtype searches.
  String _groundCreatureGuard(String cleanName, List<String> keywords) {
    final lowerName = cleanName.toLowerCase();
    final hasFlyingKeyword = keywords.any(
      (k) => k.trim().toLowerCase() == 'flying',
    );
    if (hasFlyingKeyword) {
      // If user asked for a non-Bird creature WITH flying (e.g. Flying Soldier),
      // avoid pure Birds unless the token is actually named Bird!
      if (!lowerName.contains('bird')) {
        return ' -t:bird';
      }
      return '';
    }

    final words = lowerName.split(RegExp(r'\s+'));
    if (words.any(_kNaturallyAirborneTypes.contains)) {
      return '';
    }

    return ' -o:flying -t:bird';
  }

  String? _extractPrimarySubtypeWord(String cleanName) {
    final words = cleanName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 2)
        .toList();
    if (words.isEmpty) return null;
    // For multi-word token types like "Elf Warrior" or "Human Soldier", the
    // final noun ("warrior", "soldier") is typically the primary MTG class/race.
    final candidate = words.last;
    if (RegExp(r'^[a-z]+$').hasMatch(candidate)) {
      return candidate;
    }
    return null;
  }

  String _toTitleWords(String text) {
    return text
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}

class _QuerySpec {
  const _QuerySpec(
    this.query, {
    this.enforceFaceColors = false,
    this.allowFirstFaceFallback = false,
    this.order,
  });

  final String query;
  final bool enforceFaceColors;
  final bool allowFirstFaceFallback;
  final String? order;
}

class _SearchResult {
  const _SearchResult({
    required this.url,
    required this.transientError,
  });

  final String? url;
  final bool transientError;
}

class _LookupOutcome {
  const _LookupOutcome({
    required this.url,
    required this.hadTransientError,
  });

  final String? url;
  final bool hadTransientError;
}
