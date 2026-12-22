import 'dart:convert';

import 'package:board_state_companion/domain/models/token_group.dart';
import 'package:board_state_companion/services/scryfall/scryfall_art_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('ScryfallArtService', () {
    test(
        'queries layout:token with exact color c= and Oracle keywords o: and caches subsequent calls',
        () async {
      var requestCount = 0;
      final client = MockClient((request) async {
        requestCount++;
        expect(request.url.host, 'api.scryfall.com');
        expect(request.url.queryParameters['include_extras'], 'true');
        final q = request.url.queryParameters['q']!;
        expect(q, contains('layout:token !"Angel"'));
        expect(q, contains('c=w'));
        expect(q, contains('o:hexproof'));
        expect(q, contains('o:flying'));

        return http.Response(
          jsonEncode({
            'data': [
              {
                'name': 'Angel',
                'layout': 'token',
                'image_status': 'highres_scan',
                'image_uris': {
                  'art_crop': 'https://cards.scryfall.io/art_crop/angel.jpg',
                },
              },
            ],
          }),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = ScryfallArtService(
        client: client,
        minRequestSpacing: Duration.zero,
      );
      final angel = TokenGroup(
        id: 'a1',
        name: 'Angel',
        basePower: 4,
        baseToughness: 4,
        colors: const [MtgColor.white],
        keywords: const ['Hexproof', 'Flying'],
      );

      final firstUrl = await service.resolveArtUrl(angel);
      final cachedUrl = await service.resolveArtUrl(angel);

      expect(firstUrl, 'https://cards.scryfall.io/art_crop/angel.jpg');
      expect(cachedUrl, firstUrl);
      expect(service.peekCached(angel), firstUrl);
      expect(requestCount, 1);
    });

    test(
        'extracts Treasure back-face (never Dinosaur front-face) on double_faced_token fallback',
        () async {
      final queriesSeen = <String>[];
      final client = MockClient((request) async {
        final q = request.url.queryParameters['q'] ?? '';
        queriesSeen.add(q);

        // Simulate Tier 1 (`layout:token !"Treasure"`) 404ing so Tier 2 (`is:token !"Treasure"`) runs:
        if (q.startsWith('layout:token')) {
          return http.Response('{"object":"error","status":404}', 404);
        }

        return http.Response(
          jsonEncode({
            'data': [
              {
                'name': 'Dinosaur // Treasure',
                'layout': 'double_faced_token',
                'image_status': 'highres_scan',
                'card_faces': [
                  {
                    'name': 'Dinosaur',
                    'type_line': 'Token Creature — Dinosaur',
                    'image_uris': {
                      'art_crop':
                          'https://cards.scryfall.io/art_crop/dinosaur_wrong.jpg',
                    },
                  },
                  {
                    'name': 'Treasure',
                    'type_line': 'Token Artifact — Treasure',
                    'image_uris': {
                      'art_crop':
                          'https://cards.scryfall.io/art_crop/treasure_back.jpg',
                    },
                  },
                ],
              },
            ],
          }),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = ScryfallArtService(
        client: client,
        minRequestSpacing: Duration.zero,
      );
      final treasure = TokenGroup(
        id: 't1',
        name: 'Treasure',
        isCreature: false,
      );

      final url = await service.resolveArtUrl(treasure);
      expect(queriesSeen.first, 'layout:token !"Treasure"');
      expect(url, 'https://cards.scryfall.io/art_crop/treasure_back.jpg');
    });

    test(
        'White/Blue Soldier rejects Bird // Soldier double_faced_token and matches Azorius non-Bird Soldier',
        () async {
      final queriesSeen = <String>[];
      final client = MockClient((request) async {
        final q = request.url.queryParameters['q'] ?? '';
        queriesSeen.add(q);

        if (q.startsWith('layout:token')) {
          return http.Response('{"object":"error","status":404}', 404);
        }

        if (q.startsWith('is:token')) {
          // Scryfall returns Bird // Soldier because combined colors = WU,
          // even though face 0 is Blue Bird and face 1 is mono-White Soldier!
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'name': 'Bird // Soldier',
                  'layout': 'double_faced_token',
                  'image_status': 'highres_scan',
                  'card_faces': [
                    {
                      'name': 'Bird',
                      'colors': ['U'],
                      'image_uris': {
                        'art_crop':
                            'https://cards.scryfall.io/art_crop/bird_wrong.jpg',
                      },
                    },
                    {
                      'name': 'Soldier',
                      'colors': ['W'],
                      'image_uris': {
                        'art_crop':
                            'https://cards.scryfall.io/art_crop/mono_white_soldier.jpg',
                      },
                    },
                  ],
                },
              ],
            }),
            200,
          );
        }

        // Tier 4: `t:creature t:soldier c=wu -o:flying -t:bird ...`
        expect(q, contains('t:creature t:soldier'));
        expect(q, contains('c=wu'));
        expect(q, contains('-o:flying'));
        expect(q, contains('-t:bird'));
        expect(request.url.queryParameters['order'], 'edhrec');

        return http.Response(
          jsonEncode({
            'data': [
              {
                'name': 'Resolute Azorius Vanguard',
                'layout': 'normal',
                'image_status': 'highres_scan',
                'image_uris': {
                  'art_crop':
                      'https://cards.scryfall.io/art_crop/azorius_soldier.jpg',
                },
              },
            ],
          }),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = ScryfallArtService(
        client: client,
        minRequestSpacing: Duration.zero,
      );
      final wuSoldier = TokenGroup(
        id: 's1',
        name: 'Soldier',
        basePower: 1,
        baseToughness: 1,
        colors: const [MtgColor.white, MtgColor.blue],
      );

      final url = await service.resolveArtUrl(wuSoldier);
      expect(url, 'https://cards.scryfall.io/art_crop/azorius_soldier.jpg');
    });

    test('resolves Marit Lage token without excluding flying via -o:flying', () async {
      final seenQueries = <String>[];
      final client = MockClient((request) async {
        final q = request.url.queryParameters['q'] ?? '';
        seenQueries.add(q);
        if (q.contains('layout:token !"Marit Lage"')) {
          return http.Response(
            jsonEncode({
              'object': 'list',
              'data': [
                {
                  'name': 'Marit Lage',
                  'layout': 'token',
                  'image_uris': {
                    'art_crop': 'https://cards.scryfall.io/art_crop/marit_lage.jpg',
                  },
                },
              ],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final service = ScryfallArtService(
        client: client,
        minRequestSpacing: Duration.zero,
      );
      final maritLage = TokenGroup(
        id: 'ml-1',
        name: 'Marit Lage',
        basePower: 20,
        baseToughness: 20,
        colors: const [MtgColor.black],
        keywords: const ['Flying', 'Indestructible'],
      );

      final url = await service.resolveArtUrl(maritLage);
      expect(url, 'https://cards.scryfall.io/art_crop/marit_lage.jpg');
      expect(seenQueries.first, contains('layout:token !"Marit Lage"'));
      expect(seenQueries.every((q) => !q.contains('-o:flying')), isTrue);
    });
  });
}
