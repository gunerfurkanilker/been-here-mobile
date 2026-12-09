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

    // Başlangıç: Karanlık Tema (Özgün Rota koyu paleti)
    controller.setDark();
    expect(controller.isDark, isTrue);
    expect(controller.themeMode, ThemeMode.dark);
    expect(BeenHereColors.background, const Color(0xFF131622));
    expect(BeenHereColors.surface, const Color(0xFF1B1F2E));
    expect(BeenHereColors.surfaceContainer, const Color(0xFF24293D));
    expect(BeenHereColors.surfaceElevated, const Color(0xFF2E344B));
    expect(BeenHereColors.primary, const Color(0xFF90F399));
    expect(BeenHereColors.primaryCompass, const Color(0xFF90F399));
    expect(BeenHereColors.onPrimary, const Color(0xFF003912));
    expect(BeenHereColors.verifiedEmerald, const Color(0xFF74D680));
    expect(BeenHereColors.secondaryAmber, const Color(0xFFA9D1A7));
    expect(BeenHereColors.goldLeague, const Color(0xFFFBBF24));
    expect(BeenHereColors.textPrimary, const Color(0xFFF8FAFC));
    expect(BeenHereColors.textSecondary, const Color(0xFF9CA6BE));
    expect(BeenHereColors.borderSubtle, const Color(0xFF333A52));
    expect(BeenHereColors.error, const Color(0xFFFFB4AB));
    expect(
      BeenHereTheme.darkTheme.colorScheme.onPrimary,
      const Color(0xFF003912),
    );
    expect(
      BeenHereTheme.darkTheme.colorScheme.surfaceContainerHighest,
      const Color(0xFF383F59),
    );
    expect(BeenHereTheme.fontFamily, 'Poppins');
    expect(
      BeenHereTheme.darkTheme.textTheme.bodyMedium?.fontFamily,
      'Poppins',
    );

    // Tema Değişimi: Aydınlık Tema (Özgün Rota aydınlık paleti)
    controller.toggleTheme();
    expect(controller.isDark, isFalse);
    expect(controller.themeMode, ThemeMode.light);
    expect(BeenHereColors.background, const Color(0xFFF6FBF1));
    expect(BeenHereColors.surface, const Color(0xFFF6FBF1));
    expect(BeenHereColors.surfaceElevated, const Color(0xFFE4EAE0));
    expect(BeenHereColors.primaryCompass, const Color(0xFF006E29));
    expect(BeenHereLightColors.softSky, const Color(0xFFC1EABF));
    expect(BeenHereColors.secondaryAmber, const Color(0xFF436745));
    expect(BeenHereColors.verifiedEmerald, const Color(0xFF006E29));
    expect(BeenHereColors.goldLeague, const Color(0xFFFBBF24));
    expect(BeenHereColors.textPrimary, const Color(0xFF171D17));
    expect(BeenHereColors.textSecondary, const Color(0xFF3F4A3E));
    expect(BeenHereColors.borderSubtle, const Color(0xFFBECABA));
    expect(
      BeenHereTheme.lightTheme.colorScheme.onPrimary,
      const Color(0xFFFFFFFF),
    );
    expect(
      BeenHereTheme.lightTheme.colorScheme.primaryContainer,
      const Color(0xFF74D680),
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
