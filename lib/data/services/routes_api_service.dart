import '../../domain/models/json_parsing_utils.dart';
import '../../domain/models/route_builder_deck_models.dart';
import '../../domain/models/route_feed_models.dart';
import 'been_here_api_client.dart';

/// Backend `RoutesController` (`/routes/*`) ile iletişim kuran HTTP servis katmanı.
///
/// Swipe & Pick Mekan Destesi (`GET /routes/discovery-deck?mode=PLACES`) ve
/// Gezgin Filtresi (`GET /routes/deck-travelers`) uç noktalarını yönetir.
class RoutesApiService {
  const RoutesApiService({required this.apiClient});

  final BeenHereApiClient apiClient;

  /// `GET /routes/discovery-deck?mode=PLACES&sort=RANDOM`
  ///
  /// Rota planlama Swipe & Pick ekranı ve Elle Mekan Arama çekmecesi için
  /// canlı veritabanından mekan destesi çeker.
  Future<List<SwipeDeckPlaceItem>> fetchSwipeDeckPlaces({
    Iterable<String>? countries,
    Iterable<String>? cities,
    Iterable<RouteDeckSourceMode>? sourceModes,
    Iterable<String>? travelerIds,
    String? query,
    String? uiCategory,
    Iterable<String>? deckCategories,
    String sort = 'RANDOM',
    String lang = 'tr',
    int limit = 40,
  }) async {
    final page = await fetchSwipeDeckPlacesPage(
      countries: countries,
      cities: cities,
      sourceModes: sourceModes,
      travelerIds: travelerIds,
      query: query,
      uiCategory: uiCategory,
      deckCategories: deckCategories,
      sort: sort,
      lang: lang,
      limit: limit,
    );
    return page.places;
  }

