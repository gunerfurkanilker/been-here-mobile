import 'dart:convert';

import 'package:been_here_mobile/data/services/been_here_api_client.dart';
import 'package:been_here_mobile/data/services/places_api_service.dart';
import 'package:been_here_mobile/data/services/routes_api_service.dart';
import 'package:been_here_mobile/ui/core/theme/been_here_theme.dart';
import 'package:been_here_mobile/ui/features/route_builder/view_models/route_builder_view_model.dart';
import 'package:been_here_mobile/ui/features/route_builder/views/route_builder_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

BuilderCountryCatalogItem _country(String code) {
  for (final continent in RouteBuilderViewModel.continentsCatalog) {
    for (final subRegion in continent.subRegions) {
      for (final country in subRegion.countries) {
        if (country.code == code) return country;
      }
    }
  }
  throw StateError('country $code not found');
}

http.Response _json(Object data, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(<String, dynamic>{'success': true, 'data': data})),
      status,
      headers: const <String, String>{
        'content-type': 'application/json; charset=utf-8',
      },
    );

Map<String, dynamic> _place(
  String id,
  String name,
  String city, {
  List<String> listIds = const <String>[],
  double? rating,
  List<String> deckCategories = const <String>[],
}) =>
    <String, dynamic>{
      'id': id,
      'name': name,
      'country_code': 'FR',
      'country_name': 'Fransa',
      'city': city,
      'photo_urls': <String>[],
      'estimated_duration_minutes': 90,
      'supported_modes': <String>['ORIGINAL_ROUTE'],
      'average_rating': ?rating,
      if (listIds.isNotEmpty) 'is_flagged': true,
      if (listIds.isNotEmpty)
        'flagged_in_lists': <Map<String, String>>[
          for (final id in listIds)
            <String, String>{'id': id, 'title': _listTitles[id] ?? id},
        ],
      'deck_categories': deckCategories,
    };

const Map<String, String> _listTitles = <String, String>{
  'list-a': 'Kafe Listesi',
  'list-b': 'Müze Listesi',
};

