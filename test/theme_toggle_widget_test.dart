import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:been_here_mobile/data/services/been_here_api_client.dart';
import 'package:been_here_mobile/data/services/media_api_service.dart';
import 'package:been_here_mobile/main.dart';
import 'package:been_here_mobile/ui/core/theme/been_here_theme.dart';
import 'package:been_here_mobile/ui/core/view_models/navigation_shell_view_model.dart';
import 'package:been_here_mobile/ui/core/widgets/been_here_shell_scaffold.dart';
import 'package:been_here_mobile/ui/core/widgets/glowing_live_tracker_button.dart';
import 'package:been_here_mobile/ui/features/route_builder/view_models/route_builder_view_model.dart';
import 'package:been_here_mobile/ui/features/route_builder/views/route_builder_screen.dart';

void main() {
  setUp(() {
    BeenHereThemeController.instance.setDark();
  });

  tearDown(() {
    BeenHereThemeController.instance.setDark();
  });

  test('BeenHereThemeController: Reaktif tema yönetimi ve dinamik renk eşleşmesi', () {
    final controller = BeenHereThemeController.instance;

    // Başlangıç: Karanlık Tema (ColorHunt: #202734, #36415A, #B7D894, #E0F8C7)
    controller.setDark();
    expect(controller.isDark, isTrue);
    expect(controller.themeMode, ThemeMode.dark);
    expect(BeenHereColors.background, const Color(0xFF202734));
    expect(BeenHereColors.surface, const Color(0xFF36415A));
    expect(BeenHereColors.surfaceElevated, const Color(0xFF414E6B));
    expect(BeenHereColors.primaryCompass, const Color(0xFFB7D894));
    expect(BeenHereColors.verifiedEmerald, const Color(0xFFB7D894));
    expect(BeenHereColors.secondaryAmber, const Color(0xFFE0F8C7));
    expect(BeenHereColors.goldLeague, const Color(0xFFE0F8C7));
    expect(BeenHereColors.textPrimary, const Color(0xFFF1F5EE));
    expect(BeenHereColors.textSecondary, const Color(0xFFB3BED1));
    expect(BeenHereColors.borderSubtle, const Color(0xFF4B597A));
    expect(
      BeenHereTheme.darkTheme.colorScheme.onPrimary,
      BeenHereDarkColors.background,
    );
    expect(BeenHereTheme.fontFamily, 'Poppins');
    expect(
      BeenHereTheme.darkTheme.textTheme.bodyMedium?.fontFamily,
      'Poppins',
    );

    // Tema Değişimi: Aydınlık Tema (ColorHunt: #FFFDF6, #FAF6E9, #DDEB9D, #A0C878)
    controller.toggleTheme();
    expect(controller.isDark, isFalse);
    expect(controller.themeMode, ThemeMode.light);
    expect(BeenHereColors.background, const Color(0xFFFFFDF6));
    expect(BeenHereColors.surface, const Color(0xFFFAF6E9));
    expect(BeenHereColors.surfaceElevated, const Color(0xFFF1EEDB));
    expect(BeenHereColors.primaryCompass, const Color(0xFFA0C878));
    expect(BeenHereLightColors.softSky, const Color(0xFFDDEB9D));
    expect(BeenHereColors.secondaryAmber, const Color(0xFF557C34));
    expect(BeenHereColors.verifiedEmerald, const Color(0xFF3E6B2C));
    expect(BeenHereColors.goldLeague, const Color(0xFF8C6D23));
    expect(BeenHereColors.textPrimary, const Color(0xFF1F2B1B));
    expect(BeenHereColors.textSecondary, const Color(0xFF53614C));
    expect(BeenHereColors.borderSubtle, const Color(0xFFE0DEC9));
    expect(
      BeenHereTheme.lightTheme.colorScheme.onPrimary,
      BeenHereLightColors.textPrimary,
    );
    expect(
      BeenHereTheme.lightTheme.colorScheme.primaryContainer,
      const Color(0xFFDDEB9D),
    );
    expect(
      BeenHereTheme.lightTheme.textTheme.bodyMedium?.fontFamily,
      'Poppins',
    );

    // setDark ve setLight doğrulamaları
    controller.setDark();
    expect(controller.isDark, isTrue);
    expect(BeenHereColors.background, BeenHereDarkColors.background);

    controller.setLight();
    expect(controller.isDark, isFalse);
    expect(BeenHereColors.background, BeenHereLightColors.background);
  });

  testWidgets(
    'Topbar: Geofence yanındaki Aydınlık / Karanlık Tema Değiştirme Butonu testi',
    (WidgetTester tester) async {
      await tester.pumpWidget(const BeenHereApp());
      await tester.pump(const Duration(milliseconds: 300));

      final controller = BeenHereThemeController.instance;
      expect(controller.isDark, isTrue);

      // Başlangıçta Koyu Tema aktif: Güneş ikonu ve Aydınlık Temaya Geç tooltip'i
      final lightToggleFinder = find.byTooltip('Aydınlık Temaya Geç');
      expect(lightToggleFinder, findsOneWidget);
      expect(find.byKey(const ValueKey('sun_icon')), findsOneWidget);
      expect(find.text('Geofence / EXIF'), findsNothing);
      expect(find.byTooltip('Geofence / EXIF'), findsOneWidget);
      expect(find.byType(GlowingLiveTrackerButton), findsOneWidget);

      // Her iki üst bar butonunun bordersız (border == null) olduğunu doğrula
      final geofenceContainer = tester.widget<Container>(
        find.descendant(
          of: find.byType(GlowingLiveTrackerButton),
          matching: find.byType(Container),
        ),
      );
      expect((geofenceContainer.decoration as BoxDecoration?)?.border, isNull);

      final themeToggleContainer = tester.widget<AnimatedContainer>(
        find.descendant(
          of: lightToggleFinder,
          matching: find.byType(AnimatedContainer),
        ),
      );
      expect(
        (themeToggleContainer.decoration as BoxDecoration?)?.border,
        isNull,
      );

      // Butona tıkla -> Aydınlık Temaya geçmeli
      await tester.tap(lightToggleFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(controller.isDark, isFalse);
      expect(find.byTooltip('Karanlık Temaya Geç'), findsOneWidget);
      expect(find.byKey(const ValueKey('moon_icon')), findsOneWidget);

      // Tekrar tıkla -> Tekrar Karanlık Temaya dönmeli
      final darkToggleFinder = find.byTooltip('Karanlık Temaya Geç');
      await tester.tap(darkToggleFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(controller.isDark, isTrue);
      expect(find.byTooltip('Aydınlık Temaya Geç'), findsOneWidget);
      expect(find.byKey(const ValueKey('sun_icon')), findsOneWidget);
    },
  );

  testWidgets(
    'Topbar: Rota Oluşturma sekmesinde başlık Mekanlar -> Planlama -> Gereksinimler olarak dinamik güncellenir',
    (WidgetTester tester) async {
      final viewModel = NavigationShellViewModel();
      var notifyCount = 0;
      viewModel.addListener(() => notifyCount += 1);

      expect(viewModel.routeBuilderHeaderTitle, 'Mekanlar');

      // Boş veya aynı değer bildirim tetiklememeli
      viewModel.updateRouteBuilderHeaderTitle('   ');
      viewModel.updateRouteBuilderHeaderTitle('Mekanlar');
      expect(notifyCount, 0);

      viewModel.selectTab(BeenHereNavTab.compassRouteBuilder);

      await tester.pumpWidget(
        MaterialApp(
          theme: BeenHereTheme.lightTheme,
          darkTheme: BeenHereTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: BeenHereShellScaffold(
            viewModel: viewModel,
            tabBodies: const <BeenHereNavTab, Widget>{
              BeenHereNavTab.home: Center(child: Text('Home Body')),
              BeenHereNavTab.compassRouteBuilder: Center(
                child: Text('Builder Body'),
              ),
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      // Varsayılan 1. aşama başlığı: Mekanlar
      expect(find.text('Mekanlar'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('compassRouteBuilder:Mekanlar')),
        findsOneWidget,
      );

      // 2. aşama: Planlama
      viewModel.updateRouteBuilderHeaderTitle('Planlama');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(viewModel.routeBuilderHeaderTitle, 'Planlama');
      expect(find.text('Planlama'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('compassRouteBuilder:Planlama')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('compassRouteBuilder:Mekanlar')),
        findsNothing,
      );

      // 3. aşama: Gereksinimler
      viewModel.updateRouteBuilderHeaderTitle('Gereksinimler');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(viewModel.routeBuilderHeaderTitle, 'Gereksinimler');
      expect(find.text('Gereksinimler'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('compassRouteBuilder:Gereksinimler')),
        findsOneWidget,
      );

      // Başka sekmeye geçip dönüldüğünde dinamik başlık korunmalı
      viewModel.selectTab(BeenHereNavTab.home);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Rotalar'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('home:Rotalar')),
        findsOneWidget,
      );

      viewModel.selectTab(BeenHereNavTab.compassRouteBuilder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Gereksinimler'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('compassRouteBuilder:Gereksinimler')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'BeenHereApp: RouteBuilderViewModel aşama geçişleri AppBar başlığını canlı senkronlar (Mekanlar -> Planlama -> Gereksinimler -> Planlama -> Mekanlar)',
    (WidgetTester tester) async {
      final mockApiClient = BeenHereApiClient(
        baseUrl: 'http://localhost:3000',
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      final mediaApiService = MediaApiService(apiClient: mockApiClient);

      await tester.pumpWidget(
        BeenHereApp(
          mediaApiService: mediaApiService,
          enablePlacesRemoteBackend: false,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // Rota Oluşturma sekmesine geç
      await tester.tap(find.byTooltip('Rota Oluştur'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      final routeBuilderScreen = tester.widget<RouteBuilderScreen>(
        find.byType(RouteBuilderScreen),
      );
      final builderViewModel = routeBuilderScreen.viewModel;

      // 1. Aşama: swipeDeck -> 'Mekanlar'
      expect(builderViewModel.creationStage, RouteCreationStage.swipeDeck);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byKey(
            const ValueKey<String>('compassRouteBuilder:Mekanlar'),
          ),
        ),
        findsOneWidget,
      );

      // 2. Aşama: dayPlanning -> 'Planlama'
      builderViewModel.openDayPlanningStage();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(builderViewModel.creationStage, RouteCreationStage.dayPlanning);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byKey(
            const ValueKey<String>('compassRouteBuilder:Planlama'),
          ),
        ),
        findsOneWidget,
      );

      // 3. Aşama: requirements -> 'Gereksinimler'
      builderViewModel.openRequirementsStage();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(builderViewModel.creationStage, RouteCreationStage.requirements);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byKey(
            const ValueKey<String>('compassRouteBuilder:Gereksinimler'),
          ),
        ),
        findsOneWidget,
      );

      // Geri: dayPlanning -> 'Planlama'
      builderViewModel.returnToDayPlanningFromRequirements();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(builderViewModel.creationStage, RouteCreationStage.dayPlanning);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byKey(
            const ValueKey<String>('compassRouteBuilder:Planlama'),
          ),
        ),
        findsOneWidget,
      );

      // Geri: swipeDeck -> 'Mekanlar'
      builderViewModel.backFromDayPlanningToSwipeDeck();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(builderViewModel.creationStage, RouteCreationStage.swipeDeck);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byKey(
            const ValueKey<String>('compassRouteBuilder:Mekanlar'),
          ),
        ),
        findsOneWidget,
      );

      // Widget ağacı kapanırken dispose listener temizliğini doğrula
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
