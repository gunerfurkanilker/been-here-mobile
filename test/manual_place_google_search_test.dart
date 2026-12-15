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
      'DB boşsa soru gösterilir, otomatik Google araması yapılmaz; Ara ile seçili konumlarda aranır ve sonuç eklenebilir',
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

          // Metinli DB araması seçili ülkelerin genelinde yapılır.
          final searchReq = deckRequests.last;
          expect(searchReq.queryParameters['q'], 'Louvre');
          expect(searchReq.queryParameters['cities'], paris.name);
          expect(searchReq.queryParameters['countries'], 'FR');

          // Soru gösterilir, Google araması kendiliğinden başlamaz.
          expect(find.text('Sonuç bulunamadı'), findsOneWidget);
          expect(
            find.text(
              'Keşif listesi ve veritabanında eşleşme yok. Google Haritalar üzerinden arayabilirsin.',
            ),
            findsOneWidget,
          );
          expect(find.text("Google Haritalar'da Ara"), findsOneWidget);
          expect(googleBodies, isEmpty);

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

          // Metin değişince Google sonucu sıfırlanır ve soru yeniden sorulur.
          await tester.enterText(
            find.byKey(const ValueKey<String>('manual-place-search-input')),
            'Orsay',
          );
          await tester.pumpAndSettle();
          expect(find.text('Louvre Müzesi'), findsNothing);
          expect(
            find.byKey(const ValueKey<String>('manual-google-search-prompt')),
            findsOneWidget,
          );
          expect(googleBodies, hasLength(1));

          // 3 karakterden kısa metinde soru gösterilmez.
          await tester.enterText(
            find.byKey(const ValueKey<String>('manual-place-search-input')),
            'Lo',
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('manual-google-search-prompt')),
            findsNothing,
          );
          expect(find.text('Sonuç bulunamadı'), findsOneWidget);

          await tester.pumpWidget(const SizedBox.shrink());
          vm.dispose();
          apiClient.close();
        }
      },
    );
  });
}
