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
      if (listIds.isNotEmpty) 'flagged_in_list_ids': listIds,
    };

void main() {
  testWidgets(
    'Bayrak butonu kartı çevirip flaglenen mekanları gösterir; şehir filtresi, rotaya ekleme ve flag kaldırma çalışır',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(375, 667);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final flaggedRequests = <Uri>[];
      final deleteRequests = <String>[];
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
          });
        }
        if (path == '/routes/deck-travelers') {
          return _json(<String, dynamic>{'items': <dynamic>[], 'count': 0});
        }
        if (request.method == 'DELETE' && path.startsWith('/places/lists/')) {
          deleteRequests.add(path);
          return _json(<String, dynamic>{'removed': true});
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
      expect(find.text('Flaglenen Mekanlar'), findsOneWidget);
      expect(find.text('Café de Flore'), findsOneWidget);
      expect(find.text('Vieux Port'), findsOneWidget);
      expect(find.text('2 mekan'), findsOneWidget);

      // Şehir hapı listeyi süzer
      await tester.tap(
        find.byKey(const ValueKey<String>('flagged-chip-Marsilya')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Café de Flore'), findsNothing);
      expect(find.text('1 mekan'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('flagged-chip-all')));
      await tester.pumpAndSettle();

      // Rotaya ekle / çıkar
      await tester.tap(find.byKey(const ValueKey<String>('flagged-add-f-2')));
      await tester.pumpAndSettle();
      expect(vm.selectedDeckPlaces.map((p) => p.id), contains('f-2'));
      await tester.tap(find.byKey(const ValueKey<String>('flagged-add-f-2')));
      await tester.pumpAndSettle();
      expect(vm.selectedDeckPlaces.map((p) => p.id), isNot(contains('f-2')));

      // Flag kaldırma: mekan tüm listelerinden çıkarılır
      await tester.tap(
        find.byKey(const ValueKey<String>('flagged-remove-f-1')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Café de Flore'), findsNothing);
      expect(find.text('1 mekan'), findsOneWidget);
      expect(deleteRequests, <String>[
        '/places/lists/list-a/items/f-1',
        '/places/lists/list-b/items/f-1',
      ]);

      // Ön yüze dönüş
      await tester.tap(
        find.byKey(const ValueKey<String>('deck-back-list-flip-to-front')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('swipe-deck-flagged-face')),
        findsNothing,
      );
      expect(find.text('Eyfel Kulesi'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      vm.dispose();
      apiClient.close();
    },
  );

  testWidgets('Flaglenen mekan yoksa boş durum gösterilir', (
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
    expect(find.text('Önerilen mekanlar'), findsOneWidget);
    expect(find.text('1 sonuç'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    vm.dispose();
    apiClient.close();
  });
}
