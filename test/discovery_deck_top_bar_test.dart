import 'package:been_here_mobile/domain/models/route_builder_deck_models.dart';
import 'package:been_here_mobile/ui/features/route_builder/views/discovery_deck_faces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

SwipeDeckPlaceItem _place(int i) => SwipeDeckPlaceItem(
  id: 'p$i',
  name: 'Mekan $i',
  countryCode: 'TR',
  countryName: 'Türkiye',
  cityName: 'İstanbul',
  photoUrls: const <String>[],
  supportedModes: const {},
);

Future<void> _pump(WidgetTester tester, double width, int count) async {
  tester.view.physicalSize = Size(width, 200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: DiscoveryDeckTopBar(
            selectedPlaces: [for (var i = 0; i < count; i++) _place(i)],
            isBatchOpen: false,
            onToggleBatch: () {},
            onNextStep: () {},
          ),
        ),
      ),
    ),
  );
}

int _thumbCount(WidgetTester tester) => find
    .byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith(
            'swipe-deck-mini-thumb-',
          ),
    )
    .evaluate()
    .length;

void main() {
  testWidgets('mini yığın 3 ile sınırlı değil, sığdığı kadar mekan gösterir', (
    tester,
  ) async {
    await _pump(tester, 375, 20);
    expect(tester.takeException(), isNull);
    expect(_thumbCount(tester), greaterThan(3));
    // En son eklenen mekan en solda.
    expect(
      find.byKey(const ValueKey<String>('swipe-deck-mini-thumb-p19')),
      findsOneWidget,
    );
  });

  testWidgets('az mekan varken hepsi görünür, dar ekranda taşma olmaz', (
    tester,
  ) async {
    await _pump(tester, 375, 5);
    expect(_thumbCount(tester), 5);

    await _pump(tester, 280, 20);
    expect(tester.takeException(), isNull);
    expect(_thumbCount(tester), greaterThanOrEqualTo(1));
  });
}
