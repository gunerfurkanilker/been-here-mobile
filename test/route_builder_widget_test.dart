import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:calendar_date_picker2/calendar_date_picker2.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:been_here_mobile/data/services/been_here_api_client.dart';
import 'package:been_here_mobile/data/services/geography_api_service.dart';
import 'package:been_here_mobile/data/services/media_api_service.dart';
import 'package:been_here_mobile/data/services/places_api_service.dart';
import 'package:been_here_mobile/data/services/routes_api_service.dart';
import 'package:been_here_mobile/data/stores/geography_store.dart';
import 'package:been_here_mobile/domain/models/geography_models.dart';
import 'package:been_here_mobile/domain/models/route_feed_models.dart';
import 'package:been_here_mobile/ui/core/theme/been_here_theme.dart';
import 'package:been_here_mobile/ui/core/widgets/geography_tree_filter_bar.dart';
import 'package:been_here_mobile/ui/features/route_builder/view_models/route_builder_view_model.dart';
import 'package:been_here_mobile/ui/features/route_builder/views/route_budget_selector_step.dart';
import 'package:been_here_mobile/ui/features/route_builder/views/route_builder_screen.dart';
import 'package:been_here_mobile/ui/features/route_builder/views/route_date_selector_step.dart';
import 'package:been_here_mobile/ui/features/route_builder/views/route_requirements_view.dart';
import 'package:been_here_mobile/ui/features/route_builder/views/route_swipe_deck_screen.dart';

void main() {
  testWidgets(
    'RouteLocationsSelectorBody: Airbnb Click-Focus başlangıç, bayrak bölmeli ülke kartı, şehir slider ve şehir odaklı seçim akışı testi',
    (WidgetTester tester) async {
      final viewModel = RouteBuilderViewModel();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RouteLocationsSelectorBody(viewModel: viewModel),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. GeographyTreeFilterBar kaldırıldı; üstte sade manuel arama kutusu ve 3 kapalı Airbnb kartı görünür
      expect(find.byType(GeographyTreeFilterBar), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('route_builder_manual_search_field')),
        findsOneWidget,
      );
      expect(find.text('Ülke veya şehir ismi ile ara...'), findsOneWidget);
      expect(find.text('Kıtalar'), findsOneWidget);
      expect(find.text('Bölgeler'), findsOneWidget);
      expect(find.text('Ülkeler'), findsOneWidget);
      expect(find.text('Kıta seçin'), findsOneWidget);
      expect(find.text('Önce kıta seçin'), findsOneWidget);
      expect(find.text('Önce bölge seçin'), findsOneWidget);

      // Başlangıçta hiçbir dropdown, filtre çipi, bağımsız sonuç bölümü veya ülke/şehir kartı görünmez
      expect(
        find.byKey(const ValueKey<String>('location-dropdown-continents')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('location-dropdown-regions')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('location-dropdown-countries')),
        findsNothing,
      );
      expect(
        find.byKey(
          const ValueKey<String>('route_builder_independent_results_section'),
        ),
        findsNothing,
      );
      expect(find.text('İspanya'), findsNothing);
      expect(find.text('Sevilla'), findsNothing);

      // 2. Kademeli açılış: Kıtalar -> Avrupa, Bölgeler -> Batı Avrupa, Ülkeler -> İspanya & Türkiye
      await tester.tap(
        find.byKey(const ValueKey<String>('location-focus-header-continents')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('location-dropdown-continents')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('continent-option-europe')),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('location-focus-header-regions')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('location-dropdown-regions')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('region-option-western_europe')),
      );
      await tester.pumpAndSettle();

      // Ülkeler kartı açıldığında henüz ülke seçilmediği için alttaki bağımsız bölüm görünmez
      await tester.tap(
        find.byKey(const ValueKey<String>('location-focus-header-countries')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(
          const ValueKey<String>('route_builder_independent_results_section'),
        ),
        findsNothing,
      );

      // Ülkeler dropdown'ından ES ve TR seç -> 3 filtre tamamlanınca altta bağımsız Ülkeler ve Şehirler açılır
      await tester.tap(
        find.byKey(const ValueKey<String>('location-dropdown-countries')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('country-option-ES')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('country-option-TR')),
      );
      await tester.pumpAndSettle();

      // Ülkeler kartını kapat (3 kart da kapalı!) -> alttaki bağımsız bölüm görünmeye devam eder!
      await tester.tap(
        find.byKey(const ValueKey<String>('location-focus-header-countries')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(
          const ValueKey<String>('route_builder_independent_results_section'),
        ),
        findsOneWidget,
      );
      expect(find.text('İspanya, Türkiye'), findsOneWidget);

      // 3. Ülke Kartı Sol Bayrak Bölmesi (Flag Strip): 90° Sola Döndürülmüş Dikey Bayrak
      expect(find.text('🇪🇸'), findsWidgets);
      expect(find.text('ES'), findsNothing);
      expect(find.byType(RotatedBox), findsWidgets);

      final locationsScrollable = find
          .descendant(
            of: find.byKey(
              const ValueKey<String>('wizard-step-locations-scroll-view'),
            ),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('🇹🇷'),
        260,
        scrollable: locationsScrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('🇹🇷'), findsWidgets);
      expect(find.text('TR'), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('route_builder_manual_search_field')),
        -300,
        scrollable: locationsScrollable,
      );
      await tester.pumpAndSettle();

      // 4. Batı Avrupa ülkeleri ve şehirleri listelenir
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('city-card-ES:Sevilla')),
        200,
        scrollable: locationsScrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('İspanya'), findsOneWidget);
      expect(find.text('Sevilla'), findsOneWidget);
      expect(find.text('Cadiz'), findsOneWidget);
      expect(find.text('Madrid'), findsOneWidget);

      // 5. Şehir seçimi testi: "Sevilla" kartına tıkla
      await tester.tap(
        find.byKey(const ValueKey<String>('city-card-ES:Sevilla')),
      );
      await tester.pumpAndSettle();

      expect(viewModel.selectedCityKeys.contains('ES:Sevilla'), isTrue);
      expect(viewModel.isCountrySelected('ES'), isTrue);
      expect(viewModel.swipeDeckHeaderCitiesLabel, 'Sevilla');

      // İkinci şehir: "Cadiz" kartına da tıkla -> İspanya altında "Sevilla, Cadiz" görünür
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('city-card-ES:Cadiz')),
        180,
        scrollable: locationsScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('city-card-ES:Cadiz')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sevilla, Cadiz'), findsOneWidget);
      expect(viewModel.swipeDeckHeaderCitiesLabel, 'Sevilla, Cadiz');

      // Yukarı çıkıp "Seçimleriniz" akordiyonunu doğrula
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('route_builder_selections_summary')),
        -300,
        scrollable: locationsScrollable,
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('route_builder_selections_summary')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(
                const ValueKey<String>('selected-country-accordion-summary-ES'),
              ),
            )
            .data,
        'Sevilla, Cadiz',
      );
      // Akordiyon varsayılan olarak kapalı başlar -> şehir çipleri henüz görünmez
      expect(
        find.byKey(const ValueKey<String>('selected-city-chip-ES:Sevilla')),
        findsNothing,
      );

      // 6. Şehir odaklı ülke banner tıklaması: İspanya'nın tüm şehirlerini seçer, tekrar tıklayınca temizler
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('country-banner-ES')),
        260,
        scrollable: locationsScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('country-banner-ES')),
      );
      await tester.pumpAndSettle();
      expect(
        viewModel.areAllCitiesInCountrySelected(
          RouteBuilderViewModel.findStaticCountryByCode('ES')!,
        ),
        isTrue,
      );
      expect(viewModel.totalSelectedCityCount, 4);

      await tester.tap(
        find.byKey(const ValueKey<String>('country-banner-ES')),
      );
      await tester.pumpAndSettle();
      expect(viewModel.isCountrySelected('ES'), isFalse);
      expect(viewModel.selectedCityKeys, isEmpty);
      expect(viewModel.swipeDeckHeaderCitiesLabel, 'Konum Seç');
      expect(
        find.byKey(const ValueKey<String>('route_builder_selections_summary')),
        findsNothing,
      );

      // 7. Şehir slider boyutu ve Clip.hardEdge doğrulaması için Sevilla'yı görünür alana getir
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('city-card-ES:Sevilla')),
        200,
        scrollable: locationsScrollable,
      );
      await tester.pumpAndSettle();

      // 7. Şehir slider boyutu ve Clip.hardEdge doğrulaması
      final verticalScrollView = tester.widget<CustomScrollView>(
        find.byKey(const ValueKey<String>('wizard-step-locations-scroll-view')),
      );
      expect(verticalScrollView.clipBehavior, Clip.hardEdge);

      final citiesRowFinder = find.byKey(
        const PageStorageKey<String>('cities-row-ES'),
      );
      expect(citiesRowFinder, findsOneWidget);
      final citiesListView = tester.widget<ListView>(citiesRowFinder);
      expect(citiesListView.clipBehavior, Clip.none);

      final citiesRowSizedBox = tester.widget<SizedBox>(
        find
            .ancestor(of: citiesRowFinder, matching: find.byType(SizedBox))
            .first,
      );
      expect(citiesRowSizedBox.height, 172.0);

      final sevillaCardSizedBox = tester.widget<SizedBox>(
        find
            .ancestor(
              of: find.byKey(const ValueKey<String>('city-card-ES:Sevilla')),
              matching: find.byType(SizedBox),
            )
            .first,
      );
      expect(sevillaCardSizedBox.width, 220.0);

      // 8. clearAllDestinationSelections birim kontrolü
      viewModel.clearAllDestinationSelections();
      expect(viewModel.hasAnyDestinationSelected, isFalse);
      expect(viewModel.selectedCountryCodes, isEmpty);
      expect(viewModel.selectedCityKeys, isEmpty);

      viewModel.dispose();
    },
  );

  group('RouteBuilder - Ortak GeographyTreeFilterBar & BeenHereSearchPanel Testleri', () {
    test(
      'RouteBuilderViewModel: BeenHereSearchFilterController, OR/AND pill filtreleme ve clearAllFilterPills seçimleri korur',
      () {
        final vm = RouteBuilderViewModel();
        final totalCountries = vm.displayedCountries.length;
        expect(totalCountries, 21);
        expect(vm.itemCountUnitLabel, 'Ülke');
        expect(vm.searchContinentsCatalog.length, 5);
        expect(vm.countItemsForContinent(ContinentFilter.europe), 12);
        expect(vm.countItemsForContinent(ContinentFilter.africa), 2);
        expect(vm.countItemsForContinent(ContinentFilter.oceania), 2);

        // Kullanıcı rota için İspanya + Sevilla'yı seçsin
        final espCountry = vm.displayedCountries.firstWhere((c) => c.code == 'ES');
        vm.toggleCitySelection(espCountry.cities.first); // Sevilla
        expect(vm.selectedCountryCodes, {'ES'});
        expect(vm.selectedCityKeys, {'ES:Sevilla'});

        // 1. Kıta/Bölge filtre hapı uygula (Afrika -> MA, ZA)
        vm.applyFilterPills([
          const RouteFeedFilterPill(
            id: 'continent:AFRICA',
            type: RouteFilterPillType.continent,
            label: 'Afrika',
            continent: ContinentFilter.africa,
          ),
        ]);
        expect(vm.displayedCountries.map((c) => c.code).toList(), ['MA', 'ZA']);

        // 2. İkinci konum hapı ekle (Şehir: İzmir -> OR birleşimi ile MA, ZA, TR)
        vm.applyFilterPills([
          ...vm.filterPills,
          const RouteFeedFilterPill(
            id: 'city:izmir',
            type: RouteFilterPillType.city,
            label: 'İzmir',
            cityName: 'İzmir',
            countryCode: 'TR',
          ),
        ]);
        expect(
          vm.displayedCountries.map((c) => c.code).toList(),
          ['TR', 'MA', 'ZA'],
        );
        // Türkiye için yalnızca İzmir şehri gösterilmeli
        final trCountry = vm.displayedCountries.firstWhere((c) => c.code == 'TR');
        expect(
          vm.getDisplayedCitiesForCountry(trCountry).map((c) => c.name).toList(),
          ['İzmir'],
        );

        // 3. Kelime hapı ekle ("Marakeş" -> AND kesişimi ile sadece MA kalır)
        vm.applyFilterPills([
          ...vm.filterPills,
          const RouteFeedFilterPill(
            id: 'keyword:marakeş',
            type: RouteFilterPillType.keyword,
            label: '"Marakeş"',
            keyword: 'Marakeş',
          ),
        ]);
        expect(vm.displayedCountries.map((c) => c.code).toList(), ['MA']);

        // 4. clearAllFilterPills çağrıldığında filtre hapları temizlenir ama rota seçimleri KORUNUR!
        vm.clearAllFilterPills();
        expect(vm.filterPills, isEmpty);
        expect(vm.displayedCountries.length, totalCountries);
        expect(vm.selectedCountryCodes, {'ES'});
        expect(vm.selectedCityKeys, {'ES:Sevilla'});
      },
    );

    testWidgets(
      'RouteLocationsSelectorBody manuel arama istisnası ve kademeli filtre kaldırma seçili rota şehirlerini korur',
      (WidgetTester tester) async {
        final vm = RouteBuilderViewModel();

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(body: RouteLocationsSelectorBody(viewModel: vm)),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Önce manuel arama ile kademeli kilit olmadan İspanya'dan Sevilla ve Cadiz seç
        await tester.enterText(
          find.byKey(const ValueKey<String>('route_builder_manual_search_field')),
          'İspanya',
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('location-focus-card-continents')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('location-focus-card-regions')),
          findsNothing,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('city-card-ES:Sevilla')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('city-card-ES:Cadiz')),
        );
        await tester.pumpAndSettle();
        expect(vm.swipeDeckHeaderCitiesLabel, 'Sevilla, Cadiz');

        // 2. Manuel aramayı 'İzmir' olarak değiştir -> sadece Türkiye & İzmir görünmeli
        await tester.enterText(
          find.byKey(const ValueKey<String>('route_builder_manual_search_field')),
          'İzmir',
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('country-banner-TR')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('city-card-TR:İzmir')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('country-banner-ES')),
          findsNothing,
        );

        // 3. Manuel aramayı X butonuyla temizle -> kademeli kartlar geri gelir, İspanya için
        // otomatik işaretlenen Avrupa / Batı Avrupa / İspanya filtreleri ve seçili şehirler korunur!
        await tester.tap(
          find.byKey(const ValueKey<String>('route_builder_manual_search_clear')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('location-focus-card-continents')),
          findsOneWidget,
        );
        expect(vm.selectedFilterContinentIds, {'europe'});
        expect(vm.selectedFilterRegionIds, {'western_europe'});
        expect(vm.selectedFilterCountryCodes, {'ES'});
        expect(vm.selectedCountryCodes, {'ES'});
        expect(vm.selectedCityKeys, {'ES:Sevilla', 'ES:Cadiz'});
        expect(vm.swipeDeckHeaderCitiesLabel, 'Sevilla, Cadiz');

        // 4. Otomatik işaretlenmiş Avrupa kıtasını çipten kaldır -> alt filtreler temizlenir,
        // seçili rota şehirleri ASLA silinmez!
        await tester.tap(
          find.byKey(const ValueKey<String>('location-focus-header-continents')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('filter-continent-chip-europe')),
        );
        await tester.pumpAndSettle();

        expect(vm.selectedFilterContinentIds, isEmpty);
        expect(vm.selectedFilterRegionIds, isEmpty);
        expect(vm.selectedFilterCountryCodes, isEmpty);
        expect(vm.selectedCountryCodes, {'ES'});
        expect(vm.selectedCityKeys, {'ES:Sevilla', 'ES:Cadiz'});
        expect(vm.swipeDeckHeaderCitiesLabel, 'Sevilla, Cadiz');

        vm.dispose();
      },
    );
  });

  group('RouteBuilderViewModel - GeographyStore DB Entegrasyonu', () {
    GeographyStore buildTestGeographyStore() {
      final payload = <String, dynamic>{
        'lang': 'tr',
        'continents': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'cont-europe',
            'code': 'EUROPE',
            'name': 'Avrupa',
            'default_name': 'Avrupa',
            'name_translations': <String, String>{
              'tr': 'Avrupa',
              'en': 'Europe',
            },
            'image_url': 'https://cdn.beenhere.dev/geo/europe.jpg',
            'places_count': 10,
            'routes_count': 5,
            'regions': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'balkans',
                'uuid': 'reg-balkans-uuid',
                'code': 'balkans',
                'continent_code': 'EUROPE',
                'name': 'Balkanlar',
                'default_name': 'Balkanlar',
                'name_translations': <String, String>{
                  'tr': 'Balkanlar',
                  'en': 'Balkans',
                },
                'image_url': 'https://cdn.beenhere.dev/geo/balkans.jpg',
                'country_codes': <String>['TR'],
                'country_names': <String>['Türkiye'],
                'places_count': 5,
                'routes_count': 3,
              },
            ],
            'countries': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'country-tr',
                'code': 'TR',
                'continent_code': 'EUROPE',
                'name': 'Türkiye',
                'default_name': 'Türkiye',
                'name_translations': <String, String>{
                  'tr': 'Türkiye',
                  'en': 'Turkey',
                },
                'aliases': <String>['Turkiye'],
                'flag_emoji': '🇹🇷',
                'image_url': 'https://cdn.beenhere.dev/geo/tr.jpg',
                'places_count': 5,
                'routes_count': 3,
                'cities': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 'city-izmir',
                    'slug': 'tr:izmir',
                    'country_code': 'TR',
                    'name': 'İzmir',
                    'default_name': 'İzmir',
                    'name_translations': <String, String>{
                      'tr': 'İzmir',
                      'en': 'Izmir',
                    },
                    'image_url': 'https://cdn.beenhere.dev/geo/izmir.jpg',
                    'is_popular': true,
                    'places_count': 3,
                    'routes_count': 2,
                  },
                ],
              },
              <String, dynamic>{
                'id': 'country-it',
                'code': 'IT',
                'continent_code': 'EUROPE',
                'name': 'İtalya',
                'default_name': 'İtalya',
                'name_translations': <String, String>{
                  'tr': 'İtalya',
                  'en': 'Italy',
                },
                'aliases': <String>['Italia'],
                'flag_emoji': '🇮🇹',
                'image_url': 'https://cdn.beenhere.dev/geo/it.jpg',
                'places_count': 5,
                'routes_count': 2,
                'cities': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 'city-rome',
                    'slug': 'it:roma',
                    'country_code': 'IT',
                    'name': 'Roma',
                    'default_name': 'Roma',
                    'name_translations': <String, String>{
                      'tr': 'Roma',
                      'en': 'Rome',
                    },
                    'image_url': 'https://cdn.beenhere.dev/geo/rome.jpg',
                    'is_popular': true,
                    'places_count': 3,
                    'routes_count': 2,
                  },
                  <String, dynamic>{
                    'id': 'city-milano',
                    'slug': 'it:milano',
                    'country_code': 'IT',
                    'name': 'Milano',
                    'default_name': 'Milano',
                    'name_translations': <String, String>{
                      'tr': 'Milano',
                      'en': 'Milan',
                    },
                    'image_url': 'https://cdn.beenhere.dev/geo/milano.jpg',
                    'is_popular': false,
                    'places_count': 2,
                    'routes_count': 0,
                  },
                ],
              },
            ],
          },
        ],
      };

      final client = MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, dynamic>{'success': true, 'data': payload}),
          ),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        ),
      );
      return GeographyStore(
        apiService: GeographyApiService(
          apiClient: BeenHereApiClient(
            baseUrl: 'https://api.beenhere.test',
            client: client,
          ),
        ),
      );
    }

    test('Yüklü GeographyStore ile Balkanlar ve çoklu dil ülke/şehir filtrelemesi çalışır', () async {
      final store = buildTestGeographyStore();
      final vm = RouteBuilderViewModel(geographyStore: store);

      var notifiedCount = 0;
      vm.addListener(() => notifiedCount++);

      // Store yüklenmeden önce statik katalog (21 ülke) kullanılır
      expect(vm.displayedCountries.length, 21);

      await store.ensureLoaded(lang: 'tr');
      expect(notifiedCount, greaterThan(0));

      // DB'den gelen 2 ülke (bölgeye atanmamış IT dahil) listelenmeli
      expect(vm.displayedCountries.map((c) => c.code).toList(), ['TR', 'IT']);
      expect(vm.countItemsForContinent(ContinentFilter.europe), 2);

      // searchContinentsCatalog içinde Balkanlar yer almalı
      final europe = vm.searchContinentsCatalog.firstWhere(
        (c) => c.continent == ContinentFilter.europe,
      );
      final balkans = europe.regions.firstWhere((r) => r.id == 'balkans');
      expect(balkans.name, 'Balkanlar');
      expect(vm.countItemsForRegion(balkans), 1);

      // Çoklu dil önerileri: "Balkans" -> "Balkanlar", "Rome" -> "Roma"
      expect(
        vm.buildSearchSuggestions('Balkans').any(
              (s) =>
                  s.type == RouteSearchSuggestionType.region &&
                  s.title == 'Balkanlar',
            ),
        isTrue,
      );
      expect(
        vm.buildSearchSuggestions('Rome').any(
              (s) =>
                  s.type == RouteSearchSuggestionType.city &&
                  s.title == 'Roma',
            ),
        isTrue,
      );

      // Çoklu dil arama metni: "Rome" yazılınca İtalya -> Roma görünmeli
      vm.updateSearchFilterQuery('Rome');
      expect(vm.displayedCountries.map((c) => c.code).toList(), ['IT']);
      expect(
        vm
            .getDisplayedCitiesForCountry(vm.displayedCountries.first)
            .map((c) => c.name)
            .toList(),
        ['Roma'],
      );

      // Çoklu dil arama metni: "Balkans" yazılınca Balkanlar ülkesi (TR) görünmeli
      vm.updateSearchFilterQuery('Balkans');
      expect(vm.displayedCountries.map((c) => c.code).toList(), ['TR']);
      vm.clearSearchFilter();

      // Kelime hapı ile çoklu dil eşleşmesi ("Italia")
      vm.applyFilterPills([
        const RouteFeedFilterPill(
          id: 'keyword:italia',
          type: RouteFilterPillType.keyword,
          label: '"Italia"',
          keyword: 'Italia',
        ),
      ]);
      expect(vm.displayedCountries.map((c) => c.code).toList(), ['IT']);
      expect(
        vm
            .getDisplayedCitiesForCountry(vm.displayedCountries.first)
            .map((c) => c.name)
            .toList(),
        ['Roma', 'Milano'],
      );

      vm.dispose();
      store.dispose();
    });
  });

  group('RouteBuilder - Adım 2: Tarih Aralığı Seçimi (Sade 2 Modlu Akış)', () {
    final fixedToday = DateTime(2026, 11, 17);

    GeographyStore buildHemisphereStore(List<Map<String, dynamic>> countries) {
      final payload = <String, dynamic>{
        'lang': 'tr',
        'continents': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'cont-sa',
            'code': 'SOUTH_AMERICA',
            'name': 'Güney Amerika',
            'default_name': 'Güney Amerika',
            'name_translations': <String, String>{'tr': 'Güney Amerika'},
            'image_url': '',
            'places_count': 10,
            'routes_count': 5,
            'regions': <Map<String, dynamic>>[],
            'countries': countries,
          },
        ],
      };

      final client = MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, dynamic>{'success': true, 'data': payload}),
          ),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        ),
      );
      return GeographyStore(
        apiService: GeographyApiService(
          apiClient: BeenHereApiClient(
            baseUrl: 'https://api.beenhere.test',
            client: client,
          ),
        ),
      );
    }

    tearDown(() {
      BeenHereThemeController.instance.setDark();
    });

    testWidgets(
      'Yalnızca Esnek Tarihler ve Belirli Tarihler görünür (Mevsimler / ayrı Anlık Gezi kartı yok); Esnek Tarihler doğrudan çalışır',
      (WidgetTester tester) async {
        final vm = RouteBuilderViewModel(clock: () => fixedToday);
        final spain = RouteBuilderViewModel
            .continentsCatalog.first.subRegions.first.countries.first;
        vm.toggleCountrySelection(spain);
        vm.goToStep(RouteWizardStep.dates);

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(
              body: ListenableBuilder(
                listenable: vm,
                builder: (_, _) => RouteDateSelectorStep(viewModel: vm),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Doğrudan 2'li sekme yapısı: yalnızca Esnek Tarihler & Belirli Tarihler
        expect(find.text('Tarih Aralığı Seçimi'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('date-mode-card-flexible')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('date-mode-card-custom')),
          findsOneWidget,
        );
        expect(find.text('Esnek Tarihler'), findsOneWidget);
        expect(find.text('Belirli Tarihler'), findsOneWidget);

        // Mevsimler, ayrı Anlık Gezi kartı ve gereksiz geri oku UI'da yoktur
        expect(
          find.byKey(const ValueKey<String>('date-mode-card-seasons')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('date-mode-card-instant')),
          findsNothing,
        );
        expect(find.text('Mevsimler'), findsNothing);
        expect(find.text('Anlık Gezi'), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('date-subview-back-button')),
          findsNothing,
        );

        // 2. Esnek Tarihler seçicisi doğrudan açıktır
        expect(
          find.byKey(const ValueKey<String>('date-subview-flexible')),
          findsOneWidget,
        );
        expect(find.text('Tek Ay'), findsOneWidget);
        expect(find.text('2 Ay'), findsOneWidget);
        expect(find.text('3 Ay'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('flexible-month-2026-11')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('flexible-month-2027-1')),
          findsOneWidget,
        );

        // Hızlı kısayol: "2 Ay" -> Kasım 2026 - Aralık 2026 + Başlangıç / Bitiş mikro pill'leri + özet bandı
        await tester.tap(
          find.byKey(const ValueKey<String>('flexible-shortcut-2-months')),
        );
        await tester.pumpAndSettle();
        expect(vm.formattedDateSummary, 'Kasım 2026 - Aralık 2026');
        expect(find.text('Başlangıç'), findsOneWidget);
        expect(find.text('Bitiş'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('date-hub-active-summary')),
          findsOneWidget,
        );

        // Temizle butonu ile esnek seçim sıfırlanır
        await tester.tap(
          find.byKey(const ValueKey<String>('flexible-clear-button')),
        );
        await tester.pumpAndSettle();
        expect(vm.flexibleStartMonth, isNull);
        expect(vm.flexibleEndMonth, isNull);
        expect(
          find.byKey(const ValueKey<String>('date-hub-active-summary')),
          findsNothing,
        );

        // Kasım 2026 seç -> tek ay özeti + "Başlangıç" mikro pill'i
        await tester.tap(
          find.byKey(const ValueKey<String>('flexible-month-2026-11')),
        );
        await tester.pumpAndSettle();
        expect(vm.formattedDateSummary, 'Kasım 2026');
        expect(find.text('Kasım 2026'), findsOneWidget);
        expect(find.text('Başlangıç'), findsOneWidget);
        expect(vm.compactDateSummaryLabel, 'Kas');

        // Ocak 2027 seç -> aralık oluşur, başlık ve kompakt özet güncellenir
        await tester.tap(
          find.byKey(const ValueKey<String>('flexible-month-2027-1')),
        );
        await tester.pumpAndSettle();
        expect(vm.formattedDateSummary, 'Kasım 2026 - Ocak 2027');
        expect(find.text('Kasım 2026 - Ocak 2027'), findsOneWidget);
        expect(find.text('Başlangıç'), findsOneWidget);
        expect(find.text('Bitiş'), findsOneWidget);
        expect(vm.compactDateSummaryLabel, 'Kas–Oca');

        // Backend payload doğrulaması
        final payload = vm.datePayload;
        expect(payload.dateMode, 'FLEXIBLE');
        expect(payload.flexiblePeriod, 'Kasım 2026 - Ocak 2027');
        expect(payload.startDate, isNull);
        expect(payload.endDate, isNull);

        // Üst özet bandındaki Temizle butonu seçimi sıfırlar
        await tester.tap(
          find.byKey(const ValueKey<String>('date-hub-clear-button')),
        );
        await tester.pumpAndSettle();
        expect(vm.hasSelectedDateValue, isFalse);

        vm.dispose();
      },
    );

    testWidgets(
      'Belirli Tarihler: geleceğe yönelik aralıkta Anlık Gezi checkbox görünmez, geçmiş günler devre dışı kalır ve Türkçe takvim çalışır',
      (WidgetTester tester) async {
        final vm = RouteBuilderViewModel(clock: () => fixedToday);
        final spain = RouteBuilderViewModel
            .continentsCatalog.first.subRegions.first.countries.first;
        vm.toggleCountrySelection(spain);
        vm.goToStep(RouteWizardStep.dates);

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(
              body: ListenableBuilder(
                listenable: vm,
                builder: (_, _) => RouteDateSelectorStep(viewModel: vm),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('date-mode-card-custom')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('date-subview-specific')),
          findsOneWidget,
        );
        expect(find.byType(CalendarDatePicker2), findsOneWidget);
        expect(find.text('Seçiniz'), findsNWidgets(2));
        expect(find.text('Kasım'), findsOneWidget);
        expect(find.text('2026'), findsOneWidget);
        expect(find.text('Pzt'), findsOneWidget);
        expect(find.text('Paz'), findsOneWidget);
        expect(find.text('November'), findsNothing);

        // Hiç tarih seçilmemişken Anlık Gezi checkbox kesinlikle görünmez
        expect(
          find.byKey(
            const ValueKey<String>('specific-date-instant-trip-checkbox-card'),
          ),
          findsNothing,
        );
        expect(
          find.byKey(
            const ValueKey<String>('specific-date-instant-trip-checkbox'),
          ),
          findsNothing,
        );

        // Geçmiş gün (2026-11-10) tıklandığında seçilmemeli
        final pastDay10 = find.byKey(
          const ValueKey<String>('calendar-day-2026-11-10'),
        );
        await tester.ensureVisible(pastDay10);
        await tester.pumpAndSettle();
        await tester.tap(pastDay10);
        await tester.pumpAndSettle();
        expect(vm.specificDateRange, isNull);

        // Geleceğe yönelik (bugünü kapsamayan) aralık: 20 - 25 Kasım
        final day20 = find.byKey(
          const ValueKey<String>('calendar-day-2026-11-20'),
        );
        final day25 = find.byKey(
          const ValueKey<String>('calendar-day-2026-11-25'),
        );
        await tester.ensureVisible(day20);
        await tester.pumpAndSettle();
        await tester.tap(day20);
        await tester.pumpAndSettle();

        await tester.ensureVisible(day25);
        await tester.pumpAndSettle();
        await tester.tap(day25);
        await tester.pumpAndSettle();

        expect(vm.specificDateRange, isNotNull);
        expect(vm.specificDateRange!.start, DateTime(2026, 11, 20));
        expect(vm.specificDateRange!.end, DateTime(2026, 11, 25));
        expect(find.text('20 Kas 2026'), findsOneWidget);
        expect(find.text('25 Kas 2026'), findsOneWidget);
        expect(find.text('6 Gün'), findsOneWidget);

        // Bugünü kapsamadığı için Anlık Gezi checkbox görünmez ve date_mode CUSTOM_RANGE kalır
        expect(vm.isInstantTripEligible, isFalse);
        expect(vm.isInstantTripEnabled, isFalse);
        expect(vm.datePayload.dateMode, 'CUSTOM_RANGE');
        expect(vm.datePayload.startDate, '2026-11-20');
        expect(vm.datePayload.endDate, '2026-11-25');
        expect(
          find.byKey(
            const ValueKey<String>('specific-date-instant-trip-checkbox-card'),
          ),
          findsNothing,
        );
        expect(find.text('Anlık gezi olarak işaretle'), findsNothing);

        // Türkçe ay seçici modu açılır ve Türkçe kısaltmalar gösterir
        final novemberPicker = find.text('Kasım');
        await tester.ensureVisible(novemberPicker);
        await tester.pumpAndSettle();
        await tester.tap(novemberPicker);
        await tester.pumpAndSettle();
        expect(find.text('Oca'), findsOneWidget);
        expect(find.text('Ara'), findsOneWidget);
        await tester.tap(find.text('Ara'));
        await tester.pumpAndSettle();
        expect(find.text('Aralık'), findsOneWidget);

        vm.dispose();
      },
    );

    testWidgets(
      'Belirli Tarihler: bugünü kapsayan aralıkta Anlık Gezi checkbox görünür, işaretlenince CURRENT_OR_PAST_TRIP olur ve gelecek tarihe geçince otomatik gizlenir',
      (WidgetTester tester) async {
        final vm = RouteBuilderViewModel(clock: () => fixedToday);
        final spain = RouteBuilderViewModel
            .continentsCatalog.first.subRegions.first.countries.first;
        vm.toggleCountrySelection(spain);
        vm.goToStep(RouteWizardStep.dates);

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(
              body: ListenableBuilder(
                listenable: vm,
                builder: (_, _) => RouteDateSelectorStep(viewModel: vm),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('date-mode-card-custom')),
        );
        await tester.pumpAndSettle();

        // 1. "Bugün" kısayoluna tıkla -> [2026-11-17, 2026-11-17] seçilir ve checkbox görünür
        final todayShortcut = find.byKey(
          const ValueKey<String>('specific-shortcut-today'),
        );
        await tester.ensureVisible(todayShortcut);
        await tester.pumpAndSettle();
        await tester.tap(todayShortcut);
        await tester.pumpAndSettle();

        expect(vm.specificDateRange!.start, DateTime(2026, 11, 17));
        expect(vm.specificDateRange!.end, DateTime(2026, 11, 17));
        expect(vm.isInstantTripEligible, isTrue);
        expect(vm.isInstantTripEnabled, isFalse);
        expect(vm.datePayload.dateMode, 'CUSTOM_RANGE');

        final checkboxCardFinder = find.byKey(
          const ValueKey<String>('specific-date-instant-trip-checkbox-card'),
        );
        final checkboxFinder = find.byKey(
          const ValueKey<String>('specific-date-instant-trip-checkbox'),
        );
        await tester.ensureVisible(checkboxCardFinder);
        await tester.pumpAndSettle();

        expect(checkboxCardFinder, findsOneWidget);
        expect(checkboxFinder, findsOneWidget);
        expect(find.text('Anlık gezi olarak işaretle'), findsOneWidget);
        expect(
          find.text(
            'Seçilen tarih aralığı bugüne denk geliyor; rotanı devam eden aktif seyahatin olarak kaydedebilirsin.',
          ),
          findsOneWidget,
        );

        // 2. Checkbox'ı işaretle -> CURRENT_OR_PAST_TRIP
        await tester.tap(checkboxFinder);
        await tester.pumpAndSettle();

        expect(vm.isInstantTripEnabled, isTrue);
        expect(vm.dateMode, RouteDateMode.instantTrip);
        expect(vm.dateMode.labelTr, 'Anlık Gezi');
        expect(vm.hasFixedDateRangeForPlanning, isTrue);
        expect(vm.customDateRange, DateTimeRange(start: fixedToday, end: fixedToday));
        expect(vm.datePayload.dateMode, 'CURRENT_OR_PAST_TRIP');
        expect(vm.datePayload.startDate, '2026-11-17');
        expect(vm.datePayload.endDate, '2026-11-17');

        // 3. "3 Gün" kısayolu ([2026-11-17, 2026-11-19]) yine bugünü kapsar -> işaret korunur ve aralık senkronlanır
        final threeDaysShortcut = find.byKey(
          const ValueKey<String>('specific-shortcut-3-days'),
        );
        await tester.ensureVisible(threeDaysShortcut);
        await tester.pumpAndSettle();
        await tester.tap(threeDaysShortcut);
        await tester.pumpAndSettle();

        expect(vm.isInstantTripEligible, isTrue);
        expect(vm.isInstantTripEnabled, isTrue);
        expect(vm.datePayload.dateMode, 'CURRENT_OR_PAST_TRIP');
        expect(vm.datePayload.startDate, '2026-11-17');
        expect(vm.datePayload.endDate, '2026-11-19');
        expect(find.text('3 Gün'), findsAtLeastNWidgets(1));

        // 4. Kart üzerinden işareti kaldır -> tekrar CUSTOM_RANGE, ancak checkbox görünmeye devam eder
        await tester.ensureVisible(checkboxCardFinder);
        await tester.pumpAndSettle();
        await tester.tap(checkboxCardFinder);
        await tester.pumpAndSettle();

        expect(vm.isInstantTripEligible, isTrue);
        expect(vm.isInstantTripEnabled, isFalse);
        expect(vm.dateMode, RouteDateMode.customRange);
        expect(vm.datePayload.dateMode, 'CUSTOM_RANGE');
        expect(checkboxCardFinder, findsOneWidget);

        // 5. Checkbox'ı tekrar işaretle, sonra takvimden bugünü kapsamayan geleceğe yönelik tarih (20-25 Kasım) seç ->
        // Checkbox otomatik gizlenir ve date_mode otomatik CUSTOM_RANGE olur!
        await tester.tap(checkboxFinder);
        await tester.pumpAndSettle();
        expect(vm.isInstantTripEnabled, isTrue);
        expect(vm.datePayload.dateMode, 'CURRENT_OR_PAST_TRIP');

        final day20 = find.byKey(
          const ValueKey<String>('calendar-day-2026-11-20'),
        );
        final day25 = find.byKey(
          const ValueKey<String>('calendar-day-2026-11-25'),
        );
        await tester.ensureVisible(day20);
        await tester.pumpAndSettle();
        await tester.tap(day20);
        await tester.pumpAndSettle();

        await tester.ensureVisible(day25);
        await tester.pumpAndSettle();
        await tester.tap(day25);
        await tester.pumpAndSettle();

        expect(vm.isInstantTripEligible, isFalse);
        expect(vm.isInstantTripEnabled, isFalse);
        expect(vm.dateMode, RouteDateMode.customRange);
        expect(vm.datePayload.dateMode, 'CUSTOM_RANGE');
        expect(vm.datePayload.startDate, '2026-11-20');
        expect(vm.datePayload.endDate, '2026-11-25');
        expect(checkboxCardFinder, findsNothing);
        expect(checkboxFinder, findsNothing);

        // 6. Temizle butonu ile temizleme + Esnek Tarihler'e geçişte instant flag sıfırlanması
        final clearCalendarBtn = find.byKey(
          const ValueKey<String>('calendar-clear-button'),
        );
        await tester.ensureVisible(clearCalendarBtn);
        await tester.pumpAndSettle();
        await tester.tap(clearCalendarBtn);
        await tester.pumpAndSettle();
        expect(vm.specificDateRange, isNull);
        expect(vm.isInstantTripEligible, isFalse);

        vm.applySpecificDurationShortcut(3);
        vm.setInstantTripEnabled(true);
        expect(vm.isInstantTripEnabled, isTrue);

        await tester.tap(
          find.byKey(const ValueKey<String>('date-mode-card-flexible')),
        );
        await tester.pumpAndSettle();
        expect(vm.isSpecificDateTabActive, isFalse);
        expect(vm.isInstantTripEnabled, isFalse);
        expect(vm.dateMode, RouteDateMode.flexible);

        vm.dispose();
      },
    );

    test(
      'DB uyumlu hemisphere (destinasyona göre otomatik hesaplama) ve selected_seasons/instantTrip ViewModel mantığı backend payload ile korunur',
      () async {
        // 1. Brezilya + Arjantin (Güney Yarım Küre) -> FLEXIBLE / CUSTOM_RANGE / CURRENT_OR_PAST_TRIP modlarında bile hemisphere == 'SOUTHERN'
        final southStore = buildHemisphereStore(<Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'br',
            'code': 'BR',
            'continent_code': 'SOUTH_AMERICA',
            'hemisphere': 'SOUTHERN',
            'name': 'Brezilya',
            'default_name': 'Brezilya',
            'name_translations': <String, String>{'tr': 'Brezilya'},
            'flag_emoji': '🇧🇷',
            'image_url': '',
            'places_count': 1,
            'routes_count': 1,
            'cities': <Map<String, dynamic>>[],
          },
          <String, dynamic>{
            'id': 'ar',
            'code': 'AR',
            'continent_code': 'SOUTH_AMERICA',
            'hemisphere': 'SOUTHERN',
            'name': 'Arjantin',
            'default_name': 'Arjantin',
            'name_translations': <String, String>{'tr': 'Arjantin'},
            'flag_emoji': '🇦🇷',
            'image_url': '',
            'places_count': 1,
            'routes_count': 1,
            'cities': <Map<String, dynamic>>[],
          },
        ]);
        await southStore.ensureLoaded(lang: 'tr');

        final southVm = RouteBuilderViewModel(
          geographyStore: southStore,
          clock: () => fixedToday,
        );
        for (final country in southVm.displayedCountries) {
          southVm.toggleCountrySelection(country);
        }
        expect(southVm.recommendedHemisphere, GeographyHemisphere.southern);
        expect(southVm.selectedHemisphere, GeographyHemisphere.southern);

        // Esnek modda payload'da eski backend alanları gönderilmez
        southVm.applyFlexibleDurationShortcut(2);
        final flexibleCreatePayload = southVm.buildCreateDraftRoutePayload();
        expect(flexibleCreatePayload['date_mode'], 'FLEXIBLE');
        expect(flexibleCreatePayload.containsKey('selected_seasons'), isFalse);
        expect(flexibleCreatePayload.containsKey('hemisphere'), isFalse);
        expect(flexibleCreatePayload.containsKey('source_modes'), isFalse);
        expect(
          flexibleCreatePayload.containsKey('added_country_currencies'),
          isFalse,
        );

        // Belirli tarih + Anlık gezi modunda da obsolete alanlar payload'da yer almaz
        southVm.applySpecificDurationShortcut(3);
        southVm.setInstantTripEnabled(true);
        final instantUpdatePayload = southVm.buildUpdateRoutePayload();
        expect(instantUpdatePayload['date_mode'], 'CURRENT_OR_PAST_TRIP');
        expect(instantUpdatePayload['start_date'], '2026-11-17');
        expect(instantUpdatePayload['end_date'], '2026-11-19');
        expect(instantUpdatePayload.containsKey('selected_seasons'), isFalse);
        expect(instantUpdatePayload.containsKey('hemisphere'), isFalse);
        expect(instantUpdatePayload.containsKey('source_modes'), isFalse);
        expect(
          instantUpdatePayload.containsKey('added_country_currencies'),
          isFalse,
        );

        southVm.dispose();
        southStore.dispose();

        // 2. Türkiye + İtalya -> Kuzey Yarım Küre + DB uyumlu mevsim ve yarım küre API'leri
        final vm = RouteBuilderViewModel(clock: () => fixedToday);
        final allCountries = RouteBuilderViewModel.continentsCatalog
            .expand((c) => c.allCountries)
            .toList(growable: false);
        final turkey = allCountries.firstWhere((c) => c.code == 'TR');
        final italy = allCountries.firstWhere((c) => c.code == 'IT');
        vm.toggleCountrySelection(turkey);
        vm.toggleCitySelection(italy.cities.first);

        expect(vm.recommendedHemisphere, GeographyHemisphere.northern);
        expect(vm.selectedHemisphere, GeographyHemisphere.northern);

        // Belirli tarih modunda date_mode korunur, obsolete alanlar payload'da yer almaz
        vm.setCustomDateRange(
          DateTimeRange(
            start: DateTime(2026, 11, 20),
            end: DateTime(2026, 11, 24),
          ),
        );
        final northCustomPayload = vm.buildCreateDraftRoutePayload();
        expect(northCustomPayload['date_mode'], 'CUSTOM_RANGE');
        expect(northCustomPayload.containsKey('selected_seasons'), isFalse);
        expect(northCustomPayload.containsKey('hemisphere'), isFalse);
        expect(northCustomPayload.containsKey('source_modes'), isFalse);
        expect(
          northCustomPayload.containsKey('added_country_currencies'),
          isFalse,
        );

        // Eski mevsim ve anlık gezi doğrulama yardımcıları ViewModel düzeyinde korunur,
        // ancak update payload'ına obsolete alanlar eklenmez
        vm.toggleSeason(RouteSeason.summer);
        vm.toggleSeason(RouteSeason.spring);
        expect(vm.formattedSelectedSeasonsTitle, 'Yaz ve İlkbahar');
        expect(
          vm.formattedSelectedSeasonRanges,
          'Mart - Mayıs 2027 / Haziran - Ağustos 2027',
        );
        expect(vm.datePayload.dateMode, 'SEASONS');
        final seasonUpdatePayload = vm.buildUpdateRoutePayload();
        expect(seasonUpdatePayload['date_mode'], 'SEASONS');
        expect(seasonUpdatePayload.containsKey('selected_seasons'), isFalse);
        expect(seasonUpdatePayload.containsKey('hemisphere'), isFalse);
        expect(seasonUpdatePayload.containsKey('source_modes'), isFalse);
        expect(
          seasonUpdatePayload.containsKey('added_country_currencies'),
          isFalse,
        );

        vm.setHemisphere(GeographyHemisphere.southern);
        expect(vm.selectedHemisphere, GeographyHemisphere.southern);
        expect(
          vm.formattedSelectedSeasonRanges,
          'Eylül - Kasım 2026 / Aralık 2026 - Şubat 2027',
        );
        final southernOverridePayload = vm.buildUpdateRoutePayload();
        expect(southernOverridePayload.containsKey('selected_seasons'), isFalse);
        expect(southernOverridePayload.containsKey('hemisphere'), isFalse);
        expect(southernOverridePayload.containsKey('source_modes'), isFalse);
        expect(
          southernOverridePayload.containsKey('added_country_currencies'),
          isFalse,
        );

        // Anlık gezi aralık doğrulaması ViewModel düzeyinde korunur
        expect(
          vm.validateAndSetInstantTripRange(
            DateTimeRange(
              start: DateTime(2026, 11, 20),
              end: DateTime(2026, 11, 25),
            ),
          ),
          isFalse,
        );
        expect(
          vm.validateAndSetInstantTripRange(
            DateTimeRange(
              start: DateTime(2026, 11, 15),
              end: DateTime(2026, 11, 20),
            ),
          ),
          isTrue,
        );

        vm.dispose();
      },
    );

    testWidgets(
      'Dark ve Light temalarda 375x667 dar ekranda Esnek, Belirli ve Anlık Gezi checkbox durumları taşma yapmaz',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(375, 667);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final isLight in [false, true]) {
          if (isLight) {
            BeenHereThemeController.instance.setLight();
          } else {
            BeenHereThemeController.instance.setDark();
          }

          final vm = RouteBuilderViewModel(clock: () => fixedToday);
          final spain = RouteBuilderViewModel
              .continentsCatalog.first.subRegions.first.countries.first;
          vm.toggleCountrySelection(spain);
          vm.goToStep(RouteWizardStep.dates);

          await tester.pumpWidget(
            MaterialApp(
              theme: isLight
                  ? BeenHereTheme.lightTheme
                  : BeenHereTheme.darkTheme,
              home: Scaffold(
                body: ListenableBuilder(
                  listenable: vm,
                  builder: (_, _) => RouteDateSelectorStep(viewModel: vm),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // 1. Esnek Tarihler: hızlı dönem seçimi + özet bandı
          await tester.tap(
            find.byKey(const ValueKey<String>('flexible-shortcut-2-months')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // 2. Belirli Tarihler: boş durum
          await tester.tap(
            find.byKey(const ValueKey<String>('date-mode-card-custom')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // 3. Bugünü kapsayan aralık ("3 Gün") -> Anlık Gezi checkbox görünür (işaretsiz & işaretli)
          final threeDaysShortcut = find.byKey(
            const ValueKey<String>('specific-shortcut-3-days'),
          );
          await tester.ensureVisible(threeDaysShortcut);
          await tester.pumpAndSettle();
          await tester.tap(threeDaysShortcut);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final checkboxCard = find.byKey(
            const ValueKey<String>('specific-date-instant-trip-checkbox-card'),
          );
          await tester.ensureVisible(checkboxCard);
          await tester.pumpAndSettle();
          expect(checkboxCard, findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.tap(
            find.byKey(
              const ValueKey<String>('specific-date-instant-trip-checkbox'),
            ),
          );
          await tester.pumpAndSettle();
          expect(vm.isInstantTripEnabled, isTrue);
          expect(tester.takeException(), isNull);

          vm.dispose();
        }
      },
    );
  });

  group('RouteBuilder - Dinamik Ülke & Şehir Görselleri ve Yer Tutucu Asset Testleri', () {
    GeographyStore buildDynamicImageGeographyStore() {
      final payload = <String, dynamic>{
        'lang': 'tr',
        'continents': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'cont-europe',
            'code': 'EUROPE',
            'name': 'Avrupa',
            'default_name': 'Avrupa',
            'name_translations': <String, String>{'tr': 'Avrupa'},
            'image_url': '',
            'places_count': 10,
            'routes_count': 5,
            'regions': <Map<String, dynamic>>[],
            'countries': <Map<String, dynamic>>[
              // 1. Ülke image_url boş, ilk şehirde Unsplash placeholder, ikinci şehirde gerçek URL var ->
              // Ülke ikinci şehrin gerçek fotoğrafını almalı; ilk şehir skyline asset kullanmalı.
              <String, dynamic>{
                'id': 'country-tr',
                'code': 'TR',
                'continent_code': 'EUROPE',
                'name': 'Türkiye',
                'default_name': 'Türkiye',
                'name_translations': <String, String>{'tr': 'Türkiye'},
                'flag_emoji': '🇹🇷',
                'image_url': '',
                'places_count': 5,
                'routes_count': 2,
                'cities': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 'city-ankara',
                    'slug': 'tr:ankara',
                    'country_code': 'TR',
                    'name': 'Ankara',
                    'default_name': 'Ankara',
                    'name_translations': <String, String>{'tr': 'Ankara'},
                    'image_url':
                        'https://images.unsplash.com/photo-1569383746724-6f1b882b8f46?auto=format&fit=crop&w=600&q=80',
                    'is_popular': true,
                    'places_count': 2,
                    'routes_count': 1,
                  },
                  <String, dynamic>{
                    'id': 'city-izmir',
                    'slug': 'tr:izmir',
                    'country_code': 'TR',
                    'name': 'İzmir',
                    'default_name': 'İzmir',
                    'name_translations': <String, String>{'tr': 'İzmir'},
                    'image_url': 'https://cdn.beenhere.dev/geo/izmir-real.jpg',
                    'is_popular': true,
                    'places_count': 3,
                    'routes_count': 1,
                  },
                  <String, dynamic>{
                    'id': 'city-bursa',
                    'slug': 'tr:bursa',
                    'country_code': 'TR',
                    'name': 'Bursa',
                    'default_name': 'Bursa',
                    'name_translations': <String, String>{'tr': 'Bursa'},
                    'image_url': null,
                    'is_popular': false,
                    'places_count': 1,
                    'routes_count': 0,
                  },
                ],
              },
              // 2. Hem ülke hem şehirleri fotoğrafsız -> her ikisi de yerel skyline asset kullanmalı.
              <String, dynamic>{
                'id': 'country-gr',
                'code': 'GR',
                'continent_code': 'EUROPE',
                'name': 'Yunanistan',
                'default_name': 'Yunanistan',
                'name_translations': <String, String>{'tr': 'Yunanistan'},
                'flag_emoji': '🇬🇷',
                'image_url': null,
                'places_count': 2,
                'routes_count': 1,
                'cities': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 'city-athens',
                    'slug': 'gr:athens',
                    'country_code': 'GR',
                    'name': 'Atina',
                    'default_name': 'Atina',
                    'name_translations': <String, String>{'tr': 'Atina'},
                    'image_url': '',
                    'is_popular': true,
                    'places_count': 2,
                    'routes_count': 1,
                  },
                ],
              },
            ],
          },
        ],
      };

      final client = MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, dynamic>{'success': true, 'data': payload}),
          ),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        ),
      );
      return GeographyStore(
        apiService: GeographyApiService(
          apiClient: BeenHereApiClient(
            baseUrl: 'https://api.beenhere.test',
            client: client,
          ),
        ),
      );
    }

    String? extractNetworkImageUrl(Image imageWidget) {
      final provider = imageWidget.image;
      if (provider is NetworkImage) {
        return provider.url;
      }
      if (provider is ResizeImage) {
        final inner = provider.imageProvider;
        if (inner is NetworkImage) {
          return inner.url;
        }
      }
      return null;
    }

    String? extractAssetImageName(Image imageWidget) {
      final provider = imageWidget.image;
      if (provider is AssetImage) {
        return provider.assetName;
      }
      if (provider is ResizeImage) {
        final inner = provider.imageProvider;
        if (inner is AssetImage) {
          return inner.assetName;
        }
      }
      return null;
    }

    tearDown(() {
      BeenHereThemeController.instance.setDark();
    });

    test(
      'ViewModel: Statik fallback Unsplash URL içermez ve DB eşlemesi ülke/şehir görsellerini doğru çözer',
      () async {
        // 1. Çevrimdışı statik fallback ülkeleri ve şehirleri Unsplash URL'si taşımaz
        for (final continent in RouteBuilderViewModel.continentsCatalog) {
          for (final country in continent.allCountries) {
            expect(country.imageUrl, isEmpty);
            for (final city in country.cities) {
              expect(city.imageUrl, isEmpty);
            }
          }
        }

        // 2. GeographyStore üzerinden gelen verilerde Unsplash temizlenir ve
        // boş ülke fotoğrafı ilk fotoğraflı şehirden çekilir
        final store = buildDynamicImageGeographyStore();
        final vm = RouteBuilderViewModel(geographyStore: store);
        await store.ensureLoaded(lang: 'tr');

        final tr = vm.displayedCountries.firstWhere((c) => c.code == 'TR');
        expect(tr.imageUrl, 'https://cdn.beenhere.dev/geo/izmir-real.jpg');
        expect(
          tr.cities.firstWhere((c) => c.name == 'Ankara').imageUrl,
          isEmpty,
        );
        expect(
          tr.cities.firstWhere((c) => c.name == 'İzmir').imageUrl,
          'https://cdn.beenhere.dev/geo/izmir-real.jpg',
        );
        expect(
          tr.cities.firstWhere((c) => c.name == 'Bursa').imageUrl,
          isEmpty,
        );

        final gr = vm.displayedCountries.firstWhere((c) => c.code == 'GR');
        expect(gr.imageUrl, isEmpty);
        expect(
          gr.cities.firstWhere((c) => c.name == 'Atina').imageUrl,
          isEmpty,
        );

        vm.dispose();
        store.dispose();
      },
    );

    testWidgets(
      'Fotoğraflı şehir/ülke Image.network, fotoğrafsız şehir/ülke skyline Image.asset kullanır (Dark & Light)',
      (WidgetTester tester) async {
        final store = buildDynamicImageGeographyStore();
        await store.ensureLoaded(lang: 'tr');

        for (final isLight in [false, true]) {
          if (isLight) {
            BeenHereThemeController.instance.setLight();
          } else {
            BeenHereThemeController.instance.setDark();
          }

          final vm = RouteBuilderViewModel(geographyStore: store);
          vm.toggleFilterContinent('europe');
          vm.toggleFilterRegion('europe_all');
          vm.toggleFilterCountry('TR');
          vm.toggleFilterCountry('GR');

          await tester.pumpWidget(
            MaterialApp(
              theme: isLight
                  ? BeenHereTheme.lightTheme
                  : BeenHereTheme.darkTheme,
              home: Scaffold(
                body: RouteLocationsSelectorBody(
                  key: ValueKey<bool>(isLight),
                  viewModel: vm,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // 3 filtrenin tamamı işaretli olduğu için kartlar kapalıyken bile
          // bağımsız Ülkeler ve Şehirler bölümünde TR ve GR görünür!
          expect(
            find.byKey(
              const ValueKey<String>('route_builder_independent_results_section'),
            ),
            findsOneWidget,
          );

          // 1. Fotoğrafı bulunan şehir ("İzmir") gerçek URL ile Image.network çizer
          final izmirStack = find
              .ancestor(
                of: find.text('İzmir'),
                matching: find.byType(Stack),
              )
              .first;
          final izmirImage = tester.widget<Image>(
            find
                .descendant(of: izmirStack, matching: find.byType(Image))
                .first,
          );
          expect(
            extractNetworkImageUrl(izmirImage),
            'https://cdn.beenhere.dev/geo/izmir-real.jpg',
          );

          // 2. Unsplash'tan temizlenen ("Ankara") ve null olan ("Bursa") şehir kartları
          // Image.network açmadan doğrudan yerel skyline Image.asset kullanır
          for (final emptyCityName in ['Ankara', 'Bursa']) {
            final cityStack = find
                .ancestor(
                  of: find.text(emptyCityName),
                  matching: find.byType(Stack),
                )
                .first;
            final cityImage = tester.widget<Image>(
              find
                  .descendant(of: cityStack, matching: find.byType(Image))
                  .first,
            );
            expect(extractNetworkImageUrl(cityImage), isNull);
            expect(
              extractAssetImageName(cityImage),
              RouteBuilderViewModel.cityPlaceholderAsset,
            );
          }

          // 3. Kendi image_url'i boş ama şehirlerinden birinde fotoğraf olan ülke ("Türkiye")
          // arka planında o şehrin fotoğrafını (Image.network) kullanır
          final turkeyBannerStack = find
              .ancestor(
                of: find.text('Türkiye'),
                matching: find.byType(Stack),
              )
              .first;
          final turkeyImage = tester.widget<Image>(
            find
                .descendant(
                  of: turkeyBannerStack,
                  matching: find.byType(Image),
                )
                .first,
          );
          expect(
            extractNetworkImageUrl(turkeyImage),
            'https://cdn.beenhere.dev/geo/izmir-real.jpg',
          );

          // 4. Hem ülkesi hem şehirleri fotoğrafsız olan ("Yunanistan" ve "Atina")
          // yerel skyline Image.asset kullanır
          final imageTestScrollable = find
              .descendant(
                of: find.byKey(
                  const ValueKey<String>('wizard-step-locations-scroll-view'),
                ),
                matching: find.byType(Scrollable),
              )
              .first;
          await tester.scrollUntilVisible(
            find.text('Atina'),
            260,
            scrollable: imageTestScrollable,
          );
          await tester.pumpAndSettle();

          final greeceBannerStack = find
              .ancestor(
                of: find.text('Yunanistan'),
                matching: find.byType(Stack),
              )
              .first;
          final greeceImage = tester.widget<Image>(
            find
                .descendant(
                  of: greeceBannerStack,
                  matching: find.byType(Image),
                )
                .first,
          );
          expect(extractNetworkImageUrl(greeceImage), isNull);
          expect(
            extractAssetImageName(greeceImage),
            RouteBuilderViewModel.cityPlaceholderAsset,
          );

          final athensStack = find
              .ancestor(
                of: find.text('Atina'),
                matching: find.byType(Stack),
              )
              .first;
          final athensImage = tester.widget<Image>(
            find
                .descendant(of: athensStack, matching: find.byType(Image))
                .first,
          );
          expect(extractNetworkImageUrl(athensImage), isNull);
          expect(
            extractAssetImageName(athensImage),
            RouteBuilderViewModel.cityPlaceholderAsset,
          );

          vm.dispose();
        }

        store.dispose();
      },
    );
  });

  group('RouteBuilder - Adım 3: Çoklu Para Birimli Dinamik Bütçe Seçimi', () {
    BuilderCountryCatalogItem findCatalogCountry(String code) {
      for (final continent in RouteBuilderViewModel.continentsCatalog) {
        for (final country in continent.allCountries) {
          if (country.code == code) return country;
        }
      }
      throw StateError('Country not found: $code');
    }

    test('ViewModel: Varsayılan 0-Sınırsız, ülke para birimi tekilleştirme, çift yönlü kur dönüşümü ve sınırsız üst tutar desteği', () async {
      final viewModel = RouteBuilderViewModel();
      addTearDown(viewModel.dispose);

      // Varsayılan değerler: TRY birincil, USD ikincil, 0 – Sınırsız (ucu açık), eklenen döviz boş
      expect(viewModel.isBudgetEnabled, isTrue);
      expect(viewModel.userCurrencyCode, 'TRY');
      expect(viewModel.secondaryCurrencyCode, 'USD');
      expect(viewModel.minBudget, 0);
      expect(viewModel.maxBudget, isNull);
      expect(viewModel.isMaxBudgetOpenEnded, isTrue);
      expect(viewModel.addedCountryCurrencies, isEmpty);
      expect(viewModel.formattedBudgetSummary, '₺0 – Sınırsız');

      final defaultUsdRange = viewModel.budgetAmountForCurrency('USD');
      expect(defaultUsdRange.min, 0);
      expect(defaultUsdRange.max, isNull);

      // Ucu açık modda sadece Min artırılınca üst sınır ucu açık (null) kalmaya devam eder
      viewModel.updateBudgetRangeForCurrency(
        currencyCode: 'TRY',
        minAmount: 15000,
      );
      expect(viewModel.minBudget, 15000);
      expect(viewModel.maxBudget, isNull);
      expect(viewModel.isMaxBudgetOpenEnded, isTrue);
      expect(viewModel.formattedBudgetSummary, r'₺15.000+ ($435+)');

      // İspanya (ES) + Fransa (FR) + Tayland (TH) + Türkiye (TR) seçelim
      final es = findCatalogCountry('ES');
      final fr = findCatalogCountry('FR');
      final th = findCatalogCountry('TH');
      final tr = findCatalogCountry('TR');

      expect(es.currencyCode, 'EUR');
      expect(es.currencySymbol, '€');
      expect(th.currencyCode, 'THB');
      expect(th.currencySymbol, '฿');

      viewModel.toggleCountrySelection(tr);
      viewModel.toggleCountrySelection(es);
      viewModel.toggleCountrySelection(fr);
      viewModel.toggleCountrySelection(th);

      // TRY hariç ve ES+FR tek EUR altında birleşmiş olmalı
      final available = viewModel.availableSelectedCountryCurrencies;
      expect(available.map((e) => e.code).toList(), ['EUR', 'THB']);
      final eurOption = available.firstWhere((e) => e.code == 'EUR');
      expect(eurOption.symbol, '€');
      expect(eurOption.countryNames, ['İspanya', 'Fransa']);
      expect(eurOption.flagEmojis, ['🇪🇸', '🇫🇷']);

      // Varsayılan olarak eklenen ülke para birimleri yine boştur
      expect(viewModel.addedCountryCurrencies, isEmpty);

      // THB ekle -> listede görünür; clearAllDestinationSelections() eklenen dövizleri de sıfırlar
      viewModel.addCountryCurrency('THB');
      expect(viewModel.addedCountryCurrencies.map((e) => e.code), ['THB']);

      // USD üzerinden somut aralık güncelleme: $1000 min, $2000 max -> TRY ve THB canlı güncellenir
      viewModel.updateBudgetRangeForCurrency(
        currencyCode: 'USD',
        minAmount: 1000,
        maxAmount: 2000,
      );
      expect(viewModel.minBudget, closeTo(34500, 0.01));
      expect(viewModel.maxBudget, closeTo(69000, 0.01));
      expect(viewModel.isMaxBudgetOpenEnded, isFalse);
      expect(
        viewModel.formattedBudgetSummary,
        r'₺34.500 – ₺69.000 ($1.000 – $2.000)',
      );
      final thbRange = viewModel.budgetAmountForCurrency('THB');
      expect(thbRange.min, closeTo(34800, 0.1));
      expect(thbRange.max, closeTo(69600, 0.1));

      // Yüksek manuel tutar: 250.000 TRY -> üst sınır engeli olmadan kabul edilir ve dövizlere çevrilir
      viewModel.updateBudgetRangeForCurrency(
        currencyCode: 'TRY',
        maxAmount: 250000,
      );
      expect(viewModel.maxBudget, 250000);
      expect(viewModel.budgetAmountForCurrency('USD').max, closeTo(7246.38, 0.1));
      expect(viewModel.budgetAmountForCurrency('THB').max, closeTo(252173.91, 0.1));

      // Somut üst sınır varken min > max dengelenmesi
      viewModel.updateBudgetRangeForCurrency(
        currencyCode: 'TRY',
        minAmount: 320000,
      );
      expect(viewModel.minBudget, 320000);
      expect(viewModel.maxBudget, 320000);

      // clearMaxAmount: true ile tekrar ucu açık (Sınırsız) moda dönüş
      viewModel.updateBudgetRangeForCurrency(
        currencyCode: 'TRY',
        minAmount: 0,
        clearMaxAmount: true,
      );
      expect(viewModel.minBudget, 0);
      expect(viewModel.maxBudget, isNull);
      expect(viewModel.isMaxBudgetOpenEnded, isTrue);
      expect(viewModel.formattedBudgetSummary, '₺0 – Sınırsız');

      // Farklı kullanıcı para birimlerinde 0 – Sınırsız korunur ve yüksek manuel tutar (örn. 1.500.000 ¥) engel olmadan kabul edilir
      viewModel.setUserCurrencyCode('USD');
      expect(viewModel.minBudget, 0);
      expect(viewModel.maxBudget, isNull);
      expect(viewModel.formattedBudgetSummary, r'$0 – Sınırsız');

      viewModel.setUserCurrencyCode('EUR');
      expect(viewModel.minBudget, 0);
      expect(viewModel.maxBudget, isNull);
      expect(viewModel.formattedBudgetSummary, '€0 – Sınırsız');

      viewModel.setUserCurrencyCode('JPY');
      viewModel.updateBudgetRangeForCurrency(
        currencyCode: 'JPY',
        maxAmount: 1500000,
      );
      expect(viewModel.maxBudget, 1500000);
      expect(viewModel.formattedBudgetSummary, contains('¥1.500.000'));

      // TRY'ye geri dön ve kur özeti formatlarını kontrol et
      viewModel.setUserCurrencyCode('TRY');
      expect(viewModel.exchangeRateSummary('USD', 'TRY'), contains('≈'));
      expect(viewModel.exchangeRateSummary('TRY', 'THB'), contains('₺'));

      // Bütçe kapatılınca alt bar etiketi güncellenir
      viewModel.setBudgetEnabled(false);
      expect(viewModel.formattedBudgetSummary, 'Bütçe Sınırı Yok');

      // Tüm konum seçimleri temizlenince eklenen para birimleri de temizlenir
      viewModel.clearAllDestinationSelections();
      expect(viewModel.addedCountryCurrencies, isEmpty);
    });

    test('ViewModel: GeographyStore DB kurları ve ülke para birimi alanları aktarılır', () async {
      final mockClient = MockClient((request) async {
        final payload = <String, dynamic>{
          'version': 1,
          'lang': 'tr',
          'exchange_rates': [
            {
              'code': 'USD',
              'symbol': r'$',
              'name_tr': 'ABD Doları',
              'rate_per_usd': 1.0,
            },
            {
              'code': 'TRY',
              'symbol': '₺',
              'name_tr': 'Türk Lirası',
              'rate_per_usd': 40.0,
            },
            {
              'code': 'THB',
              'symbol': '฿',
              'name_tr': 'Tayland Bahtı',
              'rate_per_usd': 36.0,
            },
          ],
          'continents': [
            {
              'id': 'c-asia',
              'code': 'ASIA',
              'name': 'Asya',
              'default_name': 'Asia',
              'name_translations': {'tr': 'Asya'},
              'image_url': '',
              'regions': [],
              'countries': [
                {
                  'id': 'country-th',
                  'code': 'TH',
                  'continent_code': 'ASIA',
                  'name': 'Tayland',
                  'default_name': 'Thailand',
                  'name_translations': {'tr': 'Tayland'},
                  'aliases': [],
                  'flag_emoji': '🇹🇭',
                  'image_url': '',
                  'places_count': 10,
                  'routes_count': 2,
                  'currency_code': 'THB',
                  'currency_symbol': '฿',
                  'currency_name_tr': 'Tayland Bahtı',
                  'cities': [],
                },
              ],
            },
          ],
        };
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, dynamic>{'success': true, 'data': payload}),
          ),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });

      final store = GeographyStore(
        apiService: GeographyApiService(
          apiClient: BeenHereApiClient(
            baseUrl: 'https://api.beenhere.test',
            client: mockClient,
          ),
        ),
      );
      await store.ensureLoaded(lang: 'tr');

      final vm = RouteBuilderViewModel(geographyStore: store);
      addTearDown(() {
        vm.dispose();
        store.dispose();
      });

      final th = vm.displayedCountries.firstWhere((c) => c.code == 'TH');
      expect(th.currencyCode, 'THB');
      expect(th.currencySymbol, '฿');
      expect(th.currencyNameTr, 'Tayland Bahtı');

      // DB kuru (1 USD = 40 TRY) ile dönüşüm doğrulanır
      vm.updateBudgetRangeForCurrency(
        currencyCode: 'USD',
        minAmount: 100,
        maxAmount: 200,
      );
      expect(vm.minBudget, closeTo(4000, 0.01));
      expect(vm.maxBudget, closeTo(8000, 0.01));
    });

    testWidgets(
      'Widget: TRY ve USD varsayılan görünür, ülke dövizleri gizli başlar, modal ile eklenir ve çift yönlü senkron çalışır',
      (WidgetTester tester) async {
        final viewModel = RouteBuilderViewModel();
        addTearDown(viewModel.dispose);

        // Tayland + İspanya + Fransa seçili iken Bütçe adımına geçelim
        viewModel.toggleCountrySelection(findCatalogCountry('TH'));
        viewModel.toggleCountrySelection(findCatalogCountry('ES'));
        viewModel.toggleCountrySelection(findCatalogCountry('FR'));
        viewModel.goToStep(RouteWizardStep.budget);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListenableBuilder(
                listenable: viewModel,
                builder: (_, _) => RouteBudgetSelectorStep(
                  key: const ValueKey<String>('wizard-step-budget'),
                  viewModel: viewModel,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        Future<void> scrollBudgetTo(Finder target) async {
          final scrollable = find
              .descendant(
                of: find.byKey(const ValueKey<String>('wizard-step-budget')),
                matching: find.byType(Scrollable),
              )
              .first;
          await tester.scrollUntilVisible(
            target,
            180,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();
        }

        // 1. Ayrı üst "Bütçe" başlığı yok; "Bütçe Yok" hapı kartın sağ üst köşesine entegre,
        // bütünleşik kartta TRY ve USD görünür, THB/EUR GİZLİ başlar
        final unifiedCardFinder = find.byKey(
          const ValueKey<String>('budget-unified-card'),
        );
        final noLimitPillFinder = find.byKey(
          const ValueKey<String>('budget-no-limit-pill'),
        );
        expect(find.text('Bütçe'), findsNothing);
        expect(find.text('Bütçe Yok'), findsOneWidget);
        expect(find.byType(Switch), findsNothing);
        expect(find.text('Varsayılan Para Birimin'), findsNothing);
        expect(find.text('Küresel Karşılık'), findsNothing);
        expect(unifiedCardFinder, findsOneWidget);
        expect(
          find.descendant(
            of: unifiedCardFinder,
            matching: noLimitPillFinder,
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('budget-card-TRY')),
            matching: noLimitPillFinder,
          ),
          findsOneWidget,
        );
        final enabledCardRect = tester.getRect(unifiedCardFinder);
        final enabledPillRect = tester.getRect(noLimitPillFinder);
        expect(
          enabledPillRect.center.dx,
          greaterThan(enabledCardRect.center.dx),
        );
        expect(enabledPillRect.top - enabledCardRect.top, lessThan(24));
        expect(find.byKey(const ValueKey<String>('budget-card-TRY')), findsOneWidget);
        expect(find.byKey(const ValueKey<String>('budget-card-USD')), findsOneWidget);
        expect(find.byKey(const ValueKey<String>('budget-card-THB')), findsNothing);
        expect(find.byKey(const ValueKey<String>('budget-card-EUR')), findsNothing);
        expect(find.text('Ekonomik'), findsNothing);
        expect(find.text('Orta'), findsNothing);
        expect(find.text('Konforlu'), findsNothing);
        expect(find.text('Lüks'), findsNothing);

        // Varsayılan 0 – Sınırsız (ucu açık) UI doğrulaması ve RangeSlider olmaması:
        // TRY ve USD Min=0, Maks boş (hint: 'Sınırsız'), ekranda RangeSlider ve uç etiketleri bulunmaz
        expect(find.byType(RangeSlider), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('budget-range-slider')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('budget-slider-min-label')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('budget-slider-max-label')),
          findsNothing,
        );

        final initialTryMin = tester.widget<TextField>(
          find.byKey(const ValueKey<String>('budget-input-TRY-min')),
        );
        final initialTryMax = tester.widget<TextField>(
          find.byKey(const ValueKey<String>('budget-input-TRY-max')),
        );
        final initialUsdMax = tester.widget<TextField>(
          find.byKey(const ValueKey<String>('budget-input-USD-max')),
        );
        expect(initialTryMin.controller?.text, '0');
        expect(initialTryMax.controller?.text, isEmpty);
        expect(initialTryMax.decoration?.hintText, 'Sınırsız');
        expect(initialUsdMax.controller?.text, isEmpty);
        expect(initialUsdMax.decoration?.hintText, 'Sınırsız');
        expect(viewModel.formattedBudgetSummary, '₺0 – Sınırsız');
        expect(viewModel.compactBudgetSummaryLabel, '₺0–Sınırsız');

        // TRY Maks kutusuna somut değer girilince USD Maks canlı güncellenir, silinince tekrar Sınırsız olur
        final initialTryMaxFinder = find.byKey(
          const ValueKey<String>('budget-input-TRY-max'),
        );
        await tester.enterText(initialTryMaxFinder, '50000');
        await tester.pumpAndSettle();
        expect(viewModel.isMaxBudgetOpenEnded, isFalse);
        expect(viewModel.maxBudget, 50000);
        expect(
          tester.widget<TextField>(
            find.byKey(const ValueKey<String>('budget-input-USD-max')),
          ).controller?.text,
          '1.449',
        );

        await tester.enterText(initialTryMaxFinder, '');
        await tester.pumpAndSettle();
        expect(viewModel.isMaxBudgetOpenEnded, isTrue);
        expect(viewModel.maxBudget, isNull);
        expect(
          tester.widget<TextField>(
            find.byKey(const ValueKey<String>('budget-input-TRY-max')),
          ).controller?.text,
          isEmpty,
        );
        expect(
          tester.widget<TextField>(
            find.byKey(const ValueKey<String>('budget-input-USD-max')),
          ).controller?.text,
          isEmpty,
        );

        await scrollBudgetTo(find.text('+ Ülke Para Birimi Ekle'));
        expect(find.text('+ Ülke Para Birimi Ekle'), findsOneWidget);

        // 2. "+ Ülke Para Birimi Ekle" butonuna bas -> seçili ülkelerin dövizleri listelenir (THB & tekil EUR)
        await tester.tap(
          find.byKey(const ValueKey<String>('budget-add-currency-button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('budget-currency-picker-sheet')),
          findsOneWidget,
        );
        expect(find.textContaining('Tayland Bahtı (THB ฿)'), findsOneWidget);
        expect(find.textContaining('Euro (EUR €)'), findsOneWidget);
        expect(find.textContaining('İspanya, Fransa'), findsOneWidget);

        // 3. Tayland Bahtı (THB) seçeneğini ekle -> sheet kapanır ve THB kartı açılır
        await tester.tap(
          find.byKey(const ValueKey<String>('budget-currency-option-THB')),
        );
        await tester.pumpAndSettle();

        await scrollBudgetTo(find.byKey(const ValueKey<String>('budget-card-THB')));
        expect(find.byKey(const ValueKey<String>('budget-card-THB')), findsOneWidget);

        // 4. Çift yönlü dinamik dönüşüm (ucu açıkken Min girilince Maks ucu açık kalır):
        // THB Minimum kutusuna 20000 gir -> TRY ve USD Min kutuları canlı güncellenir, Maks Sınırsız kalır
        final thbMinFinder = find.byKey(
          const ValueKey<String>('budget-input-THB-min'),
        );
        await scrollBudgetTo(thbMinFinder);
        await tester.enterText(thbMinFinder, '20000');
        await tester.pumpAndSettle();

        expect(viewModel.isMaxBudgetOpenEnded, isTrue);
        await scrollBudgetTo(find.byKey(const ValueKey<String>('budget-input-TRY-min')));
        final tryMinField = tester.widget<TextField>(
          find.byKey(const ValueKey<String>('budget-input-TRY-min')),
        );
        expect(tryMinField.controller?.text, '19.828');

        await scrollBudgetTo(find.byKey(const ValueKey<String>('budget-input-USD-min')));
        final usdMinField = tester.widget<TextField>(
          find.byKey(const ValueKey<String>('budget-input-USD-min')),
        );
        expect(usdMinField.controller?.text, '575');

        // USD Maksimum kutusuna 2000 gir -> TRY ve THB Maks kutuları canlı güncellenir
        final usdMaxFinder = find.byKey(
          const ValueKey<String>('budget-input-USD-max'),
        );
        await scrollBudgetTo(usdMaxFinder);
        await tester.enterText(usdMaxFinder, '2000');
        await tester.pumpAndSettle();

        await scrollBudgetTo(find.byKey(const ValueKey<String>('budget-input-TRY-max')));
        final tryMaxField = tester.widget<TextField>(
          find.byKey(const ValueKey<String>('budget-input-TRY-max')),
        );
        expect(tryMaxField.controller?.text, '69.000');

        await scrollBudgetTo(find.byKey(const ValueKey<String>('budget-input-THB-max')));
        final thbMaxField = tester.widget<TextField>(
          find.byKey(const ValueKey<String>('budget-input-THB-max')),
        );
        expect(thbMaxField.controller?.text, '69.600');

        // Yüksek tutar (250000 TRY) elle girildiğinde üst sınır engeli olmadan USD ve THB güncellenir
        final tryMaxFinder = find.byKey(
          const ValueKey<String>('budget-input-TRY-max'),
        );
        await scrollBudgetTo(tryMaxFinder);
        await tester.enterText(tryMaxFinder, '250000');
        await tester.pumpAndSettle();
        expect(viewModel.maxBudget, 250000);
        expect(
          tester.widget<TextField>(
            find.byKey(const ValueKey<String>('budget-input-USD-max')),
          ).controller?.text,
          '7.246',
        );
        await scrollBudgetTo(find.byKey(const ValueKey<String>('budget-input-THB-max')));
        expect(
          tester.widget<TextField>(
            find.byKey(const ValueKey<String>('budget-input-THB-max')),
          ).controller?.text,
          '252.174',
        );

        // Maks kutusu boşaltıldığında tüm para birimleri tekrar Sınırsız (ucu açık) moda döner
        await scrollBudgetTo(tryMaxFinder);
        await tester.enterText(tryMaxFinder, '');
        await tester.pumpAndSettle();
        expect(viewModel.isMaxBudgetOpenEnded, isTrue);
        expect(viewModel.maxBudget, isNull);
        expect(
          tester.widget<TextField>(
            find.byKey(const ValueKey<String>('budget-input-USD-max')),
          ).controller?.text,
          isEmpty,
        );
        await scrollBudgetTo(find.byKey(const ValueKey<String>('budget-input-THB-max')));
        expect(
          tester.widget<TextField>(
            find.byKey(const ValueKey<String>('budget-input-THB-max')),
          ).controller?.text,
          isEmpty,
        );

        // TRY Minimum kutusuna 25000 gir -> USD ve THB Min kutuları canlı güncellenir
        final tryMinFinder = find.byKey(
          const ValueKey<String>('budget-input-TRY-min'),
        );
        await scrollBudgetTo(tryMinFinder);
        await tester.enterText(tryMinFinder, '25000');
        await tester.pumpAndSettle();

        await scrollBudgetTo(find.byKey(const ValueKey<String>('budget-input-USD-min')));
        final usdMinAfterTry = tester.widget<TextField>(
          find.byKey(const ValueKey<String>('budget-input-USD-min')),
        );
        expect(usdMinAfterTry.controller?.text, '725');

        await scrollBudgetTo(find.byKey(const ValueKey<String>('budget-input-THB-min')));
        final thbMinAfterTry = tester.widget<TextField>(
          find.byKey(const ValueKey<String>('budget-input-THB-min')),
        );
        expect(thbMinAfterTry.controller?.text, '25.217');

        // Min kutusu boşaltıldığında 0 olur
        await scrollBudgetTo(tryMinFinder);
        await tester.enterText(tryMinFinder, '');
        await tester.pumpAndSettle();
        expect(viewModel.minBudget, 0);
        expect(viewModel.formattedBudgetSummary, '₺0 – Sınırsız');

        // 5. THB kartını X butonuyla kaldır -> kart kaybolur
        final removeThbFinder = find.byKey(
          const ValueKey<String>('budget-remove-currency-THB'),
        );
        await scrollBudgetTo(removeThbFinder);
        await tester.tap(removeThbFinder);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey<String>('budget-card-THB')), findsNothing);

        // 6. Kartın sağ üst köşesindeki "Bütçe Yok" hapı -> bütçeyi kapatır,
        // kapalı kartın aynı sağ üst köşesinde aktif "Bütçe Yok ✓" gösterir (ekstra ikinci buton yok)
        await tester.drag(
          find.descendant(
            of: find.byKey(const ValueKey<String>('wizard-step-budget')),
            matching: find.byType(ListView),
          ).first,
          const Offset(0, 600),
        );
        await tester.pumpAndSettle();
        final pillRectBeforeDisable = tester.getRect(noLimitPillFinder);
        await tester.tap(noLimitPillFinder);
        await tester.pumpAndSettle();

        final disabledCardFinder = find.byKey(
          const ValueKey<String>('budget-disabled-state-card'),
        );
        expect(viewModel.isBudgetEnabled, isFalse);
        expect(unifiedCardFinder, findsNothing);
        expect(disabledCardFinder, findsOneWidget);
        expect(find.text('Bütçe sınırı belirtilmedi'), findsOneWidget);
        expect(find.text('Bütçe Yok ✓'), findsOneWidget);
        expect(find.text('Bütçe Belirle'), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('budget-enable-cta-button')),
          findsNothing,
        );
        expect(
          find.descendant(
            of: disabledCardFinder,
            matching: noLimitPillFinder,
          ),
          findsOneWidget,
        );
        final disabledCardRect = tester.getRect(disabledCardFinder);
        final disabledPillRect = tester.getRect(noLimitPillFinder);
        expect(
          disabledPillRect.center.dx,
          greaterThan(disabledCardRect.center.dx),
        );
        expect(
          disabledPillRect.top,
          closeTo(pillRectBeforeDisable.top, 1.0),
        );
        expect(
          disabledPillRect.right,
          closeTo(pillRectBeforeDisable.right, 1.0),
        );
        expect(viewModel.formattedBudgetSummary, 'Bütçe Sınırı Yok');
        expect(viewModel.compactBudgetSummaryLabel, 'Bütçe Yok');

        // Aynı sağ üst köşedeki "Bütçe Yok ✓" hapına tekrar dokunulunca bütçe yeniden açılır
        await tester.tap(noLimitPillFinder);
        await tester.pumpAndSettle();
        expect(viewModel.isBudgetEnabled, isTrue);
        expect(disabledCardFinder, findsNothing);
        expect(unifiedCardFinder, findsOneWidget);
        expect(find.text('Bütçe Yok'), findsOneWidget);
        expect(
          find.descendant(
            of: unifiedCardFinder,
            matching: noLimitPillFinder,
          ),
          findsOneWidget,
        );

        // Tekrar kapatıp 4. adıma geçilebildiğini doğrula
        await tester.tap(noLimitPillFinder);
        await tester.pumpAndSettle();
        expect(viewModel.isBudgetEnabled, isFalse);

        // Kapalıyken bile sonraki adıma geçilebilmeli ve kompakt bütçe özeti güncellenmeli
        expect(viewModel.compactBudgetSummaryLabel, 'Bütçe Yok');
        viewModel.goToNextStep();
        expect(viewModel.currentStep, RouteWizardStep.travelers);
      },
    );

    testWidgets(
      'Widget: Dark ve Light temada 375px dar ekranda bütçe adımı ve modal sıfır overflow verir',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(375, 667);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          BeenHereThemeController.instance.setDark();
        });

        for (final isDark in [true, false]) {
          if (isDark) {
            BeenHereThemeController.instance.setDark();
          } else {
            BeenHereThemeController.instance.setLight();
          }

          final viewModel = RouteBuilderViewModel();
          // Yalnızca Türkiye (TRY) seçiliyken modal mesajını ve eklenen döviz kartını test edelim
          viewModel.toggleCountrySelection(findCatalogCountry('TR'));
          viewModel.addCountryCurrency('EUR');
          viewModel.goToStep(RouteWizardStep.budget);

          await tester.pumpWidget(
            MaterialApp(
              theme: isDark
                  ? BeenHereTheme.darkTheme
                  : BeenHereTheme.lightTheme,
              home: Scaffold(
                body: ListenableBuilder(
                  listenable: viewModel,
                  builder: (_, _) => RouteBudgetSelectorStep(
                    key: const ValueKey<String>('wizard-step-budget'),
                    viewModel: viewModel,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final scrollable = find
              .descendant(
                of: find.byKey(const ValueKey<String>('wizard-step-budget')),
                matching: find.byType(Scrollable),
              )
              .first;

          expect(tester.takeException(), isNull);
          expect(find.byType(RangeSlider), findsNothing);
          expect(find.byKey(const ValueKey<String>('budget-card-TRY')), findsOneWidget);

          // Dar ekranda sağ üst köşedeki Bütçe Yok toggle geçişi de sıfır overflow vermeli
          final narrowNoLimitPill = find.byKey(
            const ValueKey<String>('budget-no-limit-pill'),
          );
          await tester.tap(narrowNoLimitPill);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey<String>('budget-disabled-state-card')),
            findsOneWidget,
          );
          await tester.tap(narrowNoLimitPill);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey<String>('budget-unified-card')),
            findsOneWidget,
          );
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey<String>('budget-card-USD')),
            180,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byKey(const ValueKey<String>('budget-card-USD')), findsOneWidget);

          await tester.scrollUntilVisible(
            find.byKey(const ValueKey<String>('budget-card-EUR')),
            180,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byKey(const ValueKey<String>('budget-card-EUR')), findsOneWidget);

          // Modal açılıp TRY/USD bilgilendirme + popüler para birimleri dar ekranda taşma yapmamalı
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey<String>('budget-add-currency-button')),
            180,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('budget-add-currency-button')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.textContaining('zaten TRY / USD kullanıyor'),
            findsOneWidget,
          );

          Navigator.of(
            tester.element(
              find.byKey(const ValueKey<String>('budget-currency-picker-sheet')),
            ),
          ).pop();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          viewModel.dispose();
        }
      },
    );
  });

  group('RouteBuilder - 4. Adım Sonrası 3\'lü Mod Seçimi ve Swipe & Pick (Wireframe 1 & 2) Testleri', () {
    BuilderCountryCatalogItem findCountryByCode(String code) {
      for (final continent in RouteBuilderViewModel.continentsCatalog) {
        for (final subRegion in continent.subRegions) {
          for (final country in subRegion.countries) {
            if (country.code == code) return country;
          }
        }
      }
      throw StateError('Ülke bulunamadı: $code');
    }

    testWidgets(
      'Wireframe 1 & 2: 3\'lü Mod Seçimi, Özel Turlar yönlendirmesi, fotoğraf geçişi, sağa/sola kaydırma, geri al (undo), çoklu filtre, elle arama ve rota önizlemesi akışı',
      (WidgetTester tester) async {
        final viewModel = RouteBuilderViewModel();
        viewModel.toggleCountrySelection(findCountryByCode('GB'));
        viewModel.goToStep(RouteWizardStep.travelers);

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(
              body: RouteBuilderScreen(viewModel: viewModel),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. RouteBuilderScreen doğrudan Swipe & Pick ekranıyla açılır (ara mod seçimi kapısı yoktur)
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-stage-view')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-stage-card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-stage-back-button')),
          findsNothing,
        );

        // Sol üst birleşik başlık ve kontrol butonları doğrulanır
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-filter-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-unified-header-tap')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-header-cities')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-header-meta')),
          findsOneWidget,
        );
        expect(find.text('İngiltere'), findsOneWidget);
        expect(
          find.byKey(
            const ValueKey<String>('swipe-deck-traveler-filter-button'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-manual-search-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-dismissed-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-selected-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-undo-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-preview-button')),
          findsOneWidget,
        );

        // İlk mekan: Big Ben / İngiltere, Londra (alt kategori satırı kaldırıldı)
        expect(find.text('Big Ben'), findsOneWidget);
        expect(find.text('İngiltere, Londra'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('swipe-card-place-categories')),
          findsNothing,
        );
        expect(find.text('Tarihi Yapı, Simge Yapı'), findsNothing);

        // 5. Karta dokunma (Tap) -> ilgili mekanın fotoğrafları arasında geçiş
        //    Fotoğraf metin etiketi (swipe-card-photo-indicator) artık yer almaz.
        expect(
          find.byKey(const ValueKey<String>('swipe-card-photo-indicator')),
          findsNothing,
        );
        expect(find.textContaining('Fotoğraf 1/3'), findsNothing);
        expect(viewModel.currentPhotoIndex, 0);
        expect(
          find.byKey(const ValueKey<String>('place-photo-gb-london-big-ben-0')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey<String>('swipe-deck-stage-card')),
        );
        await tester.pumpAndSettle();
        expect(viewModel.currentPhotoIndex, 1);
        expect(
          find.byKey(const ValueKey<String>('place-photo-gb-london-big-ben-1')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey<String>('swipe-deck-stage-card')),
        );
        await tester.pumpAndSettle();
        expect(viewModel.currentPhotoIndex, 2);
        expect(
          find.byKey(const ValueKey<String>('place-photo-gb-london-big-ben-2')),
          findsOneWidget,
        );

        // 6. Sağa kaydırma eylemi (Swipe Right) -> Seçili mekanlar listesine ekleme
        await tester.drag(
          find.byKey(const ValueKey<String>('swipe-deck-stage-card')),
          const Offset(240, 0),
        );
        await tester.pumpAndSettle();

        expect(viewModel.selectedDeckPlaces.length, 1);
        expect(viewModel.selectedDeckPlaces.first.name, 'Big Ben');
        expect(
          find.byKey(
            const ValueKey<String>(
              'swipe-side-mini-card-selected-gb-london-big-ben',
            ),
          ),
          findsOneWidget,
        );
        // Sıradaki mekana geçilmiş olmalı (Tower Bridge)
        expect(find.text('Tower Bridge'), findsOneWidget);

        // 7. Sola kaydırma eylemi (Swipe Left) -> Seçilmemiş mekanlar listesine ekleme
        await tester.drag(
          find.byKey(const ValueKey<String>('swipe-deck-stage-card')),
          const Offset(-240, 0),
        );
        await tester.pumpAndSettle();

        expect(viewModel.dismissedDeckPlaces.length, 1);
        expect(viewModel.dismissedDeckPlaces.first.name, 'Tower Bridge');
        expect(
          find.byKey(
            const ValueKey<String>(
              'swipe-side-mini-card-dismissed-gb-london-tower-bridge',
            ),
          ),
          findsOneWidget,
        );

        // 8. Sol Alt "Önceki işlemi geri al" (Undo) butonu -> Sola kaydırılan Tower Bridge geri gelir
        await tester.tap(
          find.byKey(const ValueKey<String>('swipe-deck-undo-button')),
        );
        await tester.pumpAndSettle();
        expect(viewModel.dismissedDeckPlaces, isEmpty);
        expect(find.text('Tower Bridge'), findsOneWidget);

        // Tekrar Undo -> Sağa kaydırılan Big Ben geri gelir
        await tester.tap(
          find.byKey(const ValueKey<String>('swipe-deck-undo-button')),
        );
        await tester.pumpAndSettle();
        expect(viewModel.selectedDeckPlaces, isEmpty);
        expect(find.text('Big Ben'), findsOneWidget);

        // Big Ben'i tekrar sağa, Tower Bridge'i sola kaydıralım
        await tester.drag(
          find.byKey(const ValueKey<String>('swipe-deck-stage-card')),
          const Offset(240, 0),
        );
        await tester.pumpAndSettle();
        await tester.drag(
          find.byKey(const ValueKey<String>('swipe-deck-stage-card')),
          const Offset(-240, 0),
        );
        await tester.pumpAndSettle();
        expect(viewModel.selectedDeckPlaces.length, 1);
        expect(viewModel.dismissedDeckPlaces.length, 1);

        // 9. Sol Orta "Seçilmemiş Mekanlar" çekmecesini aç ve Tower Bridge'i Seçili Listeye al
        await tester.tap(
          find.byKey(const ValueKey<String>('swipe-deck-dismissed-button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-dismissed-sheet')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'dismissed-to-selected-gb-london-tower-bridge',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(viewModel.dismissedDeckPlaces, isEmpty);
        expect(viewModel.selectedDeckPlaces.length, 2);
        Navigator.of(
          tester.element(
            find.byKey(const ValueKey<String>('swipe-deck-dismissed-sheet')),
          ),
        ).pop();
        await tester.pumpAndSettle();

        // 10. Sağ Üst "Elle Mekan Arama" çekmecesini aç, "Efes" ara ve seçili listeye ekle
        await tester.tap(
          find.byKey(const ValueKey<String>('swipe-deck-manual-search-button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-manual-search-sheet')),
          findsOneWidget,
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('manual-place-search-input')),
          'Efes',
        );
        await tester.pumpAndSettle();
        expect(find.text('Efes Antik Kenti'), findsOneWidget);

        await tester.tap(
          find.byKey(
            const ValueKey<String>('manual-search-add-tr-izmir-efes'),
          ),
        );
        await tester.pumpAndSettle();
        expect(viewModel.selectedDeckPlaces.length, 3);
        Navigator.of(
          tester.element(
            find.byKey(
              const ValueKey<String>('swipe-deck-manual-search-sheet'),
            ),
          ),
        ).pop();
        await tester.pumpAndSettle();

        // 11. Sol Üst 5 sekmeli "Rota Ayarları" çekmecesini aç ve Kaynak sekmesine geç
        await tester.tap(
          find.byKey(const ValueKey<String>('swipe-deck-filter-button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-route-settings-sheet')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('route-settings-tab-source')),
        );
        await tester.pumpAndSettle();

        // Gezgin Rotaları'nı da çoklu olarak seçelim; alt kategori çipleri artık yer almamalı
        expect(
          find.byKey(const ValueKey<String>('filter-category-Tarihi Yapı')),
          findsNothing,
        );
        expect(find.text('Kategoriler (Çoklu Seçim)'), findsNothing);
        await tester.tap(
          find.byKey(const ValueKey<String>('filter-source-traveler')),
        );
        await tester.pumpAndSettle();
        expect(
          viewModel.activeDeckSourceModes.contains(
            RouteDeckSourceMode.originalRoute,
          ),
          isTrue,
        );
        expect(
          viewModel.activeDeckSourceModes.contains(
            RouteDeckSourceMode.travelerRoutes,
          ),
          isTrue,
        );

        await tester.tap(
          find.byKey(const ValueKey<String>('route-settings-apply-button')),
        );
        await tester.pumpAndSettle();
        expect(
          viewModel.activeDeckFilterSummaryLabel,
          'Özgün Rota + Gezgin Rotaları',
        );

        // 12. Sağ Alt `→` butonuna basınca yeni Günlük Planlama (Day Planning) ekranına geçilir,
        //     sol alttaki `←` ile tekrar Swipe & Pick ekranına dönülebilir
        await tester.tap(
          find.byKey(const ValueKey<String>('swipe-deck-preview-button')),
        );
        await tester.pumpAndSettle();
        expect(viewModel.creationStage, RouteCreationStage.dayPlanning);
        expect(
          find.byKey(const ValueKey<String>('route-day-planning-view')),
          findsOneWidget,
        );
        expect(find.text('Günlük Planlama'), findsOneWidget);
        expect(find.text('Esnek Planlama'), findsOneWidget);
        expect(find.text('Seçtiğin Konumlar'), findsOneWidget);
        expect(find.text('3 / 20'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('day-planning-back-button')),
        );
        await tester.pumpAndSettle();
        expect(viewModel.creationStage, RouteCreationStage.swipeDeck);
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-stage-view')),
          findsOneWidget,
        );

        // 13. Rota Ayarları -> Kaynak sekmesinden "Özel Turlar (Tur Şirketleri) ↗" seçildiğinde
        //     özel yönlendirme ekranına geçilmeli ve geri butonu tekrar Swipe Deck'e döndürmeli
        await tester.tap(
          find.byKey(const ValueKey<String>('swipe-deck-filter-button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('route-settings-tab-source')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('filter-source-private-tours')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('private-tours-redirect-view')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(
            const ValueKey<String>('private-tours-back-to-modes-button'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-stage-view')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Dar ekran (375x667) Dark & Light temada 3\'lü Mod Seçimi ve Swipe & Pick ekranı sıfır overflow verir',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(375, 667);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          BeenHereThemeController.instance.setDark();
        });

        for (final isDark in [true, false]) {
          if (isDark) {
            BeenHereThemeController.instance.setDark();
          } else {
            BeenHereThemeController.instance.setLight();
          }

          final viewModel = RouteBuilderViewModel();
          viewModel.toggleCountrySelection(findCountryByCode('ES'));
          viewModel.goToStep(RouteWizardStep.travelers);
          viewModel.enterRouteCreationFlow();

          await tester.pumpWidget(
            MaterialApp(
              theme: isDark
                  ? BeenHereTheme.darkTheme
                  : BeenHereTheme.lightTheme,
              home: Scaffold(
                body: RouteBuilderScreen(viewModel: viewModel),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Gezgin Rotaları ile Swipe & Pick ekranına geç
          await tester.tap(
            find.byKey(const ValueKey<String>('route-mode-card-traveler')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey<String>('swipe-deck-stage-card')),
            findsOneWidget,
          );

          viewModel.dispose();
        }
      },
    );

    test(
      'GenieEffectGeometry: p=0 tam dikdörtgen, p=0.45 S-eğrisi hunisi, p=1.0 sağ/sol orta 42x42 mini deste emilimi ve tam ayna simetrisi',
      () {
        const Size stageSize = Size(400.0, 800.0);
        const double w = 400.0;
        const double h = 800.0;
        const double dockInset = GenieEffectGeometry.dockEdgeInset; // 14.0
        const double dockSize = GenieEffectGeometry.dockSize; // 42.0
        const double dockTop = h / 2 - dockSize / 2; // 379.0
        const double dockBottom = h / 2 + dockSize / 2; // 421.0

        // 1. p = 0.0 iken sağ/sol fark etmeksizin tam ekran dikdörtgen (0..W, 0..H)
        for (final int dir in <int>[1, -1]) {
          for (final double u in <double>[0.0, 0.25, 0.5, 0.75, 1.0]) {
            final GenieColumnBounds col = GenieEffectGeometry.computeColumnBounds(
              size: stageSize,
              progress: 0.0,
              direction: dir,
              u: u,
            );
            expect(col.x, closeTo(w * u, 0.001));
            expect(col.yTop, closeTo(0.0, 0.001));
            expect(col.yBottom, closeTo(h, 0.001));
            expect(col.height, closeTo(h, 0.001));
          }
        }

        // 2. p = 0.45 sağa çekimde:
        //    - Ön kenar (sağ, u=1.0) sağ orta 42px yüksekliğe daralır
        //    - Arka kenar (sol, u=0.0) belirgin biçimde daha uzundur (gerçek macOS Genie hunisi)
        //    - Orta sütun (u=0.5) S-eğrisi geçişi üzerinde ara yüksekliktedir
        final GenieColumnBounds rightLeadMid =
            GenieEffectGeometry.computeColumnBounds(
          size: stageSize,
          progress: 0.45,
          direction: 1,
          u: 1.0,
        );
        final GenieColumnBounds rightCenterMid =
            GenieEffectGeometry.computeColumnBounds(
          size: stageSize,
          progress: 0.45,
          direction: 1,
          u: 0.5,
        );
        final GenieColumnBounds rightTrailMid =
            GenieEffectGeometry.computeColumnBounds(
          size: stageSize,
          progress: 0.45,
          direction: 1,
          u: 0.0,
        );
        expect(rightLeadMid.x, closeTo(w - dockInset, 0.01));
        expect(rightLeadMid.yTop, closeTo(dockTop, 0.01));
        expect(rightLeadMid.yBottom, closeTo(dockBottom, 0.01));
        expect(rightLeadMid.height, closeTo(dockSize, 0.01));
        expect(rightTrailMid.height, greaterThan(500.0));
        expect(rightCenterMid.height, greaterThan(rightLeadMid.height));
        expect(rightCenterMid.height, lessThan(rightTrailMid.height));

        // 3. p = 1.0 sağa çekimde tüm kart sağ ortadaki 42x42 seçilmiş deste hedefine toplanır
        for (final double u in <double>[0.0, 0.25, 0.5, 0.75, 1.0]) {
          final GenieColumnBounds col = GenieEffectGeometry.computeColumnBounds(
            size: stageSize,
            progress: 1.0,
            direction: 1,
            u: u,
          );
          expect(
            col.x,
            closeTo((w - dockInset - dockSize) + dockSize * u, 0.01),
          );
          expect(col.x, greaterThanOrEqualTo(w - 56.0 - 0.01));
          expect(col.x, lessThanOrEqualTo(w - 14.0 + 0.01));
          expect(col.yTop, closeTo(dockTop, 0.01));
          expect(col.yBottom, closeTo(dockBottom, 0.01));
        }

        final Rect rightEndBounds = GenieEffectGeometry.buildContourPath(
          size: stageSize,
          progress: 1.0,
          direction: 1,
        ).getBounds();
        expect(rightEndBounds.left, closeTo(w - 56.0, 0.05));
        expect(rightEndBounds.right, closeTo(w - 14.0, 0.05));
        expect(rightEndBounds.top, closeTo(dockTop, 0.05));
        expect(rightEndBounds.bottom, closeTo(dockBottom, 0.05));

        // 4. Sola çekimde (direction = -1) birebir ayna simetrisi ile sol orta 42x42 hedefine toplanır
        for (final double u in <double>[0.0, 0.25, 0.5, 0.75, 1.0]) {
          final GenieColumnBounds rightSample =
              GenieEffectGeometry.computeColumnBounds(
            size: stageSize,
            progress: 0.45,
            direction: 1,
            u: u,
          );
          final GenieColumnBounds mirroredLeftSample =
              GenieEffectGeometry.computeColumnBounds(
            size: stageSize,
            progress: 0.45,
            direction: -1,
            u: 1.0 - u,
          );
          expect(mirroredLeftSample.x, closeTo(w - rightSample.x, 0.01));
          expect(mirroredLeftSample.yTop, closeTo(rightSample.yTop, 0.01));
          expect(
            mirroredLeftSample.yBottom,
            closeTo(rightSample.yBottom, 0.01),
          );
        }

        for (final double u in <double>[0.0, 0.25, 0.5, 0.75, 1.0]) {
          final GenieColumnBounds col = GenieEffectGeometry.computeColumnBounds(
            size: stageSize,
            progress: 1.0,
            direction: -1,
            u: u,
          );
          expect(col.x, closeTo(dockInset + dockSize * u, 0.01));
          expect(col.x, greaterThanOrEqualTo(14.0 - 0.01));
          expect(col.x, lessThanOrEqualTo(56.0 + 0.01));
          expect(col.yTop, closeTo(dockTop, 0.01));
          expect(col.yBottom, closeTo(dockBottom, 0.01));
        }

        final Rect leftEndBounds = GenieEffectGeometry.buildContourPath(
          size: stageSize,
          progress: 1.0,
          direction: -1,
        ).getBounds();
        expect(leftEndBounds.left, closeTo(14.0, 0.05));
        expect(leftEndBounds.right, closeTo(56.0, 0.05));
        expect(leftEndBounds.top, closeTo(dockTop, 0.05));
        expect(leftEndBounds.bottom, closeTo(dockBottom, 0.05));

        // 5. GPU buildTransformMatrix:
        //    - p = 0 iken Matrix4.identity()
        //    - p = 0.45 iken 3D perspektif (entry(3,2) != 0) + hedef yönüne kayma
        //    - p = 1.0 iken tam sağ orta [W-56, W-14] veya sol orta [14, 56] 42x42 kutusu
        expect(
          GenieEffectGeometry.buildTransformMatrix(
            size: stageSize,
            progress: 0.0,
            direction: 1,
          ),
          Matrix4.identity(),
        );

        final Matrix4 rightMidMatrix = GenieEffectGeometry.buildTransformMatrix(
          size: stageSize,
          progress: 0.45,
          direction: 1,
        );
        expect(rightMidMatrix, isNot(Matrix4.identity()));
        expect(rightMidMatrix.entry(3, 2).abs(), greaterThan(0.0));

        final Matrix4 rightEndMatrix = GenieEffectGeometry.buildTransformMatrix(
          size: stageSize,
          progress: 1.0,
          direction: 1,
        );
        final Rect rightTransformedRect = MatrixUtils.transformRect(
          rightEndMatrix,
          Offset.zero & stageSize,
        );
        expect(rightTransformedRect.left, closeTo(w - 56.0, 0.1));
        expect(rightTransformedRect.right, closeTo(w - 14.0, 0.1));
        expect(rightTransformedRect.top, closeTo(dockTop, 0.1));
        expect(rightTransformedRect.bottom, closeTo(dockBottom, 0.1));

        final Matrix4 leftEndMatrix = GenieEffectGeometry.buildTransformMatrix(
          size: stageSize,
          progress: 1.0,
          direction: -1,
        );
        final Rect leftTransformedRect = MatrixUtils.transformRect(
          leftEndMatrix,
          Offset.zero & stageSize,
        );
        expect(leftTransformedRect.left, closeTo(14.0, 0.1));
        expect(leftTransformedRect.right, closeTo(56.0, 0.1));
        expect(leftTransformedRect.top, closeTo(dockTop, 0.1));
        expect(leftTransformedRect.bottom, closeTo(dockBottom, 0.1));

        // 6. Yatay damlacık (teardrop) formu:
        //    - p = 0 iken tam dikdörtgen (tipHalfH == H/2)
        //    - p >= 0.55 (0.55 ve 0.90) sağa çekimde:
        //      * Sağ uç (x = W) tam ortada (y = H/2) sivri uç (tipHalfH == 0)
        //      * (W, 0) ve (W, H) köşeleri dışarıda; sol taraf yuvarlak damlacık gövdesi
        //    - p >= 0.55 sola çekimde:
        //      * Tam ayna simetrisi ile sol uç (x = 0) tam ortada (y = H/2) sivri uç
        //      * Sağ taraf yuvarlak damlacık gövdesi
        expect(
          GenieEffectGeometry.computeDropletTipHalfHeight(stageSize, 0.0),
          closeTo(h * 0.5, 0.001),
        );
        expect(
          GenieEffectGeometry.computeDropletTipHalfHeight(stageSize, 0.55),
          closeTo(0.0, 0.001),
        );
        expect(
          GenieEffectGeometry.computeDropletTipHalfHeight(stageSize, 0.90),
          closeTo(0.0, 0.001),
        );

        for (final double p in <double>[0.55, 0.90]) {
          final Path rightDroplet = GenieEffectGeometry.buildSmoothGenieClipPath(
            size: stageSize,
            progress: p,
            direction: 1,
          );
          final Rect rightDropletBounds = rightDroplet.getBounds();
          expect(rightDropletBounds.right, closeTo(w, 0.1));
          expect(rightDropletBounds.left, closeTo(0.0, 0.1));
          // Sivri uç sağ ortada (W, H/2): 2px içeride dolu, üst/altında boş, köşeler dışarıda
          expect(rightDroplet.contains(const Offset(w - 2.0, h * 0.5)), isTrue);
          expect(
            rightDroplet.contains(const Offset(w - 2.0, h * 0.5 - 30.0)),
            isFalse,
          );
          expect(
            rightDroplet.contains(const Offset(w - 2.0, h * 0.5 + 30.0)),
            isFalse,
          );
          expect(rightDroplet.contains(const Offset(w, 0.0)), isFalse);
          expect(rightDroplet.contains(const Offset(w, h)), isFalse);
          // Sol taraf yuvarlak damlacık gövdesi (geniş karın, yuvarlatılmış sol köşeler)
          expect(rightDroplet.contains(const Offset(2.0, h * 0.5)), isTrue);
          expect(
            rightDroplet.contains(const Offset(w * 0.36, h * 0.15)),
            isTrue,
          );
          expect(
            rightDroplet.contains(const Offset(w * 0.36, h * 0.85)),
            isTrue,
          );
          expect(rightDroplet.contains(const Offset(2.0, 2.0)), isFalse);
          expect(rightDroplet.contains(const Offset(2.0, h - 2.0)), isFalse);

          final Path leftDroplet = GenieEffectGeometry.buildSmoothGenieClipPath(
            size: stageSize,
            progress: p,
            direction: -1,
          );
          final Rect leftDropletBounds = leftDroplet.getBounds();
          expect(leftDropletBounds.left, closeTo(0.0, 0.1));
          expect(leftDropletBounds.right, closeTo(w, 0.1));
          // Sivri uç sol ortada (0, H/2): 2px içeride dolu, üst/altında boş, köşeler dışarıda
          expect(leftDroplet.contains(const Offset(2.0, h * 0.5)), isTrue);
          expect(
            leftDroplet.contains(const Offset(2.0, h * 0.5 - 30.0)),
            isFalse,
          );
          expect(
            leftDroplet.contains(const Offset(2.0, h * 0.5 + 30.0)),
            isFalse,
          );
          expect(leftDroplet.contains(const Offset(0.0, 0.0)), isFalse);
          expect(leftDroplet.contains(const Offset(0.0, h)), isFalse);
          // Sağ taraf yuvarlak damlacık gövdesi
          expect(leftDroplet.contains(const Offset(w - 2.0, h * 0.5)), isTrue);
          expect(
            leftDroplet.contains(const Offset(w * 0.64, h * 0.15)),
            isTrue,
          );
          expect(
            leftDroplet.contains(const Offset(w * 0.64, h * 0.85)),
            isTrue,
          );
          expect(leftDroplet.contains(const Offset(w - 2.0, 2.0)), isFalse);
          expect(leftDroplet.contains(const Offset(w - 2.0, h - 2.0)), isFalse);
        }
      },
    );

    testWidgets(
      'Swipe & Pick: 60fps saf GPU yatay damlacık (teardrop) formu, sürükleme sırasında alttan sıradaki mekan gözükmez (akış bitince 0 -> 1 opasiteyle gelir), yeşil/kırmızı parlama ve ikon yok, yan mini desteler gizlenmez ve büyür',
      (WidgetTester tester) async {
        final viewModel = RouteBuilderViewModel();
        viewModel.toggleCountrySelection(findCountryByCode('GB'));
        viewModel.goToStep(RouteWizardStep.travelers);
        viewModel.enterRouteCreationFlow();
        viewModel.openOriginalRouteSwipeDeck();

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(
              body: RouteBuilderScreen(viewModel: viewModel),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final stageViewFinder = find.byKey(
          const ValueKey<String>('swipe-deck-stage-view'),
        );
        final cardFinder = find.byKey(
          const ValueKey<String>('swipe-deck-stage-card'),
        );
        final genieTransformFinder = find.byKey(
          const ValueKey<String>('swipe-deck-genie-transform'),
        );
        final genieClipFinder = find.byKey(
          const ValueKey<String>('swipe-deck-genie-clip'),
        );
        final surfaceFinder = find.byKey(
          const ValueKey<String>('swipe-deck-card-surface'),
        );
        final fadeFinder = find.byKey(
          const ValueKey<String>('swipe-deck-card-fade'),
        );
        final bottomMenuFrostFinder = find.byKey(
          const ValueKey<String>('swipe-deck-bottom-menu-frost'),
        );
        final filterOpacityFinder = find.byKey(
          const ValueKey<String>('swipe-deck-filter-controls-opacity'),
        );
        final searchOpacityFinder = find.byKey(
          const ValueKey<String>('swipe-deck-search-button-opacity'),
        );
        final undoOpacityFinder = find.byKey(
          const ValueKey<String>('swipe-deck-undo-button-opacity'),
        );
        final previewOpacityFinder = find.byKey(
          const ValueKey<String>('swipe-deck-preview-button-opacity'),
        );
        final selectedScaleFinder = find.byKey(
          const ValueKey<String>('swipe-deck-selected-button-scale'),
        );
        final dismissedScaleFinder = find.byKey(
          const ValueKey<String>('swipe-deck-dismissed-button-scale'),
        );

        // SnapshotWidget ve eski Tinder translate/rotate kullanılmaz;
        // saf GPU Transform + ClipPath (GenieFunnelClipper) kullanılır
        expect(find.byType(SnapshotWidget), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-genie-snapshot')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-card-rotation')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-card-translate')),
          findsNothing,
        );
        expect(genieTransformFinder, findsOneWidget);
        expect(genieClipFinder, findsOneWidget);

        // Seçilenler / Seçilmeyenler destelerinde gizleme AnimatedOpacity wrapper'ı bulunmaz;
        // hiç mekan yokken her iki tarafta yarı saydam 42x42 boş kart yuvası görünür (bordersız, sayısız)
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-selected-button-opacity')),
          findsNothing,
        );
        expect(
          find.byKey(
            const ValueKey<String>('swipe-deck-dismissed-button-opacity'),
          ),
          findsNothing,
        );
        final selectedEmptySlotFinder = find.byKey(
          const ValueKey<String>('swipe-side-empty-slot-selected'),
        );
        final dismissedEmptySlotFinder = find.byKey(
          const ValueKey<String>('swipe-side-empty-slot-dismissed'),
        );
        expect(selectedEmptySlotFinder, findsOneWidget);
        expect(dismissedEmptySlotFinder, findsOneWidget);

        for (final slotFinder in <Finder>[
          selectedEmptySlotFinder,
          dismissedEmptySlotFinder,
        ]) {
          final slotRect = tester.getRect(slotFinder);
          expect(slotRect.width, closeTo(42.0, 0.1));
          expect(slotRect.height, closeTo(42.0, 0.1));

          // 1. Eşmerkezli 3.2px parlak metalik gümüş halka (CustomPaint + LinearGradient)
          final customPaintFinder = find.descendant(
            of: slotFinder,
            matching: find.byType(CustomPaint),
          );
          expect(customPaintFinder, findsOneWidget);
          final customPaint = tester.widget<CustomPaint>(customPaintFinder);
          final bezelPainter =
              customPaint.foregroundPainter! as ConcentricSilverBezelPainter;
          expect(bezelPainter.outerRadius, closeTo(13.0, 0.001));
          expect(bezelPainter.bezelThickness, closeTo(3.2, 0.001));
          expect(bezelPainter.innerRadius, closeTo(9.8, 0.001));
          expect(bezelPainter.silverGradient.colors.length, greaterThanOrEqualTo(4));

          // 2. Her 4 kenarda eşit 3.2px boşluk (Padding) ve 9.8px iç yarıçap (ClipRRect)
          final slotPadding = tester.widget<Padding>(
            find.descendant(of: slotFinder, matching: find.byType(Padding)).first,
          );
          expect(slotPadding.padding, const EdgeInsets.all(3.2));

          final slotClip = tester.widget<ClipRRect>(
            find.descendant(of: slotFinder, matching: find.byType(ClipRRect)),
          );
          expect(slotClip.borderRadius, BorderRadius.circular(9.8));

          // 3. Orta kısımda gerçek şeffaf Liquid Glass (BackdropFilter) ve sıfır ikon/yazı
          expect(
            find.descendant(
              of: slotFinder,
              matching: find.byType(BackdropFilter),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(of: slotFinder, matching: find.byType(Icon)),
            findsNothing,
          );
          expect(
            find.descendant(of: slotFinder, matching: find.byType(Text)),
            findsNothing,
          );
        }
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-selected-count')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-dismissed-count')),
          findsNothing,
        );
        expect(selectedScaleFinder, findsOneWidget);
        expect(dismissedScaleFinder, findsOneWidget);
        expect(
          tester.widget<Transform>(selectedScaleFinder).alignment,
          Alignment.centerRight,
        );
        expect(
          tester.widget<Transform>(dismissedScaleFinder).alignment,
          Alignment.centerLeft,
        );
        expect(
          tester
              .widget<Transform>(selectedScaleFinder)
              .transform
              .getMaxScaleOnAxis(),
          closeTo(1.0, 0.001),
        );
        expect(
          tester
              .widget<Transform>(dismissedScaleFinder)
              .transform
              .getMaxScaleOnAxis(),
          closeTo(1.0, 0.001),
        );

        // Dinlenme halinde GPU matris identity, ClipPath Clip.none ve progress == 0
        expect(
          tester.widget<Transform>(genieTransformFinder).transform,
          Matrix4.identity(),
        );
        final initialClip = tester.widget<ClipPath>(genieClipFinder);
        expect(initialClip.clipBehavior, Clip.none);
        final initialClipper = initialClip.clipper! as GenieFunnelClipper;
        expect(initialClipper.progress, closeTo(0.0, 0.001));
        expect(initialClipper.direction, 0);

        // Kart yüzeyinde yeşil/kırmızı parlama, boxShadow veya renkli border yoktur
        final surfaceDecoration =
            tester.widget<Container>(surfaceFinder).decoration! as BoxDecoration;
        expect(surfaceDecoration.boxShadow, isNull);
        expect(surfaceDecoration.border, isNull);

        // 0. Kart yanlardan boşluksuz tam genişlikte ve sadece alt menü şeridi buzlu
        final stageRect = tester.getRect(stageViewFinder);
        final cardRect = tester.getRect(cardFinder);
        expect(cardRect.left, closeTo(0.0, 0.01));
        expect(cardRect.right, closeTo(stageRect.right, 0.01));
        expect(cardRect.bottom, closeTo(stageRect.bottom, 0.01));

        expect(bottomMenuFrostFinder, findsOneWidget);
        final frostRect = tester.getRect(bottomMenuFrostFinder);
        expect(frostRect.bottom, closeTo(stageRect.bottom, 0.01));
        final shaderMaskFinder = find.descendant(
          of: bottomMenuFrostFinder,
          matching: find.byType(ShaderMask),
        );
        expect(shaderMaskFinder, findsOneWidget);
        expect(
          tester.widget<ShaderMask>(shaderMaskFinder).blendMode,
          BlendMode.dstIn,
        );
        expect(
          find.descendant(
            of: bottomMenuFrostFinder,
            matching: find.byType(ImageFiltered),
          ),
          findsOneWidget,
        );

        // Mekan başlığı ve konumu alt menü alanının üstünde yer alır (alt kategori satırı kaldırıldı)
        expect(
          find.byKey(const ValueKey<String>('swipe-card-place-categories')),
          findsNothing,
        );
        final locationRect = tester.getRect(
          find.byKey(const ValueKey<String>('swipe-card-place-location')),
        );
        expect(
          locationRect.bottom,
          lessThanOrEqualTo(stageRect.bottom - 68.0),
        );

        // Başlangıçta ilk kart (Big Ben) 1.0 opasitede ve çevre butonları görünür (1.0)
        expect(find.text('Big Ben'), findsOneWidget);
        expect(
          tester.widget<FadeTransition>(fadeFinder).opacity.value,
          closeTo(1.0, 0.001),
        );
        expect(
          tester.widget<AnimatedOpacity>(filterOpacityFinder).opacity,
          1.0,
        );
        expect(
          tester.widget<AnimatedOpacity>(searchOpacityFinder).opacity,
          1.0,
        );
        expect(
          tester.widget<AnimatedOpacity>(undoOpacityFinder).opacity,
          1.0,
        );
        expect(
          tester.widget<AnimatedOpacity>(previewOpacityFinder).opacity,
          1.0,
        );

        // =====================================================================
        // 0.5. EŞİK ALTI ÇEKİP BIRAKMA:
        //      Kart ~200ms yumuşak geri dönüş animasyonuyla tam ekrana geri açılır.
        // =====================================================================
        final cancelGesture = await tester.startGesture(
          tester.getCenter(cardFinder),
        );
        await cancelGesture.moveBy(const Offset(20, 0));
        await tester.pump();
        await cancelGesture.moveBy(const Offset(25, 0));
        await tester.pump();

        final clipperBeforeSnapBack =
            tester.widget<ClipPath>(genieClipFinder).clipper!
                as GenieFunnelClipper;
        final double progressBeforeSnapBack = clipperBeforeSnapBack.progress;
        expect(progressBeforeSnapBack, greaterThan(0.05));
        expect(clipperBeforeSnapBack.direction, 1);

        await cancelGesture.up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 90));
        final clipperMidSnapBack =
            tester.widget<ClipPath>(genieClipFinder).clipper!
                as GenieFunnelClipper;
        expect(clipperMidSnapBack.progress, greaterThan(0.0));
        expect(clipperMidSnapBack.progress, lessThan(progressBeforeSnapBack));

        await tester.pumpAndSettle();
        final clipperAfterSnapBack =
            tester.widget<ClipPath>(genieClipFinder).clipper!
                as GenieFunnelClipper;
        expect(clipperAfterSnapBack.progress, closeTo(0.0, 0.001));
        expect(clipperAfterSnapBack.direction, 0);
        expect(
          tester.widget<Transform>(genieTransformFinder).transform,
          Matrix4.identity(),
        );
        expect(find.text('Big Ben'), findsOneWidget);
        expect(viewModel.selectedDeckPlaces, isEmpty);

        // =====================================================================
        // 1. SAĞA ÇEKİM (60fps GPU DAMLACIK -> SAĞ ORTA SEÇİLMİŞ MEKAN DESTESİ):
        //    - Transform + ClipPath (GenieFunnelClipper, sivri uç sağda) aktif
        //    - Yeşil tik / kırmızı X ikonları ÇIKMAZ (findsNothing)
        //    - Yeşil/kırmızı parlama / boxShadow YOK
        //    - Sürükleme ve akış sırasında alttan sıradaki mekan GÖZÜKMEZ (findsNothing)
        //    - Sağ orta Seçilenler destesi gizlenmez ve > 1.15x büyür
        //    - Kategori/Gezgin/Arama/Geri Al/Önizleme butonları gizlenir (opacity: 0.0)
        // =====================================================================
        final rightGesture = await tester.startGesture(
          tester.getCenter(cardFinder),
        );
        await rightGesture.moveBy(const Offset(20, 0));
        await tester.pump();
        await rightGesture.moveBy(const Offset(160, 0));
        await tester.pump();

        // A) Saf GPU Damlacık Transform & ClipPath sağ yönde (+1) aktif;
        //    canlı sürüklemede zarif yarı-damlacık tavanında (0.26) kalır, aşırı büzüşmez
        final rightTransform = tester.widget<Transform>(genieTransformFinder);
        expect(rightTransform.transform, isNot(Matrix4.identity()));
        final rightClip = tester.widget<ClipPath>(genieClipFinder);
        expect(rightClip.clipBehavior, Clip.antiAlias);
        final rightClipper = rightClip.clipper! as GenieFunnelClipper;
        expect(rightClipper.direction, 1);
        final double rightDragProgress = rightClipper.progress;
        expect(rightDragProgress, closeTo(0.26, 0.01));

        // Kart yüzeyinde hala yeşil/kırmızı glow veya border yok
        final rightSurfaceDecoration =
            tester.widget<Container>(surfaceFinder).decoration! as BoxDecoration;
        expect(rightSurfaceDecoration.boxShadow, isNull);
        expect(rightSurfaceDecoration.border, isNull);

        // B) Sürükleme sırasında alttan sıradaki mekan (Tower Bridge) HEMEN GÖZÜKMEZ
        final nextCardFinder = find.byKey(
          const ValueKey<String>('swipe-deck-next-card'),
        );
        expect(nextCardFinder, findsNothing);
        expect(
          find.byKey(const ValueKey<String>('swipe-next-card-place-title')),
          findsNothing,
        );
        expect(find.text('Tower Bridge'), findsNothing);

        // C) Sağa/sola kaydırmada artık tik / X ikonları ÇIKMAZ
        expect(
          find.byKey(const ValueKey<String>('swipe-card-right-check-icon')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-card-left-x-icon')),
          findsNothing,
        );

        // D) Sağ orta Seçilenler destesi GİZLENMEZ ve 1.24x büyür; sol orta 1.0 kalır
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-selected-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-dismissed-button')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<Transform>(selectedScaleFinder)
              .transform
              .getMaxScaleOnAxis(),
          closeTo(1.24, 0.01),
        );
        expect(
          tester
              .widget<Transform>(dismissedScaleFinder)
              .transform
              .getMaxScaleOnAxis(),
          closeTo(1.0, 0.001),
        );

        // E) Diğer çevre butonları (Kategori/Gezgin, Elle Arama, Geri Al, Önizleme) gizlenir
        expect(
          tester.widget<AnimatedOpacity>(filterOpacityFinder).opacity,
          0.0,
        );
        expect(
          tester.widget<AnimatedOpacity>(searchOpacityFinder).opacity,
          0.0,
        );
        expect(
          tester.widget<AnimatedOpacity>(undoOpacityFinder).opacity,
          0.0,
        );
        expect(
          tester.widget<AnimatedOpacity>(previewOpacityFinder).opacity,
          0.0,
        );

        // F) Parmağı bırak -> eşik tamamlandığı için 185ms seri tam animasyon (0.26 -> 1.0)
        //    çalışır; akış sürerken sıradaki mekan HALA gözükmez, bitince 0 -> 1 opasiteyle gelir
        await rightGesture.up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 90));
        final midRightSwipeOutClipper =
            tester.widget<ClipPath>(genieClipFinder).clipper!
                as GenieFunnelClipper;
        expect(midRightSwipeOutClipper.progress, greaterThan(rightDragProgress));
        expect(midRightSwipeOutClipper.progress, lessThan(1.0));
        expect(find.text('Tower Bridge'), findsNothing);

        await tester.pump(const Duration(milliseconds: 110));
        expect(find.text('Tower Bridge'), findsOneWidget);
        final opacityAtNewCardStart =
            tester.widget<FadeTransition>(fadeFinder).opacity.value;
        expect(opacityAtNewCardStart, lessThan(0.25));

        await tester.pump(const Duration(milliseconds: 120));
        final opacityMidFadeIn =
            tester.widget<FadeTransition>(fadeFinder).opacity.value;
        expect(opacityMidFadeIn, greaterThan(opacityAtNewCardStart));
        expect(opacityMidFadeIn, lessThan(1.0));

        await tester.pumpAndSettle();
        expect(
          tester.widget<FadeTransition>(fadeFinder).opacity.value,
          closeTo(1.0, 0.001),
        );
        expect(
          tester.widget<Transform>(genieTransformFinder).transform,
          Matrix4.identity(),
        );
        expect(
          tester
              .widget<Transform>(selectedScaleFinder)
              .transform
              .getMaxScaleOnAxis(),
          closeTo(1.0, 0.001),
        );

        // =====================================================================
        // 2. SOLA ÇEKİM (60fps GPU DAMLACIK -> SOL ORTA SEÇİLMEMİŞ MEKAN DESTESİ):
        //    - Transform + ClipPath (direction == -1, canlı tavan 0.26) aktif
        //    - Sürükleme sırasında alttan sıradaki mekan GÖZÜKMEZ
        //    - Önceden seçilen Big Ben sağ orta mini kartı GİZLENMEZ (görünür kalır)
        //    - Sol orta Seçilmemiş destesi 1.24x büyür; sağ orta 1.0 kalır
        // =====================================================================
        final leftGesture = await tester.startGesture(
          tester.getCenter(cardFinder),
        );
        await leftGesture.moveBy(const Offset(-20, 0));
        await tester.pump();
        await leftGesture.moveBy(const Offset(-160, 0));
        await tester.pump();

        // A) Saf GPU Damlacık Transform & ClipPath sol yönde (-1) canlı tavan 0.26 ile aktif
        expect(
          tester.widget<Transform>(genieTransformFinder).transform,
          isNot(Matrix4.identity()),
        );
        final leftClipper =
            tester.widget<ClipPath>(genieClipFinder).clipper!
                as GenieFunnelClipper;
        expect(leftClipper.direction, -1);
        expect(leftClipper.progress, closeTo(0.26, 0.01));

        // B) Sürükleme sırasında alttan sıradaki mekan gözükmez
        expect(nextCardFinder, findsNothing);

        // C) Tik / X ikonları çıkmaz
        expect(
          find.byKey(const ValueKey<String>('swipe-card-left-x-icon')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-card-right-check-icon')),
          findsNothing,
        );

        // D) Sağ ortadaki Big Ben mini kartı kaydırma sırasında GİZLENMEZ (görünür kalır);
        //    sol orta Seçilmeyenler destesi 1.24x büyür, sağ orta 1.0 kalır
        expect(
          find.byKey(
            const ValueKey<String>(
              'swipe-side-mini-card-selected-gb-london-big-ben',
            ),
          ),
          findsOneWidget,
        );
        expect(
          tester
              .widget<Transform>(dismissedScaleFinder)
              .transform
              .getMaxScaleOnAxis(),
          closeTo(1.24, 0.01),
        );
        expect(
          tester
              .widget<Transform>(selectedScaleFinder)
              .transform
              .getMaxScaleOnAxis(),
          closeTo(1.0, 0.001),
        );

        // E) Diğer çevre butonları gizlenir
        expect(
          tester.widget<AnimatedOpacity>(filterOpacityFinder).opacity,
          0.0,
        );
        expect(
          tester.widget<AnimatedOpacity>(searchOpacityFinder).opacity,
          0.0,
        );
        expect(
          tester.widget<AnimatedOpacity>(undoOpacityFinder).opacity,
          0.0,
        );
        expect(
          tester.widget<AnimatedOpacity>(previewOpacityFinder).opacity,
          0.0,
        );

        // F) Parmağı bırak -> sola Genie emilimi tamamlanır ve sonraki kart 0 -> 1 opasiteyle gelir
        await leftGesture.up();
        await tester.pumpAndSettle();
        expect(
          tester.widget<FadeTransition>(fadeFinder).opacity.value,
          closeTo(1.0, 0.001),
        );
        expect(
          tester
              .widget<Transform>(dismissedScaleFinder)
              .transform
              .getMaxScaleOnAxis(),
          closeTo(1.0, 0.001),
        );
        expect(viewModel.selectedDeckPlaces.length, 1);
        expect(viewModel.dismissedDeckPlaces.length, 1);

        // =====================================================================
        // 3. SEÇİLENLER & GEÇİLENLER KENAR LİSTESİ:
        //    Kart eklendikten sonra yarı saydam boş yuvalar yerini bordersız/sayısız
        //    birbirinin üstüne binen maks. 5 küçük mekan resim kartına bırakır
        // =====================================================================
        expect(selectedEmptySlotFinder, findsNothing);
        expect(dismissedEmptySlotFinder, findsNothing);
        final selectedFirstCardFinder = find.byKey(
          const ValueKey<String>(
            'swipe-side-mini-card-selected-gb-london-big-ben',
          ),
        );
        final dismissedFirstCardFinder = find.byKey(
          const ValueKey<String>(
            'swipe-side-mini-card-dismissed-gb-london-tower-bridge',
          ),
        );
        expect(selectedFirstCardFinder, findsOneWidget);
        expect(dismissedFirstCardFinder, findsOneWidget);

        // Her iki taraftaki küçük kartlarda border olmamalı ve sayı indikatörleri bulunmamalı
        final selectedMiniDecoration = tester
            .widget<Container>(selectedFirstCardFinder)
            .decoration! as BoxDecoration;
        final dismissedMiniDecoration = tester
            .widget<Container>(dismissedFirstCardFinder)
            .decoration! as BoxDecoration;
        expect(selectedMiniDecoration.border, isNull);
        expect(dismissedMiniDecoration.border, isNull);
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-selected-count')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-dismissed-count')),
          findsNothing,
        );

        // Toplam 6 seçili mekan olacak şekilde 5 mekan daha ekleyelim ->
        // Sağ kenarda yukarıdan aşağıya maksimum 5 küçük resim kartı olmalı
        for (int i = 0; i < 5; i++) {
          viewModel.swipeCurrentPlaceRight();
        }
        await tester.pumpAndSettle();

        expect(viewModel.selectedDeckPlaces.length, 6);
        final selectedMiniCardsFinder = find.byWidgetPredicate(
          (widget) =>
              widget.key is ValueKey<String> &&
              (widget.key! as ValueKey<String>)
                  .value
                  .startsWith('swipe-side-mini-card-selected-'),
        );
        expect(selectedMiniCardsFinder, findsNWidgets(5));

        // Küçük kartların yukarıdan aşağıya birbirinin üstüne binerek (overlapping) sıralandığını doğrula
        final firstMiniRect = tester.getRect(selectedMiniCardsFinder.at(0));
        final secondMiniRect = tester.getRect(selectedMiniCardsFinder.at(1));
        expect(firstMiniRect.top, lessThan(secondMiniRect.top));
        // İkinci kart, birinci kartın alt kenarından daha yukarıdan başlar (üst üste biner)
        expect(secondMiniRect.top, lessThan(firstMiniRect.bottom));
        expect(
          secondMiniRect.top - firstMiniRect.top,
          closeTo(22.0, 0.1),
        );
      },
    );

    test(
      'RouteBuilderViewModel: Gezgin filtresi kapsamı (Yerel / Global), seçili ülke yerel gezginleri ve özet getter testleri',
      () {
        final vm = RouteBuilderViewModel();

        // Varsayılan kapsam: Yerel Gezginler
        expect(vm.deckTravelerScope, DeckTravelerScope.local);
        expect(vm.effectiveSelectedCountryCodes, isEmpty);
        expect(vm.selectedLocalCountriesLabel, isEmpty);
        // Seçili ülke yokken localDeckTravelers tüm kataloğu döndürür
        expect(
          vm.localDeckTravelers.length,
          RouteBuilderViewModel.deckTravelersCatalog.length,
        );
        // Geriye uyumlu availableDeckTravelers tüm katalog isimlerini içerir
        expect(
          RouteBuilderViewModel.availableDeckTravelers,
          containsAll(<String>[
            'Oliver Bennett',
            'Charlotte Davies',
            'Furkan Güner',
            'Marco Polo',
          ]),
        );

        // 1. İngiltere (GB) + İspanya'dan şehir (ES:Sevilla) seçelim
        vm.toggleCountrySelection(findCountryByCode('GB'));
        final esCountry = findCountryByCode('ES');
        vm.toggleCitySelection(esCountry.cities.first); // Sevilla

        expect(vm.effectiveSelectedCountryCodes, {'GB', 'ES'});
        expect(vm.selectedLocalCountriesLabel, '🇬🇧 İngiltere, 🇪🇸 İspanya');

        // Yerel gezginler yalnızca GB ve ES kökenli olmalı
        final localNames =
            vm.localDeckTravelers.map((t) => t.displayName).toList();
        expect(
          localNames,
          containsAll(<String>[
            'Oliver Bennett',
            'Charlotte Davies',
            'Elena Morales',
            'Carlos Mendoza',
          ]),
        );
        expect(localNames, isNot(contains('Marco Polo')));
        expect(localNames, isNot(contains('Furkan Güner')));
        expect(vm.displayedDeckTravelers, vm.localDeckTravelers);

        // 2. Global gezginlere geçince uluslararası gezginler de gelir
        vm.setDeckTravelerScope(DeckTravelerScope.global);
        expect(vm.deckTravelerScope, DeckTravelerScope.global);
        final globalNames =
            vm.displayedDeckTravelers.map((t) => t.displayName).toList();
        expect(
          globalNames,
          containsAll(<String>[
            'Marco Polo',
            'Furkan Güner',
            'Kenji Takahashi',
            'Sofia Rossi',
            'Oliver Bennett',
          ]),
        );

        // 3. Gezgin seçimi activeDeckFilterSummaryLabel'ı etkilemez (ayrı filtre)
        vm.toggleDeckTravelerFilter('Oliver Bennett');
        expect(vm.activeDeckTravelers, {'Oliver Bennett'});
        expect(vm.selectedDeckTravelerItems.length, 1);
        expect(vm.selectedDeckTravelerItems.first.id, 'oliver-bennett');
        expect(vm.activeDeckTravelerSummaryLabel, 'Oliver Bennett');
        expect(vm.activeDeckFilterSummaryLabel, 'Özgün Rota');

        // Çoklu seçim -> '+1' özeti
        vm.toggleDeckTravelerFilter('Marco Polo');
        expect(vm.activeDeckTravelerSummaryLabel, 'Oliver Bennett +1');

        // resetDeckFilters yalnızca kaynak modunu varsayılana sıfırlar, gezgin filtresini korur
        vm.toggleDeckSourceMode(RouteDeckSourceMode.travelerRoutes);
        expect(vm.activeDeckFilterSummaryLabel, 'Özgün Rota + Gezgin Rotaları');
        vm.resetDeckFilters();
        expect(vm.activeDeckFilterSummaryLabel, 'Özgün Rota');
        expect(vm.activeDeckTravelers, {'Oliver Bennett', 'Marco Polo'});

        // clearDeckTravelerFilters yalnızca gezgin filtresini temizler
        vm.clearDeckTravelerFilters();
        expect(vm.activeDeckTravelers, isEmpty);
        expect(vm.activeDeckTravelerSummaryLabel, isEmpty);

        vm.dispose();
      },
    );

    testWidgets(
      'Swipe & Pick: Ayrı Gezgin Filtresi butonu kategorilerin hemen altında konumlanır, boş/dolu insan figürü, Yerel/Global seçimi ve swipe gizlenmesi çalışır',
      (WidgetTester tester) async {
        final viewModel = RouteBuilderViewModel();
        viewModel.toggleCountrySelection(findCountryByCode('GB'));
        viewModel.goToStep(RouteWizardStep.travelers);
        viewModel.enterRouteCreationFlow();
        viewModel.openOriginalRouteSwipeDeck();

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(
              body: RouteBuilderScreen(viewModel: viewModel),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final categoryFilterButton = find.byKey(
          const ValueKey<String>('swipe-deck-filter-button'),
        );
        final travelerFilterButton = find.byKey(
          const ValueKey<String>('swipe-deck-traveler-filter-button'),
        );

        expect(categoryFilterButton, findsOneWidget);
        expect(travelerFilterButton, findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-header-cities')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-stage-back-button')),
          findsNothing,
        );

        // 1. Gezgin butonu, Rota Ayarları ([≡]) butonunun hemen altında ve aynı sol hizada olmalıdır
        final categoryRect = tester.getRect(categoryFilterButton);
        final travelerRect = tester.getRect(travelerFilterButton);
        expect(travelerRect.top, greaterThanOrEqualTo(categoryRect.bottom));
        expect(travelerRect.left, closeTo(categoryRect.left, 0.5));
        expect(travelerRect.width, closeTo(44.0, 0.5));
        expect(travelerRect.height, closeTo(44.0, 0.5));

        // 2. Seçim yokken içi boş (regular) insan figürü ikonu gösterilir ve yanında aktif etiket yoktur
        final emptyUserIcon = tester.widget<PhosphorIcon>(
          find.descendant(
            of: travelerFilterButton,
            matching: find.byType(PhosphorIcon),
          ),
        );
        expect(
          emptyUserIcon.icon,
          PhosphorIcons.user(PhosphorIconsStyle.regular),
        );
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-active-traveler-label')),
          findsNothing,
        );

        // Sadeleştirilmiş Mekan Filtresi -> Kaynak sekmesinde eski Gezginler ve Kategoriler bölümleri bulunmamalıdır
        await tester.tap(categoryFilterButton);
        await tester.pumpAndSettle();
        expect(find.text('Mekan Filtresi'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('route-settings-tab-source')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Rota Kaynakları & Tur Şirketleri'), findsOneWidget);
        expect(find.text('Gezginler (Çoklu Seçim)'), findsNothing);
        expect(find.text('Kategoriler (Çoklu Seçim)'), findsNothing);
        await tester.tap(
          find.byKey(const ValueKey<String>('route-settings-apply-button')),
        );
        await tester.pumpAndSettle();

        // 3. Gezgin butonuna tıkla -> Gezgin Seçimi çekmecesi açılır, varsayılan Yerel Gezginler (GB)
        await tester.tap(travelerFilterButton);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('swipe-deck-traveler-sheet')),
          findsOneWidget,
        );
        expect(find.text('Gezgin Seçimi'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('traveler-scope-local')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('traveler-scope-global')),
          findsOneWidget,
        );
        expect(viewModel.deckTravelerScope, DeckTravelerScope.local);
        expect(find.text('🇬🇧 İngiltere yerel gezginleri'), findsOneWidget);

        // Sadece İngiltere (GB) yerel gezginleri listelenmeli
        expect(
          find.byKey(const ValueKey<String>('traveler-option-oliver-bennett')),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey<String>('traveler-option-charlotte-davies'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('traveler-option-marco-polo')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('traveler-option-furkan-guner')),
          findsNothing,
        );

        // 4. Global Gezginler sekmesine geç -> diğer ülkelerden global gezginler listelenir
        await tester.tap(
          find.byKey(const ValueKey<String>('traveler-scope-global')),
        );
        await tester.pumpAndSettle();

        expect(viewModel.deckTravelerScope, DeckTravelerScope.global);
        expect(
          find.text('Dünya genelinden tüm doğrulanmış gezginler'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('traveler-option-marco-polo')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('traveler-option-furkan-guner')),
          findsOneWidget,
        );

        // Marco Polo'yu seç ve uygula -> deste yalnızca Marco Polo mekanına (British Museum) filtrelenir
        await tester.tap(
          find.byKey(const ValueKey<String>('traveler-option-marco-polo')),
        );
        await tester.pumpAndSettle();
        expect(viewModel.activeDeckTravelers, {'Marco Polo'});
        expect(viewModel.remainingDeckPlaces.length, 1);
        expect(viewModel.remainingDeckPlaces.first.name, 'British Museum');

        await tester.tap(
          find.byKey(const ValueKey<String>('traveler-sheet-apply-button')),
        );
        await tester.pumpAndSettle();

        // Ana ekranda aktif gezgin etiketi ve dolu (fill) insan figürü görünmeli
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-active-traveler-label')),
          findsOneWidget,
        );
        expect(find.text('Marco Polo'), findsOneWidget);
        expect(find.text('British Museum'), findsOneWidget);

        final filledUserIcon = tester.widget<PhosphorIcon>(
          find.descendant(
            of: travelerFilterButton,
            matching: find.byType(PhosphorIcon),
          ),
        );
        expect(
          filledUserIcon.icon,
          PhosphorIcons.user(PhosphorIconsStyle.fill),
        );

        // 5. Kart sağa çekilirken ayrı Gezgin Filtresi butonu da gizlenir (opacity: 0.0)
        final cardFinder = find.byKey(
          const ValueKey<String>('swipe-deck-stage-card'),
        );
        final travelerOpacityAncestor = find
            .ancestor(
              of: travelerFilterButton,
              matching: find.byType(AnimatedOpacity),
            )
            .first;
        expect(
          tester.widget<AnimatedOpacity>(travelerOpacityAncestor).opacity,
          1.0,
        );

        final dragGesture = await tester.startGesture(
          tester.getCenter(cardFinder),
        );
        await dragGesture.moveBy(const Offset(20, 0));
        await tester.pump();
        await dragGesture.moveBy(const Offset(30, 0));
        await tester.pump();
        expect(
          tester.widget<AnimatedOpacity>(travelerOpacityAncestor).opacity,
          0.0,
        );
        await dragGesture.moveBy(const Offset(-30, 0));
        await dragGesture.up();
        await tester.pumpAndSettle();
        expect(
          tester.widget<AnimatedOpacity>(travelerOpacityAncestor).opacity,
          1.0,
        );

        // 6. Tekrar açıp ikinci gezgin seç ('+1' özeti), ardından 'Temizle' ile sıfırla
        await tester.tap(travelerFilterButton);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('traveler-option-furkan-guner')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('traveler-sheet-apply-button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Marco Polo +1'), findsOneWidget);

        await tester.tap(travelerFilterButton);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('traveler-sheet-clear-button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('traveler-sheet-apply-button')),
        );
        await tester.pumpAndSettle();

        expect(viewModel.activeDeckTravelers, isEmpty);
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-active-traveler-label')),
          findsNothing,
        );

        viewModel.dispose();
      },
    );

    testWidgets(
      'Swipe & Pick: Yerel gezgini olmayan ülke seçildiğinde boş durum kartı ve Global Gezginleri Göster butonu çalışır',
      (WidgetTester tester) async {
        final viewModel = RouteBuilderViewModel();
        viewModel.toggleCountrySelection(findCountryByCode('NO'));
        viewModel.goToStep(RouteWizardStep.travelers);
        viewModel.enterRouteCreationFlow();
        viewModel.openOriginalRouteSwipeDeck();

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(
              body: RouteBuilderScreen(viewModel: viewModel),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(
            const ValueKey<String>('swipe-deck-traveler-filter-button'),
          ),
        );
        await tester.pumpAndSettle();

        expect(viewModel.deckTravelerScope, DeckTravelerScope.local);
        expect(viewModel.localDeckTravelers, isEmpty);
        expect(
          find.text('Seçili ülkeler için yerel gezgin bulunamadı'),
          findsOneWidget,
        );

        final switchGlobalButton = find.byKey(
          const ValueKey<String>('traveler-empty-switch-global-button'),
        );
        expect(switchGlobalButton, findsOneWidget);

        await tester.tap(switchGlobalButton);
        await tester.pumpAndSettle();

        expect(viewModel.deckTravelerScope, DeckTravelerScope.global);
        expect(
          find.byKey(const ValueKey<String>('traveler-option-marco-polo')),
          findsOneWidget,
        );

        viewModel.dispose();
      },
    );

    testWidgets(
      'Dar ekran (375x667) Dark & Light temada Swipe & Pick ayrı Gezgin Filtresi ve Gezgin Seçimi çekmecesi sıfır overflow verir',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(375, 667);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          BeenHereThemeController.instance.setDark();
        });

        for (final isDark in [true, false]) {
          if (isDark) {
            BeenHereThemeController.instance.setDark();
          } else {
            BeenHereThemeController.instance.setLight();
          }

          final viewModel = RouteBuilderViewModel();
          viewModel.toggleCountrySelection(findCountryByCode('GB'));
          viewModel.toggleCountrySelection(findCountryByCode('ES'));
          viewModel.goToStep(RouteWizardStep.travelers);
          viewModel.enterRouteCreationFlow();
          viewModel.openOriginalRouteSwipeDeck();

          await tester.pumpWidget(
            MaterialApp(
              theme: isDark
                  ? BeenHereTheme.darkTheme
                  : BeenHereTheme.lightTheme,
              home: Scaffold(
                body: RouteBuilderScreen(viewModel: viewModel),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Gezgin Seçimi çekmecesini aç (Yerel sekme)
          await tester.tap(
            find.byKey(
              const ValueKey<String>('swipe-deck-traveler-filter-button'),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey<String>('swipe-deck-traveler-sheet')),
            findsOneWidget,
          );

          // Yerel gezgin seç -> Global sekmeye geç -> bir gezgin daha seç -> Uygula
          await tester.tap(
            find.byKey(
              const ValueKey<String>('traveler-option-oliver-bennett'),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.tap(
            find.byKey(const ValueKey<String>('traveler-scope-global')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.tap(
            find.byKey(const ValueKey<String>('traveler-option-marco-polo')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.tap(
            find.byKey(const ValueKey<String>('traveler-sheet-apply-button')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Ana ekranda aktif gezgin özet pill'i de sıfır overflow ile görünmeli
          expect(
            find.byKey(
              const ValueKey<String>('swipe-deck-active-traveler-label'),
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          viewModel.dispose();
        }
      },
    );

    test(
      'RouteBuilderViewModel: Aşağı/yukarı kaydırmayla mekanları kategorize etmeden sonraya bırakma, önceki mekana dönme ve liste sonunda kategorize edilmemiş mekanlara otomatik sarma',
      () {
        final vm = RouteBuilderViewModel();
        vm.toggleCountrySelection(findCountryByCode('GB'));
        vm.enterRouteCreationFlow();
        vm.openOriginalRouteSwipeDeck();

        final initialList = vm.remainingDeckPlaces;
        expect(initialList.length, greaterThan(2));
        final firstPlace = initialList.first;
        final secondPlace = initialList[1];
        final lastPlace = initialList.last;

        expect(vm.currentDeckIndex, 0);
        expect(vm.currentDeckPlace?.id, firstPlace.id);
        expect(vm.hasMultipleRemainingDeckPlaces, isTrue);

        // 1. moveToNextDeckPlace() ile kategorize etmeden sıradaki mekana geç (Big Ben -> Tower Bridge)
        expect(vm.moveToNextDeckPlace(), isFalse);
        expect(vm.currentDeckIndex, 1);
        expect(vm.currentDeckPlace?.id, secondPlace.id);
        expect(vm.selectedDeckPlaces, isEmpty);
        expect(vm.dismissedDeckPlaces, isEmpty);
        expect(vm.didJustLoopUncategorized, isFalse);

        // 2. moveToPreviousDeckPlace() ile önceki kategorize edilmemiş mekana geri dön (Tower Bridge -> Big Ben)
        expect(vm.moveToPreviousDeckPlace(), isFalse);
        expect(vm.currentDeckIndex, 0);
        expect(vm.currentDeckPlace?.id, firstPlace.id);
        expect(vm.selectedDeckPlaces, isEmpty);
        expect(vm.dismissedDeckPlaces, isEmpty);

        // 3. Başta iken önceki mekana sar -> son mekana gider
        expect(vm.moveToPreviousDeckPlace(), isTrue);
        expect(vm.currentDeckIndex, initialList.length - 1);
        expect(vm.currentDeckPlace?.id, lastPlace.id);

        // 4. Liste sonundan moveToNextDeckPlace() -> true (wrapped) döndürür ve ilk kategorize edilmemiş mekana sarar
        expect(vm.moveToNextDeckPlace(), isTrue);
        expect(vm.currentDeckIndex, 0);
        expect(vm.currentDeckPlace?.id, firstPlace.id);
        expect(vm.didJustLoopUncategorized, isTrue);

        // 5. İlk mekanı (Big Ben) sonraya bırakıp listenin sonundaki mekanı sağa kaydır ->
        //    liste sonu bittiği için otomatik olarak başa (kategorize edilmemiş ilk mekana) döner
        for (int i = 0; i < initialList.length - 1; i++) {
          expect(vm.moveToNextDeckPlace(), isFalse);
        }
        expect(vm.currentDeckPlace?.id, lastPlace.id);
        vm.swipeCurrentPlaceRight();
        expect(vm.selectedDeckPlaces.map((p) => p.id), <String>[lastPlace.id]);
        expect(vm.currentDeckIndex, 0);
        expect(vm.currentDeckPlace?.id, firstPlace.id);
        expect(vm.didJustLoopUncategorized, isTrue);

        // 6. Aynı davranış sola kaydırmada da geçerlidir
        final afterRightList = vm.remainingDeckPlaces;
        final nextLastPlace = afterRightList.last;
        for (int i = 0; i < afterRightList.length - 1; i++) {
          expect(vm.moveToNextDeckPlace(), isFalse);
        }
        expect(vm.currentDeckPlace?.id, nextLastPlace.id);
        vm.swipeCurrentPlaceLeft();
        expect(
          vm.dismissedDeckPlaces.map((p) => p.id),
          <String>[nextLastPlace.id],
        );
        expect(vm.currentDeckIndex, 0);
        expect(vm.currentDeckPlace?.id, firstPlace.id);
        expect(vm.didJustLoopUncategorized, isTrue);

        // 7. Undo sonrası imleç 0'a sıfırlanır ve geri alınan mekan aktif olur
        vm.undoLastSwipe();
        expect(vm.currentDeckIndex, 0);
        expect(vm.currentDeckPlace?.id, nextLastPlace.id);
        expect(vm.didJustLoopUncategorized, isFalse);

        vm.dispose();
      },
    );

    testWidgets(
      'Swipe & Pick: Yukarı/aşağı kaydırmayla mekanı sonraya bırakma, mouse wheel desteği ve liste sonunda kategorize edilmemiş mekanlara dönüldüğünde üst mikro bildirim hapı',
      (WidgetTester tester) async {
        final viewModel = RouteBuilderViewModel();
        viewModel.toggleCountrySelection(findCountryByCode('GB'));
        viewModel.goToStep(RouteWizardStep.travelers);
        viewModel.enterRouteCreationFlow();
        viewModel.openOriginalRouteSwipeDeck();

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(
              body: RouteBuilderScreen(viewModel: viewModel),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final cardFinder = find.byKey(
          const ValueKey<String>('swipe-deck-stage-card'),
        );
        final verticalTranslateFinder = find.byKey(
          const ValueKey<String>('swipe-deck-vertical-translate'),
        );
        final loopNoticeFinder = find.byKey(
          const ValueKey<String>('swipe-deck-loop-notice'),
        );

        expect(cardFinder, findsOneWidget);
        expect(verticalTranslateFinder, findsOneWidget);
        expect(loopNoticeFinder, findsNothing);
        expect(find.text('Big Ben'), findsOneWidget);

        // 1. Yukarı sürükleme (Offset(0, -140)) -> Big Ben kategorize edilmeden Tower Bridge'e geçer
        await tester.drag(cardFinder, const Offset(0, -140));
        await tester.pumpAndSettle();

        expect(find.text('Tower Bridge'), findsOneWidget);
        expect(viewModel.currentDeckIndex, 1);
        expect(viewModel.selectedDeckPlaces, isEmpty);
        expect(viewModel.dismissedDeckPlaces, isEmpty);
        expect(loopNoticeFinder, findsNothing);

        // 2. Aşağı sürükleme (Offset(0, 140)) -> önceki kategorize edilmemiş mekana (Big Ben) geri döner
        await tester.drag(cardFinder, const Offset(0, 140));
        await tester.pumpAndSettle();

        expect(find.text('Big Ben'), findsOneWidget);
        expect(viewModel.currentDeckIndex, 0);
        expect(viewModel.selectedDeckPlaces, isEmpty);
        expect(viewModel.dismissedDeckPlaces, isEmpty);

        // 3. Masaüstü / Trackpad mouse wheel (PointerScrollEvent) ile aşağı & yukarı gezinme
        final cardCenter = tester.getCenter(cardFinder);
        final mouse = TestPointer(2, PointerDeviceKind.mouse);
        await tester.sendEventToBinding(mouse.hover(cardCenter));
        await tester.sendEventToBinding(mouse.scroll(const Offset(0, 80)));
        await tester.pumpAndSettle();
        expect(find.text('Tower Bridge'), findsOneWidget);
        expect(viewModel.currentDeckIndex, 1);

        // Debounce süresini (340ms) geçip wheel yukarı -> Big Ben'e geri döner
        await tester.pump(const Duration(milliseconds: 360));
        await tester.sendEventToBinding(mouse.scroll(const Offset(0, -80)));
        await tester.pumpAndSettle();
        expect(find.text('Big Ben'), findsOneWidget);
        expect(viewModel.currentDeckIndex, 0);

        // 4. Listenin sonuna kadar yukarı kaydır ve son mekandan bir kez daha yukarı kaydır ->
        //    kategorize edilmemiş ilk mekana (Big Ben) sarar ve üst bildirim hapı görünür
        final int totalRemaining = viewModel.remainingDeckPlaces.length;
        for (int i = 0; i < totalRemaining - 1; i++) {
          await tester.drag(cardFinder, const Offset(0, -140));
          await tester.pumpAndSettle();
        }
        expect(viewModel.currentDeckIndex, totalRemaining - 1);
        expect(loopNoticeFinder, findsNothing);

        await tester.drag(cardFinder, const Offset(0, -140));
        await tester.pumpAndSettle();

        expect(viewModel.currentDeckIndex, 0);
        expect(find.text('Big Ben'), findsOneWidget);
        expect(loopNoticeFinder, findsOneWidget);
        expect(
          find.text('Kategorize edilmeyen mekanlar tekrar gösteriliyor'),
          findsOneWidget,
        );
        expect(viewModel.selectedDeckPlaces, isEmpty);
        expect(viewModel.dismissedDeckPlaces, isEmpty);

        // 2 saniye sonra mikro bildirim hapı otomatik kaybolur
        await tester.pump(const Duration(milliseconds: 2100));
        await tester.pumpAndSettle();
        expect(loopNoticeFinder, findsNothing);

        viewModel.dispose();
      },
    );
  });

  group('RouteBuilder - Günlük / Esnek Rota Planlama (Day Planning Stage) Testleri', () {
    BuilderCountryCatalogItem findCountryByCode(String code) {
      for (final continent in RouteBuilderViewModel.continentsCatalog) {
        for (final subRegion in continent.subRegions) {
          for (final country in subRegion.countries) {
            if (country.code == code) return country;
          }
        }
      }
      throw StateError('Ülke bulunamadı: $code');
    }

    SwipeDeckPlaceItem findPlaceById(String id) {
      return RouteBuilderViewModel.mockSwipeDeckPlacesCatalog.firstWhere(
        (p) => p.id == id,
      );
    }

    test(
      'RouteBuilderViewModel: Süre/tarih formatlayıcıları, sabit & esnek tarih başlatma, çoklu aktarım, gün sıralama ve ekleme/silme birim testleri',
      () {
        // 1. Türkçe süre formatlayıcı
        expect(RouteBuilderViewModel.formatDurationTr(0), '0 dk');
        expect(RouteBuilderViewModel.formatDurationTr(45), '45 dk');
        expect(RouteBuilderViewModel.formatDurationTr(60), '1 sa');
        expect(RouteBuilderViewModel.formatDurationTr(120), '2 sa');
        expect(RouteBuilderViewModel.formatDurationTr(225), '3 sa 45 dk');

        // 2. Türkçe noktalı tarih & gün adı formatlayıcı
        expect(
          RouteBuilderViewModel.formatDotDate(DateTime(2027, 1, 1)),
          '01.01.2027',
        );
        expect(
          RouteBuilderViewModel.formatDotDateWithWeekday(DateTime(2027, 1, 1)),
          '01.01.2027 Cuma',
        );
        expect(
          RouteBuilderViewModel.formatDotDateWithWeekday(DateTime(2027, 1, 4)),
          '04.01.2027 Pazartesi',
        );

        // 3. Katalog mekanlarının gerçekçi tahmini süreleri (> 0)
        for (final place in RouteBuilderViewModel.mockSwipeDeckPlacesCatalog) {
          expect(place.estimatedDurationMinutes, greaterThanOrEqualTo(45));
        }

        // 4. Sabit tarih (01.01.2027 - 04.01.2027, 4 gün) ile planlama başlatma
        final vm = RouteBuilderViewModel(clock: () => DateTime(2026, 12, 1));
        vm.toggleCountrySelection(findCountryByCode('GB'));
        vm.setCustomDateRange(
          DateTimeRange(
            start: DateTime(2027, 1, 1),
            end: DateTime(2027, 1, 4),
          ),
        );
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-big-ben')); // 60 dk
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-tower-bridge')); // 75 dk
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-british-museum')); // 180 dk
        vm.enterRouteCreationFlow();
        vm.openDayPlanningStage();

        expect(vm.creationStage, RouteCreationStage.dayPlanning);
        expect(vm.hasFixedDateRangeForPlanning, isTrue);
        expect(vm.planDaysCount, 4);
        expect(vm.planStartDate, DateTime(2027, 1, 1));
        expect(vm.planEndDate, DateTime(2027, 1, 4));
        expect(vm.unassignedPoolPlaces.length, 3);

        // Çoklu seçim ve tek seferde Gün 1'e aktarım
        vm.togglePoolPlaceSelection('gb-london-big-ben');
        vm.togglePoolPlaceSelection('gb-london-tower-bridge');
        expect(vm.selectedPoolPlaceIds, <String>[
          'gb-london-big-ben',
          'gb-london-tower-bridge',
        ]);
        vm.assignSelectedPoolPlacesToDay(0);

        expect(vm.selectedPoolPlaceIds, isEmpty);
        expect(vm.unassignedPoolPlaces.map((p) => p.id), <String>[
          'gb-london-british-museum',
        ]);
        expect(vm.placesForPlanDay(0).map((p) => p.id), <String>[
          'gb-london-big-ben',
          'gb-london-tower-bridge',
        ]);
        expect(vm.durationMinutesForPlanDay(0), 135); // 2 sa 15 dk

        // Gün 3'e British Museum ata, sonra Gün 3'ü Gün 1'e taşı
        vm.togglePoolPlaceSelection('gb-london-british-museum');
        vm.assignSelectedPoolPlacesToDay(2);
        expect(vm.unassignedPoolPlaces, isEmpty);
        expect(vm.placesForPlanDay(2).map((p) => p.id), <String>[
          'gb-london-british-museum',
        ]);

        vm.reorderPlanDay(2, 0);
        // 3. günün içeriği 1. güne geçer, eski 1. gün 2. güne kayar, tarihler kronolojik kalır
        expect(vm.placesForPlanDay(0).map((p) => p.id), <String>[
          'gb-london-british-museum',
        ]);
        expect(vm.placesForPlanDay(1).map((p) => p.id), <String>[
          'gb-london-big-ben',
          'gb-london-tower-bridge',
        ]);
        expect(vm.dateForPlanDay(0), DateTime(2027, 1, 1));
        expect(vm.dateForPlanDay(1), DateTime(2027, 1, 2));
        expect(vm.dateForPlanDay(2), DateTime(2027, 1, 3));

        // Gün Ekle -> bitiş tarihi 1 gün uzar
        vm.addPlanDay();
        expect(vm.planDaysCount, 5);
        expect(vm.planEndDate, DateTime(2027, 1, 5));

        // Gün 1 silinince British Museum havuza döner ve bitiş tarihi geri kısalır
        vm.removePlanDay(0);
        expect(vm.planDaysCount, 4);
        expect(vm.planEndDate, DateTime(2027, 1, 4));
        expect(vm.unassignedPoolPlaces.map((p) => p.id), <String>[
          'gb-london-british-museum',
        ]);

        vm.dispose();
      },
    );

    testWidgets(
      '1. Sabit tarih seçiliyken Başlangıç Tarihi / X Gün / Bitiş Tarihi ve gün başlıklarında Türkçe gün adıyla tarih + süre gösterilir',
      (WidgetTester tester) async {
        final vm = RouteBuilderViewModel(clock: () => DateTime(2026, 12, 1));
        vm.toggleCountrySelection(findCountryByCode('GB'));
        vm.setCustomDateRange(
          DateTimeRange(
            start: DateTime(2027, 1, 1),
            end: DateTime(2027, 1, 4),
          ),
        );
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-big-ben')); // 60 dk
        vm.addPlaceToSelectedManually(findPlaceById('es-sevilla-real-alcazar')); // 150 dk
        vm.addPlaceToSelectedManually(findPlaceById('tr-izmir-saat-kulesi')); // 45 dk (60+150+45 = 255 = 4 sa 15 dk)
        vm.enterRouteCreationFlow();
        vm.openDayPlanningStage();

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('day-planning-fixed-date-summary')),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey<String>('day-planning-flexible-days-dropdown'),
          ),
          findsNothing,
        );
        expect(find.text('Başlangıç Tarihi'), findsOneWidget);
        expect(find.text('01.01.2027'), findsOneWidget);
        expect(find.text('4 Gün'), findsOneWidget);
        expect(find.text('Bitiş Tarihi'), findsOneWidget);
        expect(find.text('04.01.2027'), findsOneWidget);

        // Gün başlıklarında Türkçe gün adıyla tarih
        final scrollList = find
            .descendant(
              of: find.byKey(const ValueKey<String>('day-planning-scroll-list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('01.01.2027 Cuma'),
          180,
          scrollable: scrollList,
        );
        expect(find.text('01.01.2027 Cuma'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('02.01.2027 Cumartesi'),
          180,
          scrollable: scrollList,
        );
        expect(find.text('02.01.2027 Cumartesi'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('03.01.2027 Pazar'),
          200,
          scrollable: scrollList,
        );
        expect(find.text('03.01.2027 Pazar'), findsOneWidget);

        // Tekrar en başa kaydır ve 1. güne 3 mekan aktar -> 4 sa 15 dk
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('day-planning-day-card-0')),
          -200,
          scrollable: scrollList,
        );
        vm.togglePoolPlaceSelection('gb-london-big-ben');
        vm.togglePoolPlaceSelection('es-sevilla-real-alcazar');
        vm.togglePoolPlaceSelection('tr-izmir-saat-kulesi');
        vm.assignSelectedPoolPlacesToDay(0);
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('day-planning-day-card-0')),
            matching: find.text('4 sa 15 dk'),
          ),
          findsOneWidget,
        );

        vm.dispose();
      },
    );

    testWidgets(
      '2. Esnek tarih seçiliyken üstte sadece X Gün dropdown görünür, gün sayısı arttırılabilir ve gün kartlarında tarih satırı yoktur',
      (WidgetTester tester) async {
        final vm = RouteBuilderViewModel();
        vm.toggleCountrySelection(findCountryByCode('GB'));
        vm.setDateMode(RouteDateMode.flexible);
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-big-ben')); // 60 dk
        vm.enterRouteCreationFlow();
        vm.openDayPlanningStage();

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
          ),
        );
        await tester.pumpAndSettle();

        // Sabit başlangıç/bitiş başlıkları YOK
        expect(find.text('Başlangıç Tarihi'), findsNothing);
        expect(find.text('Bitiş Tarihi'), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('day-planning-fixed-date-summary')),
          findsNothing,
        );

        // Esnek gün sayısı dropdown'ı VAR ve varsayılan 4 Gün
        final dropdownFinder = find.byKey(
          const ValueKey<String>('day-planning-flexible-days-dropdown'),
        );
        expect(dropdownFinder, findsOneWidget);
        expect(find.text('4 Gün'), findsOneWidget);

        // Gün kartlarında sabit takvim tarihi satırı YOK
        expect(
          find.byKey(const ValueKey<String>('day-planning-day-0-date')),
          findsNothing,
        );

        // Big Ben'i 1. güne ekle -> "Ortalama 1 sa" görünmeli
        vm.togglePoolPlaceSelection('gb-london-big-ben');
        vm.assignSelectedPoolPlacesToDay(0);
        await tester.pumpAndSettle();
        expect(find.text('Ortalama 1 sa'), findsOneWidget);

        // Dropdown'dan gün sayısını 6 Gün'e arttır
        await tester.tap(dropdownFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('6 Gün').last);
        await tester.pumpAndSettle();

        expect(vm.planDaysCount, 6);
        expect(find.text('6 Gün'), findsOneWidget);

        vm.dispose();
      },
    );

    testWidgets(
      '3. Seçtiğin Konumlar havuzundan çoklu seçimle birden fazla mekan tek seferde güne aktarılır, havuzdan eksilir ve gün süresi güncellenir',
      (WidgetTester tester) async {
        final vm = RouteBuilderViewModel();
        vm.toggleCountrySelection(findCountryByCode('GB'));
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-big-ben')); // 60 dk
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-tower-bridge')); // 75 dk
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-british-museum')); // 180 dk
        vm.enterRouteCreationFlow();
        vm.openDayPlanningStage();

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Seçtiğin Konumlar'), findsOneWidget);
        expect(find.text('3 / 20'), findsOneWidget);
        expect(
          find.byKey(
            const ValueKey<String>('day-planning-pool-place-gb-london-big-ben'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey<String>(
              'day-planning-pool-place-gb-london-tower-bridge',
            ),
          ),
          findsOneWidget,
        );

        // Çoklu seçim: Big Ben + Tower Bridge
        await tester.tap(
          find.byKey(
            const ValueKey<String>('day-planning-pool-place-gb-london-big-ben'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'day-planning-pool-place-gb-london-tower-bridge',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(vm.selectedPoolPlaceIds.length, 2);
        expect(
          find.text('2 mekan seçildi — aktarmak istediğin güne dokun'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('day-planning-day-0-assign-chip')),
          findsOneWidget,
        );

        // 1. gün kartına dokun -> seçili 2 mekan tek seferde Gün 1'e aktarılır
        await tester.tap(
          find.byKey(const ValueKey<String>('day-planning-day-0-assign-chip')),
        );
        await tester.pumpAndSettle();

        expect(vm.selectedPoolPlaceIds, isEmpty);
        expect(vm.unassignedPoolPlaces.length, 1);
        expect(vm.placesForPlanDay(0).length, 2);
        expect(find.text('Ortalama 2 sa 15 dk'), findsOneWidget);
        expect(
          find.byKey(
            const ValueKey<String>('day-planning-day-0-place-gb-london-big-ben'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey<String>(
              'day-planning-day-0-place-gb-london-tower-bridge',
            ),
          ),
          findsOneWidget,
        );

        // Kalan son mekanı (British Museum) da seçip Gün 1'e aktar -> havuz tamamlandı durumu
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'day-planning-pool-place-gb-london-british-museum',
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('day-planning-day-0-body')),
        );
        await tester.pumpAndSettle();

        expect(vm.unassignedPoolPlaces, isEmpty);
        expect(
          find.byKey(const ValueKey<String>('day-planning-pool-all-assigned')),
          findsOneWidget,
        );
        expect(find.text('Ortalama 5 sa 15 dk'), findsOneWidget);

        // Günden 1 mekanı (×) kaldır -> havuza geri döner
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'day-planning-day-0-remove-place-gb-london-big-ben',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(vm.unassignedPoolPlaces.length, 1);
        expect(vm.unassignedPoolPlaces.first.id, 'gb-london-big-ben');
        expect(find.text('Ortalama 4 sa 15 dk'), findsOneWidget);

        vm.dispose();
      },
    );

    testWidgets(
      '4. Gün üzerine basılarak 3. gün 1. güne taşınır: içerikler 1. güne geçer, sabit tarihler kronolojik kalır',
      (WidgetTester tester) async {
        final vm = RouteBuilderViewModel(clock: () => DateTime(2026, 12, 1));
        vm.toggleCountrySelection(findCountryByCode('GB'));
        vm.setCustomDateRange(
          DateTimeRange(
            start: DateTime(2027, 1, 1),
            end: DateTime(2027, 1, 3),
          ),
        );
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-big-ben'));
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-british-museum'));
        vm.enterRouteCreationFlow();
        vm.openDayPlanningStage();

        // Gün 1 -> Big Ben, Gün 3 -> British Museum
        vm.togglePoolPlaceSelection('gb-london-big-ben');
        vm.assignSelectedPoolPlacesToDay(0);
        vm.togglePoolPlaceSelection('gb-london-british-museum');
        vm.assignSelectedPoolPlacesToDay(2);

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
          ),
        );
        await tester.pumpAndSettle();

        // Gün 3 sol şeridini görünür yap ve tıkla
        final scrollList = find
            .descendant(
              of: find.byKey(const ValueKey<String>('day-planning-scroll-list')),
              matching: find.byType(Scrollable),
            )
            .first;
        final day3Strip = find.byKey(
          const ValueKey<String>('day-planning-day-2-reorder-strip'),
        );
        await tester.scrollUntilVisible(day3Strip, 200, scrollable: scrollList);
        await tester.pumpAndSettle();
        await tester.tap(day3Strip);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('day-planning-reorder-sheet')),
          findsOneWidget,
        );
        expect(find.text('Gün 3 Sırasını Değiştir'), findsOneWidget);

        // Hedef olarak Gün 1'i (index 0) seç
        await tester.tap(
          find.byKey(const ValueKey<String>('day-planning-reorder-target-0')),
        );
        await tester.pumpAndSettle();

        // Yukarı kaydırıp Gün 1 ve Gün 2 içerik/tarihlerini doğrula
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('day-planning-day-card-0')),
          -200,
          scrollable: scrollList,
        );
        await tester.pumpAndSettle();

        // Artık Gün 1'de British Museum, Gün 2'de Big Ben olmalı ve tarihler kronolojik kalmalı!
        expect(vm.placesForPlanDay(0).map((p) => p.id), <String>[
          'gb-london-british-museum',
        ]);
        expect(vm.placesForPlanDay(1).map((p) => p.id), <String>[
          'gb-london-big-ben',
        ]);
        expect(
          find.byKey(
            const ValueKey<String>(
              'day-planning-day-0-place-gb-london-british-museum',
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('day-planning-day-card-0')),
            matching: find.text('01.01.2027 Cuma'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('day-planning-day-card-1')),
            matching: find.text('02.01.2027 Cumartesi'),
          ),
          findsOneWidget,
        );

        vm.dispose();
      },
    );

    testWidgets(
      '5. Gün Ekle ve gün silme (-) butonları çalışır; silinen günün mekanları havuza geri döner',
      (WidgetTester tester) async {
        final vm = RouteBuilderViewModel(clock: () => DateTime(2026, 12, 1));
        vm.toggleCountrySelection(findCountryByCode('GB'));
        vm.setCustomDateRange(
          DateTimeRange(
            start: DateTime(2027, 1, 1),
            end: DateTime(2027, 1, 2),
          ),
        );
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-big-ben'));
        vm.enterRouteCreationFlow();
        vm.openDayPlanningStage();
        vm.togglePoolPlaceSelection('gb-london-big-ben');
        vm.assignSelectedPoolPlacesToDay(0);

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
          ),
        );
        await tester.pumpAndSettle();

        expect(vm.planDaysCount, 2);
        expect(find.text('02.01.2027'), findsOneWidget);

        // Gün Ekle -> 3 gün ve bitiş tarihi 03.01.2027
        final scrollList = find
            .descendant(
              of: find.byKey(const ValueKey<String>('day-planning-scroll-list')),
              matching: find.byType(Scrollable),
            )
            .first;
        final addDayBtn = find.byKey(
          const ValueKey<String>('day-planning-add-day-button'),
        );
        await tester.scrollUntilVisible(addDayBtn, 200, scrollable: scrollList);
        await tester.pumpAndSettle();
        await tester.tap(addDayBtn);
        await tester.pumpAndSettle();

        expect(vm.planDaysCount, 3);
        // Yukarı kaydırıp üst tarih özetini ve Gün 1 silme butonunu doğrula
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('day-planning-fixed-date-summary')),
          -200,
          scrollable: scrollList,
        );
        await tester.pumpAndSettle();
        expect(find.text('03.01.2027'), findsOneWidget);

        // Gün 1'i (-) ile sil -> 2 gün kalır, Big Ben havuza geri döner!
        final removeDay0Btn = find.byKey(
          const ValueKey<String>('day-planning-day-0-remove-button'),
        );
        await tester.scrollUntilVisible(
          removeDay0Btn,
          120,
          scrollable: scrollList,
        );
        await tester.pumpAndSettle();
        await tester.tap(removeDay0Btn);
        await tester.pumpAndSettle();

        expect(vm.planDaysCount, 2);
        expect(vm.unassignedPoolPlaces.map((p) => p.id), <String>[
          'gb-london-big-ben',
        ]);
        expect(
          find.byKey(
            const ValueKey<String>('day-planning-pool-place-gb-london-big-ben'),
          ),
          findsOneWidget,
        );

        vm.dispose();
      },
    );

    testWidgets(
      '6. Günlük Planlama <-> Esnek Planlama geçişi, serbest sıralama, Sonraki Adım özeti ve ← ile Swipe Deck dönüşü çalışır',
      (WidgetTester tester) async {
        final vm = RouteBuilderViewModel();
        vm.toggleCountrySelection(findCountryByCode('GB'));
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-big-ben')); // 60 dk
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-tower-bridge')); // 75 dk
        vm.enterRouteCreationFlow();
        vm.openDayPlanningStage();

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
          ),
        );
        await tester.pumpAndSettle();

        // Varsayılan Günlük Planlama
        expect(vm.planningMode, RoutePlanningMode.daily);
        expect(
          find.byKey(const ValueKey<String>('day-planning-day-card-0')),
          findsOneWidget,
        );

        // Esnek Planlama'ya geç
        await tester.tap(
          find.byKey(const ValueKey<String>('day-planning-mode-flexible')),
        );
        await tester.pumpAndSettle();

        expect(vm.planningMode, RoutePlanningMode.flexible);
        expect(
          find.byKey(const ValueKey<String>('day-planning-day-card-0')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('day-planning-flexible-summary')),
          findsOneWidget,
        );
        expect(find.text('Toplam Tahmini Süre: 2 sa 15 dk'), findsOneWidget);
        expect(
          vm.flexibleOrderedPlaces.map((p) => p.id).toList(),
          <String>['gb-london-big-ben', 'gb-london-tower-bridge'],
        );

        // Tower Bridge'i yukarı taşı -> sırası değişir
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'flexible-place-move-up-gb-london-tower-bridge',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          vm.flexibleOrderedPlaces.map((p) => p.id).toList(),
          <String>['gb-london-tower-bridge', 'gb-london-big-ben'],
        );

        // Sonraki Adım butonuna bas -> 3. Aşama (Gereksinimler) ekranı açılır, oradan özet sheet açılır ve onaylanır
        await tester.tap(
          find.byKey(const ValueKey<String>('day-planning-next-step-button')),
        );
        await tester.pumpAndSettle();
        expect(vm.creationStage, RouteCreationStage.requirements);
        expect(
          find.byKey(const ValueKey<String>('route-requirements-stage')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('requirements-save-button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('route-final-summary-sheet')),
          findsOneWidget,
        );
        expect(find.text('Rota Planı Özeti'), findsOneWidget);
        await tester.tap(
          find.byKey(
            const ValueKey<String>('route-final-summary-confirm-button'),
          ),
        );
        await tester.pumpAndSettle();

        // Gereksinimler'den Planlama'ya geri dön
        await tester.tap(
          find.byKey(const ValueKey<String>('requirements-back-button')),
        );
        await tester.pumpAndSettle();
        expect(vm.creationStage, RouteCreationStage.dayPlanning);

        // Esnek listeden Big Ben'i çıkar
        await tester.tap(
          find.byKey(
            const ValueKey<String>('flexible-place-remove-gb-london-big-ben'),
          ),
        );
        await tester.pumpAndSettle();
        expect(vm.flexibleOrderedPlaces.length, 1);
        expect(find.text('Toplam Tahmini Süre: 1 sa 15 dk'), findsOneWidget);

        // Tekrar Günlük Planlama'ya geç ve ← ile Swipe Deck'e dön
        await tester.tap(
          find.byKey(const ValueKey<String>('day-planning-mode-daily')),
        );
        await tester.pumpAndSettle();
        expect(vm.planningMode, RoutePlanningMode.daily);

        await tester.tap(
          find.byKey(const ValueKey<String>('day-planning-back-button')),
        );
        await tester.pumpAndSettle();
        expect(vm.creationStage, RouteCreationStage.swipeDeck);
        expect(
          find.byKey(const ValueKey<String>('swipe-deck-stage-view')),
          findsOneWidget,
        );

        vm.dispose();
      },
    );

    testWidgets(
      '7. Dar ekran (375x667) Dark & Light temada Günlük / Esnek Planlama ve modalları sıfır overflow verir',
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

          final vm = RouteBuilderViewModel(clock: () => DateTime(2026, 12, 1));
          vm.toggleCountrySelection(findCountryByCode('GB'));
          vm.setCustomDateRange(
            DateTimeRange(
              start: DateTime(2027, 9, 28),
              end: DateTime(2027, 10, 1),
            ),
          );
          vm.addPlaceToSelectedManually(findPlaceById('gb-london-big-ben'));
          vm.addPlaceToSelectedManually(findPlaceById('gb-london-tower-bridge'));
          vm.addPlaceToSelectedManually(findPlaceById('es-sevilla-real-alcazar'));
          vm.enterRouteCreationFlow();
          vm.openDayPlanningStage();

          await tester.pumpWidget(
            MaterialApp(
              theme: isDark
                  ? BeenHereTheme.darkTheme
                  : BeenHereTheme.lightTheme,
              home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Çoklu seçim ipucu + gün kartında "+ 2 Mekanı Ekle" overflow kontrolü
          await tester.tap(
            find.byKey(
              const ValueKey<String>(
                'day-planning-pool-place-gb-london-big-ben',
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              const ValueKey<String>(
                'day-planning-pool-place-gb-london-tower-bridge',
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.tap(
            find.byKey(
              const ValueKey<String>('day-planning-day-0-assign-chip'),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Sıra değiştir sheet overflow kontrolü
          await tester.tap(
            find.byKey(
              const ValueKey<String>('day-planning-day-0-reorder-strip'),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          Navigator.of(
            tester.element(
              find.byKey(const ValueKey<String>('day-planning-reorder-sheet')),
            ),
          ).pop();
          await tester.pumpAndSettle();

          // Esnek Planlama overflow kontrolü
          final dayScroll = find
              .descendant(
                of: find.byKey(
                  const ValueKey<String>('day-planning-scroll-list'),
                ),
                matching: find.byType(Scrollable),
              )
              .first;
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey<String>('day-planning-mode-flexible')),
            -200,
            scrollable: dayScroll,
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('day-planning-mode-flexible')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Sonraki Adım -> Gereksinimler ekranı & final özet sheet overflow kontrolü
          await tester.tap(
            find.byKey(const ValueKey<String>('day-planning-next-step-button')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey<String>('route-requirements-stage')),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('requirements-save-button')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tap(
            find.byKey(
              const ValueKey<String>('route-final-summary-confirm-button'),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          vm.dispose();
        }
      },
    );

    test(
      'RouteBuilderViewModel: Günden mekana tıklayarak başka güne tekli/çoklu/karma taşıma, transferableSelectedCountForDay ve removePlaceFromDay seçim temizleme birim testi',
      () {
        final vm = RouteBuilderViewModel();
        vm.toggleCountrySelection(findCountryByCode('GB'));
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-big-ben')); // 60 dk
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-tower-bridge')); // 75 dk
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-british-museum')); // 180 dk
        vm.enterRouteCreationFlow();
        vm.openDayPlanningStage();

        // Big Ben & Tower Bridge -> Gün 1, British Museum havuzda kalsın
        vm.togglePoolPlaceSelection('gb-london-big-ben');
        vm.togglePoolPlaceSelection('gb-london-tower-bridge');
        vm.assignSelectedPoolPlacesToDay(0);
        expect(vm.placesForPlanDay(0).map((p) => p.id), <String>[
          'gb-london-big-ben',
          'gb-london-tower-bridge',
        ]);
        expect(vm.durationMinutesForPlanDay(0), 135);
        expect(vm.unassignedPoolPlaces.map((p) => p.id), <String>[
          'gb-london-british-museum',
        ]);

        // Bilinmeyen id seçilemez
        vm.togglePoolPlaceSelection('unknown-place-id');
        expect(vm.selectedPoolPlaceIds, isEmpty);

        // Gün 1'deki Big Ben seçilsin
        vm.togglePoolPlaceSelection('gb-london-big-ben');
        expect(vm.selectedPoolPlaceIds, <String>['gb-london-big-ben']);
        expect(vm.hasSelectedDayAssignedPlaces, isTrue);
        expect(vm.hasSelectedUnassignedPoolPlaces, isFalse);
        expect(vm.transferableSelectedCountForDay(0), 0);
        expect(vm.transferableSelectedCountForDay(1), 1);
        expect(vm.isMoveOnlyTransferForDay(1), isTrue);
        expect(vm.isMixedTransferForDay(1), isFalse);

        // Big Ben'i doğrudan Gün 2'ye taşı
        vm.assignSelectedPoolPlacesToDay(1);
        expect(vm.selectedPoolPlaceIds, isEmpty);
        expect(vm.placesForPlanDay(0).map((p) => p.id), <String>[
          'gb-london-tower-bridge',
        ]);
        expect(vm.durationMinutesForPlanDay(0), 75);
        expect(vm.placesForPlanDay(1).map((p) => p.id), <String>[
          'gb-london-big-ben',
        ]);
        expect(vm.durationMinutesForPlanDay(1), 60);

        // Karma seçim: Havuzdan British Museum (1.) + Gün 1'den Tower Bridge (2.)
        vm.togglePoolPlaceSelection('gb-london-british-museum');
        vm.togglePoolPlaceSelection('gb-london-tower-bridge');
        expect(vm.hasSelectedDayAssignedPlaces, isTrue);
        expect(vm.hasSelectedUnassignedPoolPlaces, isTrue);
        expect(vm.transferableSelectedCountForDay(0), 1); // Sadece British Museum
        expect(vm.transferableSelectedCountForDay(1), 2); // İkisi de
        expect(vm.isMixedTransferForDay(1), isTrue);
        expect(vm.isMoveOnlyTransferForDay(1), isFalse);

        // Gün 2'ye aktar -> seçim sırası korunur, kopya oluşmaz
        vm.assignSelectedPoolPlacesToDay(1);
        expect(vm.selectedPoolPlaceIds, isEmpty);
        expect(vm.unassignedPoolPlaces, isEmpty);
        expect(vm.placesForPlanDay(0), isEmpty);
        expect(vm.durationMinutesForPlanDay(0), 0);
        expect(vm.placesForPlanDay(1).map((p) => p.id), <String>[
          'gb-london-big-ben',
          'gb-london-british-museum',
          'gb-london-tower-bridge',
        ]);
        expect(vm.durationMinutesForPlanDay(1), 315);

        // Gün 2'deki bir mekan seçiliyken removePlaceFromDay çağrılırsa seçimden de temizlenir
        vm.togglePoolPlaceSelection('gb-london-big-ben');
        expect(vm.isPoolPlaceSelected('gb-london-big-ben'), isTrue);
        vm.removePlaceFromDay(1, 'gb-london-big-ben');
        expect(vm.isPoolPlaceSelected('gb-london-big-ben'), isFalse);
        expect(vm.selectedPoolPlaceIds, isEmpty);
        expect(vm.unassignedPoolPlaces.map((p) => p.id), <String>[
          'gb-london-big-ben',
        ]);

        // Karma seçimde halihazırda hedef günde olan mekan kopya oluşturmaz
        vm.togglePoolPlaceSelection('gb-london-tower-bridge'); // Gün 2'de
        vm.togglePoolPlaceSelection('gb-london-big-ben'); // Havuzda
        vm.assignSelectedPoolPlacesToDay(1);
        expect(vm.placesForPlanDay(1).map((p) => p.id), <String>[
          'gb-london-british-museum',
          'gb-london-tower-bridge',
          'gb-london-big-ben',
        ]);

        vm.dispose();
      },
    );

    testWidgets(
      '8. Gün 1 içindeki bir mekana tıklayarak seçme, Gün 1 kendi üzerine aktarım rozeti çıkmaması ve Gün 2/3 üzerine dokunarak doğrudan taşıma',
      (WidgetTester tester) async {
        final vm = RouteBuilderViewModel();
        vm.toggleCountrySelection(findCountryByCode('GB'));
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-big-ben')); // 60 dk
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-tower-bridge')); // 75 dk
        vm.enterRouteCreationFlow();
        vm.openDayPlanningStage();

        // Başlangıçta her iki mekanı Gün 1'e yerleştir
        vm.togglePoolPlaceSelection('gb-london-big-ben');
        vm.togglePoolPlaceSelection('gb-london-tower-bridge');
        vm.assignSelectedPoolPlacesToDay(0);

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ortalama 2 sa 15 dk'), findsOneWidget);

        // Gün 1 içindeki Big Ben kartına dokunarak seç
        await tester.tap(
          find.byKey(
            const ValueKey<String>('day-planning-day-0-place-gb-london-big-ben'),
          ),
        );
        await tester.pumpAndSettle();

        expect(vm.selectedPoolPlaceIds, <String>['gb-london-big-ben']);
        expect(
          find.byKey(
            const ValueKey<String>(
              'day-planning-day-0-place-badge-gb-london-big-ben',
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.text('1 mekan seçildi — taşımak istediğin güne dokun'),
          findsOneWidget,
        );

        // Gün 1'de kendi üzerine aktarım rozeti ÇIKMAMALI
        expect(
          find.byKey(const ValueKey<String>('day-planning-day-0-assign-chip')),
          findsNothing,
        );

        // Gün 2'de "+ 1 Mekanı Taşı" rozeti ÇIKMALI
        expect(
          find.byKey(const ValueKey<String>('day-planning-day-1-assign-chip')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('day-planning-day-1-assign-chip')),
            matching: find.text('+ 1 Mekanı Taşı'),
          ),
          findsOneWidget,
        );

        // Gün 2'ye dokun -> Big Ben doğrudan Gün 2'ye taşınır, iki günün süresi de güncellenir
        final day1AssignChip8 = find.byKey(
          const ValueKey<String>('day-planning-day-1-assign-chip'),
        );
        await tester.ensureVisible(day1AssignChip8);
        await tester.pumpAndSettle();
        await tester.tap(day1AssignChip8);
        await tester.pumpAndSettle();

        expect(vm.selectedPoolPlaceIds, isEmpty);
        expect(vm.placesForPlanDay(0).map((p) => p.id), <String>[
          'gb-london-tower-bridge',
        ]);
        expect(vm.placesForPlanDay(1).map((p) => p.id), <String>[
          'gb-london-big-ben',
        ]);
        final day8Scroll = find
            .descendant(
              of: find.byKey(const ValueKey<String>('day-planning-scroll-list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('day-planning-day-card-0')),
          -180,
          scrollable: day8Scroll,
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('day-planning-day-card-0')),
            matching: find.text('Ortalama 1 sa 15 dk'),
          ),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('day-planning-day-card-1')),
          180,
          scrollable: day8Scroll,
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('day-planning-day-card-1')),
            matching: find.text('Ortalama 1 sa'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey<String>('day-planning-day-1-place-gb-london-big-ben'),
          ),
          findsOneWidget,
        );

        // Gün 1'deki Tower Bridge'i seçip × ile çıkarınca seçimden de temizlenmeli ve havuza dönmeli
        await tester.scrollUntilVisible(
          find.byKey(
            const ValueKey<String>(
              'day-planning-day-0-place-gb-london-tower-bridge',
            ),
          ),
          -180,
          scrollable: day8Scroll,
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(
            const ValueKey<String>(
              'day-planning-day-0-place-gb-london-tower-bridge',
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'day-planning-day-0-place-gb-london-tower-bridge',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(vm.isPoolPlaceSelected('gb-london-tower-bridge'), isTrue);

        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'day-planning-day-0-remove-place-gb-london-tower-bridge',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(vm.selectedPoolPlaceIds, isEmpty);
        expect(vm.placesForPlanDay(0), isEmpty);
        expect(vm.unassignedPoolPlaces.map((p) => p.id), <String>[
          'gb-london-tower-bridge',
        ]);

        vm.dispose();
      },
    );

    testWidgets(
      '9. Havuz + Gün 1 karma çoklu seçimi ve Gün 2 içinden çoklu mekan seçerek tek seferde başka güne taşıma',
      (WidgetTester tester) async {
        final vm = RouteBuilderViewModel();
        vm.toggleCountrySelection(findCountryByCode('GB'));
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-big-ben')); // 60 dk
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-tower-bridge')); // 75 dk
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-british-museum')); // 180 dk
        vm.enterRouteCreationFlow();
        vm.openDayPlanningStage();

        // Gün 1 -> Big Ben + Tower Bridge, Havuz -> British Museum
        vm.togglePoolPlaceSelection('gb-london-big-ben');
        vm.togglePoolPlaceSelection('gb-london-tower-bridge');
        vm.assignSelectedPoolPlacesToDay(0);

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
          ),
        );
        await tester.pumpAndSettle();

        // Karma seçim: Havuzdan British Museum (1) + Gün 1'den Big Ben (2)
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'day-planning-pool-place-gb-london-british-museum',
            ),
          ),
        );
        await tester.pumpAndSettle();
        final day0BigBen9 = find.byKey(
          const ValueKey<String>('day-planning-day-0-place-gb-london-big-ben'),
        );
        await tester.ensureVisible(day0BigBen9);
        await tester.pumpAndSettle();
        await tester.tap(day0BigBen9);
        await tester.pumpAndSettle();

        expect(vm.selectedPoolPlaceIds, <String>[
          'gb-london-british-museum',
          'gb-london-big-ben',
        ]);
        final day9Scroll = find
            .descendant(
              of: find.byKey(const ValueKey<String>('day-planning-scroll-list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('2 mekan seçildi — aktarmak istediğin güne dokun'),
          -180,
          scrollable: day9Scroll,
        );
        await tester.pumpAndSettle();
        expect(
          find.text('2 mekan seçildi — aktarmak istediğin güne dokun'),
          findsOneWidget,
        );
        // Gün 1 için sadece British Museum aktarılabilir (+ 1 Mekanı Ekle)
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('day-planning-day-0-assign-chip')),
          180,
          scrollable: day9Scroll,
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('day-planning-day-0-assign-chip')),
            matching: find.text('+ 1 Mekanı Ekle'),
          ),
          findsOneWidget,
        );
        // Gün 2 için karma aktarım (+ 2 Mekanı Aktar)
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('day-planning-day-1-assign-chip')),
          180,
          scrollable: day9Scroll,
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('day-planning-day-1-assign-chip')),
            matching: find.text('+ 2 Mekanı Aktar'),
          ),
          findsOneWidget,
        );

        // Gün 2'ye dokun -> ikisi birden seçim sırasıyla Gün 2'ye geçer
        final day1AssignChip = find.byKey(
          const ValueKey<String>('day-planning-day-1-assign-chip'),
        );
        await tester.ensureVisible(day1AssignChip);
        await tester.pumpAndSettle();
        await tester.tap(day1AssignChip);
        await tester.pumpAndSettle();

        expect(vm.unassignedPoolPlaces, isEmpty);
        expect(vm.placesForPlanDay(0).map((p) => p.id), <String>[
          'gb-london-tower-bridge',
        ]);
        expect(vm.placesForPlanDay(1).map((p) => p.id), <String>[
          'gb-london-british-museum',
          'gb-london-big-ben',
        ]);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('day-planning-day-card-1')),
            matching: find.text('Ortalama 4 sa'),
          ),
          findsOneWidget,
        );

        // Şimdi Gün 2 içindeki her iki mekanı çoklu seçip tek seferde Gün 1'e taşı
        final day1MuseumCard = find.byKey(
          const ValueKey<String>(
            'day-planning-day-1-place-gb-london-british-museum',
          ),
        );
        await tester.ensureVisible(day1MuseumCard);
        await tester.pumpAndSettle();
        await tester.tap(day1MuseumCard);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            const ValueKey<String>('day-planning-day-1-place-gb-london-big-ben'),
          ),
        );
        await tester.pumpAndSettle();

        // Gün 2'nin tamamı seçili -> Gün 2 kendi üzerine aktarım hedefi olmamalı
        expect(
          find.byKey(const ValueKey<String>('day-planning-day-1-assign-chip')),
          findsNothing,
        );
        final day0AssignChip = find.byKey(
          const ValueKey<String>('day-planning-day-0-assign-chip'),
        );
        await tester.ensureVisible(day0AssignChip);
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: day0AssignChip,
            matching: find.text('+ 2 Mekanı Taşı'),
          ),
          findsOneWidget,
        );

        await tester.tap(day0AssignChip);
        await tester.pumpAndSettle();

        expect(vm.placesForPlanDay(1), isEmpty);
        expect(vm.placesForPlanDay(0).map((p) => p.id), <String>[
          'gb-london-tower-bridge',
          'gb-london-british-museum',
          'gb-london-big-ben',
        ]);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('day-planning-day-card-0')),
          -180,
          scrollable: day9Scroll,
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('day-planning-day-card-0')),
            matching: find.text('Ortalama 5 sa 15 dk'),
          ),
          findsOneWidget,
        );

        vm.dispose();
      },
    );

    testWidgets(
      '10. Havuz tamamen boşken bir günden mekan seçildiğinde seçim ipucu + Temizle çubuğu görünür ve 375x667 Dark/Light sıfır overflow verir',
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

          final vm = RouteBuilderViewModel();
          vm.toggleCountrySelection(findCountryByCode('GB'));
          vm.addPlaceToSelectedManually(findPlaceById('gb-london-big-ben'));
          vm.addPlaceToSelectedManually(findPlaceById('gb-london-tower-bridge'));
          vm.enterRouteCreationFlow();
          vm.openDayPlanningStage();

          // Tüm mekanları Gün 1'e yerleştir -> havuz tamamen boş
          vm.togglePoolPlaceSelection('gb-london-big-ben');
          vm.togglePoolPlaceSelection('gb-london-tower-bridge');
          vm.assignSelectedPoolPlacesToDay(0);
          expect(vm.unassignedPoolPlaces, isEmpty);

          await tester.pumpWidget(
            MaterialApp(
              theme: isDark
                  ? BeenHereTheme.darkTheme
                  : BeenHereTheme.lightTheme,
              home: Scaffold(
                body: RouteBuilderScreen(
                  key: ValueKey<bool>(isDark),
                  viewModel: vm,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey<String>('day-planning-pool-all-assigned')),
            findsOneWidget,
          );

          // Gün 1'den Big Ben'e dokun -> havuz boş olmasına rağmen ipucu + Temizle görünmeli
          await tester.tap(
            find.byKey(
              const ValueKey<String>(
                'day-planning-day-0-place-gb-london-big-ben',
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          expect(
            find.byKey(const ValueKey<String>('day-planning-selection-hint')),
            findsOneWidget,
          );
          expect(
            find.text('1 mekan seçildi — taşımak istediğin güne dokun'),
            findsOneWidget,
          );
          expect(
            find.byKey(
              const ValueKey<String>('day-planning-clear-pool-selection'),
            ),
            findsOneWidget,
          );
          expect(find.text('Temizle'), findsOneWidget);

          // Temizle'ye bas -> seçim ve ipucu çubuğu temizlenir
          await tester.tap(
            find.byKey(
              const ValueKey<String>('day-planning-clear-pool-selection'),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(vm.selectedPoolPlaceIds, isEmpty);
          expect(
            find.byKey(const ValueKey<String>('day-planning-selection-hint')),
            findsNothing,
          );

          // Tekrar seçip Gün 2'ye taşı -> sıfır overflow
          await tester.tap(
            find.byKey(
              const ValueKey<String>(
                'day-planning-day-0-place-gb-london-big-ben',
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final day1AssignChip10 = find.byKey(
            const ValueKey<String>('day-planning-day-1-assign-chip'),
          );
          await tester.ensureVisible(day1AssignChip10);
          await tester.pumpAndSettle();
          await tester.tap(day1AssignChip10);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(vm.placesForPlanDay(1).map((p) => p.id), <String>[
            'gb-london-big-ben',
          ]);

          vm.dispose();
        }
      },
    );

    testWidgets(
      '11. Gün + (Mekan Ekle) paneliyle bir mekan birden fazla güne atanabilir, panelde uyarı gösterilir, atanmamışlar havuzda kalır ve tüm günlerden silinince havuza döner',
      (WidgetTester tester) async {
        final vm = RouteBuilderViewModel();
        vm.toggleCountrySelection(findCountryByCode('GB'));
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-big-ben')); // 60 dk
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-tower-bridge')); // 75 dk
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-british-museum')); // 180 dk
        vm.enterRouteCreationFlow();
        vm.openDayPlanningStage();

        // Başlangıçta Big Ben Gün 1'e atansın; Tower Bridge & British Museum havuzda kalsın
        vm.togglePoolPlaceSelection('gb-london-big-ben');
        vm.assignSelectedPoolPlacesToDay(0);
        expect(vm.unassignedPoolPlaces.map((p) => p.id), <String>[
          'gb-london-tower-bridge',
          'gb-london-british-museum',
        ]);

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
          ),
        );
        await tester.pumpAndSettle();

        // Gün 3 kartının '+' butonunu görünür yapıp aç
        final scrollList = find
            .descendant(
              of: find.byKey(const ValueKey<String>('day-planning-scroll-list')),
              matching: find.byType(Scrollable),
            )
            .first;
        final day3AddBtn = find.byKey(
          const ValueKey<String>('day-planning-day-2-add-place-button'),
        );
        await tester.scrollUntilVisible(day3AddBtn, 200, scrollable: scrollList);
        await tester.pumpAndSettle();
        await tester.tap(day3AddBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('day-planning-add-place-sheet')),
          findsOneWidget,
        );
        expect(find.text('Gün 3 İçin Mekan Ekle'), findsOneWidget);
        expect(find.text('Zaten Gün 1\'de ekli'), findsOneWidget);

        // Başka günde ekli olan Big Ben'i seç -> uyarı kutusu belirgin mesajı göstermeli
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'day-planning-add-sheet-place-gb-london-big-ben',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(
            const ValueKey<String>('day-planning-add-sheet-duplicate-warning'),
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            'Uyarı: Seçtiğiniz mekan(lar) başka bir günde zaten yer alıyor. Eklerseniz aynı mekan birden fazla günde planlanmış olur.',
          ),
          findsOneWidget,
        );

        // Onayla -> Big Ben hem Gün 1'de hem Gün 3'te olmalı, atanmamışlar havuzda kalmalı
        await tester.tap(
          find.byKey(
            const ValueKey<String>('day-planning-add-sheet-confirm-button'),
          ),
        );
        await tester.pumpAndSettle();

        expect(vm.assignedDayIndicesForPlace('gb-london-big-ben'), <int>[0, 2]);
        expect(vm.isPlaceAssignedToMultipleDays('gb-london-big-ben'), isTrue);
        expect(vm.placesForPlanDay(0).map((p) => p.id), <String>[
          'gb-london-big-ben',
        ]);
        expect(vm.placesForPlanDay(2).map((p) => p.id), <String>[
          'gb-london-big-ben',
        ]);
        expect(vm.unassignedPoolPlaces.map((p) => p.id), <String>[
          'gb-london-tower-bridge',
          'gb-london-british-museum',
        ]);

        // Gün 1'den kaldırılınca Gün 3'te hala olduğu için üst havuza DÖNMEMELİ
        vm.removePlaceFromDay(0, 'gb-london-big-ben');
        await tester.pumpAndSettle();
        expect(vm.assignedDayIndicesForPlace('gb-london-big-ben'), <int>[2]);
        expect(
          vm.unassignedPoolPlaces.any((p) => p.id == 'gb-london-big-ben'),
          isFalse,
        );

        // Gün 3'ten de kaldırılınca artık hiçbir günde olmadığı için üst havuza DÖNMELİ
        vm.removePlaceFromDay(2, 'gb-london-big-ben');
        await tester.pumpAndSettle();
        expect(vm.assignedDayIndicesForPlace('gb-london-big-ben'), isEmpty);
        expect(
          vm.unassignedPoolPlaces.any((p) => p.id == 'gb-london-big-ben'),
          isTrue,
        );

        vm.dispose();
      },
    );

    testWidgets(
      '12. Birden fazla güne atanan mekan olduğunda ana ekranda uyarı rozeti ve kart ikonu görünür, uyarı panelinden kaldırılınca uyarı otomatik kalkar',
      (WidgetTester tester) async {
        final vm = RouteBuilderViewModel();
        vm.toggleCountrySelection(findCountryByCode('GB'));
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-big-ben'));
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-tower-bridge'));
        vm.enterRouteCreationFlow();
        vm.openDayPlanningStage();

        vm.addPlacesToPlanDay(0, const <String>['gb-london-big-ben']);
        vm.addPlacesToPlanDay(2, const <String>['gb-london-big-ben']);

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
          ),
        );
        await tester.pumpAndSettle();

        // Ana ekranda uyarı butonu ve Gün 1 kartındaki mini uyarı ikonu görünmeli
        final warningBtn = find.byKey(
          const ValueKey<String>('day-planning-multi-day-warning-button'),
        );
        expect(warningBtn, findsOneWidget);
        expect(
          find.text('1 mekan birden fazla günde yer alıyor'),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey<String>(
              'day-planning-day-0-duplicate-badge-gb-london-big-ben',
            ),
          ),
          findsOneWidget,
        );

        // Uyarı butonuna bas -> uyarı paneli açılır ve Gün 1, Gün 3 özetini listeler
        await tester.tap(warningBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(
            const ValueKey<String>('day-planning-duplicate-warning-sheet'),
          ),
          findsOneWidget,
        );
        expect(find.text('Birden Fazla Güne Atanan Mekanlar'), findsOneWidget);
        expect(find.text('Big Ben → Gün 1, Gün 3'), findsOneWidget);

        // Panel içinden Gün 3'ten çıkar -> tekrarlanan mekan kalmaz, uyarı kalkar
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'day-planning-duplicate-remove-gb-london-big-ben-day-2',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(vm.multiDayAssignedPlaces, isEmpty);
        expect(vm.assignedDayIndicesForPlace('gb-london-big-ben'), <int>[0]);

        // Paneli kapat -> ana ekrandaki uyarı butonu ve kart rozeti kalkmış olmalı
        await tester.tap(find.text('Kapat'));
        await tester.pumpAndSettle();

        expect(warningBtn, findsNothing);
        expect(
          find.byKey(
            const ValueKey<String>(
              'day-planning-day-0-duplicate-badge-gb-london-big-ben',
            ),
          ),
          findsNothing,
        );

        vm.dispose();
      },
    );

    testWidgets(
      '13. Aynı mekan hem Gün 1 hem Gün 3 içinde varken Gün 1 kopyasını seçip Gün 2 üzerine taşıyınca Gün 3 kopyası korunur',
      (WidgetTester tester) async {
        final vm = RouteBuilderViewModel();
        vm.toggleCountrySelection(findCountryByCode('GB'));
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-big-ben'));
        vm.addPlaceToSelectedManually(findPlaceById('gb-london-tower-bridge'));
        vm.enterRouteCreationFlow();
        vm.openDayPlanningStage();

        vm.addPlacesToPlanDay(0, const <String>['gb-london-big-ben']);
        vm.addPlacesToPlanDay(2, const <String>['gb-london-big-ben']);

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
          ),
        );
        await tester.pumpAndSettle();

        // Gün 1 içindeki Big Ben kopyasına dokun
        await tester.tap(
          find.byKey(
            const ValueKey<String>('day-planning-day-0-place-gb-london-big-ben'),
          ),
        );
        await tester.pumpAndSettle();

        // Yalnızca Gün 1'deki kopya seçili olmalı, Gün 3'teki kopya seçilmemeli
        expect(vm.isDayPlaceSelected(0, 'gb-london-big-ben'), isTrue);
        expect(vm.isDayPlaceSelected(2, 'gb-london-big-ben'), isFalse);
        expect(
          find.byKey(
            const ValueKey<String>(
              'day-planning-day-0-place-badge-gb-london-big-ben',
            ),
          ),
          findsOneWidget,
        );

        // Gün 1 ve Gün 3'te Big Ben zaten olduğu için sadece Gün 2'ye (ve Gün 4'e) taşınabilmeli
        expect(vm.transferableSelectedCountForDay(0), 0);
        expect(vm.transferableSelectedCountForDay(1), 1);
        expect(vm.transferableSelectedCountForDay(2), 0);
        expect(
          find.byKey(const ValueKey<String>('day-planning-day-0-assign-chip')),
          findsNothing,
        );

        // Gün 2'ye taşı
        final day13Scroll = find
            .descendant(
              of: find.byKey(const ValueKey<String>('day-planning-scroll-list')),
              matching: find.byType(Scrollable),
            )
            .first;
        final day1AssignChip = find.byKey(
          const ValueKey<String>('day-planning-day-1-assign-chip'),
        );
        await tester.scrollUntilVisible(
          day1AssignChip,
          160,
          scrollable: day13Scroll,
        );
        await tester.pumpAndSettle();
        await tester.tap(day1AssignChip);
        await tester.pumpAndSettle();

        // Gün 1 boşalır, Gün 2'ye Big Ben gelir, Gün 3'teki Big Ben KORUNUR!
        expect(vm.placesForPlanDay(0), isEmpty);
        expect(vm.placesForPlanDay(1).map((p) => p.id), <String>[
          'gb-london-big-ben',
        ]);
        expect(vm.placesForPlanDay(2).map((p) => p.id), <String>[
          'gb-london-big-ben',
        ]);
        expect(vm.assignedDayIndicesForPlace('gb-london-big-ben'), <int>[1, 2]);

        vm.dispose();
      },
    );

    testWidgets(
      '14. Adım 1 SliverList tembel yükleme, katalog önbelleği, scroll sırasında tam ekran rebuild olmaması ve 375x667 Dark/Light sıfır overflow',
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

          final vm = RouteBuilderViewModel();
          for (final continent in vm.availableFilterContinents) {
            vm.toggleFilterContinent(continent.id);
            for (final subRegion in continent.subRegions) {
              vm.toggleFilterRegion(subRegion.id);
              for (final country in subRegion.countries) {
                vm.toggleFilterCountry(country.code);
              }
            }
          }

          // ViewModel önbellek doğrulaması: aynı filtrede aynı liste referansı döner
          final firstRead = vm.displayedCountries;
          final secondRead = vm.displayedCountries;
          expect(identical(firstRead, secondRead), isTrue);
          expect(
            RouteBuilderViewModel.findStaticCountryByCode('TR')?.name,
            'Türkiye',
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: isDark
                  ? BeenHereTheme.darkTheme
                  : BeenHereTheme.lightTheme,
              home: Scaffold(
                body: RouteLocationsSelectorBody(
                  key: ValueKey<bool>(isDark),
                  viewModel: vm,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // 3 filtrenin tamamı işaretli olduğu için kartlar kapalıyken bile
          // 21 ülke bağımsız SliverList.builder ile tembel yüklenir
          expect(
            find.byKey(
              const ValueKey<String>('route_builder_independent_results_section'),
            ),
            findsOneWidget,
          );

          // Konum seçici CustomScrollView + SliverList kullanır ve yalnızca görünür ülkeleri tembel yükler
          expect(
            find.byKey(
              const ValueKey<String>('wizard-step-locations-scroll-view'),
            ),
            findsOneWidget,
          );
          final outerSliverList = tester.widget<SliverList>(
            find.byType(SliverList).first,
          );
          expect(outerSliverList.delegate.estimatedChildCount, 21);
          // 21 ülkenin tamamı yerine yalnızca ekranda/önbellekte olan birkaç ülke satırı oluşturulur
          expect(
            find.byType(ListView).evaluate().length,
            lessThan(vm.displayedCountries.length),
          );
          expect(find.text('Yeni Zelanda'), findsNothing);

          // Aşağı kaydırınca aşağıdaki ülkeler tembel yüklenir
          final locationsScrollable = find
              .descendant(
                of: find.byKey(
                  const ValueKey<String>('wizard-step-locations-scroll-view'),
                ),
                matching: find.byType(Scrollable),
              )
              .first;
          await tester.scrollUntilVisible(
            find.text('Yeni Zelanda'),
            350,
            scrollable: locationsScrollable,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Yeni Zelanda'), findsOneWidget);

          // Günlük Planlama '+' ve çoklu gün uyarı modallarının da 375x667'de sıfır overflow verdiğini doğrula
          vm.toggleCountrySelection(findCountryByCode('GB'));
          vm.addPlaceToSelectedManually(findPlaceById('gb-london-big-ben'));
          vm.addPlaceToSelectedManually(findPlaceById('gb-london-tower-bridge'));
          vm.openDayPlanningStage();
          vm.addPlacesToPlanDay(0, const <String>['gb-london-big-ben']);
          vm.addPlacesToPlanDay(1, const <String>['gb-london-big-ben']);
          await tester.pumpWidget(
            MaterialApp(
              theme: isDark
                  ? BeenHereTheme.darkTheme
                  : BeenHereTheme.lightTheme,
              home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // '+' paneli overflow kontrolü
          await tester.tap(
            find.byKey(
              const ValueKey<String>('day-planning-day-0-add-place-button'),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          Navigator.of(
            tester.element(
              find.byKey(const ValueKey<String>('day-planning-add-place-sheet')),
            ),
          ).pop();
          await tester.pumpAndSettle();

          // Çoklu gün uyarı paneli overflow kontrolü
          await tester.tap(
            find.byKey(
              const ValueKey<String>('day-planning-multi-day-warning-button'),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('Kapat'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          vm.dispose();
        }
      },
    );
  });

  group(
    'RouteBuilder - Canlı DB RoutesApiService (Swipe Deck & Deck Travelers) Entegrasyonu',
    () {
      BuilderCountryCatalogItem findCountryByCode(String code) {
        for (final continent in RouteBuilderViewModel.continentsCatalog) {
          for (final subRegion in continent.subRegions) {
            for (final country in subRegion.countries) {
              if (country.code == code) return country;
            }
          }
        }
        throw StateError('Ülke bulunamadı: $code');
      }

      test(
        '1. RoutesApiService & ViewModel: discovery-deck sort=RANDOM, countries/cities/source_modes/traveler_ids gönderir, estimated_duration_minutes parse edip Günlük Planlama süresine aktarır',
        () async {
          final capturedUris = <Uri>[];
          final mockClient = MockClient((http.Request request) async {
            capturedUris.add(request.url);
            if (request.url.path == '/routes/discovery-deck') {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{
                      'mode': 'PLACES',
                      'count': 2,
                      'items': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'id': 'place-db-1',
                          'name': 'Kemeraltı Çarşısı',
                          'default_name': 'Kemeraltı Bazaar',
                          'country_code': 'tr',
                          'country_name': 'Türkiye',
                          'city': 'İzmir',
                          'photo_urls': <String>[
                            'https://cdn.beenhere.dev/places/kemeralti.jpg',
                          ],
                          'estimated_duration_minutes': 135,
                          'supported_modes': <String>[
                            'ORIGINAL_ROUTE',
                            'TRAVELER_ROUTES',
                          ],
                          'traveler_author': 'Ayşe Demir',
                          'traveler_author_id': 'user-uuid-ayse',
                        },
                        <String, dynamic>{
                          'id': 'place-db-2',
                          'default_name': 'Asansör Terası',
                          'country_code': 'TR',
                          'country_name': 'Türkiye',
                          'city': 'İzmir',
                          'photo_urls': <String>[],
                          'media_gallery': <Map<String, dynamic>>[
                            <String, dynamic>{
                              'url':
                                  'https://cdn.beenhere.dev/places/asansor.jpg',
                            },
                          ],
                          'estimated_duration_minutes': 50,
                          'supported_modes': <String>['ORIGINAL_ROUTE'],
                        },
                      ],
                    },
                  }),
                ),
                200,
                headers: const <String, String>{
                  'content-type': 'application/json; charset=utf-8',
                },
              );
            }
            return http.Response('Not found', 404);
          });

          final apiClient = BeenHereApiClient(
            baseUrl: 'https://api.beenhere.test',
            client: mockClient,
          );
          final routesApiService = RoutesApiService(apiClient: apiClient);
          final vm = RouteBuilderViewModel(routesApiService: routesApiService);

          final tr = findCountryByCode('TR');
          final izmir = tr.cities.firstWhere((c) => c.name == 'İzmir');
          vm.toggleCitySelection(izmir);

          expect(vm.isSwipeDeckRemoteEnabled, isTrue);
          vm.openOriginalRouteSwipeDeck();
          await Future<void>.delayed(Duration.zero);
          await Future<void>.delayed(Duration.zero);

          expect(capturedUris.length, 1);
          final reqUri = capturedUris.single;
          expect(reqUri.path, '/routes/discovery-deck');
          expect(reqUri.queryParameters['mode'], 'PLACES');
          expect(reqUri.queryParameters['sort'], 'RANDOM');
          expect(reqUri.queryParameters['countries'], 'TR');
          expect(reqUri.queryParameters['cities'], 'İzmir');
          expect(reqUri.queryParameters['source_modes'], 'ORIGINAL_ROUTE');

          // Backend'in RANDOM sırası aynen korunur (Big Ben/hero sabitlemesi yok)
          expect(vm.remainingDeckPlaces.length, 2);
          expect(vm.remainingDeckPlaces[0].id, 'place-db-1');
          expect(vm.remainingDeckPlaces[0].name, 'Kemeraltı Çarşısı');
          expect(vm.remainingDeckPlaces[0].estimatedDurationMinutes, 135);
          expect(vm.remainingDeckPlaces[0].travelerAuthor, 'Ayşe Demir');
          expect(vm.remainingDeckPlaces[0].travelerAuthorId, 'user-uuid-ayse');
          expect(vm.remainingDeckPlaces[1].id, 'place-db-2');
          expect(vm.remainingDeckPlaces[1].name, 'Asansör Terası');
          expect(
            vm.remainingDeckPlaces[1].photoUrls,
            <String>['https://cdn.beenhere.dev/places/asansor.jpg'],
          );
          expect(vm.remainingDeckPlaces[1].estimatedDurationMinutes, 50);

          // Her iki mekanı sağa kaydırıp Günlük Planlamaya aktar -> 135 + 50 = 185 dk
          vm.swipeCurrentPlaceRight();
          vm.swipeCurrentPlaceRight();
          vm.openDayPlanningStage();
          vm.togglePoolPlaceSelection('place-db-1');
          vm.togglePoolPlaceSelection('place-db-2');
          vm.assignSelectedPoolPlacesToDay(0);

          expect(vm.durationMinutesForPlanDay(0), 185);
          expect(
            RouteBuilderViewModel.formatDurationTr(
              vm.durationMinutesForPlanDay(0),
            ),
            '3 sa 5 dk',
          );

          vm.dispose();
          apiClient.close();
        },
      );

      test(
        '2. fetchDeckTravelers LOCAL/GLOBAL canlı çeker, seçilen gezgin UUID ile desteyi yeniden yükler ve DB boş dönünce sahte mock verilere DÜŞMEZ',
        () async {
          final capturedUris = <Uri>[];
          bool returnEmptyDeck = false;
          bool returnEmptyTravelers = false;

          final mockClient = MockClient((http.Request request) async {
            capturedUris.add(request.url);
            if (request.url.path == '/routes/deck-travelers') {
              if (returnEmptyTravelers) {
                return http.Response.bytes(
                  utf8.encode(
                    jsonEncode(<String, dynamic>{
                      'success': true,
                      'data': <String, dynamic>{
                        'scope': request.url.queryParameters['scope'] ?? 'LOCAL',
                        'items': <Map<String, dynamic>>[],
                        'count': 0,
                      },
                    }),
                  ),
                  200,
                );
              }
              final scope = request.url.queryParameters['scope'] ?? 'LOCAL';
              final items = scope == 'LOCAL'
                  ? <Map<String, dynamic>>[
                      <String, dynamic>{
                        'id': 'uuid-traveler-local-1',
                        'username': 'ege_kasif',
                        'display_name': 'Ege Kaşifi',
                        'home_country_code': 'TR',
                        'home_country_name': 'Türkiye',
                        'home_city': 'İzmir',
                        'flag_emoji': '🇹🇷',
                        'rank_label': 'Bölge Öncüsü',
                        'routes_count': 12,
                        'is_global_explorer': false,
                        'avatar_url': '',
                      },
                    ]
                  : <Map<String, dynamic>>[
                      <String, dynamic>{
                        'id': 'uuid-traveler-global-1',
                        'username': 'global_nomad',
                        'display_name': 'Global Nomad',
                        'home_country_code': 'JP',
                        'home_country_name': 'Japonya',
                        'home_city': 'Tokyo',
                        'flag_emoji': '🇯🇵',
                        'rank_label': 'Rota Ustası',
                        'routes_count': 41,
                        'is_global_explorer': true,
                        'avatar_url': '',
                      },
                    ];
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{
                      'scope': scope,
                      'items': items,
                      'count': items.length,
                    },
                  }),
                ),
                200,
              );
            }

            if (request.url.path == '/routes/discovery-deck') {
              final items = returnEmptyDeck
                  ? <Map<String, dynamic>>[]
                  : <Map<String, dynamic>>[
                      <String, dynamic>{
                        'id': 'place-db-traveler-1',
                        'name': 'Kordon Boyu',
                        'country_code': 'TR',
                        'country_name': 'Türkiye',
                        'city': 'İzmir',
                        'photo_urls': <String>[],
                        'estimated_duration_minutes': 75,
                        'supported_modes': <String>[
                          'ORIGINAL_ROUTE',
                          'TRAVELER_ROUTES',
                        ],
                        'traveler_author': 'Ege Kaşifi',
                        'traveler_author_id': 'uuid-traveler-local-1',
                      },
                    ];
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{
                      'mode': 'PLACES',
                      'items': items,
                      'count': items.length,
                    },
                  }),
                ),
                200,
              );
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
          vm.toggleCitySelection(findCountryByCode('TR').cities.first);

          // 1. LOCAL gezginleri canlı yükle
          await vm.ensureDeckTravelersLoaded();
          expect(capturedUris.last.path, '/routes/deck-travelers');
          expect(capturedUris.last.queryParameters['scope'], 'LOCAL');
          expect(capturedUris.last.queryParameters['countries'], 'TR');
          expect(vm.displayedDeckTravelers.length, 1);
          expect(vm.displayedDeckTravelers.first.id, 'uuid-traveler-local-1');

          // 2. Gezgin seçilince discovery-deck isteği traveler_ids=uuid-traveler-local-1 ile gider
          vm.toggleDeckTravelerFilter('Ege Kaşifi');
          await Future<void>.delayed(Duration.zero);
          await Future<void>.delayed(Duration.zero);
          final deckReq = capturedUris.last;
          expect(deckReq.path, '/routes/discovery-deck');
          expect(
            deckReq.queryParameters['traveler_ids'],
            'uuid-traveler-local-1',
          );
          expect(vm.remainingDeckPlaces.single.name, 'Kordon Boyu');

          // 3. GLOBAL kapsama geç -> countries parametresi olmadan GLOBAL isteği gider
          vm.setDeckTravelerScope(DeckTravelerScope.global);
          await Future<void>.delayed(Duration.zero);
          await Future<void>.delayed(Duration.zero);
          final globalReq = capturedUris.last;
          expect(globalReq.path, '/routes/deck-travelers');
          expect(globalReq.queryParameters['scope'], 'GLOBAL');
          expect(globalReq.queryParameters.containsKey('countries'), isFalse);
          expect(vm.displayedDeckTravelers.single.displayName, 'Global Nomad');

          // 4. DB boş dönünce ASLA statik mock verilere düşmez!
          returnEmptyDeck = true;
          returnEmptyTravelers = true;
          await vm.loadSwipeDeckPlaces();
          await vm.loadDeckTravelers(scope: DeckTravelerScope.global);
          await vm.searchDeckPlacesRemote('olmayan-yer');

          expect(vm.remainingDeckPlaces, isEmpty);
          expect(vm.globalDeckTravelers, isEmpty);
          expect(vm.searchCatalogPlaces('olmayan-yer'), isEmpty);

          vm.dispose();
          apiClient.close();
        },
      );

      testWidgets(
        '3. Canlı DB Swipe Deck yükleniyor, hata + Tekrar Dene, alt kategori yokluğu, canlı elle arama ve 375x667 Dark/Light sıfır overflow',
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

            Completer<http.Response>? pendingFirstDeckCompleter =
                Completer<http.Response>();
            bool failNextDeckCall = false;
            int deckCalls = 0;

            final mockClient = MockClient((http.Request request) async {
              if (request.url.path == '/routes/discovery-deck') {
                deckCalls++;
                final q = request.url.queryParameters['q'] ?? '';
                if (q.isNotEmpty) {
                  return http.Response.bytes(
                    utf8.encode(
                      jsonEncode(<String, dynamic>{
                        'success': true,
                        'data': <String, dynamic>{
                          'mode': 'PLACES',
                          'items': <Map<String, dynamic>>[
                            <String, dynamic>{
                              'id': 'place-db-search-1',
                              'name': 'Galata Kulesi',
                              'country_code': 'TR',
                              'country_name': 'Türkiye',
                              'city': 'İstanbul',
                              'photo_urls': <String>[],
                              'estimated_duration_minutes': 90,
                              'supported_modes': <String>['ORIGINAL_ROUTE'],
                            },
                          ],
                          'count': 1,
                        },
                      }),
                    ),
                    200,
                  );
                }

                if (deckCalls == 1 && pendingFirstDeckCompleter != null) {
                  return pendingFirstDeckCompleter.future;
                }

                if (failNextDeckCall) {
                  failNextDeckCall = false;
                  return http.Response.bytes(
                    utf8.encode(
                      jsonEncode(<String, dynamic>{
                        'success': false,
                        'statusCode': 503,
                        'message': 'Mekan servisi geçici olarak yanıt vermiyor.',
                      }),
                    ),
                    503,
                    headers: const <String, String>{
                      'content-type': 'application/json; charset=utf-8',
                    },
                  );
                }

                return http.Response.bytes(
                  utf8.encode(
                    jsonEncode(<String, dynamic>{
                      'success': true,
                      'data': <String, dynamic>{
                        'mode': 'PLACES',
                        'items': <Map<String, dynamic>>[
                          <String, dynamic>{
                            'id': 'place-db-live-1',
                            'name': 'Alaçatı Taş Sokaklar',
                            'country_code': 'TR',
                            'country_name': 'Türkiye',
                            'city': 'İzmir',
                            'photo_urls': <String>[],
                            'estimated_duration_minutes': 120,
                            'supported_modes': <String>[
                              'ORIGINAL_ROUTE',
                              'TRAVELER_ROUTES',
                            ],
                            'traveler_author': 'Deniz Kaya',
                            'traveler_author_id': 'uuid-deniz',
                          },
                        ],
                        'count': 1,
                      },
                    }),
                  ),
                  200,
                );
              }

              if (request.url.path == '/routes/deck-travelers') {
                return http.Response.bytes(
                  utf8.encode(
                    jsonEncode(<String, dynamic>{
                      'success': true,
                      'data': <String, dynamic>{
                        'scope': request.url.queryParameters['scope'] ?? 'LOCAL',
                        'items': <Map<String, dynamic>>[
                          <String, dynamic>{
                            'id': 'uuid-deniz',
                            'username': 'deniz_k',
                            'display_name': 'Deniz Kaya',
                            'home_country_code': 'TR',
                            'home_country_name': 'Türkiye',
                            'home_city': 'İzmir',
                            'flag_emoji': '🇹🇷',
                            'rank_label': 'Yerel Kaşif',
                            'routes_count': 9,
                            'is_global_explorer': false,
                          },
                        ],
                        'count': 1,
                      },
                    }),
                  ),
                  200,
                );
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
            vm.toggleCitySelection(findCountryByCode('TR').cities.first);
            vm.enterRouteCreationFlow();
            vm.openOriginalRouteSwipeDeck();

            await tester.pumpWidget(
              MaterialApp(
                theme: isDark
                    ? BeenHereTheme.darkTheme
                    : BeenHereTheme.lightTheme,
                home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
              ),
            );
            await tester.pump();
            expect(tester.takeException(), isNull);

            // 1. İlk yükleme sırasında Yükleniyor kartı görünür
            expect(
              find.byKey(const ValueKey<String>('swipe-deck-loading-indicator')),
              findsOneWidget,
            );

            // İlk çağrıyı 503 hatayla sonlandır -> Hata + Tekrar Dene görünmeli
            pendingFirstDeckCompleter.complete(
              http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': false,
                    'statusCode': 503,
                    'message': 'Mekan servisi geçici olarak yanıt vermiyor.',
                  }),
                ),
                503,
                headers: const <String, String>{
                  'content-type': 'application/json; charset=utf-8',
                },
              ),
            );
            pendingFirstDeckCompleter = null;
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            final retryBtn = find.byKey(
              const ValueKey<String>('swipe-deck-retry-button'),
            );
            expect(retryBtn, findsOneWidget);
            expect(find.text('Tekrar Dene'), findsOneWidget);

            // Tekrar Dene'ye bas -> canlı mekan yüklenir
            await tester.tap(retryBtn);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            expect(find.text('Alaçatı Taş Sokaklar'), findsOneWidget);
            expect(find.text('Türkiye, İzmir'), findsOneWidget);
            // Alt kategori etiketi hem kartta hem üst başlıkta YOK
            expect(
              find.byKey(const ValueKey<String>('swipe-card-place-categories')),
              findsNothing,
            );
            expect(
              find.byKey(const ValueKey<String>('swipe-deck-header-cities')),
              findsOneWidget,
            );
            expect(find.text('Kategoriler, Tur şirketleri'), findsNothing);

            // Birleşik Rota Ayarları çekmecesini aç -> Kaynak sekmesinde Kategoriler bölümü yok, overflow yok
            await tester.tap(
              find.byKey(const ValueKey<String>('swipe-deck-filter-button')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(
                const ValueKey<String>('swipe-deck-route-settings-sheet'),
              ),
              findsOneWidget,
            );
            await tester.tap(
              find.byKey(const ValueKey<String>('route-settings-tab-source')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(find.text('Kategoriler (Çoklu Seçim)'), findsNothing);
            expect(
              find.text('Rota Kaynakları & Tur Şirketleri'),
              findsOneWidget,
            );
            await tester.tap(
              find.byKey(const ValueKey<String>('route-settings-apply-button')),
            );
            await tester.pumpAndSettle();

            // Gezgin çekmecesini aç -> canlı DB gezgini yüklenir, overflow yok
            await tester.tap(
              find.byKey(
                const ValueKey<String>('swipe-deck-traveler-filter-button'),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(find.text('Deniz Kaya'), findsOneWidget);
            await tester.tap(
              find.byKey(const ValueKey<String>('traveler-sheet-apply-button')),
            );
            await tester.pumpAndSettle();

            // Elle mekan arama çekmecesi -> canlı arama çalışır ve süre gösterir
            await tester.tap(
              find.byKey(
                const ValueKey<String>('swipe-deck-manual-search-button'),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            await tester.enterText(
              find.byKey(const ValueKey<String>('manual-place-search-input')),
              'Galata',
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(find.text('Galata Kulesi'), findsOneWidget);
            expect(find.text('Türkiye, İstanbul • Ortalama 1 sa 30 dk'), findsOneWidget);

            Navigator.of(
              tester.element(
                find.byKey(
                  const ValueKey<String>('swipe-deck-manual-search-sheet'),
                ),
              ),
            ).pop();
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            vm.dispose();
            apiClient.close();
          }
        },
      );

      testWidgets(
        '4. Şehir seçilmemişken (boş veya sadece ülke seçiliyken) 0 HTTP isteği atılır, Şehir Seç yönlendirmesi görünür ve şehir seçilip Uygula denince backend isteği gider',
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

            final capturedUris = <Uri>[];
            final mockClient = MockClient((http.Request request) async {
              capturedUris.add(request.url);
              if (request.url.path == '/routes/discovery-deck') {
                return http.Response.bytes(
                  utf8.encode(
                    jsonEncode(<String, dynamic>{
                      'success': true,
                      'data': <String, dynamic>{
                        'mode': 'PLACES',
                        'items': <Map<String, dynamic>>[
                          <String, dynamic>{
                            'id': 'place-city-gated-1',
                            'name': 'Tarihi Saat Kulesi',
                            'country_code': 'TR',
                            'country_name': 'Türkiye',
                            'city': 'İzmir',
                            'photo_urls': <String>[],
                            'estimated_duration_minutes': 60,
                            'supported_modes': <String>['ORIGINAL_ROUTE'],
                          },
                        ],
                        'count': 1,
                      },
                    }),
                  ),
                  200,
                );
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

            await tester.pumpWidget(
              MaterialApp(
                theme: isDark
                    ? BeenHereTheme.darkTheme
                    : BeenHereTheme.lightTheme,
                home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // 1. Hiç konum seçilmemişken 0 HTTP isteği ve Şehir Seç kartı görünür
            expect(vm.hasSelectedCityForDeck, isFalse);
            expect(capturedUris, isEmpty);
            expect(
              find.byKey(const ValueKey<String>('swipe-deck-select-city-prompt')),
              findsOneWidget,
            );
            expect(find.text('Keşfetmek İstediğin Şehri Seç'), findsOneWidget);
            expect(find.text('Destedeki Tüm Mekanları İncelediniz'), findsNothing);

            // Doğrudan API tetikleyicileri çağrılsa da 0 HTTP isteği atılır
            await vm.loadSwipeDeckPlaces();
            await vm.loadDeckTravelers(scope: DeckTravelerScope.local);
            await vm.searchDeckPlacesRemote('Galata');
            expect(capturedUris, isEmpty);

            // 2. Yalnızca ülke seçili olup hiç şehir seçilmemişken de 0 HTTP isteği atılır
            vm.toggleCountrySelection(findCountryByCode('TR'));
            expect(vm.hasSelectedCityForDeck, isFalse);
            await vm.loadSwipeDeckPlaces();
            await vm.loadDeckTravelers(scope: DeckTravelerScope.local);
            await vm.searchDeckPlacesRemote('Galata');
            await tester.pumpAndSettle();
            expect(capturedUris, isEmpty);
            expect(
              find.byKey(const ValueKey<String>('swipe-deck-select-city-prompt')),
              findsOneWidget,
            );

            // 3. "Şehir Seç" butonuna bas -> Rota Ayarları çekmecesi Konum sekmesinde açılır
            await tester.tap(
              find.byKey(const ValueKey<String>('swipe-deck-select-city-cta')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(
                const ValueKey<String>('swipe-deck-route-settings-sheet'),
              ),
              findsOneWidget,
            );
            expect(
              find.byKey(
                const ValueKey<String>('wizard-step-locations-scroll-view'),
              ),
              findsOneWidget,
            );

            // Şehir seçip Uygula'ya bas -> artık backend isteği atılır ve mekan gelir
            final firstCountry = vm.displayedCountries.first;
            final firstCity = firstCountry.cities.first;
            await tester.enterText(
              find.byKey(
                const ValueKey<String>('route_builder_manual_search_field'),
              ),
              firstCity.name,
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(
                ValueKey<String>(
                  'city-card-${firstCountry.code}:${firstCity.name}',
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(vm.hasSelectedCityForDeck, isTrue);

            await tester.tap(
              find.byKey(const ValueKey<String>('route-settings-apply-button')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            expect(capturedUris.length, 1);
            expect(capturedUris.single.path, '/routes/discovery-deck');
            expect(capturedUris.single.queryParameters['cities'], firstCity.name);
            expect(find.text('Tarihi Saat Kulesi'), findsOneWidget);
            expect(
              find.byKey(const ValueKey<String>('swipe-deck-select-city-prompt')),
              findsNothing,
            );

            vm.dispose();
            apiClient.close();
          }
        },
      );
    },
  );

  group(
    'RouteBuilder - Canlı DB Taslak Rota & Günlük Planlama Senkronu',
    () {
      BuilderCountryCatalogItem findCountryByCode(String code) {
        final normalized = code.toUpperCase();
        for (final region in RouteBuilderViewModel.continentsCatalog) {
          for (final sub in region.subRegions) {
            for (final c in sub.countries) {
              if (c.code.toUpperCase() == normalized) return c;
            }
          }
        }
        throw StateError('Test ülkesi bulunamadı: $code');
      }

      test(
        'İlk saveDraftPlanToBackend çağrısı POST /routes gönderir; metadata, çoklu gün durakları ve havuzdaki (day_number = null) durakları doğru taşır',
        () async {
          final capturedRequests = <http.Request>[];

          final mockClient = MockClient((request) async {
            capturedRequests.add(request);

            if (request.method == 'GET' &&
                request.url.path == '/routes/discovery-deck') {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{
                      'mode': 'PLACES',
                      'items': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'id': 'place-uuid-1',
                          'name': 'Big Ben',
                          'country_code': 'GB',
                          'country_name': 'İngiltere',
                          'city': 'Londra',
                          'photo_urls': <String>[],
                          'estimated_duration_minutes': 90,
                          'supported_modes': <String>[
                            'ORIGINAL_ROUTE',
                            'TRAVELER_ROUTES',
                          ],
                        },
                        <String, dynamic>{
                          'id': 'place-uuid-2',
                          'name': 'Tower Bridge',
                          'country_code': 'GB',
                          'country_name': 'İngiltere',
                          'city': 'Londra',
                          'photo_urls': <String>[],
                          'estimated_duration_minutes': 75,
                          'supported_modes': <String>['ORIGINAL_ROUTE'],
                        },
                        <String, dynamic>{
                          'id': 'place-uuid-3',
                          'name': 'Hyde Park',
                          'country_code': 'GB',
                          'country_name': 'İngiltere',
                          'city': 'Londra',
                          'photo_urls': <String>[],
                          'estimated_duration_minutes': 120,
                          'supported_modes': <String>['ORIGINAL_ROUTE'],
                        },
                      ],
                      'count': 3,
                    },
                  }),
                ),
                200,
                headers: const <String, String>{
                  'content-type': 'application/json; charset=utf-8',
                },
              );
            }

            if (request.method == 'POST' && request.url.path == '/routes') {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{
                      'id': 'draft-route-uuid-101',
                      'title': 'Londra Kış Kaçamağı',
                      'status': 'DRAFT',
                    },
                  }),
                ),
                201,
                headers: const <String, String>{
                  'content-type': 'application/json; charset=utf-8',
                },
              );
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

          // 1. Konum, tarih (mevsimler + yarımküre), bütçe + para birimi, ziyaretçi seç
          vm.toggleCitySelection(findCountryByCode('GB').cities.first);
          vm.setDateMode(RouteDateMode.seasons);
          vm.toggleSeason(RouteSeason.winter);
          vm.setHemisphere(GeographyHemisphere.northern);
          vm.updateBudgetRangeForCurrency(
            currencyCode: vm.userCurrencyCode,
            minAmount: 1200,
            maxAmount: 3400,
          );
          vm.addCountryCurrency('GBP');
          vm.updateAdultsCount(1);

          // 2. Desteyi yükle ve 3 mekanı sağa kaydırarak seç
          vm.enterRouteCreationFlow();
          vm.openOriginalRouteSwipeDeck();
          await vm.loadSwipeDeckPlaces();
          expect(vm.remainingDeckPlaces.length, 3);

          vm.swipeCurrentPlaceRight();
          vm.swipeCurrentPlaceRight();
          vm.swipeCurrentPlaceRight();
          expect(vm.selectedDeckPlaces.length, 3);

          // 3. Günlük planlamaya geç: Big Ben -> Gün 1 & Gün 2, Tower Bridge -> Gün 1, Hyde Park -> Havuzda (null)
          vm.openDayPlanningStage();
          vm.setPlanDayCount(2);
          vm.addPlacesToPlanDay(0, const <String>[
            'place-uuid-1',
            'place-uuid-2',
          ]);
          vm.addPlacesToPlanDay(1, const <String>['place-uuid-1']);
          expect(vm.unassignedPoolPlaces.map((p) => p.id), <String>[
            'place-uuid-3',
          ]);

          // 4. Taslak olarak kaydet -> POST /routes
          expect(vm.activeDraftRouteId, isNull);
          expect(vm.lastDraftSavedAt, isNull);
          final saved = await vm.saveDraftPlanToBackend(
            customTitle: 'Londra Kış Kaçamağı',
          );

          expect(saved, isTrue);
          expect(vm.activeDraftRouteId, 'draft-route-uuid-101');
          expect(vm.lastDraftSavedAt, isNotNull);
          expect(vm.draftSyncErrorMessage, isNull);

          final postReq = capturedRequests.singleWhere(
            (r) => r.method == 'POST' && r.url.path == '/routes',
          );
          final body = jsonDecode(postReq.body) as Map<String, dynamic>;

          expect(body['title'], 'Londra Kış Kaçamağı');
          expect(body['countries'], <String>['GB']);
          expect(body['planning_mode'], 'DAILY');
          expect(body['duration_days'], 2);
          expect(body['date_mode'], 'SEASONS');
          expect(body.containsKey('selected_seasons'), isFalse);
          expect(body.containsKey('hemisphere'), isFalse);
          expect(body.containsKey('source_modes'), isFalse);
          expect(body['currency'], vm.userCurrencyCode);
          expect(body['estimated_min_budget'], 1200);
          expect(body['estimated_total_budget'], 3400);
          expect(body.containsKey('added_country_currencies'), isFalse);
          expect(body['adults_count'], 3);
          expect(body['travelers_count'], 3);

          final stops = (body['stops'] as List<dynamic>)
              .cast<Map<String, dynamic>>();
          expect(stops.length, 4);
          expect(stops[0], <String, dynamic>{
            'place_id': 'place-uuid-1',
            'day_number': 1,
            'order_index': 0,
          });
          expect(stops[1], <String, dynamic>{
            'place_id': 'place-uuid-2',
            'day_number': 1,
            'order_index': 1,
          });
          expect(stops[2], <String, dynamic>{
            'place_id': 'place-uuid-1',
            'day_number': 2,
            'order_index': 0,
          });
          expect(stops[3], <String, dynamic>{
            'place_id': 'place-uuid-3',
            'day_number': null,
            'order_index': 0,
          });

          vm.dispose();
          apiClient.close();
        },
      );

      test(
        'İkinci saveDraftPlanToBackend çağrısı PATCH /routes/:id ve PUT /routes/:id/day-plan gönderir; deleteActiveDraftRoute DELETE /routes/:id çağırır',
        () async {
          final requestLog = <String>[];
          Map<String, dynamic>? lastPatchBody;
          Map<String, dynamic>? lastPutDayPlanBody;

          final mockClient = MockClient((request) async {
            requestLog.add('${request.method} ${request.url.path}');

            if (request.method == 'GET' &&
                request.url.path == '/routes/discovery-deck') {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{
                      'mode': 'PLACES',
                      'items': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'id': 'place-a',
                          'name': 'Plaza de España',
                          'country_code': 'ES',
                          'country_name': 'İspanya',
                          'city': 'Sevilla',
                          'photo_urls': <String>[],
                          'estimated_duration_minutes': 90,
                          'supported_modes': <String>['ORIGINAL_ROUTE'],
                        },
                        <String, dynamic>{
                          'id': 'place-b',
                          'name': 'Real Alcázar',
                          'country_code': 'ES',
                          'country_name': 'İspanya',
                          'city': 'Sevilla',
                          'photo_urls': <String>[],
                          'estimated_duration_minutes': 120,
                          'supported_modes': <String>['ORIGINAL_ROUTE'],
                        },
                      ],
                      'count': 2,
                    },
                  }),
                ),
                200,
              );
            }

            if (request.method == 'POST' && request.url.path == '/routes') {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{
                      'id': 'draft-es-77',
                      'status': 'DRAFT',
                    },
                  }),
                ),
                201,
              );
            }

            if (request.method == 'PATCH' &&
                request.url.path == '/routes/draft-es-77') {
              lastPatchBody =
                  jsonDecode(request.body) as Map<String, dynamic>;
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{'id': 'draft-es-77'},
                  }),
                ),
                200,
              );
            }

            if (request.method == 'PUT' &&
                request.url.path == '/routes/draft-es-77/day-plan') {
              lastPutDayPlanBody =
                  jsonDecode(request.body) as Map<String, dynamic>;
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{'id': 'draft-es-77'},
                  }),
                ),
                200,
              );
            }

            if (request.method == 'DELETE' &&
                request.url.path == '/routes/draft-es-77') {
              return http.Response('', 204);
            }

            if (request.method == 'DELETE' &&
                request.url.path == '/routes/draft-es-77/stops/stop-1') {
              return http.Response('', 204);
            }

            if (request.method == 'GET' &&
                request.url.path == '/routes/draft-es-77') {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{'id': 'draft-es-77'},
                  }),
                ),
                200,
              );
            }

            if (request.method == 'POST' &&
                request.url.path == '/routes/match-exif') {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{'matched': <dynamic>[]},
                  }),
                ),
                200,
              );
            }

            return http.Response('Not found', 404);
          });

          final apiClient = BeenHereApiClient(
            baseUrl: 'https://api.beenhere.test',
            client: mockClient,
          );
          final routesApi = RoutesApiService(apiClient: apiClient);
          final vm = RouteBuilderViewModel(routesApiService: routesApi);

          vm.toggleCitySelection(findCountryByCode('ES').cities.first);
          vm.enterRouteCreationFlow();
          vm.openOriginalRouteSwipeDeck();
          await vm.loadSwipeDeckPlaces();
          vm.swipeCurrentPlaceRight();
          vm.swipeCurrentPlaceRight();
          vm.openDayPlanningStage();
          vm.setPlanDayCount(2);
          vm.addPlacesToPlanDay(0, const <String>['place-a']);
          vm.addPlacesToPlanDay(1, const <String>['place-b']);

          // 1. İlk kayıt -> POST /routes
          expect(await vm.saveDraftPlanToBackend(), isTrue);
          expect(vm.activeDraftRouteId, 'draft-es-77');

          // 2. Günlerin sırasını değiştir ve ikinci kez kaydet (DAILY)
          vm.reorderPlanDay(0, 1);
          expect(
            await vm.saveDraftPlanToBackend(customTitle: 'Sevilla Güncel Plan'),
            isTrue,
          );

          expect(requestLog, contains('PATCH /routes/draft-es-77'));
          expect(requestLog, contains('PUT /routes/draft-es-77/day-plan'));
          expect(lastPatchBody?['title'], 'Sevilla Güncel Plan');
          expect(lastPatchBody?['planning_mode'], 'DAILY');
          expect(lastPutDayPlanBody?['planning_mode'], 'DAILY');
          expect(lastPutDayPlanBody?['duration_days'], 2);
          final dailyDays = (lastPutDayPlanBody?['days'] as List<dynamic>)
              .cast<Map<String, dynamic>>();
          expect(dailyDays.length, 2);
          expect(
            ((dailyDays[0]['stops'] as List<dynamic>).first
                as Map<String, dynamic>)['place_id'],
            'place-b',
          );
          expect(
            ((dailyDays[1]['stops'] as List<dynamic>).first
                as Map<String, dynamic>)['place_id'],
            'place-a',
          );
          expect(lastPutDayPlanBody?['unassigned_stops'], isEmpty);

          // 3. FLEXIBLE moda geç ve tekrar kaydet -> days = [], unassigned_stops = 2 mekan
          vm.setPlanningMode(RoutePlanningMode.flexible);
          expect(await vm.saveDraftPlanToBackend(), isTrue);
          expect(lastPutDayPlanBody?['planning_mode'], 'FLEXIBLE');
          expect(lastPutDayPlanBody?['days'], isEmpty);
          final flexUnassigned =
              (lastPutDayPlanBody?['unassigned_stops'] as List<dynamic>)
                  .cast<Map<String, dynamic>>();
          expect(flexUnassigned.length, 2);
          expect(flexUnassigned[0]['place_id'], 'place-a');
          expect(flexUnassigned[1]['place_id'], 'place-b');

          // 4. Ek servis metodlarını doğrula (GET detail, DELETE stop, POST match-exif)
          final detail = await routesApi.fetchRouteDetails('draft-es-77');
          expect(detail['id'], 'draft-es-77');
          final removed =
              await routesApi.removeRouteStop('draft-es-77', 'stop-1');
          expect(removed['deleted'], isTrue);
          final exifRes = await routesApi.matchExifCoordinates(<String, dynamic>{
            'route_id': 'draft-es-77',
            'photos': <Map<String, dynamic>>[],
          });
          expect(exifRes['matched'], isA<List<dynamic>>());

          // 5. Taslağı sil -> DELETE /routes/draft-es-77
          final deleted = await vm.deleteActiveDraftRoute();
          expect(deleted, isTrue);
          expect(requestLog, contains('DELETE /routes/draft-es-77'));
          expect(vm.activeDraftRouteId, isNull);
          expect(vm.lastDraftSavedAt, isNull);

          vm.dispose();
          apiClient.close();
        },
      );

      testWidgets(
        'RouteDayPlanningView özet modalı (375x667 Dark & Light sıfır taşma): başlık düzenleme, EXIF notu, taslak kaydetme/güncelleme ve hata bandı çalışır',
        (tester) async {
          for (final isDark in <bool>[true, false]) {
            if (isDark) {
              BeenHereThemeController.instance.setDark();
            } else {
              BeenHereThemeController.instance.setLight();
            }

            tester.view.physicalSize = const Size(375, 667);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
              BeenHereThemeController.instance.setDark();
            });

            String? capturedPostTitle;
            bool failPatchUpdate = false;

            final mockClient = MockClient((request) async {
              if (request.method == 'GET' &&
                  request.url.path == '/routes/discovery-deck') {
                return http.Response.bytes(
                  utf8.encode(
                    jsonEncode(<String, dynamic>{
                      'success': true,
                      'data': <String, dynamic>{
                        'mode': 'PLACES',
                        'items': <Map<String, dynamic>>[
                          <String, dynamic>{
                            'id': 'place-ege-1',
                            'name': 'Efes Antik Kenti',
                            'country_code': 'TR',
                            'country_name': 'Türkiye',
                            'city': 'İzmir',
                            'photo_urls': <String>[],
                            'estimated_duration_minutes': 150,
                            'supported_modes': <String>['ORIGINAL_ROUTE'],
                          },
                          <String, dynamic>{
                            'id': 'place-ege-2',
                            'name': 'Şirince Köyü',
                            'country_code': 'TR',
                            'country_name': 'Türkiye',
                            'city': 'İzmir',
                            'photo_urls': <String>[],
                            'estimated_duration_minutes': 90,
                            'supported_modes': <String>['ORIGINAL_ROUTE'],
                          },
                        ],
                        'count': 2,
                      },
                    }),
                  ),
                  200,
                );
              }

              if (request.method == 'POST' && request.url.path == '/routes') {
                final body = jsonDecode(request.body) as Map<String, dynamic>;
                capturedPostTitle = body['title'] as String?;
                return http.Response.bytes(
                  utf8.encode(
                    jsonEncode(<String, dynamic>{
                      'success': true,
                      'data': <String, dynamic>{
                        'id': 'draft-tr-55',
                        'title': capturedPostTitle,
                        'status': 'DRAFT',
                      },
                    }),
                  ),
                  201,
                );
              }

              if (request.method == 'PATCH' &&
                  request.url.path == '/routes/draft-tr-55') {
                if (failPatchUpdate) {
                  return http.Response.bytes(
                    utf8.encode(
                      jsonEncode(<String, dynamic>{
                        'success': false,
                        'statusCode': 503,
                        'message': 'Taslak kaydedilemedi, tekrar deneyin.',
                      }),
                    ),
                    503,
                    headers: const <String, String>{
                      'content-type': 'application/json; charset=utf-8',
                    },
                  );
                }
                return http.Response.bytes(
                  utf8.encode(
                    jsonEncode(<String, dynamic>{
                      'success': true,
                      'data': <String, dynamic>{'id': 'draft-tr-55'},
                    }),
                  ),
                  200,
                );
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

            vm.toggleCitySelection(findCountryByCode('TR').cities.first);
            vm.enterRouteCreationFlow();
            vm.openOriginalRouteSwipeDeck();
            await vm.loadSwipeDeckPlaces();
            vm.swipeCurrentPlaceRight();
            vm.swipeCurrentPlaceRight();
            vm.openDayPlanningStage();
            // 1 mekanı Gün 1'e ata, 1 mekanı havuzda bırak -> EXIF notu görünmeli
            vm.addPlacesToPlanDay(0, const <String>['place-ege-1']);

            await tester.pumpWidget(
              MaterialApp(
                theme: isDark
                    ? BeenHereTheme.darkTheme
                    : BeenHereTheme.lightTheme,
                home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Sonraki Adım -> Gereksinimler -> Final Rota Planı Özeti modalını aç
            await tester.tap(
              find.byKey(
                const ValueKey<String>('day-planning-next-step-button'),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const ValueKey<String>('route-requirements-stage')),
              findsOneWidget,
            );

            await tester.tap(
              find.byKey(const ValueKey<String>('requirements-save-button')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            expect(
              find.byKey(const ValueKey<String>('route-final-summary-sheet')),
              findsOneWidget,
            );
            expect(
              find.byKey(
                const ValueKey<String>('day-planning-summary-exif-note'),
              ),
              findsOneWidget,
            );
            expect(find.text('Taslak Olarak Kaydet'), findsOneWidget);

            // Rota başlığını düzenle
            await tester.enterText(
              find.byKey(
                const ValueKey<String>('route-final-summary-title-field'),
              ),
              'Ege Yaz Keşfi',
            );
            await tester.pump();
            expect(vm.draftRouteTitle, 'Ege Yaz Keşfi');

            // Taslak Olarak Kaydet -> POST /routes -> başarı bandı + "Taslağı Güncelle"
            await tester.tap(
              find.byKey(
                const ValueKey<String>('route-final-summary-confirm-button'),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(capturedPostTitle, 'Ege Yaz Keşfi');
            expect(
              find.byKey(
                const ValueKey<String>('route-final-summary-save-success'),
              ),
              findsOneWidget,
            );
            expect(find.text('Taslağı Güncelle'), findsOneWidget);

            // Sonraki güncellemede hata simüle et -> hata bandı görünmeli
            failPatchUpdate = true;
            await tester.tap(
              find.byKey(
                const ValueKey<String>('route-final-summary-confirm-button'),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(
                const ValueKey<String>('route-final-summary-save-error'),
              ),
              findsOneWidget,
            );
            expect(
              find.text('Taslak kaydedilemedi, tekrar deneyin.'),
              findsOneWidget,
            );

            // Modalı kapat
            Navigator.of(
              tester.element(
                find.byKey(
                  const ValueKey<String>('route-final-summary-sheet'),
                ),
              ),
            ).pop();
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            vm.dispose();
            apiClient.close();
          }
        },
      );
    },
  );

  group(
    'RouteBuilder - Doğrudan Swipe Deck, Sadeleştirilmiş Başlık ve 2 Sekmeli Mekan Filtresi Çekmecesi',
    () {
      testWidgets(
        '1. RouteBuilderScreen doğrudan Swipe Deck ile açılır (geri butonu yoktur); başlık 1. satırda Konum Seç, 2. satırda yalnızca kaynak özeti (Özgün Rota) gösterir',
        (tester) async {
          tester.view.physicalSize = const Size(375, 667);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final vm = RouteBuilderViewModel();
          expect(vm.isRouteCreationFlowActive, isTrue);
          expect(vm.creationStage, RouteCreationStage.swipeDeck);

          await tester.pumpWidget(
            MaterialApp(
              theme: BeenHereTheme.darkTheme,
              home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          expect(
            find.byKey(const ValueKey<String>('swipe-deck-stage-view')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('swipe-deck-stage-back-button')),
            findsNothing,
          );
          expect(
            find.byKey(
              const ValueKey<String>('route-swipe-deck-unified-header'),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('swipe-deck-unified-header-tap')),
            findsOneWidget,
          );

          final citiesText = tester.widget<Text>(
            find.byKey(const ValueKey<String>('swipe-deck-header-cities')),
          );
          final metaText = tester.widget<Text>(
            find.byKey(const ValueKey<String>('swipe-deck-header-meta')),
          );
          expect(citiesText.data, 'Konum Seç');
          expect(metaText.data, 'Özgün Rota');
          expect(metaText.data, isNot(contains('Kişi')));
          expect(metaText.data, isNot(contains('Sınırsız')));

          vm.dispose();
        },
      );

      testWidgets(
        '2. Birleşik başlığa dokununca yalnızca Konum ve Kaynak sekmeli Mekan Filtresi açılır (Tarih/Bütçe/Kişi yoktur); şehir ve kaynak seçilince başlık güncellenir',
        (tester) async {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final vm = RouteBuilderViewModel(
            clock: () => DateTime(2026, 7, 10),
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: BeenHereTheme.darkTheme,
              home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Birleşik başlığa dokun -> 2 sekmeli Mekan Filtresi çekmecesi açılır
          await tester.tap(
            find.byKey(const ValueKey<String>('swipe-deck-unified-header-tap')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(
              const ValueKey<String>('swipe-deck-route-settings-sheet'),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('route-settings-tab-locations')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('route-settings-tab-source')),
            findsOneWidget,
          );
          // Tarih, Bütçe, Kişi sekmeleri artık Mekan Filtresi içinde olmamalıdır
          expect(
            find.byKey(const ValueKey<String>('route-settings-tab-dates')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey<String>('route-settings-tab-budget')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey<String>('route-settings-tab-travelers')),
            findsNothing,
          );

          // 1. Konum sekmesi varsayılan açık -> Manuel arama ile İspanya'dan Sevilla ve Cadiz seç
          await tester.enterText(
            find.byKey(
              const ValueKey<String>('route_builder_manual_search_field'),
            ),
            'İspanya',
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('city-card-ES:Sevilla')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('city-card-ES:Cadiz')),
          );
          await tester.pumpAndSettle();

          // 2. Kaynak sekmesi -> Gezgin Rotaları'nı da çoklu seç -> 'Özgün + Gezgin Rotaları'
          await tester.tap(
            find.byKey(const ValueKey<String>('route-settings-tab-source')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('filter-source-traveler')),
          );
          await tester.pumpAndSettle();

          // Uygula ile kapat
          await tester.tap(
            find.byKey(const ValueKey<String>('route-settings-apply-button')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Sol üst başlık 1. satır: yalnızca seçili şehirler
          // 2. satır: yalnızca aktif kaynak özeti
          final citiesText = tester.widget<Text>(
            find.byKey(const ValueKey<String>('swipe-deck-header-cities')),
          );
          final metaText = tester.widget<Text>(
            find.byKey(const ValueKey<String>('swipe-deck-header-meta')),
          );
          expect(citiesText.data, 'Sevilla, Cadiz');
          expect(metaText.data, 'Özgün + Gezgin Rotaları');

          vm.dispose();
        },
      );

      testWidgets(
        '3. Mekan kaydırıldıktan sonra yeni şehir ekleme seçimleri korur; seçili şehir çıkarılınca veya Kaynak->Sıfırla basılınca onay uyarısı çıkar',
        (tester) async {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final vm = RouteBuilderViewModel();
          final es = RouteBuilderViewModel.findStaticCountryByCode('ES')!;
          final sevilla = es.cities.firstWhere((c) => c.name == 'Sevilla');
          vm.toggleCitySelection(sevilla);

          await tester.pumpWidget(
            MaterialApp(
              theme: BeenHereTheme.darkTheme,
              home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
            ),
          );
          await tester.pumpAndSettle();

          // Sevilla'daki 1 mekanı sağa, 1 mekanı sola kaydır
          vm.swipeCurrentPlaceRight();
          vm.swipeCurrentPlaceLeft();
          expect(vm.selectedDeckPlaces.length, 1);
          expect(vm.dismissedDeckPlaces.length, 1);

          // A) Yeni şehir ("Cadiz") ekle -> uyarı YOK, mekanlar korunur!
          await tester.tap(
            find.byKey(const ValueKey<String>('swipe-deck-unified-header-tap')),
          );
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(
              const ValueKey<String>('route_builder_manual_search_field'),
            ),
            'Cadiz',
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('city-card-ES:Cadiz')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              const ValueKey<String>('route_builder_manual_search_clear'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('route-settings-apply-button')),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(
              const ValueKey<String>('route-settings-location-change-warning'),
            ),
            findsNothing,
          );
          expect(vm.selectedDeckPlaces.length, 1);
          expect(vm.dismissedDeckPlaces.length, 1);
          expect(vm.swipeDeckHeaderCitiesLabel, 'Sevilla, Cadiz');

          // B) Daha önce seçilmiş "Sevilla" Seçimleriniz akordiyonu açılıp çipten çıkarılınca konum değişikliği uyarısı çıkar!
          await tester.tap(
            find.byKey(const ValueKey<String>('swipe-deck-unified-header-tap')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              const ValueKey<String>('selected-country-accordion-header-ES'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('selected-city-chip-ES:Sevilla')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('route-settings-apply-button')),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(
              const ValueKey<String>('route-settings-location-change-warning'),
            ),
            findsOneWidget,
          );

          // Vazgeç -> Sevilla ve kaydırılan mekanlar geri yüklenir
          await tester.tap(
            find.byKey(
              const ValueKey<String>('route-settings-location-warning-cancel'),
            ),
          );
          await tester.pumpAndSettle();
          expect(vm.swipeDeckHeaderCitiesLabel, 'Sevilla, Cadiz');
          expect(vm.selectedDeckPlaces.length, 1);
          expect(vm.dismissedDeckPlaces.length, 1);

          // Tekrar Sevilla'yı Seçimleriniz akordiyonundan çıkar ve "Devam Et" onayla -> Sevilla mekanları temizlenir, Cadiz kalır
          await tester.tap(
            find.byKey(const ValueKey<String>('swipe-deck-unified-header-tap')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              const ValueKey<String>('selected-country-accordion-header-ES'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('selected-city-chip-ES:Sevilla')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('route-settings-apply-button')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              const ValueKey<String>('route-settings-location-warning-confirm'),
            ),
          );
          await tester.pumpAndSettle();
          expect(vm.swipeDeckHeaderCitiesLabel, 'Cadiz');
          // Yalnızca kaldırılan "Sevilla" mekanı temizlenir; seçili kalan "Cadiz" mekanı korunur!
          expect(
            vm.selectedDeckPlaces.any((p) => p.cityName == 'Sevilla'),
            isFalse,
          );
          expect(
            vm.dismissedDeckPlaces.any((p) => p.cityName == 'Sevilla'),
            isFalse,
          );
          expect(vm.selectedDeckPlaces, isEmpty);
          expect(vm.dismissedDeckPlaces.length, 1);
          expect(vm.dismissedDeckPlaces.first.cityName, 'Cadiz');

          // C) Tekrar 1 mekan kaydır, Kaynak sekmesinden "Mekan Seçimlerini Sıfırla" -> uyarı & onay
          vm.swipeCurrentPlaceRight();
          expect(vm.hasSwipedDeckProgress, isTrue);

          await tester.tap(
            find.byKey(const ValueKey<String>('swipe-deck-filter-button')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('route-settings-tab-source')),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(
              const ValueKey<String>('route-settings-reset-deck-button'),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(
              const ValueKey<String>('swipe-deck-reset-warning-dialog'),
            ),
            findsOneWidget,
          );

          await tester.tap(
            find.byKey(
              const ValueKey<String>('swipe-deck-reset-warning-confirm'),
            ),
          );
          await tester.pumpAndSettle();
          expect(vm.hasSwipedDeckProgress, isFalse);
          expect(vm.swipeDeckHeaderCitiesLabel, 'Cadiz');

          await tester.tap(
            find.byKey(const ValueKey<String>('route-settings-apply-button')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          vm.dispose();
        },
      );

      testWidgets(
        '4. 375x667 Dark & Light temada sadeleştirilmiş Swipe Deck başlığı ve 2 sekmeli Mekan Filtresi çekmecesi sıfır overflow verir',
        (tester) async {
          for (final isDark in <bool>[true, false]) {
            if (isDark) {
              BeenHereThemeController.instance.setDark();
            } else {
              BeenHereThemeController.instance.setLight();
            }

            tester.view.physicalSize = const Size(375, 667);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
              BeenHereThemeController.instance.setDark();
            });

            final vm = RouteBuilderViewModel();
            final es = RouteBuilderViewModel.findStaticCountryByCode('ES')!;
            vm.toggleCitySelection(es.cities[0]);
            vm.toggleCitySelection(es.cities[1]);
            vm.swipeCurrentPlaceRight();

            await tester.pumpWidget(
              MaterialApp(
                theme: isDark
                    ? BeenHereTheme.darkTheme
                    : BeenHereTheme.lightTheme,
                home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Mekan Filtresi çekmecesini aç ve 2 sekmenin tamamında sıfır overflow doğrula
            await tester.tap(
              find.byKey(
                const ValueKey<String>('swipe-deck-unified-header-tap'),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            for (final tabKey in const <String>[
              'route-settings-tab-locations',
              'route-settings-tab-source',
            ]) {
              final tabFinder = find.byKey(ValueKey<String>(tabKey));
              await tester.ensureVisible(tabFinder);
              await tester.tap(tabFinder);
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }

            await tester.tap(
              find.byKey(const ValueKey<String>('route-settings-apply-button')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            vm.dispose();
          }
        },
      );
    },
  );

  group(
    'RouteLocationsSelectorBody - Airbnb Click-Focus, Kademeli Kilit, Çoklu Seçim & Manuel Arama İstisnası',
    () {
      tearDown(() {
        BeenHereThemeController.instance.setDark();
      });

      testWidgets(
        '1. İlk açılışta 3 Airbnb kartı tamamen kapalı başlar; dropdown, çip ve ülke listesi görünmez',
        (WidgetTester tester) async {
          final vm = RouteBuilderViewModel();

          await tester.pumpWidget(
            MaterialApp(
              theme: BeenHereTheme.lightTheme,
              home: Scaffold(body: RouteLocationsSelectorBody(viewModel: vm)),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Sadece 3 kapalı özet kartı görünür
          expect(
            find.byKey(const ValueKey<String>('location-focus-card-continents')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('location-focus-card-regions')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('location-focus-card-countries')),
            findsOneWidget,
          );
          expect(find.text('Kıtalar'), findsOneWidget);
          expect(find.text('Kıta seçin'), findsOneWidget);
          expect(find.text('Bölgeler'), findsOneWidget);
          expect(find.text('Önce kıta seçin'), findsOneWidget);
          expect(find.text('Ülkeler'), findsOneWidget);
          expect(find.text('Önce bölge seçin'), findsOneWidget);

          // Hiçbir dropdown tetikleyicisi, çip, Seçimleriniz veya bağımsız sonuç bölümü görünmez
          expect(
            find.byKey(const ValueKey<String>('location-dropdown-continents')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey<String>('location-dropdown-regions')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey<String>('location-dropdown-countries')),
            findsNothing,
          );
          expect(
            find.byKey(
              const ValueKey<String>('route_builder_independent_results_section'),
            ),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey<String>('route_builder_selections_summary')),
            findsNothing,
          );
          expect(find.text('İspanya'), findsNothing);
          expect(find.text('Sevilla'), findsNothing);

          vm.dispose();
        },
      );

      testWidgets(
        '2. Üst kademe kilidi ve cascade temizleme: kıta olmadan bölge/ülke açılamaz, kıta çıkarılınca alt filtreler temizlenir ama seçili şehirler korunur',
        (WidgetTester tester) async {
          final vm = RouteBuilderViewModel();

          // A) ViewModel kilit doğrulaması: kıta yokken bölge & ülke seçimi strict no-op
          expect(vm.canSelectFilterRegions, isFalse);
          expect(vm.canSelectFilterCountries, isFalse);
          vm.toggleFilterRegion('western_europe');
          vm.toggleFilterCountry('ES');
          expect(vm.selectedFilterRegionIds, isEmpty);
          expect(vm.selectedFilterCountryCodes, isEmpty);
          expect(vm.cascadingDisplayedCountries, isEmpty);

          await tester.pumpWidget(
            MaterialApp(
              theme: BeenHereTheme.darkTheme,
              home: Scaffold(body: RouteLocationsSelectorBody(viewModel: vm)),
            ),
          );
          await tester.pumpAndSettle();

          // B) UI'da kilitli "Bölgeler" kartına tıklanırsa Bölgeler açılmaz, Kıtalar kartına yönlendirir
          await tester.tap(
            find.byKey(const ValueKey<String>('location-focus-header-regions')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('location-dropdown-regions')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey<String>('location-dropdown-continents')),
            findsOneWidget,
          );

          // Kilitli "Ülkeler ve Şehirler" kartına tıklanırsa yine açılamaz
          await tester.tap(
            find.byKey(
              const ValueKey<String>('location-focus-header-countries'),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('location-dropdown-countries')),
            findsNothing,
          );

          // C) Avrupa + Asya seç, ardından Batı Avrupa + Doğu Asya seç, ülke filtreleri ES + JP ekle
          vm.toggleFilterContinent('europe');
          vm.toggleFilterContinent('asia');
          // Seçilmeyen Afrika bölgesini seçmeye çalışmak no-op olmalı!
          vm.toggleFilterRegion('north_africa');
          expect(vm.selectedFilterRegionIds, isEmpty);

          vm.toggleFilterRegion('western_europe');
          vm.toggleFilterRegion('east_asia');
          // Seçilmeyen bölgenin ülkesini (MA) filtrelemeye çalışmak no-op olmalı!
          vm.toggleFilterCountry('MA');
          expect(vm.selectedFilterCountryCodes, isEmpty);

          vm.toggleFilterCountry('ES');
          vm.toggleFilterCountry('JP');
          expect(vm.selectedFilterCountryCodes, {'ES', 'JP'});

          // Rota için ES:Sevilla ve JP:Tokyo şehirlerini seç
          final spain = RouteBuilderViewModel.findStaticCountryByCode('ES')!;
          final japan = RouteBuilderViewModel.findStaticCountryByCode('JP')!;
          vm.toggleCitySelection(spain.cities.first); // Sevilla
          vm.toggleCitySelection(japan.cities.first); // Tokyo
          expect(vm.selectedCityKeys, {'ES:Sevilla', 'JP:Tokyo'});

          // D) Asya kıtasını çıkar -> east_asia ve JP filtreleri cascade temizlenir;
          // ancak ES:Sevilla ve JP:Tokyo rota seçimleri ASLA silinmez!
          vm.removeFilterContinent('asia');
          expect(vm.selectedFilterContinentIds, {'europe'});
          expect(vm.selectedFilterRegionIds, {'western_europe'});
          expect(vm.selectedFilterCountryCodes, {'ES'});
          expect(vm.selectedCityKeys, {'ES:Sevilla', 'JP:Tokyo'});
          expect(vm.selectedCountryCodes, {'ES', 'JP'});
          expect(
            vm.groupedAvailableFilterRegions.every(
              (g) => g.continentId == 'europe',
            ),
            isTrue,
          );

          // clearCascadingLocationFilters tüm filtreleri sıfırlar ama rota şehirlerini korur
          vm.clearCascadingLocationFilters();
          expect(vm.selectedFilterContinentIds, isEmpty);
          expect(vm.selectedFilterRegionIds, isEmpty);
          expect(vm.selectedFilterCountryCodes, isEmpty);
          expect(vm.selectedCityKeys, {'ES:Sevilla', 'JP:Tokyo'});

          vm.dispose();
        },
      );

      testWidgets(
        '3. Çoklu kıta -> gruplanmış bölgeler -> gruplanmış ülkeler -> şehir seçimi ve Seçimleriniz akordiyon/çip kaldırma akışı',
        (WidgetTester tester) async {
          tester.view.physicalSize = const Size(412, 892);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final vm = RouteBuilderViewModel();

          await tester.pumpWidget(
            MaterialApp(
              theme: BeenHereTheme.darkTheme,
              home: Scaffold(body: RouteLocationsSelectorBody(viewModel: vm)),
            ),
          );
          await tester.pumpAndSettle();

          // 1. Kart 1 (Kıtalar) aç -> dropdown aç -> Avrupa & Asya çoklu seç
          await tester.tap(
            find.byKey(const ValueKey<String>('location-focus-header-continents')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('location-dropdown-continents')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('continent-option-europe')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('continent-option-asia')),
          );
          await tester.pumpAndSettle();

          // Kıtalar kartı içinde seçili kıta çipleri görünür
          expect(
            find.byKey(const ValueKey<String>('filter-continent-chip-europe')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('filter-continent-chip-asia')),
            findsOneWidget,
          );

          // 2. Kart 2 (Bölgeler) aç -> Kart 1 kapanır ve özette "Avrupa, Asya" yazar
          await tester.tap(
            find.byKey(const ValueKey<String>('location-focus-header-regions')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('location-dropdown-continents')),
            findsNothing,
          );
          expect(find.text('Avrupa, Asya'), findsOneWidget);

          // Bölgeler dropdown'ını aç -> YALNIZCA Avrupa ve Asya bölgeleri gruplanmış görünür
          await tester.tap(
            find.byKey(const ValueKey<String>('location-dropdown-regions')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('region-option-western_europe')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('region-option-east_asia')),
            findsOneWidget,
          );
          // Seçilmeyen kıtaların bölgeleri ASLA görünmez!
          expect(
            find.byKey(const ValueKey<String>('region-option-north_africa')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey<String>('region-option-usa_canada')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey<String>('region-option-australia_nz')),
            findsNothing,
          );

          await tester.tap(
            find.byKey(const ValueKey<String>('region-option-western_europe')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('region-option-east_asia')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('filter-region-chip-western_europe')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('filter-region-chip-east_asia')),
            findsOneWidget,
          );

          // 3. Kart 3 (Ülkeler) aç -> Kart 2 kapanır ve özette "Batı Avrupa, Doğu Asya" yazar
          await tester.tap(
            find.byKey(const ValueKey<String>('location-focus-header-countries')),
          );
          await tester.pumpAndSettle();
          expect(find.text('Batı Avrupa, Doğu Asya'), findsOneWidget);

          // Henüz ülke seçilmediği için 3. kart açık olsa bile alttaki bağımsız
          // "Ülkeler ve Şehirler" bölümü GÖRÜNMEZ!
          expect(vm.areAllCascadingFiltersSelected, isFalse);
          expect(
            find.byKey(
              const ValueKey<String>('route_builder_independent_results_section'),
            ),
            findsNothing,
          );
          expect(find.byKey(const ValueKey<String>('country-banner-ES')), findsNothing);

          // Gruplanmış ülkeler dropdown'ından ES ve JP seç -> 3 filtre tamamlandığı anda
          // alttaki bağımsız "Ülkeler ve Şehirler" bölümü görünür!
          await tester.tap(
            find.byKey(const ValueKey<String>('location-dropdown-countries')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('country-option-ES')),
          );
          await tester.pumpAndSettle();
          expect(vm.areAllCascadingFiltersSelected, isTrue);
          expect(
            find.byKey(
              const ValueKey<String>('route_builder_independent_results_section'),
            ),
            findsOneWidget,
          );
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('country-option-JP')),
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('country-option-JP')),
          );
          await tester.pumpAndSettle();

          // Dropdown'ı kapat ve filtre çiplerini doğrula
          await tester.tap(
            find.byKey(const ValueKey<String>('location-dropdown-countries')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('filter-country-chip-ES')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('filter-country-chip-JP')),
            findsOneWidget,
          );

          // 3. Kartı da kapat (tüm 3 Airbnb kartı kapalı!) -> Ülkeler özetinde "İspanya, Japonya"
          // yazar ve alttaki bağımsız Ülkeler ve Şehirler bölümü görünmeye DEVAM EDER!
          await tester.tap(
            find.byKey(const ValueKey<String>('location-focus-header-countries')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('location-dropdown-countries')),
            findsNothing,
          );
          expect(find.text('İspanya, Japonya'), findsOneWidget);
          expect(
            find.byKey(
              const ValueKey<String>('route_builder_independent_results_section'),
            ),
            findsOneWidget,
          );
          expect(find.text('2 ülke'), findsOneWidget);

          // 4. Şehir kartlarından Sevilla, Cadiz ve Tokyo seç
          await tester.tap(
            find.byKey(const ValueKey<String>('city-card-ES:Sevilla')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('city-card-ES:Cadiz')),
          );
          await tester.pumpAndSettle();

          final outerScrollable = find
              .descendant(
                of: find.byKey(
                  const ValueKey<String>('wizard-step-locations-scroll-view'),
                ),
                matching: find.byType(Scrollable),
              )
              .first;
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey<String>('city-card-JP:Tokyo')),
            260,
            scrollable: outerScrollable,
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('city-card-JP:Tokyo')),
          );
          await tester.pumpAndSettle();

          // Yukarı çık ve "Seçimleriniz" akordiyonlarını doğrula
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey<String>('route_builder_selections_summary')),
            -350,
            scrollable: outerScrollable,
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey<String>('selected-country-accordion-ES')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('selected-country-accordion-JP')),
            findsOneWidget,
          );
          expect(
            tester
                .widget<Text>(
                  find.byKey(
                    const ValueKey<String>(
                      'selected-country-accordion-summary-ES',
                    ),
                  ),
                )
                .data,
            'Sevilla, Cadiz',
          );
          expect(
            tester
                .widget<Text>(
                  find.byKey(
                    const ValueKey<String>(
                      'selected-country-accordion-summary-JP',
                    ),
                  ),
                )
                .data,
            'Tokyo',
          );
          // Akordiyonlar varsayılan olarak KAPALI başlar -> şehir çipleri henüz görünmez!
          expect(
            find.byKey(const ValueKey<String>('selected-city-chip-ES:Sevilla')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey<String>('selected-city-chip-ES:Cadiz')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey<String>('selected-city-chip-JP:Tokyo')),
            findsNothing,
          );

          // ES akordiyon başlığına tıkla -> açılır ve şehir çiplerini gösterir; tekrar tıklayınca kapanır
          await tester.tap(
            find.byKey(
              const ValueKey<String>('selected-country-accordion-header-ES'),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('selected-city-chip-ES:Sevilla')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('selected-city-chip-ES:Cadiz')),
            findsOneWidget,
          );

          await tester.tap(
            find.byKey(
              const ValueKey<String>('selected-country-accordion-header-ES'),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('selected-city-chip-ES:Sevilla')),
            findsNothing,
          );

          // Tekrar aç ve çipten kaldır: Sevilla çıkar -> özet "Cadiz" olur;
          // JP akordiyonunu açıp Tokyo'yu çıkar -> Japonya tamamen kalkar
          await tester.tap(
            find.byKey(
              const ValueKey<String>('selected-country-accordion-header-ES'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('selected-city-chip-ES:Sevilla')),
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<Text>(
                  find.byKey(
                    const ValueKey<String>(
                      'selected-country-accordion-summary-ES',
                    ),
                  ),
                )
                .data,
            'Cadiz',
          );
          expect(vm.selectedCityKeys, {'ES:Cadiz', 'JP:Tokyo'});

          await tester.tap(
            find.byKey(
              const ValueKey<String>('selected-country-accordion-header-JP'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('selected-city-chip-JP:Tokyo')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('selected-country-accordion-JP')),
            findsNothing,
          );
          expect(vm.selectedCountryCodes, {'ES'});
          expect(vm.selectedCityKeys, {'ES:Cadiz'});

          vm.dispose();
        },
      );

      testWidgets(
        '4. Manuel arama istisnası: kıta/bölge kilidi olmadan tüm dünyadan arar, üst kartları gizler ve temizleyince eski filtreler geri gelir',
        (WidgetTester tester) async {
          final vm = RouteBuilderViewModel();
          // Önce sadece Afrika kıtasını seçmiş olalım (Tokyo Afrika'da değil!)
          vm.toggleFilterContinent('africa');
          vm.toggleFilterRegion('north_africa');

          await tester.pumpWidget(
            MaterialApp(
              theme: BeenHereTheme.lightTheme,
              home: Scaffold(body: RouteLocationsSelectorBody(viewModel: vm)),
            ),
          );
          await tester.pumpAndSettle();

          // Manuel aramaya "Tokyo" yaz -> Kıtalar/Bölgeler kartları gizlenir, Afrika filtresi devre dışı kalır!
          await tester.enterText(
            find.byKey(const ValueKey<String>('route_builder_manual_search_field')),
            'Tokyo',
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey<String>('location-focus-card-continents')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey<String>('location-focus-card-regions')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey<String>('location-focus-card-countries')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey<String>('route_builder_manual_search_banner')),
            findsOneWidget,
          );

          // Sadece Japonya ve eşleşen Tokyo şehri gelir (Kyoto/Osaka gizlenir)
          expect(
            find.byKey(const ValueKey<String>('country-banner-JP')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('city-card-JP:Tokyo')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('city-card-JP:Kyoto')),
            findsNothing,
          );

          // Ülke adı ("Japonya") yazılınca Japonya'nın tüm şehirleri gelir
          await tester.enterText(
            find.byKey(const ValueKey<String>('route_builder_manual_search_field')),
            'Japonya',
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('city-card-JP:Tokyo')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('city-card-JP:Kyoto')),
            findsOneWidget,
          );

          // Temizle butonu -> kademeli kartlar ve mevcut Afrika + Kuzey Afrika seçimleri geri döner!
          await tester.tap(
            find.byKey(const ValueKey<String>('route_builder_manual_search_clear')),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey<String>('location-focus-card-continents')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('location-focus-card-regions')),
            findsOneWidget,
          );
          expect(find.text('Afrika'), findsOneWidget);
          expect(find.text('Kuzey Afrika'), findsOneWidget);
          expect(vm.selectedFilterContinentIds, {'africa'});
          expect(vm.selectedFilterRegionIds, {'north_africa'});

          vm.dispose();
        },
      );

      test(
        '5. MockClient backend doğrulaması: GET /geography/regions?continents=EUROPE,ASIA, GET /geography/countries?continents=...&regions=...&include_cities=true ve manuel arama (continents/regions OLMADAN!)',
        () async {
          final capturedUris = <Uri>[];

          final mockClient = MockClient((request) async {
            capturedUris.add(request.url);

            if (request.url.path == '/geography/regions') {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{
                      'lang': 'tr',
                      'continents_filter': <String>['EUROPE', 'ASIA'],
                      'total': 2,
                      'regions': <Map<String, dynamic>>[],
                      'grouped': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'continent_code': 'EUROPE',
                          'continent_name': 'Avrupa',
                          'regions': <Map<String, dynamic>>[
                            <String, dynamic>{
                              'id': 'balkans',
                              'uuid': 'reg-balkans',
                              'code': 'balkans',
                              'continent_code': 'EUROPE',
                              'name': 'Balkanlar',
                              'default_name': 'Balkanlar',
                              'name_translations': <String, String>{
                                'tr': 'Balkanlar',
                              },
                              'image_url': '',
                              'country_codes': <String>['TR'],
                              'country_names': <String>['Türkiye'],
                              'places_count': 10,
                              'routes_count': 4,
                            },
                          ],
                        },
                        <String, dynamic>{
                          'continent_code': 'ASIA',
                          'continent_name': 'Asya',
                          'regions': <Map<String, dynamic>>[
                            <String, dynamic>{
                              'id': 'central_asia',
                              'uuid': 'reg-central-asia',
                              'code': 'central_asia',
                              'continent_code': 'ASIA',
                              'name': 'Orta Asya',
                              'default_name': 'Orta Asya',
                              'name_translations': <String, String>{
                                'tr': 'Orta Asya',
                              },
                              'image_url': '',
                              'country_codes': <String>['UZ'],
                              'country_names': <String>['Özbekistan'],
                              'places_count': 6,
                              'routes_count': 2,
                            },
                          ],
                        },
                      ],
                    },
                  }),
                ),
                200,
                headers: const <String, String>{
                  'content-type': 'application/json; charset=utf-8',
                },
              );
            }

            if (request.url.path == '/geography/countries') {
              final q = request.url.queryParameters['q'];
              if (q != null && q.isNotEmpty) {
                // Manuel arama yanıtı: yerel katalogda olmayan Portekiz -> Lizbon
                return http.Response.bytes(
                  utf8.encode(
                    jsonEncode(<String, dynamic>{
                      'success': true,
                      'data': <String, dynamic>{
                        'lang': 'tr',
                        'total': 1,
                        'grouped': <Map<String, dynamic>>[],
                        'countries': <Map<String, dynamic>>[
                          <String, dynamic>{
                            'id': 'country-pt',
                            'code': 'PT',
                            'continent_code': 'EUROPE',
                            'name': 'Portekiz',
                            'default_name': 'Portekiz',
                            'name_translations': <String, String>{
                              'tr': 'Portekiz',
                              'en': 'Portugal',
                            },
                            'aliases': <String>['Portugal'],
                            'flag_emoji': '🇵🇹',
                            'image_url': '',
                            'places_count': 4,
                            'routes_count': 1,
                            'cities': <Map<String, dynamic>>[
                              <String, dynamic>{
                                'id': 'city-lisbon',
                                'slug': 'pt:lizbon',
                                'country_code': 'PT',
                                'name': 'Lizbon',
                                'default_name': 'Lizbon',
                                'name_translations': <String, String>{
                                  'tr': 'Lizbon',
                                  'en': 'Lisbon',
                                },
                                'image_url': '',
                                'is_popular': true,
                                'places_count': 4,
                                'routes_count': 1,
                              },
                            ],
                          },
                        ],
                      },
                    }),
                  ),
                  200,
                  headers: const <String, String>{
                    'content-type': 'application/json; charset=utf-8',
                  },
                );
              }

              // Kademeli çoklu bölge ülke yanıtı
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{
                      'lang': 'tr',
                      'total': 2,
                      'countries': <Map<String, dynamic>>[],
                      'grouped': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'region_id': 'balkans',
                          'region_code': 'balkans',
                          'region_name': 'Balkanlar',
                          'continent_code': 'EUROPE',
                          'continent_name': 'Avrupa',
                          'countries': <Map<String, dynamic>>[
                            <String, dynamic>{
                              'id': 'country-tr',
                              'code': 'TR',
                              'continent_code': 'EUROPE',
                              'name': 'Türkiye',
                              'default_name': 'Türkiye',
                              'name_translations': <String, String>{
                                'tr': 'Türkiye',
                              },
                              'flag_emoji': '🇹🇷',
                              'image_url': '',
                              'places_count': 10,
                              'routes_count': 4,
                              'region_ids': <String>['balkans'],
                              'cities': <Map<String, dynamic>>[
                                <String, dynamic>{
                                  'id': 'city-ist',
                                  'slug': 'tr:istanbul',
                                  'country_code': 'TR',
                                  'name': 'İstanbul',
                                  'default_name': 'İstanbul',
                                  'name_translations': <String, String>{
                                    'tr': 'İstanbul',
                                  },
                                  'image_url': '',
                                  'is_popular': true,
                                  'places_count': 10,
                                  'routes_count': 4,
                                },
                              ],
                            },
                          ],
                        },
                        <String, dynamic>{
                          'region_id': 'central_asia',
                          'region_code': 'central_asia',
                          'region_name': 'Orta Asya',
                          'continent_code': 'ASIA',
                          'continent_name': 'Asya',
                          'countries': <Map<String, dynamic>>[
                            <String, dynamic>{
                              'id': 'country-uz',
                              'code': 'UZ',
                              'continent_code': 'ASIA',
                              'name': 'Özbekistan',
                              'default_name': 'Özbekistan',
                              'name_translations': <String, String>{
                                'tr': 'Özbekistan',
                              },
                              'flag_emoji': '🇺🇿',
                              'image_url': '',
                              'places_count': 6,
                              'routes_count': 2,
                              'region_ids': <String>['central_asia'],
                              'cities': <Map<String, dynamic>>[
                                <String, dynamic>{
                                  'id': 'city-samarkand',
                                  'slug': 'uz:semerkant',
                                  'country_code': 'UZ',
                                  'name': 'Semerkant',
                                  'default_name': 'Semerkant',
                                  'name_translations': <String, String>{
                                    'tr': 'Semerkant',
                                  },
                                  'image_url': '',
                                  'is_popular': true,
                                  'places_count': 6,
                                  'routes_count': 2,
                                },
                              ],
                            },
                          ],
                        },
                      ],
                    },
                  }),
                ),
                200,
                headers: const <String, String>{
                  'content-type': 'application/json; charset=utf-8',
                },
              );
            }

            return http.Response('Not Found', 404);
          });

          final apiClient = BeenHereApiClient(
            baseUrl: 'https://api.beenhere.test',
            client: mockClient,
          );
          final store = GeographyStore(
            apiService: GeographyApiService(apiClient: apiClient),
          );
          final vm = RouteBuilderViewModel(geographyStore: store);

          // 1. Çoklu kıta seçimi -> GET /geography/regions?continents=EUROPE,ASIA
          vm.toggleFilterContinent('europe');
          vm.toggleFilterContinent('asia');
          await Future<void>.delayed(Duration.zero);

          final regionRequests = capturedUris
              .where((u) => u.path == '/geography/regions')
              .toList();
          expect(regionRequests, isNotEmpty);
          expect(regionRequests.last.queryParameters['continents'], 'EUROPE,ASIA');
          expect(
            vm.groupedAvailableFilterRegions
                .expand((g) => g.regions)
                .map((r) => r.id)
                .toList(),
            ['balkans', 'central_asia'],
          );

          // 2. Çoklu bölge seçimi -> GET /geography/countries?continents=EUROPE,ASIA&regions=balkans,central_asia&include_cities=true
          vm.toggleFilterRegion('balkans');
          vm.toggleFilterRegion('central_asia');
          await Future<void>.delayed(Duration.zero);

          final cascadingCountryRequests = capturedUris
              .where(
                (u) =>
                    u.path == '/geography/countries' &&
                    !u.queryParameters.containsKey('q'),
              )
              .toList();
          expect(cascadingCountryRequests, isNotEmpty);
          final lastCascadingUri = cascadingCountryRequests.last;
          expect(lastCascadingUri.queryParameters['continents'], 'EUROPE,ASIA');
          expect(
            lastCascadingUri.queryParameters['regions'],
            'balkans,central_asia',
          );
          expect(lastCascadingUri.queryParameters['include_cities'], 'true');
          // Henüz ülke seçilmediği için cascadingDisplayedCountries boştur,
          // ancak groupedAvailableFilterCountries TR ve UZ'yi sunar
          expect(vm.areAllCascadingFiltersSelected, isFalse);
          expect(vm.cascadingDisplayedCountries, isEmpty);
          expect(
            vm.groupedAvailableFilterCountries
                .expand((g) => g.countries)
                .map((c) => c.code)
                .toList(),
            ['TR', 'UZ'],
          );

          // Ülkeler seçilince 3 filtre tamamlanır ve TR & UZ alttaki bağımsız bölümde döner
          vm.toggleFilterCountry('TR');
          vm.toggleFilterCountry('UZ');
          expect(vm.areAllCascadingFiltersSelected, isTrue);
          expect(
            vm.cascadingDisplayedCountries.map((c) => c.code).toList(),
            ['TR', 'UZ'],
          );

          // Uzaktan gelen Özbekistan -> Semerkant seçildiğinde Seçimleriniz listesinde eksiksiz görünür!
          final uzbekistan = vm.cascadingDisplayedCountries.firstWhere(
            (c) => c.code == 'UZ',
          );
          vm.toggleCitySelection(uzbekistan.cities.first);
          expect(vm.selectedCitiesGroupedByCountry.length, 1);
          expect(vm.selectedCitiesGroupedByCountry.first.countryName, 'Özbekistan');
          expect(
            vm.selectedCitiesGroupedByCountry.first.cities.first.name,
            'Semerkant',
          );

          // 3. Manuel arama -> GET /geography/countries?include_cities=true&q=Lizbon (continents & regions ASLA GÖNDERİLMEZ!)
          vm.updateManualLocationSearchQuery('Lizbon');
          await Future<void>.delayed(Duration.zero);

          final manualSearchRequests = capturedUris
              .where(
                (u) =>
                    u.path == '/geography/countries' &&
                    u.queryParameters['q'] == 'Lizbon',
              )
              .toList();
          expect(manualSearchRequests.length, 1);
          final manualUri = manualSearchRequests.single;
          expect(manualUri.queryParameters['include_cities'], 'true');
          expect(manualUri.queryParameters.containsKey('continents'), isFalse);
          expect(manualUri.queryParameters.containsKey('regions'), isFalse);

          expect(
            vm.cascadingDisplayedCountries.map((c) => c.code).toList(),
            ['PT'],
          );
          final portugal = vm.cascadingDisplayedCountries.single;
          expect(
            vm
                .getCascadingDisplayedCitiesForCountry(portugal)
                .map((c) => c.name)
                .toList(),
            ['Lizbon'],
          );
          vm.toggleCitySelection(portugal.cities.single);
          expect(
            vm.selectedCitiesGroupedByCountry.map((g) => g.countryCode).toList(),
            ['UZ', 'PT'],
          );

          vm.dispose();
          store.dispose();
          apiClient.close();
        },
      );

      testWidgets(
        '6. 375x667 mobil boyutta Dark & Light temada tüm durumlar (kapalı kartlar, açık dropdown+çipler, Seçimleriniz, manuel arama) sıfır overflow verir',
        (WidgetTester tester) async {
          for (final isDark in <bool>[true, false]) {
            if (isDark) {
              BeenHereThemeController.instance.setDark();
            } else {
              BeenHereThemeController.instance.setLight();
            }

            tester.view.physicalSize = const Size(375, 667);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
              BeenHereThemeController.instance.setDark();
            });

            final vm = RouteBuilderViewModel();

            await tester.pumpWidget(
              MaterialApp(
                theme: isDark
                    ? BeenHereTheme.darkTheme
                    : BeenHereTheme.lightTheme,
                home: Scaffold(
                  body: RouteLocationsSelectorBody(
                    key: ValueKey<bool>(isDark),
                    viewModel: vm,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Kart 1 açık + dropdown açık + çoklu kıta seçimi
            await tester.tap(
              find.byKey(
                const ValueKey<String>('location-focus-header-continents'),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const ValueKey<String>('location-dropdown-continents')),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const ValueKey<String>('continent-option-europe')),
            );
            await tester.tap(
              find.byKey(const ValueKey<String>('continent-option-asia')),
            );
            await tester.tap(
              find.byKey(const ValueKey<String>('continent-option-africa')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Kart 2 açık + gruplanmış dropdown + çoklu bölge seçimi
            await tester.tap(
              find.byKey(const ValueKey<String>('location-focus-header-regions')),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const ValueKey<String>('location-dropdown-regions')),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const ValueKey<String>('region-option-western_europe')),
            );
            await tester.tap(
              find.byKey(const ValueKey<String>('region-option-east_asia')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Kart 3 açık + gruplanmış ülke dropdown + şehir seçimi + Seçimleriniz akordiyonları
            await tester.tap(
              find.byKey(
                const ValueKey<String>('location-focus-header-countries'),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const ValueKey<String>('location-dropdown-countries')),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const ValueKey<String>('country-option-ES')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            await tester.tap(
              find.byKey(const ValueKey<String>('location-focus-header-countries')),
            );
            await tester.pumpAndSettle();
            expect(
              find.byKey(
                const ValueKey<String>('route_builder_independent_results_section'),
              ),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);
            await tester.tap(
              find.byKey(const ValueKey<String>('city-card-ES:Sevilla')),
            );
            await tester.tap(
              find.byKey(const ValueKey<String>('city-card-ES:Cadiz')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Manuel arama durumu
            await tester.enterText(
              find.byKey(
                const ValueKey<String>('route_builder_manual_search_field'),
              ),
              'Tokyo',
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            vm.dispose();
          }
        },
      );

      testWidgets(
        '7. Elle aramadan seçilen İstanbul & Tokyo için kıta/bölge/ülke filtreleri otomatik çoklu işaretlenir; arama temizlenince 3 kart kapalıyken bile alttaki bağımsız bölümde her iki ülke görünür',
        (WidgetTester tester) async {
          tester.view.physicalSize = const Size(375, 667);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final vm = RouteBuilderViewModel();

          await tester.pumpWidget(
            MaterialApp(
              theme: BeenHereTheme.darkTheme,
              home: Scaffold(body: RouteLocationsSelectorBody(viewModel: vm)),
            ),
          );
          await tester.pumpAndSettle();

          // Başlangıçta hiçbir filtre seçili değil ve alttaki bağımsız bölüm gizli
          expect(vm.selectedFilterContinentIds, isEmpty);
          expect(vm.selectedFilterRegionIds, isEmpty);
          expect(vm.selectedFilterCountryCodes, isEmpty);
          expect(vm.shouldShowCountryCitiesResults, isFalse);
          expect(
            find.byKey(
              const ValueKey<String>('route_builder_independent_results_section'),
            ),
            findsNothing,
          );

          // 1. Elle "İstanbul" arat ve İstanbul'u seç -> TR'nin kıta/bölge/ülke filtreleri otomatik işaretlenir
          await tester.enterText(
            find.byKey(const ValueKey<String>('route_builder_manual_search_field')),
            'İstanbul',
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('city-card-TR:İstanbul')),
          );
          await tester.pumpAndSettle();

          expect(vm.selectedCityKeys, {'TR:İstanbul'});
          expect(vm.selectedFilterContinentIds, {'europe'});
          expect(vm.selectedFilterRegionIds, {'western_europe'});
          expect(vm.selectedFilterCountryCodes, {'TR'});

          // 2. Elle "Tokyo" arat ve Tokyo'yu seç -> JP'nin kıta/bölge/ülke filtreleri de çoklu olarak eklenir!
          await tester.enterText(
            find.byKey(const ValueKey<String>('route_builder_manual_search_field')),
            'Tokyo',
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('city-card-JP:Tokyo')),
          );
          await tester.pumpAndSettle();

          expect(vm.selectedCityKeys, {'TR:İstanbul', 'JP:Tokyo'});
          expect(vm.selectedFilterContinentIds, {'europe', 'asia'});
          expect(vm.selectedFilterRegionIds, {'western_europe', 'east_asia'});
          expect(vm.selectedFilterCountryCodes, {'TR', 'JP'});

          // 3. Manuel aramayı temizle -> 3 Airbnb kartı kapalı halde özetleri gösterir VE
          // alttaki bağımsız "Ülkeler ve Şehirler" bölümünde hem Türkiye hem Japonya görünür!
          await tester.tap(
            find.byKey(const ValueKey<String>('route_builder_manual_search_clear')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          expect(vm.areAllCascadingFiltersSelected, isTrue);
          expect(vm.shouldShowCountryCitiesResults, isTrue);
          expect(find.text('Avrupa, Asya'), findsOneWidget);
          expect(find.text('Batı Avrupa, Doğu Asya'), findsOneWidget);
          expect(find.text('Türkiye, Japonya'), findsOneWidget);
          expect(
            find.byKey(
              const ValueKey<String>('route_builder_independent_results_section'),
            ),
            findsOneWidget,
          );
          expect(find.text('2 ülke'), findsOneWidget);
          expect(
            vm.cascadingDisplayedCountries.map((c) => c.code).toList(),
            ['TR', 'JP'],
          );

          final outerScrollable = find
              .descendant(
                of: find.byKey(
                  const ValueKey<String>('wizard-step-locations-scroll-view'),
                ),
                matching: find.byType(Scrollable),
              )
              .first;
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey<String>('country-banner-TR')),
            240,
            scrollable: outerScrollable,
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('country-banner-TR')),
            findsOneWidget,
          );

          await tester.scrollUntilVisible(
            find.byKey(const ValueKey<String>('country-banner-JP')),
            240,
            scrollable: outerScrollable,
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('country-banner-JP')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          vm.dispose();
        },
      );

      test(
        '8. MockClient uzak manuel arama: yerel katalogda olmayan uzak ülke (Portekiz/Lizbon) ve İstanbul seçilince gerçek bölge/kıta otomatik işaretlenir, arama temizlenince altta eksiksiz kalır',
        () async {
          final capturedUris = <Uri>[];

          final mockClient = MockClient((request) async {
            capturedUris.add(request.url);

            if (request.url.path == '/geography/countries' &&
                request.url.queryParameters['q'] == 'İstanbul') {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{
                      'lang': 'tr',
                      'total': 1,
                      'grouped': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'region_id': 'balkans',
                          'region_code': 'balkans',
                          'region_name': 'Balkanlar',
                          'continent_code': 'EUROPE',
                          'continent_name': 'Avrupa',
                          'countries': <Map<String, dynamic>>[
                            <String, dynamic>{
                              'id': 'country-tr',
                              'code': 'TR',
                              'continent_code': 'EUROPE',
                              'name': 'Türkiye',
                              'default_name': 'Türkiye',
                              'name_translations': <String, String>{
                                'tr': 'Türkiye',
                              },
                              'flag_emoji': '🇹🇷',
                              'image_url': '',
                              'places_count': 10,
                              'routes_count': 4,
                              'region_ids': <String>['balkans'],
                              'region_names': <String>['Balkanlar'],
                              'cities': <Map<String, dynamic>>[
                                <String, dynamic>{
                                  'id': 'city-ist',
                                  'slug': 'tr:istanbul',
                                  'country_code': 'TR',
                                  'name': 'İstanbul',
                                  'default_name': 'İstanbul',
                                  'name_translations': <String, String>{
                                    'tr': 'İstanbul',
                                  },
                                  'image_url': '',
                                  'is_popular': true,
                                  'places_count': 10,
                                  'routes_count': 4,
                                },
                              ],
                            },
                          ],
                        },
                      ],
                      'countries': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'id': 'country-tr',
                          'code': 'TR',
                          'continent_code': 'EUROPE',
                          'name': 'Türkiye',
                          'default_name': 'Türkiye',
                          'name_translations': <String, String>{'tr': 'Türkiye'},
                          'flag_emoji': '🇹🇷',
                          'image_url': '',
                          'places_count': 10,
                          'routes_count': 4,
                          'region_ids': <String>['balkans'],
                          'region_names': <String>['Balkanlar'],
                          'cities': <Map<String, dynamic>>[
                            <String, dynamic>{
                              'id': 'city-ist',
                              'slug': 'tr:istanbul',
                              'country_code': 'TR',
                              'name': 'İstanbul',
                              'default_name': 'İstanbul',
                              'name_translations': <String, String>{
                                'tr': 'İstanbul',
                              },
                              'image_url': '',
                              'is_popular': true,
                              'places_count': 10,
                              'routes_count': 4,
                            },
                          ],
                        },
                      ],
                    },
                  }),
                ),
                200,
                headers: const <String, String>{
                  'content-type': 'application/json; charset=utf-8',
                },
              );
            }

            if (request.url.path == '/geography/countries' &&
                request.url.queryParameters['q'] == 'Lizbon') {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{
                      'lang': 'tr',
                      'total': 1,
                      'grouped': <Map<String, dynamic>>[],
                      'countries': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'id': 'country-pt',
                          'code': 'PT',
                          'continent_code': 'EUROPE',
                          'name': 'Portekiz',
                          'default_name': 'Portekiz',
                          'name_translations': <String, String>{
                            'tr': 'Portekiz',
                          },
                          'flag_emoji': '🇵🇹',
                          'image_url': '',
                          'places_count': 5,
                          'routes_count': 2,
                          'region_ids': <String>['southern_europe'],
                          'region_names': <String>['Güney Avrupa'],
                          'cities': <Map<String, dynamic>>[
                            <String, dynamic>{
                              'id': 'city-lisbon',
                              'slug': 'pt:lizbon',
                              'country_code': 'PT',
                              'name': 'Lizbon',
                              'default_name': 'Lizbon',
                              'name_translations': <String, String>{
                                'tr': 'Lizbon',
                              },
                              'image_url': '',
                              'is_popular': true,
                              'places_count': 5,
                              'routes_count': 2,
                            },
                          ],
                        },
                      ],
                    },
                  }),
                ),
                200,
                headers: const <String, String>{
                  'content-type': 'application/json; charset=utf-8',
                },
              );
            }

            if (request.url.path == '/geography/regions') {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{
                      'lang': 'tr',
                      'continents_filter': <String>['EUROPE'],
                      'total': 2,
                      'regions': <Map<String, dynamic>>[],
                      'grouped': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'continent_code': 'EUROPE',
                          'continent_name': 'Avrupa',
                          'regions': <Map<String, dynamic>>[
                            <String, dynamic>{
                              'id': 'balkans',
                              'uuid': 'reg-balkans',
                              'code': 'balkans',
                              'continent_code': 'EUROPE',
                              'name': 'Balkanlar',
                              'default_name': 'Balkanlar',
                              'name_translations': <String, String>{
                                'tr': 'Balkanlar',
                              },
                              'image_url': '',
                              'country_codes': <String>['TR'],
                              'country_names': <String>['Türkiye'],
                              'places_count': 10,
                              'routes_count': 4,
                            },
                            <String, dynamic>{
                              'id': 'southern_europe',
                              'uuid': 'reg-se',
                              'code': 'southern_europe',
                              'continent_code': 'EUROPE',
                              'name': 'Güney Avrupa',
                              'default_name': 'Güney Avrupa',
                              'name_translations': <String, String>{
                                'tr': 'Güney Avrupa',
                              },
                              'image_url': '',
                              'country_codes': <String>['PT'],
                              'country_names': <String>['Portekiz'],
                              'places_count': 5,
                              'routes_count': 2,
                            },
                          ],
                        },
                      ],
                    },
                  }),
                ),
                200,
                headers: const <String, String>{
                  'content-type': 'application/json; charset=utf-8',
                },
              );
            }

            if (request.url.path == '/geography/countries') {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{
                      'lang': 'tr',
                      'total': 1,
                      'countries': <Map<String, dynamic>>[],
                      'grouped': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'region_id': 'balkans',
                          'region_code': 'balkans',
                          'region_name': 'Balkanlar',
                          'continent_code': 'EUROPE',
                          'continent_name': 'Avrupa',
                          'countries': <Map<String, dynamic>>[
                            <String, dynamic>{
                              'id': 'country-tr',
                              'code': 'TR',
                              'continent_code': 'EUROPE',
                              'name': 'Türkiye',
                              'default_name': 'Türkiye',
                              'name_translations': <String, String>{
                                'tr': 'Türkiye',
                              },
                              'flag_emoji': '🇹🇷',
                              'image_url': '',
                              'places_count': 10,
                              'routes_count': 4,
                              'region_ids': <String>['balkans'],
                              'cities': <Map<String, dynamic>>[
                                <String, dynamic>{
                                  'id': 'city-ist',
                                  'slug': 'tr:istanbul',
                                  'country_code': 'TR',
                                  'name': 'İstanbul',
                                  'default_name': 'İstanbul',
                                  'name_translations': <String, String>{
                                    'tr': 'İstanbul',
                                  },
                                  'image_url': '',
                                  'is_popular': true,
                                  'places_count': 10,
                                  'routes_count': 4,
                                },
                              ],
                            },
                          ],
                        },
                      ],
                    },
                  }),
                ),
                200,
                headers: const <String, String>{
                  'content-type': 'application/json; charset=utf-8',
                },
              );
            }

            return http.Response('Not Found', 404);
          });

          final apiClient = BeenHereApiClient(
            baseUrl: 'https://api.beenhere.test',
            client: mockClient,
          );
          final store = GeographyStore(
            apiService: GeographyApiService(apiClient: apiClient),
          );
          final vm = RouteBuilderViewModel(geographyStore: store);

          // 1. Filtreler boşken elle "İstanbul" ara ve seç -> EUROPE + balkans + TR otomatik işaretlenir
          vm.updateManualLocationSearchQuery('İstanbul');
          await Future<void>.delayed(Duration.zero);
          final tr = vm.cascadingDisplayedCountries.firstWhere(
            (c) => c.code == 'TR',
          );
          vm.toggleCitySelection(tr.cities.first);
          await Future<void>.delayed(Duration.zero);

          expect(vm.selectedFilterContinentIds, {'europe'});
          expect(vm.selectedFilterRegionIds, {'balkans'});
          expect(vm.selectedFilterCountryCodes, {'TR'});

          // 2. Yerel katalogda olmayan "Lizbon" ara ve seç -> southern_europe + PT de eklenir
          vm.updateManualLocationSearchQuery('Lizbon');
          await Future<void>.delayed(Duration.zero);
          final pt = vm.cascadingDisplayedCountries.firstWhere(
            (c) => c.code == 'PT',
          );
          vm.toggleCitySelection(pt.cities.single);
          await Future<void>.delayed(Duration.zero);

          expect(vm.selectedFilterContinentIds, {'europe'});
          expect(vm.selectedFilterRegionIds, {'balkans', 'southern_europe'});
          expect(vm.selectedFilterCountryCodes, {'TR', 'PT'});

          // Arka planda /geography/regions ve /geography/countries güncellemeleri tetiklenmiş olmalı
          expect(
            capturedUris.any((u) => u.path == '/geography/regions'),
            isTrue,
          );
          expect(
            capturedUris.any(
              (u) =>
                  u.path == '/geography/countries' &&
                  !u.queryParameters.containsKey('q') &&
                  u.queryParameters['regions'] == 'balkans,southern_europe',
            ),
            isTrue,
          );

          // 3. Manuel aramayı temizle -> hem 3 özet doğru hem de alttaki bağımsız listede
          // yerel katalogda olmayan PT bile önbellekten çözülerek TR ile birlikte görünür!
          vm.clearManualLocationSearch();
          expect(vm.areAllCascadingFiltersSelected, isTrue);
          expect(vm.shouldShowCountryCitiesResults, isTrue);
          expect(vm.filterContinentsSummary, 'Avrupa');
          expect(vm.filterRegionsSummary, 'Balkanlar, Güney Avrupa');
          expect(vm.filterCountriesSummary, 'Türkiye, Portekiz');
          expect(
            vm.cascadingDisplayedCountries.map((c) => c.code).toList(),
            ['TR', 'PT'],
          );

          vm.dispose();
          store.dispose();
          apiClient.close();
        },
      );

      testWidgets(
        '9. Rota Ayarları bottom sheet tam ekran (viewportHeight) açılır ve kapatılınca (Uygula & X) YALNIZCA elle arama metni sıfırlanır; seçili şehirler ve otomatik filtreler korunur',
        (WidgetTester tester) async {
          for (final isDark in <bool>[true, false]) {
            if (isDark) {
              BeenHereThemeController.instance.setDark();
            } else {
              BeenHereThemeController.instance.setLight();
            }

            tester.view.physicalSize = const Size(375, 667);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
              BeenHereThemeController.instance.setDark();
            });

            final vm = RouteBuilderViewModel();

            await tester.pumpWidget(
              MaterialApp(
                theme: isDark
                    ? BeenHereTheme.darkTheme
                    : BeenHereTheme.lightTheme,
                home: Scaffold(
                  body: RouteBuilderScreen(
                    key: ValueKey<bool>(isDark),
                    viewModel: vm,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // 1. Rota Ayarları bottom sheet'ini aç ve tam ekran yüksekliğini (667.0) doğrula
            await tester.tap(
              find.byKey(
                const ValueKey<String>('swipe-deck-unified-header-tap'),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            final sheetFinder = find.byKey(
              const ValueKey<String>('swipe-deck-route-settings-sheet'),
            );
            expect(sheetFinder, findsOneWidget);
            expect(tester.getSize(sheetFinder).height, 667.0);

            // 2. Elle "İstanbul" arat ve İstanbul'u seç -> Uygula ile kapat
            final searchFieldFinder = find.byKey(
              const ValueKey<String>('route_builder_manual_search_field'),
            );
            await tester.enterText(searchFieldFinder, 'İstanbul');
            await tester.pumpAndSettle();
            expect(vm.isManualLocationSearchActive, isTrue);

            await tester.tap(
              find.byKey(const ValueKey<String>('city-card-TR:İstanbul')),
            );
            await tester.pumpAndSettle();

            await tester.tap(
              find.byKey(const ValueKey<String>('route-settings-apply-button')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Kapatıldıktan sonra YALNIZCA elle arama sıfırlanır; seçili şehir ve otomatik filtreler KORUNUR!
            expect(vm.manualLocationSearchQuery, isEmpty);
            expect(vm.isManualLocationSearchActive, isFalse);
            expect(vm.selectedCityKeys, {'TR:İstanbul'});
            expect(vm.selectedCountryCodes, {'TR'});
            expect(vm.selectedFilterContinentIds, {'europe'});
            expect(vm.selectedFilterRegionIds, {'western_europe'});
            expect(vm.selectedFilterCountryCodes, {'TR'});

            // 3. Bottom sheet'i tekrar aç -> arama kutusu boş, filtreler & seçimler korunmuş olmalı
            await tester.tap(
              find.byKey(
                const ValueKey<String>('swipe-deck-unified-header-tap'),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(tester.getSize(sheetFinder).height, 667.0);

            final reopenedField = tester.widget<TextField>(searchFieldFinder);
            expect(reopenedField.controller?.text, isEmpty);
            expect(find.text('Avrupa'), findsOneWidget);
            expect(find.text('Batı Avrupa'), findsOneWidget);
            expect(find.text('Türkiye'), findsWidgets);
            expect(
              find.byKey(
                const ValueKey<String>('route_builder_selections_summary'),
              ),
              findsOneWidget,
            );
            expect(
              find.byKey(
                const ValueKey<String>(
                  'route_builder_independent_results_section',
                ),
              ),
              findsOneWidget,
            );

            // 4. Tekrar elle "Tokyo" arat ve Tokyo'yu seç -> bu kez X (Kapat) butonuyla kapat
            await tester.enterText(searchFieldFinder, 'Tokyo');
            await tester.pumpAndSettle();
            expect(vm.isManualLocationSearchActive, isTrue);

            final sheetLocationsScrollView = find.byKey(
              const ValueKey<String>('wizard-step-locations-scroll-view'),
            );
            await tester.drag(sheetLocationsScrollView, const Offset(0, -180));
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const ValueKey<String>('city-card-JP:Tokyo')),
            );
            await tester.pumpAndSettle();

            await tester.tap(
              find.byKey(const ValueKey<String>('route-settings-close-button')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // X ile kapatıldığında da YALNIZCA elle arama sıfırlanır; tüm seçimler ve çoklu filtreler korunur!
            expect(vm.manualLocationSearchQuery, isEmpty);
            expect(vm.isManualLocationSearchActive, isFalse);
            expect(vm.selectedCityKeys, {'TR:İstanbul', 'JP:Tokyo'});
            expect(vm.selectedCountryCodes, {'TR', 'JP'});
            expect(vm.selectedFilterContinentIds, {'europe', 'asia'});
            expect(vm.selectedFilterRegionIds, {'western_europe', 'east_asia'});
            expect(vm.selectedFilterCountryCodes, {'TR', 'JP'});

            // Son kez açıp arama kutusunun boş ve çoklu filtre özetlerinin korunduğunu doğrula
            await tester.tap(
              find.byKey(
                const ValueKey<String>('swipe-deck-unified-header-tap'),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              tester.widget<TextField>(searchFieldFinder).controller?.text,
              isEmpty,
            );
            expect(find.text('Avrupa, Asya'), findsOneWidget);
            expect(find.text('Batı Avrupa, Doğu Asya'), findsOneWidget);
            expect(find.text('Türkiye, Japonya'), findsOneWidget);

            await tester.tap(
              find.byKey(const ValueKey<String>('route-settings-close-button')),
            );
            await tester.pumpAndSettle();

            vm.dispose();
          }
        },
      );

      testWidgets(
        '10. Seçimleriniz akordiyonları varsayılan kapalı başlar, X, Y, Z +N özetini gösterir ve 375x667 Dark/Light temada sıfır overflow verir',
        (WidgetTester tester) async {
          final turkey = RouteBuilderViewModel.findStaticCountryByCode('TR')!;
          // 1, 2, 3 ve 5 şehir için formatSelectedCitiesSummary birim doğrulaması
          expect(
            RouteBuilderViewModel.formatSelectedCitiesSummary(
              turkey.cities.take(1).toList(),
            ),
            'İstanbul',
          );
          expect(
            RouteBuilderViewModel.formatSelectedCitiesSummary(
              turkey.cities.take(2).toList(),
            ),
            'İstanbul, İzmir',
          );
          expect(
            RouteBuilderViewModel.formatSelectedCitiesSummary(
              turkey.cities.take(3).toList(),
            ),
            'İstanbul, İzmir, Ankara',
          );
          expect(
            RouteBuilderViewModel.formatSelectedCitiesSummary(turkey.cities),
            'İstanbul, İzmir, Ankara +2',
          );

          for (final isDark in <bool>[true, false]) {
            if (isDark) {
              BeenHereThemeController.instance.setDark();
            } else {
              BeenHereThemeController.instance.setLight();
            }

            tester.view.physicalSize = const Size(375, 667);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
              BeenHereThemeController.instance.setDark();
            });

            final vm = RouteBuilderViewModel();
            // Türkiye'nin 5 şehrinin tamamını seç (İstanbul, İzmir, Ankara, Fethiye, Marmaris)
            vm.toggleSelectAllCitiesOfCountry(turkey);

            await tester.pumpWidget(
              MaterialApp(
                theme: isDark
                    ? BeenHereTheme.darkTheme
                    : BeenHereTheme.lightTheme,
                home: Scaffold(
                  body: RouteLocationsSelectorBody(
                    key: ValueKey<bool>(isDark),
                    viewModel: vm,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Akordiyon varsayılan KAPALI başlar ve sağda "İstanbul, İzmir, Ankara +2" gösterir
            expect(
              tester
                  .widget<Text>(
                    find.byKey(
                      const ValueKey<String>(
                        'selected-country-accordion-summary-TR',
                      ),
                    ),
                  )
                  .data,
              'İstanbul, İzmir, Ankara +2',
            );
            expect(
              find.byKey(const ValueKey<String>('selected-city-chip-TR:İstanbul')),
              findsNothing,
            );

            // Başlığa tıklayınca akordiyon açılır ve tüm 5 şehir çipi görünür
            await tester.tap(
              find.byKey(
                const ValueKey<String>('selected-country-accordion-header-TR'),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const ValueKey<String>('selected-city-chip-TR:İstanbul')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey<String>('selected-city-chip-TR:Marmaris')),
              findsOneWidget,
            );

            // Tekrar başlığa tıklayınca akordiyon kapanır
            await tester.tap(
              find.byKey(
                const ValueKey<String>('selected-country-accordion-header-TR'),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const ValueKey<String>('selected-city-chip-TR:İstanbul')),
              findsNothing,
            );

            vm.dispose();
          }
        },
      );
    },
  );

  group(
    'RouteBuilder - 3 Aşamalı Akış (Mekanlar -> Planlama -> Gereksinimler), Başlangıç Noktası & Kişiye Özel Evraklar',
    () {
      // Geçerli 1x1 şeffaf PNG baytları (Image.memory önizleme testi için)
      final samplePngBytes = Uint8List.fromList(const <int>[
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
        0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
        0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
        0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
        0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
        0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
        0x42, 0x60, 0x82,
      ]);

      final samplePdfBytes = Uint8List.fromList(
        utf8.encode('%PDF-1.4\n%Sample Been Here Ticket\n%%EOF'),
      );

      tearDown(() {
        BeenHereThemeController.instance.setDark();
      });

      testWidgets(
        '1. 3 aşama geçişi ve currentStageHeaderTitle: Mekanlar -> Planlama -> Gereksinimler -> Planlama -> Mekanlar',
        (tester) async {
          final vm = RouteBuilderViewModel();
          vm.swipeCurrentPlaceRight();

          expect(vm.creationStage, RouteCreationStage.swipeDeck);
          expect(vm.currentStageHeaderTitle, 'Mekanlar');

          await tester.pumpWidget(
            MaterialApp(
              theme: BeenHereTheme.darkTheme,
              home: Scaffold(body: RouteSwipeDeckScreen(viewModel: vm)),
            ),
          );
          await tester.pumpAndSettle();

          // Aşama 1: Mekanlar -> sağ alt ok ile Aşama 2: Planlama
          await tester.tap(
            find.byKey(const ValueKey<String>('swipe-deck-preview-button')),
          );
          await tester.pumpAndSettle();
          expect(vm.creationStage, RouteCreationStage.dayPlanning);
          expect(vm.currentStageHeaderTitle, 'Planlama');
          expect(
            find.byKey(const ValueKey<String>('route-day-planning-view')),
            findsOneWidget,
          );

          // Aşama 2: Planlama -> Sonraki Adım ile Aşama 3: Gereksinimler
          await tester.tap(
            find.byKey(const ValueKey<String>('day-planning-next-step-button')),
          );
          await tester.pumpAndSettle();
          expect(vm.creationStage, RouteCreationStage.requirements);
          expect(vm.currentStageHeaderTitle, 'Gereksinimler');
          expect(
            find.byKey(const ValueKey<String>('route-requirements-stage')),
            findsOneWidget,
          );

          // Aşama 3 -> Geri -> Aşama 2: Planlama
          await tester.tap(
            find.byKey(const ValueKey<String>('requirements-back-button')),
          );
          await tester.pumpAndSettle();
          expect(vm.creationStage, RouteCreationStage.dayPlanning);
          expect(vm.currentStageHeaderTitle, 'Planlama');

          // Aşama 2 -> Geri -> Aşama 1: Mekanlar
          await tester.tap(
            find.byKey(const ValueKey<String>('day-planning-back-button')),
          );
          await tester.pumpAndSettle();
          expect(vm.creationStage, RouteCreationStage.swipeDeck);
          expect(vm.currentStageHeaderTitle, 'Mekanlar');

          vm.dispose();
        },
      );

      testWidgets(
        '2. Planlama ekranında Yolculuk Başlangıcı, Tarih, Bütçe ve Kişi Sayısı modalları çalışır ve canlı güncellenir',
        (tester) async {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final vm = RouteBuilderViewModel(
            clock: () => DateTime(2026, 7, 10),
          );
          vm.swipeCurrentPlaceRight();
          vm.openDayPlanningStage();

          await tester.pumpWidget(
            MaterialApp(
              theme: BeenHereTheme.darkTheme,
              home: Scaffold(body: RouteBuilderScreen(viewModel: vm)),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey<String>('day-planning-trip-params-card')),
            findsOneWidget,
          );
          expect(vm.hasDepartureLocation, isFalse);
          expect(vm.departureLocationLabel, 'Başlangıç noktası seç');

          // A) Yolculuk Başlangıcı modalı -> İstanbul seç
          await tester.tap(
            find.byKey(const ValueKey<String>('day-planning-param-departure')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('day-planning-departure-sheet')),
            findsOneWidget,
          );

          await tester.enterText(
            find.byKey(const ValueKey<String>('departure-city-search-field')),
            'istanbul',
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              const ValueKey<String>('departure-city-option-TR:İstanbul'),
            ),
          );
          await tester.pumpAndSettle();

          expect(vm.hasDepartureLocation, isTrue);
          expect(vm.departureCountryCode, 'TR');
          expect(vm.departureCity, 'İstanbul');
          expect(vm.departureLocationLabel, '🇹🇷 İstanbul');
          expect(find.text('🇹🇷 İstanbul'), findsOneWidget);

          // Serbest şehir adı yazıp seçme + ardından Temizle
          await tester.tap(
            find.byKey(const ValueKey<String>('day-planning-param-departure')),
          );
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey<String>('departure-city-search-field')),
            'Bodrum',
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('departure-custom-city-option')),
          );
          await tester.pumpAndSettle();
          expect(vm.departureCountryCode, isNull);
          expect(vm.departureCity, 'Bodrum');
          expect(vm.departureLocationLabel, 'Bodrum');

          // Tekrar İstanbul'a çek (temizle de çalışır)
          await tester.tap(
            find.byKey(const ValueKey<String>('day-planning-param-departure')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('departure-sheet-clear-button')),
          );
          await tester.pumpAndSettle();
          expect(vm.hasDepartureLocation, isFalse);

          // B) Tarih modalı -> Belirli tarih aralığı -> Uygula -> gün sayısı senkronlanır
          await tester.tap(
            find.byKey(const ValueKey<String>('day-planning-param-date')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('day-planning-date-sheet')),
            findsOneWidget,
          );
          vm.setCustomDateRange(
            DateTimeRange(
              start: DateTime(2026, 7, 14),
              end: DateTime(2026, 7, 18),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              const ValueKey<String>('day-planning-param-sheet-apply-button'),
            ),
          );
          await tester.pumpAndSettle();
          expect(vm.planDaysCount, 5);
          expect(find.text('14–18 Tem'), findsOneWidget);

          // C) Bütçe modalı -> Bütçe Yok toggle
          await tester.tap(
            find.byKey(const ValueKey<String>('day-planning-param-budget')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('day-planning-budget-sheet')),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('budget-no-limit-pill')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              const ValueKey<String>('day-planning-param-sheet-apply-button'),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Bütçe Yok'), findsOneWidget);

          // D) Kişi Sayısı modalı -> yetişkin +1 -> 3 Kişi
          await tester.tap(
            find.byKey(const ValueKey<String>('day-planning-param-travelers')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('day-planning-travelers-sheet')),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('route-travelers-adults-inc')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              const ValueKey<String>('day-planning-param-sheet-apply-button'),
            ),
          );
          await tester.pumpAndSettle();
          expect(vm.totalTravelersCount, 3);
          expect(find.text('3 Kişi'), findsOneWidget);

          vm.dispose();
        },
      );

      testWidgets(
        '3. Gereksinimler ekranında çoklu Konaklama & Ulaşım seçimi, PDF/PNG kişiye özel evrak ekleme, gizlilik rozeti, önizleme ve silme çalışır',
        (tester) async {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final vm = RouteBuilderViewModel();
          vm.setDepartureLocation(countryCode: 'TR', cityName: 'İstanbul');
          vm.swipeCurrentPlaceRight();
          vm.openRequirementsStage();

          int pickCallCount = 0;
          Future<PickedRouteDocumentFile?> mockPickFile() async {
            pickCallCount++;
            if (pickCallCount == 1) {
              return PickedRouteDocumentFile(
                fileName: 'thy-bilet.pdf',
                mimeType: 'application/pdf',
                bytes: samplePdfBytes,
                sizeBytes: 245760,
              );
            }
            return PickedRouteDocumentFile(
              fileName: 'otel-voucher.png',
              mimeType: 'image/png',
              bytes: samplePngBytes,
              sizeBytes: samplePngBytes.length,
            );
          }

          await tester.pumpWidget(
            MaterialApp(
              theme: BeenHereTheme.darkTheme,
              home: Scaffold(
                body: RouteRequirementsView(
                  viewModel: vm,
                  onPickDocumentFile: mockPickFile,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // 3 ana bölüm ve gizlilik rozeti doğrulanır
          expect(
            find.byKey(
              const ValueKey<String>('route-requirements-accommodation-section'),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(
              const ValueKey<String>('route-requirements-transport-section'),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(
              const ValueKey<String>('route-requirements-documents-section'),
            ),
            findsOneWidget,
          );

          final reqScroll = find
              .descendant(
                of: find.byKey(
                  const ValueKey<String>('route-requirements-scroll-list'),
                ),
                matching: find.byType(Scrollable),
              )
              .first;

          // Çoklu Konaklama türü seçimi (Otel + Butik Otel)
          await tester.tap(
            find.byKey(const ValueKey<String>('accommodation-type-HOTEL')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              const ValueKey<String>('accommodation-type-BOUTIQUE_HOTEL'),
            ),
          );
          await tester.pumpAndSettle();
          expect(vm.selectedAccommodationTypes, <RouteAccommodationType>{
            RouteAccommodationType.hotel,
            RouteAccommodationType.boutiqueHotel,
          });
          expect(vm.selectedAccommodationSummaryLabel, 'Otel, Butik Otel');

          // Çoklu Ulaşım türü seçimi (Uçak + Toplu Taşıma)
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey<String>('transport-type-FLIGHT')),
            160,
            scrollable: reqScroll,
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('transport-type-FLIGHT')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('transport-type-PUBLIC_TRANSIT')),
          );
          await tester.pumpAndSettle();
          expect(vm.selectedTransportTypes, <RouteTransportType>{
            RouteTransportType.flight,
            RouteTransportType.publicTransit,
          });

          // Evraklar bölümüne in & gizlilik rozetini doğrula
          await tester.scrollUntilVisible(
            find.byKey(
              const ValueKey<String>('requirements-documents-privacy-badge'),
            ),
            200,
            scrollable: reqScroll,
          );
          expect(
            find.textContaining('Yalnızca sana özel'),
            findsOneWidget,
          );

          // 1. PDF Evrak ekle
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey<String>('requirements-doc-add-button')),
            200,
            scrollable: reqScroll,
          );
          await tester.enterText(
            find.byKey(const ValueKey<String>('requirements-doc-title-field')),
            'Gidiş Uçak Bileti',
          );
          await tester.pump();
          await tester.tap(
            find.byKey(
              const ValueKey<String>('requirements-doc-pick-file-button'),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('thy-bilet.pdf'), findsOneWidget);

          await tester.tap(
            find.byKey(const ValueKey<String>('requirements-doc-add-button')),
          );
          await tester.pumpAndSettle();
          expect(vm.privateDocuments.length, 1);
          expect(vm.privateDocuments.first.isPdf, isTrue);
          expect(vm.privateDocuments.first.isPrivate, isTrue);

          // 2. PNG Evrak ekle
          await tester.enterText(
            find.byKey(const ValueKey<String>('requirements-doc-title-field')),
            'Otel Rezervasyonu',
          );
          await tester.pump();
          await tester.tap(
            find.byKey(
              const ValueKey<String>('requirements-doc-pick-file-button'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('requirements-doc-add-button')),
          );
          await tester.pumpAndSettle();
          expect(vm.privateDocuments.length, 2);
          expect(vm.privateDocuments[1].isImage, isTrue);

          // PNG Önizle dialog'u (Image.memory ile açılır ve kapanır)
          final pngDocId = vm.privateDocuments[1].localId;
          final pngPreviewFinder = find.byKey(
            ValueKey<String>('requirements-doc-preview-$pngDocId'),
          );
          await tester.scrollUntilVisible(
            pngPreviewFinder,
            240,
            scrollable: reqScroll,
          );
          await tester.ensureVisible(pngPreviewFinder);
          await tester.pumpAndSettle();
          await tester.tap(pngPreviewFinder);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('requirements-doc-preview-dialog')),
            findsOneWidget,
          );
          expect(find.byType(Image), findsWidgets);
          await tester.tap(find.text('Kapat'));
          await tester.pumpAndSettle();

          // PDF evrakı sil -> 1 evrak kalır
          final pdfDocId = vm.privateDocuments.first.localId;
          final pdfRemoveFinder = find.byKey(
            ValueKey<String>('requirements-doc-remove-$pdfDocId'),
          );
          await tester.scrollUntilVisible(
            pdfRemoveFinder,
            -160,
            scrollable: reqScroll,
          );
          await tester.ensureVisible(pdfRemoveFinder);
          await tester.pumpAndSettle();
          await tester.tap(pdfRemoveFinder);
          await tester.pumpAndSettle();
          expect(vm.privateDocuments.length, 1);
          expect(vm.privateDocuments.first.title, 'Otel Rezervasyonu');

          // Final özet modalında Başlangıç, Konaklama, Ulaşım ve 🔒 1 Kişisel Evrak görünür
          await tester.tap(
            find.byKey(const ValueKey<String>('requirements-save-button')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('route-final-summary-sheet')),
            findsOneWidget,
          );
          expect(find.text('🇹🇷 İstanbul'), findsOneWidget);
          expect(find.text('Otel, Butik Otel'), findsOneWidget);
          expect(find.text('🔒 1 Kişisel Evrak'), findsOneWidget);

          // ViewModel geçersiz MIME doğrulaması
          final badMimeError = vm.addPrivateDocument(
            title: 'Zararlı Dosya',
            file: const PickedRouteDocumentFile(
              fileName: 'script.exe',
              mimeType: 'application/x-msdownload',
            ),
          );
          expect(badMimeError, isNotNull);

          vm.dispose();
        },
      );

      test(
        '4. MockClient uçtan uca kayıt: departure, accommodation_types, transport_types + presigned upload + POST/GET/DELETE /routes/:id/documents',
        () async {
          Map<String, dynamic>? capturedPostRoute;
          Map<String, dynamic>? capturedPatchRoute;
          Map<String, dynamic>? capturedPutDayPlan;
          Map<String, dynamic>? capturedPresignedReq;
          bool uploadedToPresignedPut = false;
          Map<String, dynamic>? capturedCreateDocReq;
          String? capturedDeletedDocPath;

          final mockClient = MockClient((request) async {
            final path = request.url.path;
            final method = request.method;

            if (method == 'POST' && path == '/routes') {
              capturedPostRoute =
                  jsonDecode(request.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{'id': 'route-3stage-001'},
                }),
                201,
                headers: const {'content-type': 'application/json'},
              );
            }

            if (method == 'PATCH' && path == '/routes/route-3stage-001') {
              capturedPatchRoute =
                  jsonDecode(request.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{'id': 'route-3stage-001'},
                }),
                200,
                headers: const {'content-type': 'application/json'},
              );
            }

            if (method == 'PUT' && path == '/routes/route-3stage-001/day-plan') {
              capturedPutDayPlan =
                  jsonDecode(request.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{'id': 'route-3stage-001'},
                }),
                200,
                headers: const {'content-type': 'application/json'},
              );
            }

            if (method == 'POST' && path == '/media/presigned-url') {
              capturedPresignedReq =
                  jsonDecode(request.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'upload_url':
                        'https://r2-private.beenhere.test/upload/doc-1',
                    'public_url': null,
                    'object_key':
                        'private/users/u-1/route-documents/route-3stage-001/bilet.pdf',
                    'mime_type': 'application/pdf',
                    'expires_in_seconds': 300,
                    'provider': 'CLOUDFLARE_R2',
                    'is_private': true,
                  },
                }),
                201,
                headers: const {'content-type': 'application/json'},
              );
            }

            if (method == 'PUT' &&
                request.url.host == 'r2-private.beenhere.test') {
              uploadedToPresignedPut = true;
              return http.Response('', 200);
            }

            if (method == 'POST' &&
                path == '/routes/route-3stage-001/documents') {
              capturedCreateDocReq =
                  jsonDecode(request.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'id': 'doc-remote-1',
                    'title': capturedCreateDocReq!['title'],
                    'file_name': capturedCreateDocReq!['file_name'],
                    'mime_type': capturedCreateDocReq!['mime_type'],
                    'file_size_bytes': capturedCreateDocReq!['file_size_bytes'],
                    'storage_key': capturedCreateDocReq!['storage_key'],
                    'download_url':
                        'https://r2-private.beenhere.test/download/doc-1?sig=abc',
                    'is_private': true,
                    'created_at': '2026-12-04T12:00:00.000Z',
                  },
                }),
                201,
                headers: const {'content-type': 'application/json'},
              );
            }

            if (method == 'GET' &&
                path == '/routes/route-3stage-001/documents') {
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'route_id': 'route-3stage-001',
                    'documents': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'id': 'doc-remote-1',
                        'title': 'Gidiş Uçak Bileti',
                        'file_name': 'bilet.pdf',
                        'mime_type': 'application/pdf',
                        'file_size_bytes': 40,
                        'storage_key':
                            'private/users/u-1/route-documents/route-3stage-001/bilet.pdf',
                        'download_url':
                            'https://r2-private.beenhere.test/download/doc-1?sig=abc',
                        'is_private': true,
                        'created_at': '2026-12-04T12:00:00.000Z',
                      },
                    ],
                    'total': 1,
                  },
                }),
                200,
                headers: const {'content-type': 'application/json'},
              );
            }

            if (method == 'DELETE' &&
                path == '/routes/route-3stage-001/documents/doc-remote-1') {
              capturedDeletedDocPath = path;
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'deleted': true,
                    'document_id': 'doc-remote-1',
                  },
                }),
                200,
                headers: const {'content-type': 'application/json'},
              );
            }

            return http.Response('Not Found: $method $path', 404);
          });

          final apiClient = BeenHereApiClient(
            baseUrl: 'https://api.beenhere.test',
            client: mockClient,
          );
          final routesApi = RoutesApiService(apiClient: apiClient);
          final mediaApi = MediaApiService(
            apiClient: apiClient,
            uploadHttpClient: mockClient,
          );
          final vm = RouteBuilderViewModel(
            routesApiService: routesApi,
            mediaApiService: mediaApi,
          );

          vm.setDepartureLocation(countryCode: 'TR', cityName: 'İzmir');
          vm.toggleAccommodationType(RouteAccommodationType.hotel);
          vm.toggleAccommodationType(RouteAccommodationType.bungalow);
          vm.toggleTransportType(RouteTransportType.flight);
          vm.toggleTransportType(RouteTransportType.rentalCar);
          final addErr = vm.addPrivateDocument(
            title: 'Gidiş Uçak Bileti',
            file: PickedRouteDocumentFile(
              fileName: 'bilet.pdf',
              mimeType: 'application/pdf',
              bytes: samplePdfBytes,
              sizeBytes: samplePdfBytes.length,
            ),
          );
          expect(addErr, isNull);
          expect(vm.privateDocuments.first.isSynced, isFalse);

          // 1. İlk kayıt -> POST /routes + POST /media/presigned-url + PUT R2 + POST /routes/:id/documents
          final firstSaved = await vm.saveOrUpdateDraftRoute(
            customTitle: 'Ege & Roma Rotası',
          );
          expect(firstSaved, isTrue);
          expect(vm.activeDraftRouteId, 'route-3stage-001');
          expect(capturedPostRoute, isNotNull);
          expect(capturedPostRoute!['departure_country_code'], 'TR');
          expect(capturedPostRoute!['departure_city'], 'İzmir');
          expect(
            capturedPostRoute!['accommodation_types'],
            <String>['HOTEL', 'BUNGALOW'],
          );
          expect(
            capturedPostRoute!['transport_types'],
            <String>['RENTAL_CAR', 'FLIGHT'],
          );

          expect(capturedPresignedReq, isNotNull);
          expect(capturedPresignedReq!['target_type'], 'ROUTE_DOCUMENT');
          expect(capturedPresignedReq!['route_id'], 'route-3stage-001');
          expect(uploadedToPresignedPut, isTrue);
          expect(capturedCreateDocReq, isNotNull);
          expect(capturedCreateDocReq!['title'], 'Gidiş Uçak Bileti');
          expect(
            capturedCreateDocReq!['storage_key'],
            'private/users/u-1/route-documents/route-3stage-001/bilet.pdf',
          );

          // Yerel evrak kaydı remoteId ve downloadUrl ile senkronlanmış olmalı
          expect(vm.privateDocuments.first.isSynced, isTrue);
          expect(vm.privateDocuments.first.remoteId, 'doc-remote-1');
          expect(
            vm.privateDocuments.first.downloadUrl,
            'https://r2-private.beenhere.test/download/doc-1?sig=abc',
          );

          // GET /routes/:id/documents doğrulaması
          final fetchedDocs = await routesApi.fetchRouteDocuments(
            'route-3stage-001',
          );
          expect(fetchedDocs.length, 1);
          expect(fetchedDocs.first.remoteId, 'doc-remote-1');
          expect(fetchedDocs.first.title, 'Gidiş Uçak Bileti');
          expect(fetchedDocs.first.isPrivate, isTrue);

          // 2. Evrakı sil + başlangıç noktasını temizle -> ikinci kayıtta PATCH + PUT day-plan + DELETE /routes/:id/documents/:docId
          vm.removePrivateDocument(vm.privateDocuments.first.localId);
          vm.clearDepartureLocation();
          expect(vm.privateDocuments, isEmpty);

          final secondSaved = await vm.saveOrUpdateDraftRoute();
          expect(secondSaved, isTrue);
          expect(capturedPatchRoute, isNotNull);
          expect(capturedPatchRoute!.containsKey('departure_city'), isTrue);
          expect(capturedPatchRoute!['departure_city'], isNull);
          expect(capturedPatchRoute!['departure_country_code'], isNull);
          expect(capturedPutDayPlan, isNotNull);
          expect(
            capturedPutDayPlan!['accommodation_types'],
            <String>['HOTEL', 'BUNGALOW'],
          );
          expect(
            capturedPutDayPlan!['transport_types'],
            <String>['RENTAL_CAR', 'FLIGHT'],
          );
          expect(
            capturedDeletedDocPath,
            '/routes/route-3stage-001/documents/doc-remote-1',
          );

          vm.dispose();
          apiClient.close();
        },
      );

      testWidgets(
        '5. 375x667 Dark & Light temada Swipe Deck, Planlama (ve parametre modalları) ile Gereksinimler (ve final özet modalı) 0 overflow verir',
        (tester) async {
          for (final isDark in <bool>[true, false]) {
            if (isDark) {
              BeenHereThemeController.instance.setDark();
            } else {
              BeenHereThemeController.instance.setLight();
            }

            tester.view.physicalSize = const Size(375, 667);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
              BeenHereThemeController.instance.setDark();
            });

            final vm = RouteBuilderViewModel(
              clock: () => DateTime(2026, 7, 10),
            );
            final tr = RouteBuilderViewModel.findStaticCountryByCode('TR')!;
            vm.toggleCitySelection(tr.cities.first);
            vm.swipeCurrentPlaceRight();
            vm.setDepartureLocation(countryCode: 'TR', cityName: 'İstanbul');
            vm.toggleAccommodationType(RouteAccommodationType.boutiqueHotel);
            vm.toggleTransportType(RouteTransportType.flight);
            vm.addPrivateDocument(
              title: 'Gidiş Uçak Bileti (Uzun Evrak Başlığı Testi)',
              file: PickedRouteDocumentFile(
                fileName: 'istanbul-roma-flight-ticket.pdf',
                mimeType: 'application/pdf',
                bytes: samplePdfBytes,
                sizeBytes: 512000,
              ),
            );

            await tester.pumpWidget(
              MaterialApp(
                theme: isDark
                    ? BeenHereTheme.darkTheme
                    : BeenHereTheme.lightTheme,
                home: Scaffold(
                  body: RouteSwipeDeckScreen(
                    key: ValueKey<bool>(isDark),
                    viewModel: vm,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Aşama 1 -> Aşama 2: Planlama
            await tester.tap(
              find.byKey(const ValueKey<String>('swipe-deck-preview-button')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Başlangıç noktası modalı 0 overflow
            await tester.tap(
              find.byKey(
                const ValueKey<String>('day-planning-param-departure'),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            Navigator.of(
              tester.element(
                find.byKey(
                  const ValueKey<String>('day-planning-departure-sheet'),
                ),
              ),
            ).pop();
            await tester.pumpAndSettle();

            // Aşama 2 -> Aşama 3: Gereksinimler
            await tester.tap(
              find.byKey(
                const ValueKey<String>('day-planning-next-step-button'),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Final özet modalı 0 overflow
            await tester.tap(
              find.byKey(const ValueKey<String>('requirements-save-button')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            await tester.tap(
              find.byKey(
                const ValueKey<String>('route-final-summary-confirm-button'),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            vm.dispose();
          }
        },
      );
    },
  );

  group('RouteBuilder - Swipe Deck Mekan Kartı Kısa Özet (short_summary)', () {
    const longSummary =
        'Tarihi yarımadanın kalbinde yer alan bu eşsiz yapı, Bizans ve Osmanlı dönemlerinden izler taşıyan görkemli kubbesi, ışık oyunlarıyla bezeli mozaikleri ve avlusundaki dingin atmosferiyle her yıl milyonlarca gezgini büyülüyor.';
    const shortExactSummary =
        'Boğaz kıyısında gün batımı manzarası ve tarihi dokusuyla öne çıkan sakin yürüyüş noktası.';

    RoutesApiService buildSummaryDeckApiService({
      required List<Map<String, dynamic>> items,
    }) {
      final mockClient = MockClient((http.Request request) async {
        if (request.method == 'GET' &&
            request.url.path == '/routes/discovery-deck') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode(<String, dynamic>{
                'success': true,
                'data': <String, dynamic>{
                  'mode': 'PLACES',
                  'count': items.length,
                  'items': items,
                },
              }),
            ),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        return http.Response('Not found', 404);
      });

      final apiClient = BeenHereApiClient(
        baseUrl: 'https://api.beenhere.test',
        client: mockClient,
      );
      return RoutesApiService(apiClient: apiClient);
    }

    tearDown(() {
      BeenHereThemeController.instance.setDark();
    });

    test(
      'SwipeDeckPlaceItem.fromJson short_summary alanını parse eder ve 90 karakter sınırında kelime bütünlüğünü koruyarak kırpar',
      () {
        // 1. Uzun özet -> 90 karakteri geçer, kelime sınırında kırpılır + '...'
        final longItem = SwipeDeckPlaceItem.fromJson(<String, dynamic>{
          'id': 'place-summary-1',
          'name': 'Ayasofya Camii',
          'country_code': 'TR',
          'country_name': 'Türkiye',
          'city': 'İstanbul',
          'short_summary': '  $longSummary  ',
          'photo_urls': <String>[
            'https://cdn.beenhere.dev/places/ayasofya-1.jpg',
          ],
          'estimated_duration_minutes': 120,
          'supported_modes': <String>['ORIGINAL_ROUTE'],
        });

        expect(longItem.shortSummary, longSummary);
        expect(longItem.hasShortSummary, isTrue);
        expect(longItem.isShortSummaryTruncated, isTrue);
        expect(longItem.compactShortSummary.endsWith('...'), isTrue);
        final prefixWithoutDots = longItem.compactShortSummary.substring(
          0,
          longItem.compactShortSummary.length - 3,
        );
        expect(
          prefixWithoutDots.length,
          lessThanOrEqualTo(SwipeDeckPlaceItem.compactSummaryMaxChars),
        );
        // Kelime ortasından kesilmemeli
        expect(longSummary.startsWith(prefixWithoutDots), isTrue);
        expect(longSummary[prefixWithoutDots.length], anyOf(' ', ','));

        // 2. 90 karakter veya daha kısa özet -> kırpılmaz
        expect(
          shortExactSummary.length,
          lessThanOrEqualTo(SwipeDeckPlaceItem.compactSummaryMaxChars),
        );
        final shortItem = SwipeDeckPlaceItem.fromJson(<String, dynamic>{
          'id': 'place-summary-2',
          'name': 'Ortaköy Sahili',
          'country_code': 'TR',
          'country_name': 'Türkiye',
          'city': 'İstanbul',
          'short_summary': shortExactSummary,
          'photo_urls': <String>[],
          'supported_modes': <String>['ORIGINAL_ROUTE'],
        });
        expect(shortItem.hasShortSummary, isTrue);
        expect(shortItem.isShortSummaryTruncated, isFalse);
        expect(shortItem.compactShortSummary, shortExactSummary);

        // 3. Boş veya null short_summary -> null & hasShortSummary == false
        final emptyItem = SwipeDeckPlaceItem.fromJson(<String, dynamic>{
          'id': 'place-summary-3',
          'name': 'Galata Köprüsü',
          'country_code': 'TR',
          'country_name': 'Türkiye',
          'city': 'İstanbul',
          'short_summary': '   \n\t  ',
          'photo_urls': <String>[],
          'supported_modes': <String>['ORIGINAL_ROUTE'],
        });
        expect(emptyItem.shortSummary, isNull);
        expect(emptyItem.hasShortSummary, isFalse);
        expect(emptyItem.isShortSummaryTruncated, isFalse);
        expect(emptyItem.compactShortSummary, isEmpty);

        // 4. Boşluksuz 110 karakterlik tek kelime -> tam 90 karakter + '...'
        final unbroken = 'A' * 110;
        final unbrokenItem = SwipeDeckPlaceItem.fromJson(<String, dynamic>{
          'id': 'place-summary-4',
          'name': 'Uzun Test',
          'country_code': 'TR',
          'country_name': 'Türkiye',
          'city': 'İstanbul',
          'short_summary': unbroken,
          'photo_urls': <String>[],
          'supported_modes': <String>['ORIGINAL_ROUTE'],
        });
        expect(unbrokenItem.isShortSummaryTruncated, isTrue);
        expect(unbrokenItem.compactShortSummary, '${'A' * 90}...');
      },
    );

    testWidgets(
      'Swipe Deck kartında başlık ve konumun altında kısaltılmış özet görünür; dokununca fotoğraf değişmez ve tam metin bottom sheet açılır',
      (WidgetTester tester) async {
        final routesApiService = buildSummaryDeckApiService(
          items: <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'place-summary-hero',
              'name': 'Ayasofya Camii',
              'country_code': 'TR',
              'country_name': 'Türkiye',
              'city': 'İstanbul',
              'short_summary': longSummary,
              'photo_urls': <String>[
                'https://cdn.beenhere.dev/places/ayasofya-1.jpg',
                'https://cdn.beenhere.dev/places/ayasofya-2.jpg',
              ],
              'estimated_duration_minutes': 120,
              'supported_modes': <String>['ORIGINAL_ROUTE'],
            },
            <String, dynamic>{
              'id': 'place-no-summary',
              'name': 'Yerebatan Sarnıcı',
              'country_code': 'TR',
              'country_name': 'Türkiye',
              'city': 'İstanbul',
              'short_summary': null,
              'photo_urls': <String>[
                'https://cdn.beenhere.dev/places/yerebatan-1.jpg',
              ],
              'estimated_duration_minutes': 60,
              'supported_modes': <String>['ORIGINAL_ROUTE'],
            },
          ],
        );

        final vm = RouteBuilderViewModel(routesApiService: routesApiService);
        final tr = RouteBuilderViewModel.findStaticCountryByCode('TR')!;
        final istanbul = tr.cities.firstWhere((c) => c.name == 'İstanbul');
        vm.toggleCitySelection(istanbul);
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

        final titleFinder = find.byKey(
          const ValueKey<String>('swipe-card-place-title'),
        );
        final locationFinder = find.byKey(
          const ValueKey<String>('swipe-card-place-location'),
        );
        final summaryTapFinder = find.byKey(
          const ValueKey<String>('swipe-card-place-short-summary-tap'),
        );
        final summaryTextFinder = find.byKey(
          const ValueKey<String>('swipe-card-place-short-summary'),
        );

        expect(titleFinder, findsOneWidget);
        expect(locationFinder, findsOneWidget);
        expect(summaryTapFinder, findsOneWidget);
        expect(summaryTextFinder, findsOneWidget);
        expect(find.text('Devamını gör'), findsOneWidget);

        // Konumun hemen altında dikey yerleşim doğrulaması
        final locationBottom = tester.getBottomLeft(locationFinder).dy;
        final summaryTop = tester.getTopLeft(summaryTextFinder).dy;
        expect(summaryTop, greaterThanOrEqualTo(locationBottom));

        // Kısaltılmış özet metni gösteriliyor
        final renderedSummaryText =
            tester.widget<Text>(summaryTextFinder).data!;
        expect(renderedSummaryText, vm.currentDeckPlace!.compactShortSummary);
        expect(renderedSummaryText.endsWith('...'), isTrue);

        // Özet alanına dokun -> fotoğraf DEĞİŞMEZ (0 kalır) ve tam metin sheet'i açılır
        expect(vm.currentPhotoIndex, 0);
        await tester.tap(summaryTapFinder);
        await tester.pumpAndSettle();

        expect(vm.currentPhotoIndex, 0);
        expect(
          find.byKey(const ValueKey<String>('swipe-card-place-summary-sheet')),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey<String>('swipe-card-place-summary-full-text'),
          ),
          findsOneWidget,
        );
        expect(find.text(longSummary), findsOneWidget);
        expect(find.text('İstanbul · Türkiye'), findsOneWidget);
        expect(find.text('2 sa'), findsOneWidget);

        // Sheet kapatılır
        await tester.tap(
          find.byKey(
            const ValueKey<String>('swipe-card-place-summary-close-button'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('swipe-card-place-summary-sheet')),
          findsNothing,
        );

        // Kartın orta fotoğraf alanına dokununca fotoğraf geçişi hâlâ çalışır
        await tester.tap(
          find.byKey(const ValueKey<String>('swipe-card-photo-tap-area')),
        );
        await tester.pumpAndSettle();
        expect(vm.currentPhotoIndex, 1);

        // Sonraki mekana geç (short_summary: null) -> özet alanı görünmez
        vm.swipeCurrentPlaceRight();
        await tester.pumpAndSettle();
        expect(vm.currentDeckPlace!.id, 'place-no-summary');
        expect(summaryTapFinder, findsNothing);
        expect(summaryTextFinder, findsNothing);

        vm.dispose();
      },
    );

    testWidgets(
      '375x667 Dark ve Light temada short_summary kartı ve tam metin bottom sheet 0 overflow verir',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(375, 667);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final isLight in [false, true]) {
          if (isLight) {
            BeenHereThemeController.instance.setLight();
          } else {
            BeenHereThemeController.instance.setDark();
          }

          final routesApiService = buildSummaryDeckApiService(
            items: <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'place-summary-narrow-$isLight',
                'name': 'Sultanahmet Meydanı ve Tarihi Dikilitaşlar',
                'country_code': 'TR',
                'country_name': 'Türkiye',
                'city': 'İstanbul',
                'short_summary': '$longSummary $longSummary',
                'photo_urls': <String>[
                  'https://cdn.beenhere.dev/places/sultanahmet-1.jpg',
                ],
                'estimated_duration_minutes': 95,
                'supported_modes': <String>['ORIGINAL_ROUTE'],
              },
            ],
          );

          final vm = RouteBuilderViewModel(routesApiService: routesApiService);
          final tr = RouteBuilderViewModel.findStaticCountryByCode('TR')!;
          final istanbul = tr.cities.firstWhere((c) => c.name == 'İstanbul');
          vm.toggleCitySelection(istanbul);
          vm.enterRouteCreationFlow();
          vm.openOriginalRouteSwipeDeck();
          await vm.loadSwipeDeckPlaces();

          await tester.pumpWidget(
            MaterialApp(
              theme: isLight
                  ? BeenHereTheme.lightTheme
                  : BeenHereTheme.darkTheme,
              home: Scaffold(
                body: ListenableBuilder(
                  listenable: vm,
                  builder: (_, _) => RouteSwipeDeckScreen(
                    key: ValueKey<bool>(isLight),
                    viewModel: vm,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Özet sheet'ini aç ve Dark & Light'ta 0 overflow doğrula
          await tester.tap(
            find.byKey(
              const ValueKey<String>('swipe-card-place-short-summary-tap'),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('swipe-card-place-summary-sheet')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          await tester.tap(
            find.byKey(
              const ValueKey<String>('swipe-card-place-summary-close-button'),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          vm.dispose();
        }
      },
    );
  });

  group('RouteBuilder - Swipe Deck ✨ AI Bakışı (Birincil) & short_summary (Fallback)', () {
    const neueBurgShortSummary =
        'Viyana Hofburg Sarayı kompleksinin en yeni ve en anıtsal kanadı olan Neue Burg, Heldenplatz meydanına bakan kavisli cephesiyle dikkat çeker.';
    const neueBurgAiSummary =
        'Neue Burg, İmparator Franz Joseph döneminde inşa edilen ve bugün Viyana’nın en önemli müzelerine ev sahipliği yapan görkemli bir saray kanadıdır.';
    const neueBurgSectionTitle = 'Öne Çıkanlar';

    Map<String, dynamic> buildNeueBurgAiPayload({
      String placeId = 'place-neue-burg',
    }) {
      return <String, dynamic>{
        'place_id': placeId,
        'lang': 'tr',
        'available': true,
        'cached': false,
        'model': 'gemini-2.5-flash',
        'summary': neueBurgAiSummary,
        'section_title': neueBurgSectionTitle,
        'bullets': <Map<String, dynamic>>[
          <String, dynamic>{
            'title': 'Tarih ve Mimari',
            'text':
                '1881 ile 1913 yılları arasında Neo-Barok tarzda tasarlanan yapı, yarım daire biçimli cephesiyle öne çıkar.',
          },
          <String, dynamic>{
            'title': 'Bugünkü Kullanımı',
            'text':
                'İçerisinde Efes Müzesi, Tarihi Müzik Aletleri Koleksiyonu, Weltmuseum Wien ve Avusturya Ulusal Kütüphanesi bulunur.',
          },
        ],
        'sources': <Map<String, dynamic>>[
          <String, dynamic>{
            'title': 'Visiting Vienna',
            'url': 'https://www.visitingvienna.com/sights/hofburg/neue-burg/',
          },
          <String, dynamic>{
            'title': 'Tripadvisor',
            'url': 'https://www.tripadvisor.com/neue-burg',
          },
        ],
        'generated_at': '2026-12-05T11:00:00Z',
      };
    }

    tearDown(() {
      BeenHereThemeController.instance.setDark();
    });

    testWidgets(
      'AI Bakışı yüklenirken ve başarıyla geldiğinde detay penceresinde YALNIZCA AI Bakışı görünür (short_summary gizli), 2. açılış önbellekten gelir ve kart önizlemesi güncellenir',
      (WidgetTester tester) async {
        final aiRequests = <Uri>[];
        final firstAiCompleter = Completer<http.Response>();

        final mockClient = MockClient((http.Request request) async {
          if (request.method == 'GET' &&
              request.url.path == '/routes/discovery-deck') {
            return http.Response.bytes(
              utf8.encode(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'mode': 'PLACES',
                    'count': 2,
                    'items': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'id': 'place-neue-burg',
                        'name': 'Neue Burg',
                        'country_code': 'AT',
                        'country_name': 'Avusturya',
                        'city': 'Viyana',
                        'short_summary': neueBurgShortSummary,
                        'photo_urls': <String>[
                          'https://cdn.beenhere.dev/places/neue-burg-1.jpg',
                          'https://cdn.beenhere.dev/places/neue-burg-2.jpg',
                        ],
                        'estimated_duration_minutes': 90,
                        'supported_modes': <String>['ORIGINAL_ROUTE'],
                      },
                      <String, dynamic>{
                        'id': 'place-belvedere',
                        'name': 'Belvedere Sarayı',
                        'country_code': 'AT',
                        'country_name': 'Avusturya',
                        'city': 'Viyana',
                        'short_summary': null,
                        'photo_urls': <String>[
                          'https://cdn.beenhere.dev/places/belvedere-1.jpg',
                        ],
                        'estimated_duration_minutes': 120,
                        'supported_modes': <String>['ORIGINAL_ROUTE'],
                      },
                    ],
                  },
                }),
              ),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }

          if (request.method == 'GET' &&
              request.url.path == '/places/place-neue-burg/ai-overview') {
            aiRequests.add(request.url);
            return firstAiCompleter.future;
          }

          if (request.method == 'GET' &&
              request.url.path == '/places/place-belvedere/ai-overview') {
            aiRequests.add(request.url);
            return http.Response.bytes(
              utf8.encode(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': buildNeueBurgAiPayload(placeId: 'place-belvedere'),
                }),
              ),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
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

        // Başlangıçta DB AI özeti olmadığı için kart üzerinde fallback short_summary görünür
        expect(
          tester
              .widget<Text>(
                find.byKey(
                  const ValueKey<String>('swipe-card-place-short-summary'),
                ),
              )
              .data,
          SwipeDeckPlaceItem.truncateSummary(neueBurgShortSummary),
        );

        // 1. Özet alanına tıkla -> fotoğraf değişmez, AI Bakışı yüklenirken YALNIZCA loading görünür (short_summary tekrar etmez)
        expect(vm.currentPhotoIndex, 0);
        await tester.tap(
          find.byKey(
            const ValueKey<String>('swipe-card-place-short-summary-tap'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(vm.currentPhotoIndex, 0);
        expect(
          find.byKey(
            const ValueKey<String>('swipe-card-place-ai-overview-loading'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey<String>('swipe-card-place-summary-full-text'),
          ),
          findsNothing,
        );

        // AI Bakışı yanıtını tamamla
        firstAiCompleter.complete(
          http.Response.bytes(
            utf8.encode(
              jsonEncode(<String, dynamic>{
                'success': true,
                'data': buildNeueBurgAiPayload(placeId: 'place-neue-burg'),
              }),
            ),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(aiRequests.length, 1);
        expect(aiRequests.single.path, '/places/place-neue-burg/ai-overview');
        expect(aiRequests.single.queryParameters['lang'], 'tr');

        // AI Bakışı başarılı -> YALNIZCA AI Bakışı görünür; short_summary (full-text) GÖSTERİLMEZ!
        expect(
          find.byKey(const ValueKey<String>('swipe-card-place-summary-sheet')),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey<String>('swipe-card-place-summary-full-text'),
          ),
          findsNothing,
        );
        expect(
          find.byKey(
            const ValueKey<String>('swipe-card-place-ai-overview-section'),
          ),
          findsOneWidget,
        );
        expect(find.text('Mekan Özeti'), findsOneWidget);
        expect(
          find.byKey(
            const ValueKey<String>('swipe-card-place-ai-overview-summary'),
          ),
          findsOneWidget,
        );
        expect(find.text(neueBurgAiSummary), findsOneWidget);
        expect(find.text(neueBurgSectionTitle), findsOneWidget);

        final bullet0 = tester.widget<Text>(
          find.byKey(
            const ValueKey<String>('swipe-card-place-ai-overview-bullet-0'),
          ),
        );
        final bullet1 = tester.widget<Text>(
          find.byKey(
            const ValueKey<String>('swipe-card-place-ai-overview-bullet-1'),
          ),
        );
        expect(bullet0.textSpan!.toPlainText(), contains('Tarih ve Mimari:'));
        expect(
          bullet1.textSpan!.toPlainText(),
          contains('Bugünkü Kullanımı:'),
        );
        expect(find.text('Visiting Vienna'), findsOneWidget);
        expect(find.text('Tripadvisor'), findsOneWidget);

        // 2. Kapat -> kart önizlemesi artık bellek önbelleğindeki AI özetiyle güncellenmiş olmalı
        await tester.tap(
          find.byKey(
            const ValueKey<String>('swipe-card-place-summary-close-button'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<Text>(
                find.byKey(
                  const ValueKey<String>('swipe-card-place-short-summary'),
                ),
              )
              .data,
          SwipeDeckPlaceItem.truncateSummary(neueBurgAiSummary),
        );

        // Aynı mekana 2. kez tıkla -> bellek önbelleğinden gelir, 2. HTTP isteği atılmaz!
        await tester.tap(
          find.byKey(
            const ValueKey<String>('swipe-card-place-short-summary-tap'),
          ),
        );
        await tester.pumpAndSettle();

        expect(aiRequests.length, 1);
        expect(find.text(neueBurgAiSummary), findsOneWidget);
        expect(
          find.byKey(
            const ValueKey<String>('swipe-card-place-summary-full-text'),
          ),
          findsNothing,
        );

        await tester.tap(
          find.byKey(
            const ValueKey<String>('swipe-card-place-summary-close-button'),
          ),
        );
        await tester.pumpAndSettle();

        // 3. short_summary & AI özeti boş olan 2. mekana geç -> '✨ AI Bakışı' tetikleyici hapı görünür ve çalışır
        vm.swipeCurrentPlaceRight();
        await tester.pumpAndSettle();

        final aiPillFinder = find.byKey(
          const ValueKey<String>('swipe-card-place-ai-trigger-pill'),
        );
        expect(aiPillFinder, findsOneWidget);
        await tester.tap(aiPillFinder);
        await tester.pumpAndSettle();

        expect(aiRequests.length, 2);
        expect(aiRequests.last.path, '/places/place-belvedere/ai-overview');
        expect(
          find.byKey(
            const ValueKey<String>('swipe-card-place-ai-overview-section'),
          ),
          findsOneWidget,
        );

        vm.dispose();
        apiClient.close();
      },
    );

    testWidgets(
      'Kart önizlemesinde DB ai_overview_translations.tr.summary önceliklidir; yoksa short_summary fallback olarak gösterilir',
      (WidgetTester tester) async {
        const dbCachedAiSummary =
            'Schönbrunn Sarayı, Habsburg hanedanının görkemli yazlık sarayı ve UNESCO Dünya Mirası listesindeki barok bahçeleriyle tanınır.';
        const fallbackOnlyShortSummary =
            'Viyana merkezinde gotik mimarisi ve renkli çatı kiremitleriyle şehrin simgesi olan katedral.';

        // Unit: tr önceliği ve ilk dolu dil fallback'i
        final enFallbackItem = SwipeDeckPlaceItem.fromJson(<String, dynamic>{
          'id': 'place-en-only',
          'name': 'Prater',
          'country_code': 'AT',
          'country_name': 'Avusturya',
          'city': 'Viyana',
          'short_summary': 'Kısa yerel özet',
          'ai_overview_translations': <String, dynamic>{
            'en': <String, dynamic>{
              'summary': 'Historic amusement park featuring the Giant Ferris Wheel.',
            },
          },
          'photo_urls': <String>[],
          'supported_modes': <String>['ORIGINAL_ROUTE'],
        });
        expect(
          enFallbackItem.aiOverviewSummary,
          'Historic amusement park featuring the Giant Ferris Wheel.',
        );
        expect(
          enFallbackItem.resolvePreviewSummary(),
          'Historic amusement park featuring the Giant Ferris Wheel.',
        );

        final mockClient = MockClient((http.Request request) async {
          if (request.method == 'GET' &&
              request.url.path == '/routes/discovery-deck') {
            return http.Response.bytes(
              utf8.encode(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'mode': 'PLACES',
                    'count': 2,
                    'items': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'id': 'place-schonbrunn',
                        'name': 'Schönbrunn Sarayı',
                        'country_code': 'AT',
                        'country_name': 'Avusturya',
                        'city': 'Viyana',
                        'short_summary': neueBurgShortSummary,
                        'ai_overview_translations': <String, dynamic>{
                          'tr': <String, dynamic>{
                            'summary': dbCachedAiSummary,
                          },
                          'en': <String, dynamic>{
                            'summary': 'English fallback summary.',
                          },
                        },
                        'photo_urls': <String>[
                          'https://cdn.beenhere.dev/places/schonbrunn-1.jpg',
                        ],
                        'estimated_duration_minutes': 150,
                        'supported_modes': <String>['ORIGINAL_ROUTE'],
                      },
                      <String, dynamic>{
                        'id': 'place-stephansdom',
                        'name': 'Aziz Stefan Katedrali',
                        'country_code': 'AT',
                        'country_name': 'Avusturya',
                        'city': 'Viyana',
                        'short_summary': fallbackOnlyShortSummary,
                        'ai_overview_translations': <String, dynamic>{},
                        'photo_urls': <String>[
                          'https://cdn.beenhere.dev/places/stephansdom-1.jpg',
                        ],
                        'estimated_duration_minutes': 60,
                        'supported_modes': <String>['ORIGINAL_ROUTE'],
                      },
                    ],
                  },
                }),
              ),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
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

        // 1. Kartta ai_overview_translations.tr.summary short_summary yerine öncelikli gösterilir
        final summaryFinder = find.byKey(
          const ValueKey<String>('swipe-card-place-short-summary'),
        );
        expect(summaryFinder, findsOneWidget);
        expect(
          tester.widget<Text>(summaryFinder).data,
          SwipeDeckPlaceItem.truncateSummary(dbCachedAiSummary),
        );
        expect(find.text('Devamını gör'), findsOneWidget);

        // 2. ai_overview_translations boş olan 2. mekana geç -> fallback short_summary gösterilir
        vm.swipeCurrentPlaceRight();
        await tester.pumpAndSettle();

        expect(summaryFinder, findsOneWidget);
        expect(
          tester.widget<Text>(summaryFinder).data,
          SwipeDeckPlaceItem.truncateSummary(fallbackOnlyShortSummary),
        );

        vm.dispose();
        apiClient.close();
      },
    );

    testWidgets(
      'AI Bakışı available: false (NO_API_KEY / GENERATION_FAILED) olduğunda otomatik short_summary fallback görünür, her ikisi de boşsa sade bilgi gösterilir',
      (WidgetTester tester) async {
        final aiRequests = <String>[];
        final mockClient = MockClient((http.Request request) async {
          if (request.method == 'GET' &&
              request.url.path == '/routes/discovery-deck') {
            return http.Response.bytes(
              utf8.encode(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'mode': 'PLACES',
                    'count': 2,
                    'items': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'id': 'place-no-key',
                        'name': 'Neue Burg',
                        'country_code': 'AT',
                        'country_name': 'Avusturya',
                        'city': 'Viyana',
                        'short_summary': neueBurgShortSummary,
                        'photo_urls': <String>[
                          'https://cdn.beenhere.dev/places/neue-burg-1.jpg',
                        ],
                        'estimated_duration_minutes': 90,
                        'supported_modes': <String>['ORIGINAL_ROUTE'],
                      },
                      <String, dynamic>{
                        'id': 'place-gen-failed-empty',
                        'name': 'Sakin Avlu',
                        'country_code': 'AT',
                        'country_name': 'Avusturya',
                        'city': 'Viyana',
                        'short_summary': null,
                        'photo_urls': <String>[
                          'https://cdn.beenhere.dev/places/avlu-1.jpg',
                        ],
                        'estimated_duration_minutes': 45,
                        'supported_modes': <String>['ORIGINAL_ROUTE'],
                      },
                    ],
                  },
                }),
              ),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }

          if (request.method == 'GET' &&
              request.url.path == '/places/place-no-key/ai-overview') {
            aiRequests.add('place-no-key');
            return http.Response.bytes(
              utf8.encode(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'place_id': 'place-no-key',
                    'lang': 'tr',
                    'available': false,
                    'reason': 'NO_API_KEY',
                  },
                }),
              ),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }

          if (request.method == 'GET' &&
              request.url.path == '/places/place-gen-failed-empty/ai-overview') {
            aiRequests.add('place-gen-failed-empty');
            return http.Response.bytes(
              utf8.encode(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'place_id': 'place-gen-failed-empty',
                    'lang': 'tr',
                    'available': false,
                    'reason': 'GENERATION_FAILED',
                  },
                }),
              ),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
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

        // 1. NO_API_KEY -> otomatik short_summary fallback görünür, hata/retry yok
        await tester.tap(
          find.byKey(
            const ValueKey<String>('swipe-card-place-short-summary-tap'),
          ),
        );
        await tester.pumpAndSettle();

        expect(aiRequests, <String>['place-no-key']);
        expect(
          find.byKey(
            const ValueKey<String>('swipe-card-place-summary-full-text'),
          ),
          findsOneWidget,
        );
        expect(find.text(neueBurgShortSummary), findsOneWidget);
        expect(
          find.byKey(
            const ValueKey<String>('swipe-card-place-ai-overview-section'),
          ),
          findsNothing,
        );
        expect(
          find.byKey(
            const ValueKey<String>('swipe-card-place-ai-overview-retry'),
          ),
          findsNothing,
        );

        // Kapatıp tekrar açınca available: false önbelleklendiği için 2. istek gitmez
        await tester.tap(
          find.byKey(
            const ValueKey<String>('swipe-card-place-summary-close-button'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(
            const ValueKey<String>('swipe-card-place-short-summary-tap'),
          ),
        );
        await tester.pumpAndSettle();
        expect(aiRequests, <String>['place-no-key']);

        await tester.tap(
          find.byKey(
            const ValueKey<String>('swipe-card-place-summary-close-button'),
          ),
        );
        await tester.pumpAndSettle();

        // 2. Hem GENERATION_FAILED hem short_summary boş -> sade bilgilendirme metni
        vm.swipeCurrentPlaceRight();
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(
            const ValueKey<String>('swipe-card-place-ai-trigger-pill'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('swipe-card-place-summary-empty')),
          findsOneWidget,
        );
        expect(
          find.text('Bu mekan için henüz özet bilgisi bulunmuyor.'),
          findsOneWidget,
        );

        vm.dispose();
        apiClient.close();
      },
    );

    testWidgets(
      'Geçici 503 ağ hatasında short_summary fallback + Tekrar Dene çubuğu görünür; Tekrar Dene başarılı olunca short_summary yerini AI Bakışına bırakır',
      (WidgetTester tester) async {
        int aiAttempt = 0;
        final mockClient = MockClient((http.Request request) async {
          if (request.method == 'GET' &&
              request.url.path == '/routes/discovery-deck') {
            return http.Response.bytes(
              utf8.encode(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'mode': 'PLACES',
                    'count': 1,
                    'items': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'id': 'place-retry-test',
                        'name': 'Neue Burg',
                        'country_code': 'AT',
                        'country_name': 'Avusturya',
                        'city': 'Viyana',
                        'short_summary': neueBurgShortSummary,
                        'photo_urls': <String>[
                          'https://cdn.beenhere.dev/places/neue-burg-1.jpg',
                        ],
                        'estimated_duration_minutes': 90,
                        'supported_modes': <String>['ORIGINAL_ROUTE'],
                      },
                    ],
                  },
                }),
              ),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }

          if (request.method == 'GET' &&
              request.url.path == '/places/place-retry-test/ai-overview') {
            aiAttempt++;
            if (aiAttempt == 1) {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': false,
                    'message': 'Geçici bağlantı hatası',
                  }),
                ),
                503,
                headers: const <String, String>{
                  'content-type': 'application/json; charset=utf-8',
                },
              );
            }
            return http.Response.bytes(
              utf8.encode(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': buildNeueBurgAiPayload(placeId: 'place-retry-test'),
                }),
              ),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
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

        // 1. 503 hatası -> fallback short_summary + kompakt 'AI Bakışı yüklenemedi' & 'Tekrar Dene' çubuğu görünür
        await tester.tap(
          find.byKey(
            const ValueKey<String>('swipe-card-place-short-summary-tap'),
          ),
        );
        await tester.pumpAndSettle();

        expect(aiAttempt, 1);
        final fallbackSummaryFinder = find.byKey(
          const ValueKey<String>('swipe-card-place-summary-full-text'),
        );
        final retryFinder = find.byKey(
          const ValueKey<String>('swipe-card-place-ai-overview-retry'),
        );
        expect(fallbackSummaryFinder, findsOneWidget);
        expect(find.text(neueBurgShortSummary), findsOneWidget);
        expect(find.text('Mekan özeti yüklenemedi'), findsOneWidget);
        expect(retryFinder, findsOneWidget);
        expect(find.text('Tekrar Dene'), findsOneWidget);

        // 2. Tekrar Dene -> AI Bakışı başarıyla gelir, short_summary ve retry çubuğu yerini AI Bakışına bırakır!
        await tester.tap(retryFinder);
        await tester.pumpAndSettle();

        expect(aiAttempt, 2);
        expect(fallbackSummaryFinder, findsNothing);
        expect(retryFinder, findsNothing);
        expect(
          find.byKey(
            const ValueKey<String>('swipe-card-place-ai-overview-section'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey<String>('swipe-card-place-ai-overview-summary'),
          ),
          findsOneWidget,
        );
        expect(find.text(neueBurgAiSummary), findsOneWidget);
        expect(find.text('Visiting Vienna'), findsOneWidget);

        vm.dispose();
        apiClient.close();
      },
    );

    testWidgets(
      '375x667 Dark ve Light temada AI Bakışı, fallback + Tekrar Dene çubuğu ve AI Bakışı kart hapı 0 overflow verir',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(375, 667);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final isLight in [false, true]) {
          if (isLight) {
            BeenHereThemeController.instance.setLight();
          } else {
            BeenHereThemeController.instance.setDark();
          }

          int aiCalls = 0;
          final mockClient = MockClient((http.Request request) async {
            if (request.method == 'GET' &&
                request.url.path == '/routes/discovery-deck') {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{
                      'mode': 'PLACES',
                      'count': 2,
                      'items': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'id': 'place-narrow-ai-1',
                          'name': 'Neue Burg — Hofburg Sarayı Kanadı',
                          'country_code': 'AT',
                          'country_name': 'Avusturya',
                          'city': 'Viyana',
                          'short_summary': neueBurgShortSummary,
                          'ai_overview_translations': <String, dynamic>{
                            'tr': <String, dynamic>{
                              'summary': neueBurgAiSummary,
                            },
                          },
                          'photo_urls': <String>[
                            'https://cdn.beenhere.dev/places/neue-burg-1.jpg',
                          ],
                          'estimated_duration_minutes': 90,
                          'supported_modes': <String>['ORIGINAL_ROUTE'],
                        },
                        <String, dynamic>{
                          'id': 'place-narrow-ai-2',
                          'name': 'Belvedere Sarayı',
                          'country_code': 'AT',
                          'country_name': 'Avusturya',
                          'city': 'Viyana',
                          'short_summary': null,
                          'photo_urls': <String>[
                            'https://cdn.beenhere.dev/places/belvedere-1.jpg',
                          ],
                          'estimated_duration_minutes': 120,
                          'supported_modes': <String>['ORIGINAL_ROUTE'],
                        },
                      ],
                    },
                  }),
                ),
                200,
                headers: const <String, String>{
                  'content-type': 'application/json; charset=utf-8',
                },
              );
            }

            if (request.method == 'GET' &&
                request.url.path.endsWith('/ai-overview')) {
              aiCalls++;
              if (aiCalls == 1) {
                return http.Response('Service Unavailable', 503);
              }
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'success': true,
                    'data': buildNeueBurgAiPayload(
                      placeId: 'place-narrow-ai-1',
                    ),
                  }),
                ),
                200,
                headers: const <String, String>{
                  'content-type': 'application/json; charset=utf-8',
                },
              );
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

          final tr = RouteBuilderViewModel.findStaticCountryByCode('TR')!;
          vm.toggleCitySelection(tr.cities.first);
          vm.enterRouteCreationFlow();
          vm.openOriginalRouteSwipeDeck();
          await vm.loadSwipeDeckPlaces();

          await tester.pumpWidget(
            MaterialApp(
              theme: isLight
                  ? BeenHereTheme.lightTheme
                  : BeenHereTheme.darkTheme,
              home: Scaffold(
                body: ListenableBuilder(
                  listenable: vm,
                  builder: (_, _) => RouteSwipeDeckScreen(
                    key: ValueKey<bool>(isLight),
                    viewModel: vm,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // 1. Önce 503 -> short_summary fallback + Tekrar Dene çubuğu 0 overflow
          await tester.tap(
            find.byKey(
              const ValueKey<String>('swipe-card-place-short-summary-tap'),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(
              const ValueKey<String>('swipe-card-place-ai-overview-retry'),
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          // 2. Tekrar Dene -> AI Bakışı tam içerik 0 overflow
          await tester.tap(
            find.byKey(
              const ValueKey<String>('swipe-card-place-ai-overview-retry'),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(
              const ValueKey<String>('swipe-card-place-ai-overview-section'),
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          await tester.tap(
            find.byKey(
              const ValueKey<String>('swipe-card-place-summary-close-button'),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // 3. short_summary & AI özeti boş kartta '✨ AI Bakışı' hapı 0 overflow
          vm.swipeCurrentPlaceRight();
          await tester.pumpAndSettle();
          expect(
            find.byKey(
              const ValueKey<String>('swipe-card-place-ai-trigger-pill'),
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          vm.dispose();
          apiClient.close();
        }
      },
    );
  });
}