void main() {
  testWidgets(
    'Bayrak butonu kartı çevirip Keşif Listelerin\'i açar; liste hapları, üst bar başlığı ve rotaya ekleme çalışır',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(375, 667);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final flaggedRequests = <Uri>[];
      final mockClient = MockClient((http.Request request) async {
        final path = request.url.path;
        if (path == '/routes/discovery-deck') {
          return _json(<String, dynamic>{
            'mode': 'PLACES',
            'items': <Map<String, dynamic>>[
              _place('deck-1', 'Eyfel Kulesi', 'Paris'),
            ],
            'count': 1,
          });
        }
        if (path == '/routes/discovery-deck/flagged') {
          flaggedRequests.add(request.url);
          return _json(<String, dynamic>{
            'mode': 'PLACES',
            'items': <Map<String, dynamic>>[
              _place(
                'f-1',
                'Café de Flore',
                'Paris',
                listIds: <String>['list-a', 'list-b'],
                rating: 4.3,
              ),
              _place('f-2', 'Vieux Port', 'Marsilya', listIds: <String>['list-a']),
            ],
            'count': 2,
            'lists': <Map<String, dynamic>>[
              <String, dynamic>{'id': 'list-a', 'title': 'Kafe Listesi', 'item_count': 2},
              <String, dynamic>{'id': 'list-b', 'title': 'Müze Listesi', 'item_count': 1},
            ],
          });
        }
        if (path == '/routes/deck-travelers') {
          return _json(<String, dynamic>{'items': <dynamic>[], 'count': 0});
        }
        return http.Response('Not found', 404);
      });

      final apiClient = BeenHereApiClient(
        baseUrl: 'https://api.beenhere.test',
        client: mockClient,
      );
      final vm = RouteBuilderViewModel(
        routesApiService: RoutesApiService(apiClient: apiClient),
        placesApiService: PlacesApiService(apiClient: apiClient),
      );
      vm.toggleCitySelection(_country('FR').cities.first);
      vm.enterRouteCreationFlow();
      vm.openOriginalRouteSwipeDeck();

      await tester.pumpWidget(
        MaterialApp(
          theme: BeenHereTheme.darkTheme,
          home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('swipe-deck-flagged-places-button')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Seçili ülkelerle sınırlı istek
      expect(flaggedRequests.single.queryParameters['countries'], 'FR');
      expect(
        find.byKey(const ValueKey<String>('swipe-deck-flagged-face')),
        findsOneWidget,
      );
      expect(find.text('Keşif Listelerin'), findsOneWidget);
      expect(find.textContaining('2 liste'), findsOneWidget);
      // Üst bar: mini kartlar yerine başlık, sonraki adım hapı gizli
      expect(find.text('Kaydedilenler'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('swipe-deck-preview-button')),
        findsNothing,
      );
      expect(find.text('Tüm kayıtlı mekanlar'), findsOneWidget);
      expect(find.text('Café de Flore'), findsOneWidget);
      expect(find.text('Kafe Listesi +1'), findsOneWidget);
      expect(find.text('2 mekan'), findsOneWidget);

      // Liste hapı listeyi süzer
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('flagged-chip-list-b')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('flagged-chip-list-b')));
      await tester.pumpAndSettle();
      expect(find.text('Vieux Port'), findsNothing);
      expect(find.text('1 mekan'), findsOneWidget);
      expect(find.text('Müze Listesi'), findsWidgets);
      await tester.dragUntilVisible(
        find.byKey(const ValueKey<String>('flagged-chip-all')),
        find.byKey(const ValueKey<String>('flagged-chips')),
        const Offset(200, 0),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('flagged-chip-all')));
      await tester.pumpAndSettle();

      // Rotaya ekle / çıkar
      await tester.tap(find.byKey(const ValueKey<String>('flagged-add-f-2')));
      await tester.pumpAndSettle();
      expect(vm.selectedDeckPlaces.map((p) => p.id), contains('f-2'));
      await tester.tap(find.byKey(const ValueKey<String>('flagged-add-f-2')));
      await tester.pumpAndSettle();
      expect(vm.selectedDeckPlaces.map((p) => p.id), isNot(contains('f-2')));

      // Ön yüze dönüş: üst bar eski haline döner
      await tester.tap(
        find.byKey(const ValueKey<String>('deck-back-list-flip-to-front')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('swipe-deck-flagged-face')),
        findsNothing,
      );
      expect(find.text('Kaydedilenler'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('swipe-deck-preview-button')),
        findsOneWidget,
      );
      expect(find.text('Eyfel Kulesi'), findsOneWidget);

      // Mini kartlar: Seçimleriniz kartın arka yüzünde açılır
      await tester.tap(
        find.byKey(const ValueKey<String>('swipe-deck-mini-deck-button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('swipe-deck-batch-overlay')),
        findsOneWidget,
      );
      expect(find.text('Seçimleriniz'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('swipe-deck-preview-button')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('swipe-deck-batch-close')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('swipe-deck-batch-overlay')),
        findsNothing,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      vm.dispose();
      apiClient.close();
    },
  );

  testWidgets(
    'Arama sonuçları Keşif Listesi / Arama Sonuçları gruplarında, tür haplarıyla süzülür',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(375, 667);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final mockClient = MockClient((http.Request request) async {
        final path = request.url.path;
        if (path == '/routes/discovery-deck') {
          final q = request.url.queryParameters['q'] ?? '';
          return _json(<String, dynamic>{
            'mode': 'PLACES',
            'items': q.isEmpty
                ? <Map<String, dynamic>>[
                    _place('deck-1', 'Eyfel Kulesi', 'Paris',
                        deckCategories: <String>['SCENIC']),
                    _place('deck-2', 'Louvre Müzesi', 'Paris',
                        deckCategories: <String>['MUSEUM_ART']),
                  ]
                : <Map<String, dynamic>>[
                    _place('deck-2', 'Louvre Müzesi', 'Paris',
                        deckCategories: <String>['MUSEUM_ART']),
                    _place('db-1', 'Café Louvre', 'Paris',
                        deckCategories: <String>['CAFE_PASTRY']),
                  ]
                    .where(
                      (p) => !(request.url.queryParameters['exclude_ids'] ?? '')
                          .split(',')
                          .contains(p['id']),
                    )
                    .toList(),
            'count': 2,
          });
        }
        if (path == '/routes/deck-travelers') {
          return _json(<String, dynamic>{'items': <dynamic>[], 'count': 0});
        }
        return http.Response('Not found', 404);
      });
      final apiClient = BeenHereApiClient(
        baseUrl: 'https://api.beenhere.test',
        client: mockClient,
      );
      final vm = RouteBuilderViewModel(
        routesApiService: RoutesApiService(apiClient: apiClient),
      );
      vm.toggleCitySelection(_country('FR').cities.first);
      vm.enterRouteCreationFlow();
      vm.openOriginalRouteSwipeDeck();

      await tester.pumpWidget(
        MaterialApp(
          theme: BeenHereTheme.darkTheme,
          home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('swipe-deck-manual-search-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Arama'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey<String>('manual-place-search-input')),
        'Louvre',
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Yazarken yalnızca eldeki deste süzülür.
      expect(
        find.byKey(const ValueKey<String>('search-group-deck')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('search-group-db')),
        findsNothing,
      );
      expect(find.text('1 sonuç'), findsOneWidget);

      // "Daha fazla sonuç gör" veritabanı sonuçlarını ekler.
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('manual-search-load-more')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('manual-search-load-more')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.text('Sınıflandırılmış sonuçlar'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('search-group-deck')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('search-group-db')),
        findsOneWidget,
      );
      expect(find.text('Louvre Müzesi'), findsOneWidget);
      expect(find.text('Café Louvre'), findsOneWidget);
      expect(find.text('2 sonuç'), findsOneWidget);

      // Tür hapı: Kafe & Pastane
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('manual-search-chip-CAFE_PASTRY')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('manual-search-chip-CAFE_PASTRY')));
      await tester.pumpAndSettle();
      expect(find.text('Louvre Müzesi'), findsNothing);
      expect(find.text('Café Louvre'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('search-group-deck')),
        findsNothing,
      );
      expect(find.text('1 sonuç'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      vm.dispose();
      apiClient.close();
    },
  );

  testWidgets('Kayıtlı mekan yoksa boş durum gösterilir', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final mockClient = MockClient((http.Request request) async {
      final path = request.url.path;
      if (path == '/routes/discovery-deck') {
        return _json(<String, dynamic>{
          'mode': 'PLACES',
          'items': <Map<String, dynamic>>[
            _place('deck-1', 'Eyfel Kulesi', 'Paris'),
          ],
          'count': 1,
        });
      }
      if (path == '/routes/discovery-deck/flagged') {
        return _json(<String, dynamic>{
          'mode': 'PLACES',
          'items': <dynamic>[],
          'count': 0,
          'lists': <dynamic>[],
        });
      }
      if (path == '/routes/deck-travelers') {
        return _json(<String, dynamic>{'items': <dynamic>[], 'count': 0});
      }
      return http.Response('Not found', 404);
    });
    final apiClient = BeenHereApiClient(
      baseUrl: 'https://api.beenhere.test',
      client: mockClient,
    );
    final vm = RouteBuilderViewModel(
      routesApiService: RoutesApiService(apiClient: apiClient),
      placesApiService: PlacesApiService(apiClient: apiClient),
    );
    vm.toggleCitySelection(_country('FR').cities.first);
    vm.enterRouteCreationFlow();
    vm.openOriginalRouteSwipeDeck();

    await tester.pumpWidget(
      MaterialApp(
        theme: BeenHereTheme.lightTheme,
        home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('swipe-deck-flagged-places-button')),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey<String>('flagged-places-empty')),
      findsOneWidget,
    );
    expect(find.text('0 mekan'), findsOneWidget);

    // Arka yüz açıkken büyüteç arama görünümüne geçer
    await tester.tap(
      find.byKey(const ValueKey<String>('deck-back-list-flip-to-front')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('swipe-deck-manual-search-button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('swipe-deck-manual-search-face')),
      findsOneWidget,
    );
    expect(find.text('Sınıflandırılmış sonuçlar'), findsOneWidget);
    expect(find.text('Keşif Listesi'), findsOneWidget);
    expect(find.text('1 sonuç'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    vm.dispose();
    apiClient.close();
  });
}
