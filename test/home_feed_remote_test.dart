import 'dart:async';
import 'dart:convert';

import 'package:been_here_mobile/data/services/been_here_api_client.dart';
import 'package:been_here_mobile/data/services/geography_api_service.dart';
import 'package:been_here_mobile/data/services/routes_api_service.dart';
import 'package:been_here_mobile/data/stores/geography_store.dart';
import 'package:been_here_mobile/domain/models/route_feed_models.dart';
import 'package:been_here_mobile/ui/core/theme/been_here_theme.dart';
import 'package:been_here_mobile/ui/features/home/view_models/home_feed_view_model.dart';
import 'package:been_here_mobile/ui/features/home/views/home_feed_screen.dart';
import 'package:been_here_mobile/ui/features/home/views/route_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _jsonResponse(
  Map<String, dynamic> body, {
  int statusCode = 200,
}) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    statusCode,
    headers: const <String, String>{
      'content-type': 'application/json; charset=utf-8',
    },
  );
}

Map<String, dynamic> _buildFeedRouteJson(
  int index, {
  String? id,
  String? title,
  double budgetUsd = 650,
  double budgetLocal = 22425,
  List<Map<String, dynamic>> stops = const <Map<String, dynamic>>[],
}) {
  return <String, dynamic>{
    'id': id ?? 'route-live-$index',
    'title': title ?? 'Canlı Ege Keşfi #$index',
    'description': 'Canlı veritabanından gelen test rotası #$index.',
    'author': <String, dynamic>{
      'username': 'gezgin_$index',
      'display_name': 'Gezgin $index',
      'rank_label': 'Master of Routes',
    },
    'continent': 'EUROPE',
    'countries': <String>['TR'],
    'country_names': <String>['Türkiye'],
    'cities': <String>['İzmir'],
    'featured_media_urls': <String>[],
    'preview_place_names': <String>['Efes', 'Şirince'],
    'date_range_text': '12–16 Mayıs 2026',
    'adults_count': 2,
    'children_count': 0,
    'duration_days': 4,
    'estimated_total_budget_usd': budgetUsd,
    'estimated_total_budget': budgetLocal,
    'currency': 'TRY',
    'local_currency_symbol': '₺',
    'budget_breakdown': <String, dynamic>{'Konaklama': 400, 'Ulaşım': 250},
    'fork_count': 14,
    'is_boosted': false,
    'is_qa_enabled': true,
    'total_stops_count': stops.isEmpty ? 2 : stops.length,
    'stops': stops,
    'stays': const <Map<String, dynamic>>[],
    'questions': const <Map<String, dynamic>>[],
  };
}

