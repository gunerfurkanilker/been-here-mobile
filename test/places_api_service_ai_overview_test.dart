import 'dart:convert';

import 'package:been_here_mobile/data/services/been_here_api_client.dart';
import 'package:been_here_mobile/data/services/places_api_service.dart';
import 'package:been_here_mobile/domain/models/place_discovery_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('PlacesApiService.fetchPlaceAiOverview', () {
    test('available: true yanitini ve lang=tr query parametresini dogru ayristirir',
        () async {
      late http.Request capturedRequest;

      final mockClient = MockClient((request) async {
        capturedRequest = request;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, dynamic>{
              'place_id': '11111111-2222-3333-4444-555555555555',
              'lang': 'tr',
              'available': true,
              'cached': true,
              'model': 'gemini-3.5-flash-lite',
              'summary':
                  'Neue Burg (Almanca "Yeni Kale" / "Yeni Saray"), en bilinen anlamiyla Viyana\'daki Hofburg Sarayi kompleksinin en yeni kanadidir.',
              'section_title': 'Viyana\'daki Neue Burg',
              'bullets': <Map<String, dynamic>>[
                <String, dynamic>{
                  'title': 'Tarih ve Mimari',
                  'text':
                      '1881–1913 yillari arasinda Gottfried Semper ve Karl von Hasenauer tarafindan neo-Barok tarzda insa edildi.',
                },
                <String, dynamic>{
                  'title': 'Bugünkü Kullanımı',
                  'text': 'Günümüzde müze ve kültür kompleksi olarak hizmet verir.',
                },
              ],
              'sources': <Map<String, dynamic>>[
                <String, dynamic>{
                  'title': 'Visiting Vienna',
                  'url': 'https://www.visitingvienna.com/sights/hofburg/neue-burg/',
                },
              ],
              'generated_at': '2026-12-05T11:20:00.000Z',
            }),
          ),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });

      final apiClient = BeenHereApiClient(
        baseUrl: 'http://localhost:3000',
        client: mockClient,
      );
      final service = PlacesApiService(apiClient: apiClient);

      final overview = await service.fetchPlaceAiOverview(
        '  11111111-2222-3333-4444-555555555555  ',
      );

      expect(capturedRequest.method, 'GET');
      expect(
        capturedRequest.url.path,
        '/places/11111111-2222-3333-4444-555555555555/ai-overview',
      );
      expect(capturedRequest.url.queryParameters, <String, String>{'lang': 'tr'});

      expect(overview.placeId, '11111111-2222-3333-4444-555555555555');
      expect(overview.lang, 'tr');
      expect(overview.available, isTrue);
      expect(overview.cached, isTrue);
      expect(overview.model, 'gemini-3.5-flash-lite');
      expect(
        overview.summary,
        'Neue Burg (Almanca "Yeni Kale" / "Yeni Saray"), en bilinen anlamiyla Viyana\'daki Hofburg Sarayi kompleksinin en yeni kanadidir.',
      );
      expect(overview.sectionTitle, 'Viyana\'daki Neue Burg');
      expect(overview.bullets, hasLength(2));
      expect(overview.bullets.first.title, 'Tarih ve Mimari');
      expect(
        overview.bullets.first.text,
        contains('Gottfried Semper'),
      );
      expect(overview.bullets.last.title, 'Bugünkü Kullanımı');
      expect(overview.sources, hasLength(1));
      expect(overview.sources.first.title, 'Visiting Vienna');
      expect(
        overview.sources.first.url,
        'https://www.visitingvienna.com/sights/hofburg/neue-burg/',
      );
      expect(
        overview.generatedAt,
        DateTime.utc(2026, 12, 5, 11, 20, 0),
      );
      expect(overview.reason, isNull);
      expect(overview.hasContent, isTrue);
    });

    test('available: false ve NO_API_KEY yanitini guvenli ayristirir', () async {
      late http.Request capturedRequest;

      final mockClient = MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'place_id': 'place-uuid-42',
            'lang': 'en',
            'available': false,
            'reason': 'NO_API_KEY',
            'summary': null,
            'section_title': null,
            'bullets': <dynamic>[],
            'sources': <dynamic>[],
          }),
          200,
          headers: const <String, String>{'content-type': 'application/json'},
        );
      });

      final apiClient = BeenHereApiClient(
        baseUrl: 'http://localhost:3000',
        client: mockClient,
      );
      final service = PlacesApiService(apiClient: apiClient);

      final overview = await service.fetchPlaceAiOverview(
        'place-uuid-42',
        lang: ' en ',
      );

      expect(capturedRequest.method, 'GET');
      expect(capturedRequest.url.path, '/places/place-uuid-42/ai-overview');
      expect(capturedRequest.url.queryParameters, <String, String>{'lang': 'en'});

      expect(overview.placeId, 'place-uuid-42');
      expect(overview.lang, 'en');
      expect(overview.available, isFalse);
      expect(overview.cached, isFalse);
      expect(overview.model, isNull);
      expect(overview.reason, 'NO_API_KEY');
      expect(overview.summary, isEmpty);
      expect(overview.sectionTitle, isEmpty);
      expect(overview.bullets, isEmpty);
      expect(overview.sources, isEmpty);
      expect(overview.generatedAt, isNull);
      expect(overview.hasContent, isFalse);
    });

    test('bos lang verildiginde tr varsayilanini kullanir ve placeId encode edilir',
        () async {
      late http.Request capturedRequest;

      final mockClient = MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'place_id': 'place/with space',
            'lang': 'tr',
            'available': true,
            'cached': false,
            'summary': '',
            'section_title': '',
            'bullets': <Map<String, dynamic>>[
              <String, dynamic>{
                'title': 'Kisa Bilgi',
                'text': 'Sadece madde iceren yanit.',
              },
            ],
            'sources': <dynamic>[],
          }),
          200,
          headers: const <String, String>{'content-type': 'application/json'},
        );
      });

      final apiClient = BeenHereApiClient(
        baseUrl: 'http://localhost:3000',
        client: mockClient,
      );
      final service = PlacesApiService(apiClient: apiClient);

      final overview = await service.fetchPlaceAiOverview(
        'place/with space',
        lang: '   ',
      );

      expect(
        capturedRequest.url.toString(),
        'http://localhost:3000/places/place%2Fwith%20space/ai-overview?lang=tr',
      );
      expect(overview.cached, isFalse);
      expect(overview.hasContent, isTrue);
    });

    test('available true ancak summary ve bullets bos ise hasContent false doner',
        () {
      final overview = PlaceAiOverview.fromJson(const <String, dynamic>{
        'place_id': 'p-1',
        'lang': 'tr',
        'available': true,
        'summary': '   ',
        'bullets': <Map<String, dynamic>>[
          <String, dynamic>{'title': ' ', 'text': ''},
        ],
        'sources': <dynamic>[],
      });

      expect(overview.bullets, isEmpty);
      expect(overview.hasContent, isFalse);
    });
  });
}
