import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:been_here_mobile/data/services/been_here_api_client.dart';
import 'package:been_here_mobile/data/services/routes_api_service.dart';
import 'package:been_here_mobile/ui/core/theme/been_here_theme.dart';
import 'package:been_here_mobile/ui/core/widgets/osm_attribution_note.dart';
import 'package:been_here_mobile/ui/features/route_builder/view_models/route_builder_view_model.dart';
import 'package:been_here_mobile/ui/features/route_builder/views/route_swipe_deck_screen.dart';

/// OSM aktarımından gelen mekan: Commons fotoğrafı ve backend'in ürettiği
/// açılış saatleri (`periods` + `utc_offset_minutes`).
Map<String, dynamic> osmPlaceJson() => <String, dynamic>{
  'id': 'osm-museum',
  'google_place_id': null,
  'source': 'osm',
  'osm_type': 'way',
  'osm_id': '200',
  'name': 'Arkeoloji Müzesi',
  'country_code': 'TR',
  'country_name': 'Türkiye',
  'city': 'İzmir',
  'district': 'Konak',
  'category_label': 'Müze',
  'deck_categories': ['MUSEUM_ART', 'HISTORIC'],
  'estimated_duration_minutes': 120,
  'location': {
    'type': 'Point',
    'coordinates': [27.13, 38.41],
  },
  'opening_hours': {
    'osm': 'Tu-Su 09:00-17:00',
    'weekday_descriptions': [
      'Pazartesi: Kapalı',
      'Salı: 09:00–17:00',
      'Çarşamba: 09:00–17:00',
      'Perşembe: 09:00–17:00',
      'Cuma: 09:00–17:00',
      'Cumartesi: 09:00–17:00',
      'Pazar: 09:00–17:00',
    ],
    'closed_days': ['Pazartesi'],
    'periods': [
      for (final day in [2, 3, 4, 5, 6, 0])
        {
          'open': {'day': day, 'hour': 9, 'minute': 0},
          'close': {'day': day, 'hour': 17, 'minute': 0},
        },
    ],
    'utc_offset_minutes': 180,
  },
  'photo_urls': ['https://upload.wikimedia.org/muze.jpg'],
  'media_gallery': [
    {
      'url': 'https://upload.wikimedia.org/muze.jpg',
      'author_display_name': 'Ayşe Yılmaz',
      'provider': 'wikimedia_commons',
      'license': 'CC BY-SA 4.0',
      'license_url': 'https://creativecommons.org/licenses/by-sa/4.0',
      'source_url': 'https://commons.wikimedia.org/wiki/File:Muze.jpg',
    },
  ],
  'supported_modes': ['ORIGINAL_ROUTE'],
};

RoutesApiService _deckApi(List<Map<String, dynamic>> items) {
  final client = MockClient((http.Request request) async {
    if (request.url.path == '/routes/discovery-deck') {
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'success': true,
            'data': {'mode': 'PLACES', 'count': items.length, 'items': items},
          }),
        ),
        200,
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );
    }
    return http.Response('Not found', 404);
  });
  return RoutesApiService(
    apiClient: BeenHereApiClient(
      baseUrl: 'https://api.beenhere.test',
      client: client,
    ),
  );
}

void main() {
  group('OSM mekan verisi', () {
    test('açılış periyotlarını, UTC ofsetini ve Commons atfını okur', () {
      final d = PlaceDetailInfo.fromJson(osmPlaceJson());
      expect(d.isOsmSource, isTrue);
      expect(d.utcOffsetMinutes, 180);
      expect(d.openingPeriods, hasLength(6));
      // Salı 12:00 İstanbul = 09:00 UTC
      expect(d.isOpenAt(DateTime.utc(2026, 12, 15, 9)), isTrue);
      // Pazartesi 12:00 İstanbul: kapalı
      expect(d.isOpenAt(DateTime.utc(2026, 12, 14, 9)), isFalse);
      final photo = d.gallery.single;
      expect(photo.isCommons, isTrue);
      expect(
        photo.creditLabel,
        'Ayşe Yılmaz · CC BY-SA 4.0 · Wikimedia Commons',
      );
      expect(
        photo.sourceUrl,
        'https://commons.wikimedia.org/wiki/File:Muze.jpg',
      );
    });

    test(
      'gezgin fotoğrafında atıf yalnızca yazardır; OSM dışı kaynak atıfsız',
      () {
        final d = PlaceDetailInfo.fromJson(<String, dynamic>{
          'source': 'google',
          'media_gallery': [
            {'url': 'https://r2/a.jpg', 'author_username': 'gezgin'},
          ],
        });
        expect(d.isOsmSource, isFalse);
        expect(d.gallery.single.creditLabel, '@gezgin');
        expect(d.gallery.single.isCommons, isFalse);
      },
    );

    testWidgets('kart arka yüzünde Commons kredisi ve OSM atfı görünür', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final vm = RouteBuilderViewModel(
        routesApiService: _deckApi([osmPlaceJson()]),
      );
      final tr = RouteBuilderViewModel.findStaticCountryByCode('TR')!;
      vm.toggleCitySelection(tr.cities.first);
      vm.enterRouteCreationFlow();
      vm.openOriginalRouteSwipeDeck();
      await vm.loadSwipeDeckPlaces();
      await tester.pumpWidget(
        MaterialApp(
          theme: BeenHereTheme.darkTheme,
          home: Scaffold(
            body: ListenableBuilder(
              listenable: vm,
              builder: (_, _) => RouteSwipeDeckScreen(viewModel: vm),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('swipe-card-flip-button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('place-detail-photo-credit')),
        findsOneWidget,
      );
      expect(
        find.text('Ayşe Yılmaz · CC BY-SA 4.0 · Wikimedia Commons'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('place-detail-no-photo')), findsNothing);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('osm-attribution')),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('swipe-card-back-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text(OsmAttributionNote.label), findsOneWidget);
    });
  });
}