void main() {
  setUp(() {
    BeenHereThemeController.instance.setDark();
  });

  group('Home Feed 1.3 - Backend RouteStop & RouteQuestion JSON Eşleme', () {
    test(
      'PublishedRouteFeedItem.fromJson media_urls, selected_vibes, birleşik warnings, nested place ve Türkçe created_at alanlarını doğru parse eder',
      () {
        final now = DateTime(2026, 5, 20, 14, 30, 0);

        final parsed = PublishedRouteFeedItem.fromJson(<String, dynamic>{
          'id': 'route-schema-1',
          'title': 'Şema Test Rotası',
          'description': 'Backend şema eşleme testi',
          'author': <String, dynamic>{
            'username': 'ayse_y',
            'display_name': 'Ayşe Yılmaz',
            'rank_label': 'Elite Traveler',
          },
          'continent': 'EUROPE',
          'countries': <String>['TR'],
          'country_names': <String>['Türkiye'],
          'cities': <String>['Muğla'],
          'stops': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'stop-1',
              'order_index': 0,
              'day_number': 1,
              'media_urls': <String>['https://cdn.beenhere.test/m1.jpg'],
              'photo_urls': <String>['https://cdn.beenhere.test/fallback.jpg'],
              'selected_vibes': <String>['Gün Batımı', 'Sakin'],
              'vibes': <String>['Eski Vibe'],
              'warnings': <String>['Pazartesi Kapalı', 'Sıcak'],
              'selected_warnings': <String>['Sıcak', 'Nakit Geçer'],
              'place': <String, dynamic>{
                'default_name': 'Kayaköy Hayalet Şehir',
                'city': 'Fethiye',
                'ui_category': 'DESTINATION',
              },
              'verification_type': 'GEO_VERIFIED',
              'rating': 5,
              'comment': 'Büyülü atmosfer.',
            },
            <String, dynamic>{
              'id': 'stop-2',
              'order_index': 1,
              'day_number': 2,
              'place_name': 'Saklıkent Kanyonu',
              'city': 'Seydikemer',
              'ui_category': 'EXPERIENCE',
              'media_urls': <String>[],
              'photo_urls': <String>['https://cdn.beenhere.test/p2.jpg'],
              'selected_vibes': <String>[],
              'vibes': <String>['Doğa'],
              'warnings': <String>[],
              'selected_warnings': <String>['Kaygan Zemin'],
            },
          ],
          'questions': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'q-1',
              'asker_display_name': 'Mehmet Demir',
              'question_text': 'Otopark var mı?',
              'created_at': '2026-01-05T10:00:00.000Z',
              'answer_text': 'Evet, girişte ücretsiz otopark mevcut.',
            },
            <String, dynamic>{
              'id': 'q-2',
              'question_text': 'Çocukla gidilir mi?',
              'created_at_label': '2 gün önce',
            },
          ],
        });

        expect(parsed.stops.length, 2);

        // 1. Durak: media_urls > photo_urls, selected_vibes > vibes, tekilleştirilmiş warnings, place fallback
        final s1 = parsed.stops[0];
        expect(s1.placeName, 'Kayaköy Hayalet Şehir');
        expect(s1.city, 'Fethiye');
        expect(s1.uiCategory, 'DESTINATION');
        expect(s1.photoUrls, <String>['https://cdn.beenhere.test/m1.jpg']);
        expect(s1.vibes, <String>['Gün Batımı', 'Sakin']);
        expect(s1.warnings, <String>['Pazartesi Kapalı', 'Sıcak', 'Nakit Geçer']);

        // 2. Durak: boş media_urls/selected_vibes -> photo_urls/vibes fallback
        final s2 = parsed.stops[1];
        expect(s2.placeName, 'Saklıkent Kanyonu');
        expect(s2.city, 'Seydikemer');
        expect(s2.uiCategory, 'EXPERIENCE');
        expect(s2.photoUrls, <String>['https://cdn.beenhere.test/p2.jpg']);
        expect(s2.vibes, <String>['Doğa']);
        expect(s2.warnings, <String>['Kaygan Zemin']);

        // Sorular: asker_username -> asker_display_name -> 'gezgin'
        expect(parsed.questions.length, 2);
        expect(parsed.questions[0].askerUsername, 'Mehmet Demir');
        expect(parsed.questions[0].createdAtLabel, '05.01.2026');
        expect(
          parsed.questions[0].answerText,
          'Evet, girişte ücretsiz otopark mevcut.',
        );
        expect(parsed.questions[1].askerUsername, 'gezgin');
        expect(parsed.questions[1].createdAtLabel, '2 gün önce');

        // Göreli Türkçe zaman biçimlendirme birim kontrolü
        expect(
          RouteQuestionItem.formatCreatedAtLabelTr(
            now.subtract(const Duration(seconds: 25)).toIso8601String(),
            now: now,
          ),
          'Az önce',
        );
        expect(
          RouteQuestionItem.formatCreatedAtLabelTr(
            now.subtract(const Duration(minutes: 12)).toIso8601String(),
            now: now,
          ),
          '12 dk önce',
        );
        expect(
          RouteQuestionItem.formatCreatedAtLabelTr(
            now.subtract(const Duration(hours: 4)).toIso8601String(),
            now: now,
          ),
          '4 sa önce',
        );
        expect(
          RouteQuestionItem.formatCreatedAtLabelTr(
            now.subtract(const Duration(days: 3)).toIso8601String(),
            now: now,
          ),
          '3 gün önce',
        );
        expect(
          RouteQuestionItem.formatCreatedAtLabelTr(
            DateTime(2026, 2, 9, 8, 15).toIso8601String(),
            now: now,
          ),
          '09.02.2026',
        );
      },
    );
  });

  group('Home Feed 1.1, 1.2 & 1.4 - Canlı Sayfalama, Lazy Detail & USD Bütçe', () {
    testWidgets(
      '1.1: Açılışta offset=0&limit=10 çeker, alta kaydırınca offset=10&limit=10 yükler, has_more=false olunca durur ve eski knob yoktur',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final requestedUris = <Uri>[];
        bool failFirstCall = true;

        final mockClient = MockClient((request) async {
          requestedUris.add(request.url);
          if (request.method == 'GET' &&
              request.url.path == '/routes/discovery-deck') {
            if (failFirstCall) {
              failFirstCall = false;
              return _jsonResponse(
                <String, dynamic>{
                  'success': false,
                  'statusCode': 503,
                  'message': 'Rota akışı geçici olarak yanıt vermiyor.',
                },
                statusCode: 503,
              );
            }

            final offset =
                int.tryParse(request.url.queryParameters['offset'] ?? '0') ?? 0;
            final limit =
                int.tryParse(request.url.queryParameters['limit'] ?? '10') ??
                10;

            if (offset == 0) {
              return _jsonResponse(<String, dynamic>{
                'success': true,
                'data': <String, dynamic>{
                  'mode': 'ROUTES',
                  'items': List<Map<String, dynamic>>.generate(
                    10,
                    (i) => _buildFeedRouteJson(i + 1),
                  ),
                  'count': 10,
                  'total_count': 13,
                  'offset': 0,
                  'limit': limit,
                  'has_more': true,
                  'next_offset': 10,
                },
              });
            }

            if (offset == 10) {
              return _jsonResponse(<String, dynamic>{
                'success': true,
                'data': <String, dynamic>{
                  'mode': 'ROUTES',
                  'items': <Map<String, dynamic>>[
                    // Mükerrer ID koruması testi (10 tekrar gelse de eklenmemeli)
                    _buildFeedRouteJson(10),
                    _buildFeedRouteJson(11),
                    _buildFeedRouteJson(12),
                    _buildFeedRouteJson(13),
                  ],
                  'count': 4,
                  'total_count': 13,
                  'offset': 10,
                  'limit': limit,
                  'has_more': false,
                  'next_offset': null,
                },
              });
            }
          }
          return http.Response('Not found', 404);
        });

        final apiClient = BeenHereApiClient(
          baseUrl: 'https://api.beenhere.test',
          client: mockClient,
        );
        final vm = HomeFeedViewModel(
          routesApiService: RoutesApiService(apiClient: apiClient),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: Scaffold(body: HomeFeedScreen(viewModel: vm)),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // İlk çağrı 503 döndü -> Kural 3: statik mock rotalara düşmez, Tekrar Dene çıkar
        expect(vm.feedRoutes, isEmpty);
        expect(
          find.byKey(const ValueKey<String>('home-feed-retry-button')),
          findsOneWidget,
        );

        // Tekrar Dene -> offset=0&limit=10
        await tester.tap(
          find.byKey(const ValueKey<String>('home-feed-retry-button')),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(vm.feedRoutes.length, 10);
        expect(vm.geographyFilteredRoutesCount, 13);
        expect(vm.hasMoreFeedRoutes, isTrue);

        final firstPageUri = requestedUris.last;
        expect(firstPageUri.queryParameters['mode'], 'ROUTES');
        expect(firstPageUri.queryParameters['offset'], '0');
        expect(firstPageUri.queryParameters['limit'], '10');

        // Eski knob / büyüteçli pull-up göstergesi tamamen kaldırılmış olmalı
        expect(find.byIcon(Icons.search_rounded), findsNothing);

        // Listenin en altına kaydır -> otomatik offset=10&limit=10 tetiklenir
        final listView = tester.widget<ListView>(find.byType(ListView));
        final controller = listView.controller!;
        controller.jumpTo(controller.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(vm.feedRoutes.length, 13);
        expect(vm.hasMoreFeedRoutes, isFalse);

        final secondPageUri = requestedUris.last;
        expect(secondPageUri.queryParameters['offset'], '10');
        expect(secondPageUri.queryParameters['limit'], '10');

        // has_more == false iken tekrar en alta inilse bile yeni HTTP isteği atılmaz
        final countBeforeExtraScroll = requestedUris.length;
        controller.jumpTo(controller.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(requestedUris.length, countBeforeExtraScroll);

        vm.dispose();
        apiClient.close();
      },
    );

    testWidgets(
      '1.2: stops: [] özet kartına tıklanınca RouteDetailScreen GET /routes/:id lazy-load yapar, durak/konaklama/soru gösterir ve yeni soru gönderir',
      (tester) async {
        tester.view.physicalSize = const Size(375, 667);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final detailCompleter = Completer<http.Response>();
        int detailCallCount = 0;
        String? postedQuestionText;

        final mockClient = MockClient((request) async {
          if (request.method == 'GET' &&
              request.url.path == '/routes/discovery-deck') {
            return _jsonResponse(<String, dynamic>{
              'success': true,
              'data': <String, dynamic>{
                'mode': 'ROUTES',
                'items': <Map<String, dynamic>>[
                  _buildFeedRouteJson(
                    1,
                    id: 'route-lazy-42',
                    title: 'Kapadokya Balon Rotası',
                    stops: const <Map<String, dynamic>>[],
                  ),
                ],
                'count': 1,
                'total_count': 1,
                'offset': 0,
                'limit': 10,
                'has_more': false,
                'next_offset': null,
              },
            });
          }

          if (request.method == 'GET' &&
              request.url.path == '/routes/route-lazy-42') {
            detailCallCount++;
            return detailCompleter.future;
          }

          if (request.method == 'POST' &&
              request.url.path == '/routes/route-lazy-42/questions') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            postedQuestionText = body['question_text'] as String?;
            return _jsonResponse(
              <String, dynamic>{
                'success': true,
                'data': <String, dynamic>{
                  'id': 'q-new-99',
                  'asker_username': 'ilker_f',
                  'question_text': postedQuestionText,
                  'created_at': DateTime.now().toIso8601String(),
                },
              },
              statusCode: 201,
            );
          }

          return http.Response('Not found', 404);
        });

        final apiClient = BeenHereApiClient(
          baseUrl: 'https://api.beenhere.test',
          client: mockClient,
        );
        final vm = HomeFeedViewModel(
          routesApiService: RoutesApiService(apiClient: apiClient),
        );

        await vm.loadInitialFeed();
        expect(vm.feedRoutes.length, 1);
        expect(vm.feedRoutes.first.stops, isEmpty);

        await tester.pumpWidget(
          MaterialApp(
            theme: BeenHereTheme.darkTheme,
            home: RouteDetailScreen(
              route: vm.feedRoutes.first,
              viewModel: vm,
            ),
          ),
        );
        // Post-frame callback -> ensureRouteDetailLoaded başlar
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(detailCallCount, 1);

        // Lazy-load sürerken loading göstergesi görünmeli
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -350));
        await tester.pump();
        expect(
          find.byKey(const ValueKey<String>('route-detail-loading-indicator')),
          findsOneWidget,
        );

        // GET /routes/route-lazy-42 tamamlanır
        detailCompleter.complete(
          _jsonResponse(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              ..._buildFeedRouteJson(
                1,
                id: 'route-lazy-42',
                title: 'Kapadokya Balon Rotası',
              ),
              'stops': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 'stop-kap-1',
                  'order_index': 0,
                  'day_number': 1,
                  'media_urls': <String>[],
                  'selected_vibes': <String>['Gün Doğumu'],
                  'warnings': <String>['Erken Kalk'],
                  'selected_warnings': <String>['Rüzgarlı'],
                  'place': <String, dynamic>{
                    'default_name': 'Göreme Açık Hava Müzesi',
                    'city': 'Nevşehir',
                    'ui_category': 'DESTINATION',
                  },
                  'verification_type': 'GEO_VERIFIED',
                  'rating': 5,
                  'comment': 'Sabah 05:30 harika.',
                },
                <String, dynamic>{
                  'id': 'stop-kap-2',
                  'order_index': 1,
                  'day_number': 2,
                  'place_name': 'Uçhisar Kalesi',
                  'city': 'Nevşehir',
                  'ui_category': 'DESTINATION',
                  'media_urls': <String>[],
                  'selected_vibes': <String>['Panoramik'],
                  'warnings': <String>[],
                  'rating': 5,
                  'comment': 'En iyi gün batımı.',
                },
              ],
              'stays': <Map<String, dynamic>>[
                <String, dynamic>{
                  'stay_type_label': 'Mağara Otel',
                  'region_or_hotel_name': 'Göreme Merkez',
                  'nights_count': 2,
                },
              ],
              'questions': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 'q-existing-1',
                  'asker_username': 'melis_k',
                  'question_text': 'Balon turu önceden rezerve edilmeli mi?',
                  'created_at': '2026-03-14T09:00:00.000Z',
                },
              ],
            },
          }),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Yüklenen duraklar, konaklama ve soru ekranda görünür
        expect(find.text('1 / 2 Durak'), findsOneWidget);
        expect(find.text('Göreme Açık Hava Müzesi'), findsWidgets);
        expect(find.text('#Gün Doğumu'), findsOneWidget);

        // Aşağı kaydır -> konaklama ve Q&A bölümü
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -650));
        await tester.pumpAndSettle();
        expect(find.text('Mağara Otel • Göreme Merkez'), findsOneWidget);

        await tester.drag(find.byType(CustomScrollView), const Offset(0, -650));
        await tester.pumpAndSettle();
        expect(find.text('@melis_k'), findsOneWidget);
        expect(find.text('14.03.2026'), findsOneWidget);

        // Yeni soru sor -> POST /routes/route-lazy-42/questions
        await tester.enterText(
          find.byType(TextField),
          'Kasım ayında hava çok soğuk olur mu?',
        );
        await tester.tap(find.text('Sor'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(postedQuestionText, 'Kasım ayında hava çok soğuk olur mu?');
        expect(find.text('@ilker_f'), findsOneWidget);

        vm.dispose();
        apiClient.close();
      },
    );

    testWidgets(
      '1.4: Canlı GeographyStore TRY/USD kuruyla min_budget_usd & max_budget_usd gönderir, boş DB statik verilere düşmez ve 375x667 Dark/Light sıfır overflow verir',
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

          final capturedUris = <Uri>[];

          final mockClient = MockClient((request) async {
            capturedUris.add(request.url);

            if (request.url.path == '/geography/tree') {
              return _jsonResponse(<String, dynamic>{
                'success': true,
                'data': <String, dynamic>{
                  'lang': 'tr',
                  'continents': <Map<String, dynamic>>[],
                  'exchange_rates': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'code': 'USD',
                      'symbol': '\$',
                      'name_tr': 'ABD Doları',
                      'rate_per_usd': 1.0,
                    },
                    <String, dynamic>{
                      'code': 'TRY',
                      'symbol': '₺',
                      'name_tr': 'Türk Lirası',
                      'rate_per_usd': 40.0,
                    },
                  ],
                },
              });
            }

            if (request.url.path == '/routes/discovery-deck') {
              // Bilerek boş liste dön -> Kural 3: statik 5 sahte rotaya ASLA düşmemeli!
              return _jsonResponse(<String, dynamic>{
                'success': true,
                'data': <String, dynamic>{
                  'mode': 'ROUTES',
                  'items': <Map<String, dynamic>>[],
                  'count': 0,
                  'total_count': 0,
                  'offset': 0,
                  'limit': 10,
                  'has_more': false,
                  'next_offset': null,
                },
              });
            }

            return http.Response('Not found', 404);
          });

          final apiClient = BeenHereApiClient(
            baseUrl: 'https://api.beenhere.test',
            client: mockClient,
          );
          final geoStore = GeographyStore(
            apiService: GeographyApiService(apiClient: apiClient),
          );
          await geoStore.ensureLoaded(lang: 'tr');

          final vm = HomeFeedViewModel(
            geographyStore: geoStore,
            routesApiService: RoutesApiService(apiClient: apiClient),
          );

          expect(vm.tryPerUsdRate, 40.0);
          expect(vm.selectedMinBudgetUsd, isNull);
          expect(vm.selectedMaxBudgetUsd, isNull);

          await tester.pumpWidget(
            MaterialApp(
              theme: isDark
                  ? BeenHereTheme.darkTheme
                  : BeenHereTheme.lightTheme,
              home: Scaffold(body: HomeFeedScreen(viewModel: vm)),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // DB boş dönünce statik mock verilere düşmez, boş durum mesajı görünür
          expect(vm.feedRoutes, isEmpty);
          expect(vm.geographyFilteredRoutesCount, 0);
          expect(
            find.text(
              'Seçilen bölge/şehir filtresinde henüz yayınlanmış rota bulunmuyor.',
            ),
            findsOneWidget,
          );

          // Bütçe filtresi güncelle (20.000 TL – 60.000 TL @ 40 TRY/USD => $500 – $1500)
          vm.updateBudgetRange(20000, 60000);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          expect(vm.selectedMinBudgetUsd, 500.0);
          expect(vm.selectedMaxBudgetUsd, 1500.0);

          final lastDeckUri = capturedUris.lastWhere(
            (u) => u.path == '/routes/discovery-deck',
          );
          expect(lastDeckUri.queryParameters['mode'], 'ROUTES');
          expect(lastDeckUri.queryParameters['min_budget_usd'], '500.0');
          expect(lastDeckUri.queryParameters['max_budget_usd'], '1500.0');

          vm.dispose();
          geoStore.dispose();
          apiClient.close();
        }
      },
    );
  });
}
