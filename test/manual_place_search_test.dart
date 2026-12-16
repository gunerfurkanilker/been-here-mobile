import 'dart:convert';

import 'package:been_here_mobile/data/services/been_here_api_client.dart';
import 'package:been_here_mobile/data/services/routes_api_service.dart';
import 'package:been_here_mobile/ui/features/route_builder/view_models/route_builder_view_model.dart';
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
  group('Elle Mekan Arama — veritabanı araması', () {
    test('Daha fazla sonuç gör destede olanları hariç tutar, gelenleri desteye ekler', () async {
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

      await vm.searchDeckPlacesRemote('Kule');
      expect(requests.last.queryParameters['sort'], 'HYPE');
      expect(requests.last.queryParameters['limit'], '20');
      expect(requests.last.queryParameters.containsKey('offset'), isFalse);
      expect(vm.searchCatalogPlaces('Kule').map((p) => p.id), ['p-1']);
      // Gelen mekan deste listesine de eklenir.
      expect(vm.remainingDeckPlaces.map((p) => p.id), ['p-1']);
      expect(vm.canLoadMoreManualSearchResults('Kule'), isTrue);

      await vm.searchDeckPlacesRemote('Kule');
      expect(requests.last.queryParameters['exclude_ids'], 'p-1');
      expect(
        vm.searchCatalogPlaces('Kule').map((p) => p.id),
        ['p-1', 'p-2'],
      );
      expect(vm.remainingDeckPlaces.map((p) => p.id), ['p-1', 'p-2']);
      expect(vm.canLoadMoreManualSearchResults('Kule'), isFalse);
      expect(vm.isManualSearchExhausted('Kule'), isTrue);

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