  /// [fetchSwipeDeckPlaces]'in sayfalı hâli: `sort=HYPE` iken [offset] ile
  /// sonraki sayfa istenir; [excludeIds] (ör. destede zaten olan mekanlar)
  /// sonuçlardan çıkarılır. Yanıt `has_more` / `next_offset` taşır (Elle Mekan
  /// Arama "Daha fazla sonuç gör").
  Future<DeckPlacesPage> fetchSwipeDeckPlacesPage({
    Iterable<String>? countries,
    Iterable<String>? cities,
    Iterable<RouteDeckSourceMode>? sourceModes,
    Iterable<String>? travelerIds,
    String? query,
    String? uiCategory,
    Iterable<String>? deckCategories,
    String sort = 'RANDOM',
    String lang = 'tr',
    int limit = 40,
    int offset = 0,
    Iterable<String>? excludeIds,
  }) async {
    final cleanedExcludeIds = (excludeIds ?? const <String>[])
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final cleanedCountries = (countries ?? const <String>[])
        .map((c) => c.trim().toUpperCase())
        .where((c) => c.isNotEmpty)
        .toList(growable: false);
    final cleanedCities = (cities ?? const <String>[])
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toList(growable: false);
    final cleanedModes = (sourceModes ?? const <RouteDeckSourceMode>[])
        .map((m) => m.apiValue)
        .toList(growable: false);
    final cleanedTravelers = (travelerIds ?? const <String>[])
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList(growable: false);
    final cleanedDeckCategories = (deckCategories ?? const <String>[])
        .map((c) => c.trim().toUpperCase())
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final trimmedQuery = query?.trim() ?? '';
    final normalizedSort =
        sort.trim().toUpperCase() == 'HYPE' ? 'HYPE' : 'RANDOM';
    final trimmedLang = lang.trim().isNotEmpty ? lang.trim() : 'tr';

    final queryParameters = <String, dynamic>{
      'mode': 'PLACES',
      'sort': normalizedSort,
      'lang': trimmedLang,
      if (cleanedCountries.isNotEmpty) 'countries': cleanedCountries.join(','),
      if (cleanedCities.isNotEmpty) 'cities': cleanedCities.join(','),
      if (cleanedModes.isNotEmpty) 'source_modes': cleanedModes.join(','),
      if (cleanedTravelers.isNotEmpty)
        'traveler_ids': cleanedTravelers.join(','),
      if (trimmedQuery.isNotEmpty) 'q': trimmedQuery,
      if (uiCategory != null && uiCategory.trim().isNotEmpty)
        'ui_category': uiCategory.trim().toUpperCase(),
      if (cleanedDeckCategories.isNotEmpty)
        'deck_categories': cleanedDeckCategories.join(','),
      'limit': limit.clamp(1, 50),
      if (normalizedSort == 'HYPE' && offset > 0) 'offset': offset,
      if (cleanedExcludeIds.isNotEmpty)
        'exclude_ids': cleanedExcludeIds.join(','),
    };

    final payload = await apiClient.get(
      '/routes/discovery-deck',
      queryParameters: queryParameters,
    );

    final List<dynamic> rawItems;
    bool? hasMore;
    int? nextOffset;
    if (payload is List) {
      rawItems = payload;
    } else {
      final map = _requireMap(payload, '/routes/discovery-deck');
      final items = map['items'];
      rawItems = items is List ? items : const <dynamic>[];
      final rawHasMore = map['has_more'];
      if (rawHasMore is bool) hasMore = rawHasMore;
      final rawNext = map['next_offset'];
      if (rawNext is num) nextOffset = rawNext.toInt();
    }

    final places = rawItems
        .whereType<Map>()
        .map(
          (item) => SwipeDeckPlaceItem.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .where((place) => place.id.isNotEmpty)
        .toList(growable: false);
    // Eski backend `has_more` döndürmezse dolu sayfa "devamı olabilir" sayılır.
    final resolvedHasMore = normalizedSort == 'HYPE' &&
        (hasMore ?? rawItems.length >= limit.clamp(1, 50));
    return DeckPlacesPage(
      places: places,
      hasMore: resolvedHasMore,
      nextOffset: resolvedHasMore
          ? (nextOffset ?? offset + rawItems.length)
          : null,
    );
  }

  /// `GET /routes/discovery-deck/flagged`
  ///
  /// Keşif Destesi "Keşif Listelerin" görünümü: kullanıcının kişisel
  /// listelerine eklediği mekanlar (destede seçili ülkelerle sınırlı) ve
  /// kullanıcının tüm listeleri.
  Future<DeckFlaggedPlacesResult> fetchFlaggedDeckPlaces({
    Iterable<String>? countries,
    String lang = 'tr',
  }) async {
    final cleanedCountries = (countries ?? const <String>[])
        .map((c) => c.trim().toUpperCase())
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final payload = await apiClient.get(
      '/routes/discovery-deck/flagged',
      queryParameters: <String, dynamic>{
        'lang': lang.trim().isNotEmpty ? lang.trim() : 'tr',
        if (cleanedCountries.isNotEmpty) 'countries': cleanedCountries.join(','),
      },
    );
    final map = _requireMap(payload, '/routes/discovery-deck/flagged');
    final rawItems = map['items'] is List ? map['items'] as List : const [];
    final rawLists = map['lists'] is List ? map['lists'] as List : const [];
    return DeckFlaggedPlacesResult(
      places: rawItems
          .whereType<Map>()
          .map(
            (item) => DeckFlaggedPlace.fromJson(Map<String, dynamic>.from(item)),
          )
          .where((flagged) => flagged.place.id.isNotEmpty)
          .toList(growable: false),
      lists: rawLists
          .whereType<Map>()
          .map((l) => DeckSavedList.fromJson(Map<String, dynamic>.from(l)))
          .where((l) => l.id.isNotEmpty)
          .toList(growable: false),
    );
  }

  /// `POST /routes/discovery-deck/google-search`
  ///
  /// Elle Mekan Arama'da DB'de bulunamayan mekanı, kullanıcı "Ara" butonuna
  /// bastığında destede seçili konumlarda Google Places'ta arar. [cities]
  /// verilirse arama yalnızca o şehirlerde yapılır. Bulunan mekanlar
  /// backend'de DB'ye kaydedilir ve deste kart formatında döner.
  Future<DeckGoogleSearchResult> searchDeckPlacesOnGoogle({
    required String query,
    required Iterable<String> countryCodes,
    Iterable<DeckSearchCity> cities = const <DeckSearchCity>[],
    String lang = 'tr',
  }) async {
    final cleanedCities = cities
        .where((c) => c.countryCode.trim().isNotEmpty && c.name.trim().isNotEmpty)
        .map(
          (c) => <String, String>{
            'country_code': c.countryCode.trim().toUpperCase(),
            'name': c.name.trim(),
          },
        )
        .toList(growable: false);
    final trimmedLang = lang.trim().isNotEmpty ? lang.trim() : 'tr';
    final payload = await apiClient.post(
      '/routes/discovery-deck/google-search',
      body: <String, dynamic>{
        'q': query.trim(),
        'lang': trimmedLang,
        'country_codes': countryCodes
            .map((c) => c.trim().toUpperCase())
            .where((c) => c.isNotEmpty)
            .toSet()
            .toList(growable: false),
        if (cleanedCities.isNotEmpty) 'cities': cleanedCities,
      },
    );

    final map = _requireMap(payload, '/routes/discovery-deck/google-search');
    final rawItems = map['items'] is List ? map['items'] as List : const [];
    final places = rawItems
        .whereType<Map>()
        .map(
          (item) => SwipeDeckPlaceItem.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .where((place) => place.id.isNotEmpty)
        .toList(growable: false);
    final rawCountries =
        map['searched_countries'] is List ? map['searched_countries'] as List : const [];
    final labels = rawCountries
        .whereType<Map>()
        .map((l) => (l['label'] ?? '').toString().trim())
        .where((l) => l.isNotEmpty)
        .toList(growable: false);

    return DeckGoogleSearchResult(
      places: places,
      searchedCountryLabels: labels,
    );
  }

  /// `GET /routes/deck-travelers`
  ///
  /// Swipe & Pick Gezgin Filtresi çekmecesi için güvenilir yerel (`LOCAL`) veya
  /// global (`GLOBAL`) gezginleri canlı veritabanından listeler.
  Future<List<DeckTravelerItem>> fetchDeckTravelers({
    DeckTravelerScope scope = DeckTravelerScope.local,
    Iterable<String>? countries,
    int limit = 50,
  }) async {
    final cleanedCountries = scope == DeckTravelerScope.local
        ? (countries ?? const <String>[])
            .map((c) => c.trim().toUpperCase())
            .where((c) => c.isNotEmpty)
            .toList(growable: false)
        : const <String>[];

    final queryParameters = <String, dynamic>{
      'scope': scope.apiValue,
      if (cleanedCountries.isNotEmpty) 'countries': cleanedCountries.join(','),
      'limit': limit.clamp(1, 100),
    };

    final payload = await apiClient.get(
      '/routes/deck-travelers',
      queryParameters: queryParameters,
    );

    final List<dynamic> rawItems;
    if (payload is List) {
      rawItems = payload;
    } else {
      final map = _requireMap(payload, '/routes/deck-travelers');
      final items = map['items'];
      rawItems = items is List ? items : const <dynamic>[];
    }

    return rawItems
        .whereType<Map>()
        .map(
          (item) => DeckTravelerItem.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .where((traveler) => traveler.id.isNotEmpty)
        .toList(growable: false);
  }

  /// `POST /routes` — Yeni taslak rota oluşturur (duraklar & sihirbaz parametreleriyle).
  Future<Map<String, dynamic>> createDraftRoute(
    Map<String, dynamic> payload,
  ) async {
    final response = await apiClient.post('/routes', body: payload);
    return _requireMap(response, '/routes');
  }

  /// `PATCH /routes/:id` — Mevcut taslak rotanın meta verilerini ve parametrelerini günceller.
  Future<Map<String, dynamic>> updateRoute(
    String routeId,
    Map<String, dynamic> payload,
  ) async {
    final encodedId = Uri.encodeComponent(routeId.trim());
    final path = '/routes/$encodedId';
    final response = await apiClient.patch(path, body: payload);
    return _requireMap(response, path);
  }

  /// `PUT /routes/:id/day-plan` — Günlük/Esnek planlamadaki tüm gün & havuz duraklarını
  /// tek seferde atomik olarak veritabanıyla senkronize eder.
  Future<Map<String, dynamic>> syncRouteDayPlan(
    String routeId,
    Map<String, dynamic> payload,
  ) async {
    final encodedId = Uri.encodeComponent(routeId.trim());
    final path = '/routes/$encodedId/day-plan';
    final response = await apiClient.put(path, body: payload);
    return _requireMap(response, path);
  }

  /// `DELETE /routes/:id/stops/:stopId` — Rotadan tekil bir durağı siler.
  Future<Map<String, dynamic>> removeRouteStop(
    String routeId,
    String stopId,
  ) async {
    final encodedRouteId = Uri.encodeComponent(routeId.trim());
    final encodedStopId = Uri.encodeComponent(stopId.trim());
    final path = '/routes/$encodedRouteId/stops/$encodedStopId';
    final response = await apiClient.delete(path);
    if (response == null) return const <String, dynamic>{'deleted': true};
    return _requireMap(response, path);
  }

  /// `DELETE /routes/:id` — Taslak veya kullanıcıya ait rotayı siler.
  Future<Map<String, dynamic>> deleteRoute(String routeId) async {
    final encodedId = Uri.encodeComponent(routeId.trim());
    final path = '/routes/$encodedId';
    final response = await apiClient.delete(path);
    if (response == null) return const <String, dynamic>{'deleted': true};
    return _requireMap(response, path);
  }

  /// `GET /routes/:id` — Rota detaylarını (duraklar, konaklamalar, meta veriler) çeker.
  Future<Map<String, dynamic>> fetchRouteDetails(String routeId) async {
    final encodedId = Uri.encodeComponent(routeId.trim());
    final path = '/routes/$encodedId';
    final response = await apiClient.get(path);
    return _requireMap(response, path);
  }

  /// `GET /routes/discovery-deck?mode=ROUTES`
  ///
  /// Anasayfa Rota Akışı için 10'lu `offset`/`limit` sayfalamalı, coğrafya ve
  /// USD bazlı bütçe filtreli yayınlanmış rotaları canlı veritabanından çeker.
  Future<HomeRoutesFeedPage> fetchHomeRoutesFeed({
    int offset = 0,
    int limit = 10,
    Iterable<String>? continents,
    Iterable<String>? regions,
    Iterable<String>? countries,
    Iterable<String>? cities,
    String? query,
    double? minBudgetUsd,
    double? maxBudgetUsd,
  }) async {
    final safeOffset = offset < 0 ? 0 : offset;
    final safeLimit = limit.clamp(1, 50);

    final cleanedContinents = (continents ?? const <String>[])
        .map((c) => c.trim().toUpperCase())
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final cleanedRegions = (regions ?? const <String>[])
        .map((r) => r.trim())
        .where((r) => r.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final cleanedCountries = (countries ?? const <String>[])
        .map((c) => c.trim().toUpperCase())
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final cleanedCities = (cities ?? const <String>[])
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final trimmedQuery = query?.trim() ?? '';

    final queryParameters = <String, dynamic>{
      'mode': 'ROUTES',
      'offset': safeOffset,
      'limit': safeLimit,
      if (cleanedContinents.isNotEmpty)
        'continents': cleanedContinents.join(','),
      if (cleanedRegions.isNotEmpty) 'regions': cleanedRegions.join(','),
      if (cleanedCountries.isNotEmpty) 'countries': cleanedCountries.join(','),
      if (cleanedCities.isNotEmpty) 'cities': cleanedCities.join(','),
      if (trimmedQuery.isNotEmpty) 'q': trimmedQuery,
      if (minBudgetUsd != null && minBudgetUsd.isFinite && minBudgetUsd >= 0)
        'min_budget_usd': double.parse(minBudgetUsd.toStringAsFixed(2)),
      if (maxBudgetUsd != null && maxBudgetUsd.isFinite && maxBudgetUsd >= 0)
        'max_budget_usd': double.parse(maxBudgetUsd.toStringAsFixed(2)),
    };

    final payload = await apiClient.get(
      '/routes/discovery-deck',
      queryParameters: queryParameters,
    );

    final map = _requireMap(payload, '/routes/discovery-deck');
    final rawItems = map['items'] is List ? map['items'] as List : const [];
    final items = rawItems
        .whereType<Map>()
        .map(
          (item) => PublishedRouteFeedItem.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .where((route) => route.id.isNotEmpty)
        .toList(growable: false);

    final resolvedOffset = parseJsonInt(map['offset'], fallback: safeOffset);
    final resolvedLimit = parseJsonInt(map['limit'], fallback: safeLimit);
    final resolvedTotalCount = parseJsonInt(
      map['total_count'],
      fallback: resolvedOffset + items.length,
    );
    final resolvedHasMore = map.containsKey('has_more')
        ? parseJsonBool(map['has_more'])
        : (resolvedOffset + items.length) < resolvedTotalCount;
    final int? resolvedNextOffset = map['next_offset'] != null
        ? parseJsonInt(map['next_offset'])
        : (resolvedHasMore ? resolvedOffset + items.length : null);

    return HomeRoutesFeedPage(
      items: items,
      totalCount: resolvedTotalCount,
      offset: resolvedOffset,
      limit: resolvedLimit,
      hasMore: resolvedHasMore,
      nextOffset: resolvedNextOffset,
    );
  }

  /// `GET /routes/:id` — Rota detaylarını duraklar, konaklamalar ve Q&A ile
  /// `PublishedRouteFeedItem` olarak döndürür.
  Future<PublishedRouteFeedItem> fetchRouteDetailModel(String routeId) async {
    final map = await fetchRouteDetails(routeId);
    return PublishedRouteFeedItem.fromJson(map);
  }

  /// `POST /routes/:id/questions` — Yayındaki bir rotaya yeni soru gönderir.
  Future<RouteQuestionItem?> askRouteQuestion(
    String routeId,
    String questionText,
  ) async {
    final trimmed = questionText.trim();
    if (trimmed.isEmpty) return null;

    final encodedId = Uri.encodeComponent(routeId.trim());
    final path = '/routes/$encodedId/questions';
    final response = await apiClient.post(
      path,
      body: <String, dynamic>{'question_text': trimmed},
    );
    if (response == null) return null;
    final map = _requireMap(response, path);
    return RouteQuestionItem.fromJson(map);
  }

  /// `POST /routes/match-exif` — Cihaz içi EXIF koordinatlarını PostGIS mekanlarıyla eşleştirir.
  Future<Map<String, dynamic>> matchExifCoordinates(
    Map<String, dynamic> payload,
  ) async {
    final response = await apiClient.post('/routes/match-exif', body: payload);
    return _requireMap(response, '/routes/match-exif');
  }

  /// `GET /routes/:id/documents` — Rotaya bağlı kişiye özel seyahat evraklarını
  /// (yalnızca rota sahibine) kısa ömürlü imzalı indirme URL'leriyle listeler.
  Future<List<RoutePrivateDocumentItem>> fetchRouteDocuments(
    String routeId,
  ) async {
    final encodedId = Uri.encodeComponent(routeId.trim());
    final path = '/routes/$encodedId/documents';
    final payload = await apiClient.get(path);

    final List<dynamic> rawDocs;
    if (payload is List) {
      rawDocs = payload;
    } else {
      final map = _requireMap(payload, path);
      final docs = map['documents'] ?? map['items'];
      rawDocs = docs is List ? docs : const <dynamic>[];
    }

    return List<RoutePrivateDocumentItem>.unmodifiable(
      rawDocs
          .whereType<Map>()
          .map(
            (item) => RoutePrivateDocumentItem.fromJson(
              Map<String, dynamic>.from(item),
            ),
          ),
    );
  }

  /// `POST /routes/:id/documents` — Presigned URL ile özel R2 alanına yüklenen
  /// kişiye özel seyahat evrakının metadata kaydını oluşturur.
  Future<RoutePrivateDocumentItem> createRouteDocument(
    String routeId, {
    required String title,
    required String fileName,
    required String mimeType,
    required String storageKey,
    int? fileSizeBytes,
  }) async {
    final encodedId = Uri.encodeComponent(routeId.trim());
    final path = '/routes/$encodedId/documents';
    final body = <String, dynamic>{
      'title': title.trim(),
      'file_name': fileName.trim(),
      'mime_type': mimeType.trim().toLowerCase(),
      'storage_key': storageKey.trim(),
      if (fileSizeBytes != null && fileSizeBytes > 0)
        'file_size_bytes': fileSizeBytes,
    };

    final response = await apiClient.post(path, body: body);
    return RoutePrivateDocumentItem.fromJson(_requireMap(response, path));
  }

  /// `DELETE /routes/:id/documents/:documentId` — Rotaya bağlı kişiye özel
  /// bir seyahat evrakını kalıcı olarak siler.
  Future<void> deleteRouteDocument(String routeId, String documentId) async {
    final encodedId = Uri.encodeComponent(routeId.trim());
    final encodedDocId = Uri.encodeComponent(documentId.trim());
    final path = '/routes/$encodedId/documents/$encodedDocId';
    await apiClient.delete(path);
  }

  Map<String, dynamic> _requireMap(dynamic payload, String path) {
    if (payload is Map<String, dynamic>) {
      return payload;
    }
    if (payload is Map) {
      return Map<String, dynamic>.from(payload);
    }
    throw BeenHereApiException(
      statusCode: 500,
      message: 'Sunucudan beklenmeyen veri formatı alındı.',
      path: path,
    );
  }
}
