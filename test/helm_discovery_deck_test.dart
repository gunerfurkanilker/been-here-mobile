import 'dart:convert';
import 'dart:math' as math;

import 'package:been_here_mobile/data/services/been_here_api_client.dart';
import 'package:been_here_mobile/data/services/routes_api_service.dart';
import 'package:been_here_mobile/ui/core/theme/been_here_theme.dart';
import 'package:been_here_mobile/ui/core/view_models/navigation_shell_view_model.dart';
import 'package:been_here_mobile/ui/core/widgets/been_here_shell_scaffold.dart';
import 'package:been_here_mobile/ui/features/route_builder/view_models/route_builder_view_model.dart';
import 'package:been_here_mobile/ui/features/route_builder/views/route_swipe_deck_screen.dart';
import 'package:been_here_mobile/ui/features/route_builder/views/ship_wheel_path.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Object data) => http.Response.bytes(
      utf8.encode(jsonEncode(<String, dynamic>{'success': true, 'data': data})),
      200,
      headers: const <String, String>{
        'content-type': 'application/json; charset=utf-8',
      },
    );

Map<String, dynamic> _place(String id, String name) => <String, dynamic>{
      'id': id,
      'name': name,
      'country_code': 'FR',
      'country_name': 'Fransa',
      'city': 'Paris',
      'photo_urls': <String>[],
      'estimated_duration_minutes': 90,
      'supported_modes': <String>['ORIGINAL_ROUTE'],
    };

RouteBuilderViewModel _staticDeckViewModel() {
  final vm = RouteBuilderViewModel();
  vm.enterRouteCreationFlow();
  vm.openOriginalRouteSwipeDeck();
  return vm;
}

Future<void> _pumpDeck(WidgetTester tester, RouteBuilderViewModel vm) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: RouteSwipeDeckScreen(viewModel: vm)),
    ),
  );
  await tester.pumpAndSettle();
}

void _useSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    BeenHereThemeController.instance.setDark();
  });
}

