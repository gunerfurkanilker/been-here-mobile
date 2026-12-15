import 'dart:async';
import 'dart:convert';

import 'package:been_here_mobile/data/services/been_here_api_client.dart';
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

Map<String, dynamic> _place(String id, String name, String city) =>
    <String, dynamic>{
      'id': id,
      'name': name,
      'country_code': 'FR',
      'country_name': 'Fransa',
      'city': city,
      'photo_urls': <String>[],
      'estimated_duration_minutes': 90,
      'supported_modes': <String>['ORIGINAL_ROUTE'],
    };

void main() {
  group('Elle Mekan Arama — DB yoksa onaylı Google araması', () {
    // Google Places varsayılan olarak askıda; bu grup açık akışı test eder.
    setUp(() => BeenHereApiConfig.googlePlacesEnabled = true);
    tearDown(() => BeenHereApiConfig.googlePlacesEnabled = false);

    test('Google araması seçili şehirlerle sınırlıdır', () {
      final vm = RouteBuilderViewModel();
      final turkey = _country('TR');
      final france = _country('FR');
      final istanbul = turkey.cities.first;
      final paris = france.cities.first;
      vm.toggleCitySelection(istanbul);
      vm.toggleCitySelection(paris);

      expect(
        vm.manualGoogleSearchCountries.map((c) => c.countryCode).toList(),
        <String>['FR', 'TR'],
      );
      expect(
        vm.manualGoogleSearchCities
            .map((c) => '${c.countryCode}:${c.name}')
            .toList(),
        <String>['TR:${istanbul.name}', 'FR:${paris.name}'],
      );
      expect(
        vm.manualGoogleSearchLocationsLabel,
        '${istanbul.name}, ${paris.name}',
      );
      vm.dispose();
    });

    testWidgets(
      'Yazarken yerel süzülür; Daha fazla sonuç gör API isteği atar; sonuç bitince Google seçeneği çıkar ve sonuç eklenebilir',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(375, 667);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          BeenHereThemeController.instance.setDark();
        });

        for (final isDark in <bool>[true, false]) {
          if (isDark) {
            BeenHereThemeController.instance.setDark();
          } else {
            BeenHereThemeController.instance.setLight();
          }

          final deckRequests = <Uri>[];
          final googleBodies = <Map<String, dynamic>>[];
          Completer<http.Response>? googleCompleter;

          final mockClient = MockClient((http.Request request) async {
            if (request.url.path == '/routes/discovery-deck') {
              deckRequests.add(request.url);
              final q = request.url.queryParameters['q'] ?? '';
              return _json(<String, dynamic>{
                'mode': 'PLACES',
                'items': q.isEmpty
                    ? <Map<String, dynamic>>[
                        _place('db-1', 'Eyfel Kulesi', 'Paris'),
                      ]
                    : <Map<String, dynamic>>[],
                'count': q.isEmpty ? 1 : 0,
              });
            }
            if (request.url.path == '/routes/discovery-deck/google-search') {
              googleBodies.add(
                jsonDecode(request.body) as Map<String, dynamic>,
              );
              googleCompleter = Completer<http.Response>();
              return googleCompleter!.future;
            }
            if (request.url.path == '/routes/deck-travelers') {
              return _json(<String, dynamic>{
                'items': <dynamic>[],
                'count': 0,
              });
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
          final france = _country('FR');
          final paris = france.cities.first;
          vm.toggleCitySelection(paris);
          vm.enterRouteCreationFlow();
          vm.openOriginalRouteSwipeDeck();

          await tester.pumpWidget(
            MaterialApp(
              theme:
                  isDark ? BeenHereTheme.darkTheme : BeenHereTheme.lightTheme,
              home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(
              const ValueKey<String>('swipe-deck-manual-search-button'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey<String>('manual-place-search-input')),
            'Louvre',
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Yazarken API'ye gidilmez; eldeki deste yerel olarak süzülür.
          expect(
            deckRequests.where((u) => u.queryParameters.containsKey('q')),
            isEmpty,
          );
          expect(find.text('Sonuç bulunamadı'), findsOneWidget);
          expect(
            find.byKey(const ValueKey<String>('manual-google-search-button')),
            findsNothing,
          );

          // "Daha fazla sonuç gör" ilgili parametrelerle API'ye gider.
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('manual-search-load-more')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('manual-search-load-more')),
          );
          await tester.pumpAndSettle();
          final searchReq = deckRequests.last;
          expect(searchReq.queryParameters['q'], 'Louvre');
          expect(searchReq.queryParameters['cities'], paris.name);
          expect(searchReq.queryParameters['countries'], 'FR');
          expect(searchReq.queryParameters['sort'], 'HYPE');
          expect(searchReq.queryParameters.containsKey('offset'), isFalse);

          // Sonuç kalmadı: Google seçeneği gösterilir ama kendiliğinden başlamaz.
          expect(
            find.byKey(const ValueKey<String>('manual-search-load-more')),
            findsNothing,
          );
          expect(find.text('Başka sonuç yok'), findsOneWidget);
          expect(find.text("Google Haritalar'da Ara"), findsOneWidget);
          expect(googleBodies, isEmpty);

          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('manual-google-search-button')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('manual-google-search-button')),
          );
          await tester.pump();
          expect(googleBodies.single['q'], 'Louvre');
          expect(googleBodies.single['country_codes'], <dynamic>['FR']);
          expect(googleBodies.single['cities'], <dynamic>[
            <String, dynamic>{'country_code': 'FR', 'name': paris.name},
          ]);

          // Arama sürerken aranan konumlar gösterilir.
          expect(
            find.byKey(
              const ValueKey<String>('manual-google-search-loading'),
            ),
            findsOneWidget,
          );
          expect(
            find.textContaining('Aranan konumlar: '),
            findsOneWidget,
          );
          expect(
            find.textContaining('Aranan konumlar: ${paris.name}'),
            findsOneWidget,
          );

          googleCompleter!.complete(
            _json(<String, dynamic>{
              'mode': 'PLACES',
              'items': <Map<String, dynamic>>[
                _place('g-louvre', 'Louvre Müzesi', 'Paris'),
              ],
              'count': 1,
              'searched_countries': <Map<String, dynamic>>[
                <String, dynamic>{'country_code': 'FR', 'label': 'Fransa'},
              ],
            }),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Louvre Müzesi'), findsOneWidget);
          // v9: Google sonuçları kendi grubunda listelenir.
          expect(
            find.byKey(const ValueKey<String>('search-group-google')),
            findsOneWidget,
          );
          expect(find.text('Google Arama Sonuçları'), findsOneWidget);

          await tester.tap(
            find.byKey(const ValueKey<String>('manual-search-add-g-louvre')),
          );
          await tester.pumpAndSettle();
          expect(
            vm.selectedDeckPlaces.map((p) => p.id),
            contains('g-louvre'),
          );

          // Metin değişince sonuçlar sıfırlanır; yeniden "Daha fazla sonuç gör".
          await tester.enterText(
            find.byKey(const ValueKey<String>('manual-place-search-input')),
            'Orsay',
          );
          await tester.pumpAndSettle();
          expect(find.text('Louvre Müzesi'), findsNothing);
          expect(
            find.byKey(const ValueKey<String>('manual-search-load-more')),
            findsOneWidget,
          );
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('manual-search-load-more')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('manual-search-load-more')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('manual-google-search-prompt')),
            findsOneWidget,
          );
          expect(googleBodies, hasLength(1));

          // 3 karakterden kısa metinde Google seçeneği gösterilmez.
          await tester.enterText(
            find.byKey(const ValueKey<String>('manual-place-search-input')),
            'Lo',
          );
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('manual-search-load-more')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('manual-search-load-more')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('manual-google-search-prompt')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey<String>('manual-search-end')),
            findsOneWidget,
          );
          expect(find.text('Sonuç bulunamadı'), findsNothing);

          await tester.pumpWidget(const SizedBox.shrink());
          vm.dispose();
          apiClient.close();
        }
      },
    );

    test('Daha fazla sonuç gör destede olanları hariç tutar, gelenleri desteye ekler; bitince Google seçeneği açılır', () async {
      final requests = <Uri>[];
      final all = <Map<String, dynamic>>[
        _place('p-1', 'Kule 1', 'Paris'),
        _place('p-2', 'Kule 2', 'Paris'),
      ];
      final mockClient = MockClient((http.Request request) async {
        if (request.url.path == '/routes/discovery-deck') {
          requests.add(request.url);
          final excluded =
              (request.url.queryParameters['exclude_ids'] ?? '').split(',');
          final rest =
              all.where((p) => !excluded.contains(p['id'])).toList();
          return _json(<String, dynamic>{
            'mode': 'PLACES',
            'items': rest.take(1).toList(),
            'count': rest.isEmpty ? 0 : 1,
            'has_more': rest.length > 1,
          });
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

      vm.resetManualSearchForQuery('Kule');
      expect(vm.canLoadMoreManualSearchResults('Kule'), isTrue);
      expect(vm.shouldOfferManualGoogleSearch('Kule'), isFalse);

      await vm.searchDeckPlacesRemote('Kule');
      expect(requests.last.queryParameters['sort'], 'HYPE');
      expect(requests.last.queryParameters['limit'], '20');
      expect(requests.last.queryParameters.containsKey('offset'), isFalse);
      expect(vm.searchCatalogPlaces('Kule').map((p) => p.id), ['p-1']);
      // Gelen mekan deste listesine de eklenir.
      expect(vm.remainingDeckPlaces.map((p) => p.id), ['p-1']);
      expect(vm.canLoadMoreManualSearchResults('Kule'), isTrue);
      expect(vm.shouldOfferManualGoogleSearch('Kule'), isFalse);

      await vm.searchDeckPlacesRemote('Kule');
      expect(requests.last.queryParameters['exclude_ids'], 'p-1');
      expect(
        vm.searchCatalogPlaces('Kule').map((p) => p.id),
        ['p-1', 'p-2'],
      );
      expect(vm.remainingDeckPlaces.map((p) => p.id), ['p-1', 'p-2']);
      expect(vm.canLoadMoreManualSearchResults('Kule'), isFalse);
      expect(vm.isManualSearchExhausted('Kule'), isTrue);
      expect(vm.shouldOfferManualGoogleSearch('Kule'), isTrue);
      // Google Places askıdayken (varsayılan) Google seçeneği hiç çıkmaz.
      BeenHereApiConfig.googlePlacesEnabled = false;
      expect(vm.shouldOfferManualGoogleSearch('Kule'), isFalse);
      BeenHereApiConfig.googlePlacesEnabled = true;

      // Bitmiş aramada tekrar istek atılmaz; metin değişince sıfırlanır.
      await vm.searchDeckPlacesRemote('Kule');
      expect(requests, hasLength(2));
      vm.resetManualSearchForQuery('Kulesi');
      expect(vm.searchCatalogPlaces('Kulesi'), isEmpty);
      expect(vm.canLoadMoreManualSearchResults('Kulesi'), isTrue);

      // Aynı metne dönülüp tekrar istenirse destedekiler yine hariç tutulur:
      // aynı sonuçlar tekrar gelmez.
      vm.resetManualSearchForQuery('Kule');
      await vm.searchDeckPlacesRemote('Kule');
      expect(
        requests.last.queryParameters['exclude_ids']!.split(','),
        containsAll(<String>['p-1', 'p-2']),
      );
      expect(vm.searchCatalogPlaces('Kule'), isEmpty);
      expect(vm.isManualSearchExhausted('Kule'), isTrue);
      expect(vm.remainingDeckPlaces.map((p) => p.id), ['p-1', 'p-2']);

      vm.dispose();
      apiClient.close();
    });
  });
}
