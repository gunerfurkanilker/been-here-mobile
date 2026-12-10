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

double _thumbLeft(WidgetTester tester, String id) => tester
    .getTopLeft(find.byKey(ValueKey<String>('swipe-deck-mini-thumb-$id')))
    .dx;

void main() {
  testWidgets('tüm mekanlar dizilir, en yeni mekan öncekinin solunda', (
    tester,
  ) async {
    await _pump(tester, 375, 20);
    expect(tester.takeException(), isNull);
    expect(_thumbCount(tester), 20);
    expect(_thumbLeft(tester, 'p19'), lessThan(_thumbLeft(tester, 'p18')));
    expect(_thumbLeft(tester, 'p18'), lessThan(_thumbLeft(tester, 'p0')));
  });

  testWidgets('yığın parmakla sola kaydırılınca eski mekanlar görünür', (
    tester,
  ) async {
    await _pump(tester, 375, 20);
    final before = _thumbLeft(tester, 'p0');
    await tester.drag(
      find.byKey(const ValueKey<String>('swipe-deck-mini-deck-scroll')),
      const Offset(-300, 0),
    );
    await tester.pumpAndSettle();
    expect(_thumbLeft(tester, 'p0'), lessThan(before));
    expect(tester.takeException(), isNull);
  });

  testWidgets('dokunma desteyi açar, dar ekranda taşma olmaz', (tester) async {
    var taps = 0;
    tester.view.physicalSize = const Size(280, 200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DiscoveryDeckTopBar(
            selectedPlaces: [for (var i = 0; i < 20; i++) _place(i)],
            isBatchOpen: false,
            onToggleBatch: () => taps++,
            onNextStep: () {},
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.tap(
      find.byKey(const ValueKey<String>('swipe-deck-mini-thumb-p19')),
    );
    expect(taps, 1);
  });
}