void main() {
  test('Gemi dümeni SVG yolu 1000x1000 viewBox içinde ayrıştırılır', () {
    final bounds = ShipWheelPath.path.getBounds();
    expect(bounds.left, greaterThanOrEqualTo(0));
    expect(bounds.top, greaterThanOrEqualTo(0));
    expect(bounds.right, lessThanOrEqualTo(1000));
    expect(bounds.bottom, lessThanOrEqualTo(1000));
    // 8 kollu simetrik dümen: genişlik ≈ yükseklik ve merkez ≈ 500.
    expect((bounds.width - bounds.height).abs(), lessThan(2));
    expect((bounds.center.dx - 500).abs(), lessThan(2));
  });

  group('Dümenli keşif destesi (yeni varsayılan görünüm)', () {
    testWidgets('Varsayılan görünüm dümenli destedir; klasik görünüm hâlâ seçilebilir',
        (WidgetTester tester) async {
      _useSize(tester, const Size(390, 844));
      final vm = _staticDeckViewModel();
      await _pumpDeck(tester, vm);

      expect(find.byKey(const ValueKey<String>('helm-deck-stage-view')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('helm-deck-wheel')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('helm-deck-selected-mini-cards')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('swipe-deck-stage-view')),
          findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RouteSwipeDeckScreen(
              viewModel: vm,
              deckStyle: RouteSwipeDeckStyle.classic,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('swipe-deck-stage-view')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('helm-deck-wheel')),
          findsNothing);
      vm.dispose();
    });

    testWidgets('Dümene dokunma/çevirme ve karta yatay sürükleme desteyi döndürür',
        (WidgetTester tester) async {
      _useSize(tester, const Size(390, 844));
      final vm = _staticDeckViewModel();
      await _pumpDeck(tester, vm);

      final list = vm.remainingDeckPlaces;
      expect(list.length, greaterThan(2));
      final first = vm.currentDeckPlace!;
      expect(find.text(first.name), findsOneWidget);

      final wheel = find.byKey(const ValueKey<String>('helm-deck-wheel'));
      final Rect wheelRect = tester.getRect(wheel);

      // Sağ yarıya dokunma -> sonraki mekan
      await tester.tapAt(wheelRect.center + const Offset(20, 0));
      await tester.pumpAndSettle();
      expect(vm.currentDeckPlace!.id, list[1].id);
      expect(find.text(list[1].name), findsOneWidget);

      // Sol yarıya dokunma -> önceki mekan
      await tester.tapAt(wheelRect.center - const Offset(20, 0));
      await tester.pumpAndSettle();
      expect(vm.currentDeckPlace!.id, first.id);

      // Dümeni saat yönünde ~90° çevir -> sonraki mekan
      final gesture = await tester.startGesture(
        wheelRect.center + const Offset(0, -40),
      );
      for (int i = 1; i <= 9; i++) {
        final double a = -90.0 + i * 10.0;
        await gesture.moveTo(
          wheelRect.center + Offset(40 * _cos(a), 40 * _sin(a)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(vm.currentDeckPlace!.id, list[1].id);

      // Eşiğin altında kalan kısa sürükleme -> kart yerine geri döner
      await tester.drag(
        find.byKey(const ValueKey<String>('helm-deck-stage-card')),
        const Offset(40, 0),
      );
      await tester.pumpAndSettle();
      expect(vm.currentDeckPlace!.id, list[1].id);

      // Karta sola sürükleme -> önceki mekan
      await tester.drag(
        find.byKey(const ValueKey<String>('helm-deck-stage-card')),
        const Offset(-140, 0),
      );
      await tester.pumpAndSettle();
      expect(vm.currentDeckPlace!.id, first.id);
      expect(vm.selectedDeckPlaces, isEmpty);
      expect(vm.dismissedDeckPlaces, isEmpty);
      vm.dispose();
    });

    testWidgets('Yukarı kaydırma rotaya ekler, aşağı ve X pas geçer; çanta rozeti güncellenir',
        (WidgetTester tester) async {
      _useSize(tester, const Size(390, 844));
      final vm = _staticDeckViewModel();
      await _pumpDeck(tester, vm);

      final first = vm.currentDeckPlace!;
      expect(find.byKey(const ValueKey<String>('helm-deck-backpack-badge')),
          findsNothing);

      await tester.drag(
        find.byKey(const ValueKey<String>('helm-deck-stage-card')),
        const Offset(0, -160),
      );
      await tester.pumpAndSettle();
      expect(vm.selectedDeckPlaces.map((p) => p.id), <String>[first.id]);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('helm-deck-backpack-badge')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(ValueKey<String>('helm-mini-card-${first.id}')),
          findsOneWidget);

      final second = vm.currentDeckPlace!;
      await tester.drag(
        find.byKey(const ValueKey<String>('helm-deck-stage-card')),
        const Offset(0, 160),
      );
      await tester.pumpAndSettle();
      expect(vm.dismissedDeckPlaces.map((p) => p.id), <String>[second.id]);

      final third = vm.currentDeckPlace!;
      await tester.tap(find.byKey(const ValueKey<String>('helm-deck-skip-button')));
      await tester.pumpAndSettle();
      expect(vm.dismissedDeckPlaces.map((p) => p.id),
          <String>[second.id, third.id]);

      await tester.tap(
        find.byKey(const ValueKey<String>('helm-deck-backpack-button')),
      );
      await tester.pumpAndSettle();
      expect(vm.creationStage, RouteCreationStage.dayPlanning);
      vm.dispose();
    });

    testWidgets('Kategori hapları backend ui_category filtresiyle desteyi yeniden yükler',
        (WidgetTester tester) async {
      _useSize(tester, const Size(390, 844));
      final requests = <Uri>[];
      final mockClient = MockClient((http.Request request) async {
        if (request.url.path == '/routes/discovery-deck') {
          requests.add(request.url);
          final cat = request.url.queryParameters['ui_category'];
          return _json(<String, dynamic>{
            'mode': 'PLACES',
            'items': cat == 'FOOD'
                ? <Map<String, dynamic>>[_place('food-1', 'Café de Flore')]
                : <Map<String, dynamic>>[
                    _place('p-1', 'Eyfel Kulesi'),
                    _place('p-2', 'Louvre'),
                  ],
          });
        }
        if (request.url.path == '/routes/deck-travelers') {
          return _json(<String, dynamic>{'items': <dynamic>[], 'count': 0});
        }
        return http.Response('Not found', 404);
      });
      final vm = RouteBuilderViewModel(
        routesApiService: RoutesApiService(
          apiClient: BeenHereApiClient(
            baseUrl: 'https://api.beenhere.test',
            client: mockClient,
          ),
        ),
      );
      final france = RouteBuilderViewModel.continentsCatalog
          .expand((c) => c.subRegions)
          .expand((r) => r.countries)
          .firstWhere((c) => c.code == 'FR');
      vm.toggleCitySelection(france.cities.first);
      vm.enterRouteCreationFlow();
      vm.openOriginalRouteSwipeDeck();
      await vm.loadSwipeDeckPlaces();
      await _pumpDeck(tester, vm);

      expect(find.text('Eyfel Kulesi'), findsOneWidget);
      expect(requests.last.queryParameters.containsKey('ui_category'), isFalse);
      for (final label in <String>['Tümü', 'Gezilecek Yerler', 'Yeme & İçme', 'Aktivite']) {
        expect(find.text(label, skipOffstage: false), findsOneWidget);
      }

      final foodPill = find.byKey(const ValueKey<String>('helm-deck-category-food'));
      await tester.ensureVisible(foodPill);
      await tester.pumpAndSettle();
      await tester.tap(foodPill);
      await tester.pumpAndSettle();
      expect(vm.deckPlaceCategory, DeckPlaceCategory.food);
      expect(requests.last.queryParameters['ui_category'], 'FOOD');
      expect(find.text('Café de Flore'), findsOneWidget);

      await tester.drag(
        find.byKey(const ValueKey<String>('helm-deck-category-pills')),
        const Offset(800, 0),
      );
      await tester.pumpAndSettle();
      final allPill = find.byKey(const ValueKey<String>('helm-deck-category-all'));
      await tester.pumpAndSettle();
      await tester.tap(allPill);
      await tester.pumpAndSettle();
      expect(vm.deckPlaceCategory, isNull);
      expect(requests.last.queryParameters.containsKey('ui_category'), isFalse);
      vm.dispose();
    });

    testWidgets('375x667 Dark & Light temada dümenli deste sıfır overflow verir',
        (WidgetTester tester) async {
      _useSize(tester, const Size(375, 667));
      for (final isDark in <bool>[true, false]) {
        if (isDark) {
          BeenHereThemeController.instance.setDark();
        } else {
          BeenHereThemeController.instance.setLight();
        }
        final vm = _staticDeckViewModel();
        vm.swipeCurrentPlaceRight();
        vm.swipeCurrentPlaceRight();
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey<bool>(isDark),
            home: Scaffold(body: RouteSwipeDeckScreen(viewModel: vm)),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        vm.dispose();
      }
    });
  });

  group('Alt menü rota oluşturma sekmesinde aşağıda kısmen görünür', () {
    testWidgets('Rota sekmesinde menü aşağı gizlenir, dokununca açılır, diğer sekmelerde tamdır',
        (WidgetTester tester) async {
      _useSize(tester, const Size(390, 844));
      final nav = NavigationShellViewModel();
      await tester.pumpWidget(
        MaterialApp(
          home: BeenHereShellScaffold(
            viewModel: nav,
            tabBodies: const <BeenHereNavTab, Widget>{
              BeenHereNavTab.home: SizedBox.expand(
                key: ValueKey<String>('home-body'),
              ),
              BeenHereNavTab.compassRouteBuilder: SizedBox.expand(
                key: ValueKey<String>('route-body'),
              ),
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      double navOffset() => tester
          .widget<Transform>(
            find.byKey(const ValueKey<String>('bottom-nav-peek-translate')),
          )
          .transform
          .getTranslation()
          .y;

      nav.selectTab(BeenHereNavTab.home);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(navOffset(), 0);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey<String>('home-body'))).dy,
        greaterThan(40),
      );

      nav.selectTab(BeenHereNavTab.compassRouteBuilder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final double tucked = navOffset();
      // Üst bar da bu sekmede tamamen gizlenir; içerik en üstten başlar.
      expect(
        tester.getTopLeft(find.byKey(const ValueKey<String>('route-body'))).dy,
        0,
      );
      expect(tucked, greaterThan(30));
      // Görünür şerit ekranın altında kalır.
      final Rect handle = tester.getRect(
        find.byKey(const ValueKey<String>('bottom-nav-peek-handle')),
      );
      expect(844 - handle.top, closeTo(kRouteBuilderNavPeekHeight, 1));

      await tester.tapAt(Offset(195, 844 - kRouteBuilderNavPeekHeight / 2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(navOffset(), 0);

      // Bir süre sonra kendiliğinden tekrar gizlenir.
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(navOffset(), tucked);

      nav.selectTab(BeenHereNavTab.profile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(navOffset(), 0);
      nav.dispose();
    });
  });
}

double _cos(double deg) => math.cos(deg * math.pi / 180.0);
double _sin(double deg) => math.sin(deg * math.pi / 180.0);
