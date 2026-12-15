import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:been_here_mobile/data/services/been_here_api_client.dart';
import 'package:been_here_mobile/data/services/places_api_service.dart';
import 'package:been_here_mobile/data/services/routes_api_service.dart';
import 'package:been_here_mobile/ui/core/theme/been_here_theme.dart';
import 'package:been_here_mobile/ui/core/widgets/map_app_picker_sheet.dart';
import 'package:been_here_mobile/ui/features/route_builder/view_models/route_builder_view_model.dart';
import 'package:been_here_mobile/ui/features/route_builder/views/route_swipe_deck_screen.dart';

List<Map<String, dynamic>> _dailyPeriods(int openHour, int closeHour) => [
  for (int day = 0; day < 7; day++)
    <String, dynamic>{
      'open': {'day': day, 'hour': openHour, 'minute': 0},
      'close': {'day': day, 'hour': closeHour, 'minute': 0},
    },
];

Map<String, dynamic> demelPlaceJson({String id = 'place-demel'}) =>
    <String, dynamic>{
      'id': id,
      'google_place_id': 'ChIJdemel',
      'name': 'Demel Vienna cafe',
      'country_code': 'AT',
      'country_name': 'Avusturya',
      'city': 'Viyana',
      'district': 'Innere Stadt',
      'category_label': 'Pastane',
      'average_rating': '4.20',
      'short_summary': 'Pasta, çörek ve strudel gibi özel lezzetlerin servis edildiği, 1888\'den kalma şık kafe.',
      'estimated_duration_minutes': 60,
      'location': {
        'type': 'Point',
        'coordinates': [16.3671, 48.2087],
      },
      'opening_hours': {
        'weekday_descriptions': [
          'Pazartesi: 10:00–19:00',
          'Salı: 10:00–19:00',
          'Çarşamba: 10:00–19:00',
          'Perşembe: 10:00–19:00',
          'Cuma: 10:00–19:00',
          'Cumartesi: 10:00–19:00',
          'Pazar: 10:00–19:00',
        ],
      },
      'media_gallery': [
        {
          'url': 'https://cdn.beenhere.test/demel-1.jpg',
          'author_display_name': 'Mehmet Yücel',
        },
        {'url': 'https://cdn.beenhere.test/demel-2.jpg'},
      ],
      'community_vibes': {'Strudel & Pasta': 12, 'Dışarıda Oturma': 7},
      'community_warnings': {'Öğleden sonra kapıda sıra': 9},
      'raw_google_payload': {
        'userRatingCount': 23100,
        'formattedAddress': 'Kohlmarkt 14, 1010 Wien',
        'utcOffsetMinutes': 60,
        'regularOpeningHours': {'periods': _dailyPeriods(10, 19)},
      },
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
  group('PlaceDetailInfo', () {
    test('backend Place JSON alanlarını ayrıştırır', () {
      final item = SwipeDeckPlaceItem.fromJson(demelPlaceJson());
      final d = item.detail;
      expect(d.categoryLabel, 'Pastane');
      expect(d.district, 'Innere Stadt');
      expect(d.rating, closeTo(4.2, 0.001));
      // Google ham verisi (raw_google_payload) okunmaz.
      expect(d.ratingCount, isNull);
      expect(d.address, isNull);
      expect(d.utcOffsetMinutes, isNull);
      expect(d.openingPeriods, isEmpty);
      expect(PlaceDetailInfo.formatCount(23100), '23,1B');
      expect(d.latitude, closeTo(48.2087, 1e-6));
      expect(d.longitude, closeTo(16.3671, 1e-6));
      expect(d.gallery.map((p) => p.author), ['Mehmet Yücel', null]);
      expect(d.vibes, ['Strudel & Pasta', 'Dışarıda Oturma']);
      expect(d.warnings.single.votes, 9);
    });

    test('mekan saatine göre açık/kapalı ve kapanış saatini hesaplar', () {
      final d = PlaceDetailInfo(
        utcOffsetMinutes: 60,
        weekdayDescriptions: SwipeDeckPlaceItem.fromJson(
          demelPlaceJson(),
        ).detail.weekdayDescriptions,
        openingPeriods: [
          for (final p in _dailyPeriods(10, 19)) PlaceOpeningPeriod.tryParse(p)!,
        ],
      );
      // 2026-12-07 Pazartesi 11:30 UTC = Viyana 12:30 -> açık
      final noonUtc = DateTime.utc(2026, 12, 7, 11, 30);
      expect(d.isOpenAt(noonUtc), isTrue);
      expect(d.todayClosingLabel(noonUtc), '19:00');
      // 19:30 UTC = Viyana 20:30 -> kapalı
      expect(d.isOpenAt(DateTime.utc(2026, 12, 7, 19, 30)), isFalse);
      expect(d.openingHoursSummary(noonUtc), 'Her gün 10:00–19:00');
    });

    test('saat dilimi yoksa açık rozeti hesaplanmaz, eksik veri boş kalır', () {
      final json = demelPlaceJson()
        ..['raw_google_payload'] = <String, dynamic>{}
        ..remove('opening_hours')
        ..remove('community_vibes');
      final d = SwipeDeckPlaceItem.fromJson(json).detail;
      expect(d.isOpenAt(DateTime.utc(2026, 12, 7, 11)), isNull);
      expect(d.todayClosingLabel(DateTime.utc(2026, 12, 7, 11)), isNull);
      expect(d.openingHoursSummary(DateTime.utc(2026, 12, 7, 11)), isNull);
      expect(d.address, isNull);
      expect(d.ratingCount, isNull);
      expect(d.vibes, isEmpty);
    });

    test('gece yarısını aşan periyot doğru değerlendirilir', () {
      final d = PlaceDetailInfo(
        utcOffsetMinutes: 60,
        openingPeriods: [
          PlaceOpeningPeriod.tryParse({
            'open': {'day': 5, 'hour': 20, 'minute': 0},
            'close': {'day': 6, 'hour': 2, 'minute': 0},
          })!,
        ],
      );
      // Cumartesi 00:30 Viyana = Cuma 23:30 UTC
      final lateUtc = DateTime.utc(2026, 12, 11, 23, 30);
      expect(d.isOpenAt(lateUtc), isTrue);
      expect(d.todayClosingLabel(lateUtc), '02:00');
    });
  });

  test('harita bağlantıları yalnızca koordinat taşır', () {
    expect(
      MapLinks.location(MapApp.google, 48.2087, 16.3671).toString(),
      'https://www.google.com/maps/search/?api=1&query=48.208700%2C16.367100',
    );
    expect(
      MapLinks.directions(MapApp.google, 48.2087, 16.3671).toString(),
      'https://www.google.com/maps/dir/?api=1&destination=48.208700%2C16.367100',
    );
    expect(
      MapLinks.location(MapApp.apple, 48.2087, 16.3671).toString(),
      'https://maps.apple.com/?ll=48.208700%2C16.367100&q=48.208700%2C16.367100',
    );
    expect(
      MapLinks.directions(MapApp.apple, 48.2087, 16.3671).toString(),
      'https://maps.apple.com/?daddr=48.208700%2C16.367100',
    );
    // Yandex: pt boylam,enlem; rtext başlangıcı boş = mevcut konum.
    expect(
      MapLinks.location(MapApp.yandex, 48.2087, 16.3671).toString(),
      'https://yandex.com.tr/maps/?pt=16.367100%2C48.208700&z=16&l=map',
    );
    expect(
      MapLinks.directions(MapApp.yandex, 48.2087, 16.3671).toString(),
      'https://yandex.com.tr/maps/?rtext=~48.208700%2C16.367100&rtt=auto',
    );
  });

  test('groupedOpeningHours art arda aynı saatleri birleştirir', () {
    const info = PlaceDetailInfo(
      weekdayDescriptions: [
        'Pazartesi: 10:00–20:00',
        'Salı: 10:00–20:00',
        'Çarşamba: 10:00–20:00',
        'Perşembe: 10:00–20:00',
        'Cuma: 10:00–20:00',
        'Cumartesi: 10:00–21:00',
        'Pazar: Kapalı',
      ],
    );
    expect(
      info.groupedOpeningHours().map((g) => '${g.days}|${g.hours}').toList(),
      [
        'Pazartesi – Cuma|10:00–20:00',
        'Cumartesi|10:00–21:00',
        'Pazar|Kapalı',
      ],
    );
  });

  group('Mekan detay sheet', () {
    Future<RouteBuilderViewModel> pumpDeck(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final vm = RouteBuilderViewModel(
        routesApiService: _deckApi([
          demelPlaceJson(),
          demelPlaceJson(id: 'place-demel-2')..['name'] = 'Café Central',
        ]),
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
      return vm;
    }

    Future<void> openSheet(WidgetTester tester) async {
      await tester.tap(
        find.byKey(const ValueKey('swipe-card-flip-button')),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('tüm bölümleri gösterir ve Rotaya Ekle kartı seçer', (
      tester,
    ) async {
      final vm = await pumpDeck(tester);
      await openSheet(tester);

      // Arka yüz başlığı: kategori + puan hapları, mekan adı
      expect(
        find.byKey(const ValueKey('swipe-card-back-face')),
        findsOneWidget,
      );
      expect(find.text('Pastane'), findsOneWidget);
      expect(find.byKey(const ValueKey('place-detail-rating')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('place-detail-stat-duration')),
        findsOneWidget,
      );
      expect(find.text('Mekan Özeti'), findsOneWidget);
      expect(find.text('Strudel & Pasta'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('place-detail-photo-dots')),
        findsOneWidget,
      );
      expect(find.text('Innere Stadt, Viyana · Avusturya'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('place-detail-opening-hours')),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('swipe-card-back-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Adres: Veri yok'), findsOneWidget);
      expect(find.text('Haritada Gör'), findsOneWidget);
      tester
          .widget<InkWell>(find.byKey(const ValueKey('place-detail-open-map')))
          .onTap!();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('map-app-picker-sheet')),
        findsOneWidget,
      );
      for (final app in ['google', 'apple', 'yandex']) {
        expect(find.byKey(ValueKey('map-app-$app-location')), findsOneWidget);
        expect(find.byKey(ValueKey('map-app-$app-directions')), findsOneWidget);
      }
      expect(find.text('Yandex Haritalar'), findsOneWidget);
      Navigator.of(
        tester.element(find.byKey(const ValueKey('map-app-picker-sheet'))),
      ).pop();
      await tester.pumpAndSettle();
      expect(find.text('Innere Stadt · Viyana'), findsOneWidget);
      expect(find.text('Her gün 10:00–19:00'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('place-detail-open-status')),
        findsOneWidget,
      );

      // Çalışma saatleri varsayılan kapalı; dokununca gruplanmış liste açılır.
      expect(
        find.byKey(const ValueKey('place-detail-hours-panel')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('place-detail-hours-toggle')));
      await tester.pumpAndSettle();
      expect(find.text('Pazartesi – Pazar'), findsOneWidget);

      // Mekan Özeti varsayılan açık; başlığa dokununca kapanır.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('place-detail-overview-toggle')),
        -200,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('swipe-card-back-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(
        find.byKey(const ValueKey('place-detail-overview-toggle')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('place-detail-overview-panel')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('place-detail-add-to-route')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('swipe-card-back-face')),
        findsNothing,
      );
      expect(vm.selectedDeckPlaces.map((p) => p.id), ['place-demel']);
      expect(vm.currentDeckPlace?.id, 'place-demel-2');
    });

    testWidgets(
      'tek fotoğraflı mekanda kart çevrilince galeri backendden tamamlanır; Gezgin Notları görünür',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final galleryCalls = <String>[];
        final placesClient = MockClient((request) async {
          if (request.url.path == '/places/place-demel/gallery') {
            galleryCalls.add(request.url.path);
            return http.Response.bytes(
              utf8.encode(
                jsonEncode({
                  'success': true,
                  'data': {
                    'photo_urls': [
                      'https://cdn.beenhere.test/g1.jpg',
                      'https://cdn.beenhere.test/g2.jpg',
                      'https://cdn.beenhere.test/g3.jpg',
                    ],
                    'media_gallery': <dynamic>[],
                  },
                }),
              ),
              200,
              headers: const {
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          return http.Response('{}', 404);
        });
        final json = demelPlaceJson()
          ..['media_gallery'] = [
            {'url': 'https://cdn.beenhere.test/g1.jpg'},
          ];
        final vm = RouteBuilderViewModel(
          routesApiService: _deckApi([json]),
          placesApiService: PlacesApiService(
            apiClient: BeenHereApiClient(
              baseUrl: 'https://api.beenhere.test',
              client: placesClient,
            ),
          ),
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
        expect(
          find.byKey(const ValueKey('place-detail-photo-dots')),
          findsNothing,
        );
        await openSheet(tester);

        expect(galleryCalls, ['/places/place-demel/gallery']);
        expect(vm.galleryForPlace('place-demel'), hasLength(3));
        expect(
          find.byKey(const ValueKey('place-detail-photo-dots')),
          findsOneWidget,
        );

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('place-detail-traveler-notes')),
          200,
          scrollable: find
              .descendant(
                of: find.byKey(const ValueKey('swipe-card-back-scroll')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(find.text('Gezgin Notları'), findsOneWidget);
        expect(find.text('3 not'), findsOneWidget);
        expect(find.text('Selin K.'), findsOneWidget);
      },
    );

    testWidgets('Pas Geç kartı atlar ve seçime eklemez', (tester) async {
      final vm = await pumpDeck(tester);
      await openSheet(tester);
      await tester.tap(find.byKey(const ValueKey('place-detail-skip')));
      await tester.pumpAndSettle();
      expect(vm.selectedDeckPlaces, isEmpty);
      expect(vm.currentDeckPlace?.id, 'place-demel-2');
    });

    testWidgets('verisi olmayan alanlarda Veri yok yazar', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final vm = RouteBuilderViewModel(
        routesApiService: _deckApi([
          <String, dynamic>{
            'id': 'bare',
            'name': 'Sade Mekan',
            'country_code': 'TR',
            'country_name': 'Türkiye',
            'city': 'İzmir',
            'short_summary': 'Kısa bir özet metni.',
            'photo_urls': <String>[],
            'supported_modes': ['ORIGINAL_ROUTE'],
          },
        ]),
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
      await openSheet(tester);

      for (final key in [
        'place-detail-category',
        'place-detail-vibes',
        'place-detail-photo-dots',
        'place-detail-traveler-tips',
        'place-detail-open-map',
      ]) {
        expect(find.byKey(ValueKey(key)), findsNothing, reason: key);
      }
      // Boş alanlar gizlenmez, "Veri yok" / "Tanımsız" ibaresi gösterir.
      for (final key in [
        'place-detail-open-status',
        'place-detail-rating',
        'place-detail-stat-closing',
        'place-detail-no-photo',
      ]) {
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
      }
      expect(find.text('Puan: Veri yok'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('place-detail-opening-hours')),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('swipe-card-back-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Adres: Veri yok'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('place-detail-no-location')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('place-detail-stat-duration')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('swipe-card-place-summary-full-text')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
