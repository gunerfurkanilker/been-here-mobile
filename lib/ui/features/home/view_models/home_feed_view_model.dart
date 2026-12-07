import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../data/repositories/static_home_routes_repository.dart';
import '../../../../data/services/been_here_api_client.dart';
import '../../../../data/services/routes_api_service.dart';
import '../../../../data/stores/geography_store.dart';
import '../../../../domain/models/geography_models.dart';
import '../../../../domain/models/route_feed_models.dart';
import '../../../core/filters/geography_tree_filter_mixin.dart';

class HomeFeedViewModel extends ChangeNotifier with GeographyTreeFilterMixin {
  HomeFeedViewModel({
    StaticHomeRoutesRepository? repository,
    this._geographyStore,
    this._routesApiService,
    bool? enableRemoteBackend,
    int pageSize = defaultPageSize,
  }) : _repository = repository ?? StaticHomeRoutesRepository(),
       _enableRemoteBackend = enableRemoteBackend ?? (_routesApiService != null),
       _pageSize = pageSize < 1 ? defaultPageSize : pageSize {
    _geographyStore?.addListener(_handleGeographyStoreChanged);
  }

  /// Varsayılan canlı sayfa boyutu (10 rota / sayfa).
  static const int defaultPageSize = 10;

  final StaticHomeRoutesRepository _repository;
  final GeographyStore? _geographyStore;
  final RoutesApiService? _routesApiService;
  final bool _enableRemoteBackend;
  final int _pageSize;

  bool _isDisposed = false;
  bool _suppressAutoReload = false;

  /// Kullanıcının detay ekranında sorduğu yeni soruları oturum bazında tutar.
  final Map<String, List<RouteQuestionItem>> _sessionQuestionsByRoute = {};

  /// Canlı akış sayfalama durumu (`GET /routes/discovery-deck?mode=ROUTES`).
  final List<PublishedRouteFeedItem> _remoteFeedRoutes =
      <PublishedRouteFeedItem>[];
  int _remoteTotalCount = 0;
  int _nextOffset = 0;
  bool _hasMoreFeedRoutes = false;
  bool _isLoadingFeed = false;
  bool _isLoadingMoreFeed = false;
  String? _feedErrorMessage;
  bool _hasCompletedInitialLoad = false;
  int _feedRequestGeneration = 0;

  /// Rota detayı lazy-load önbellek ve durum haritaları (`GET /routes/:id`).
  final Map<String, PublishedRouteFeedItem> _routeDetailsById =
      <String, PublishedRouteFeedItem>{};
  final Set<String> _loadingDetailRouteIds = <String>{};
  final Map<String, String> _detailErrorsByRouteId = <String, String>{};

  bool get isRemoteBackendEnabled =>
      _enableRemoteBackend && _routesApiService != null;

  int get pageSize => _pageSize;

  bool get hasMoreFeedRoutes =>
      isRemoteBackendEnabled ? _hasMoreFeedRoutes : false;

  bool get isLoadingFeed => _isLoadingFeed;

  bool get isLoadingMoreFeed => _isLoadingMoreFeed;

  String? get feedErrorMessage => _feedErrorMessage;

  bool get hasCompletedInitialLoad => _hasCompletedInitialLoad;

  void _handleGeographyStoreChanged() {
    if (_isDisposed) return;
    notifyListeners();
  }

  @override
  GeographyStore? get geographyStore => _geographyStore;

  @override
  int get activeFilterCount =>
      enabledFilterPillsCount + (isBudgetFilterActive ? 1 : 0);

  /// 1 USD karşılığı TRY kuru: canlı `GeographyStore` kurunu önceliklendirir,
  /// yoksa taban kur kataloğu (`resolveBaselineExchangeRate('TRY')`) veya 34.5 fallback'i döner.
  double get tryPerUsdRate {
    final liveRate = _geographyStore?.exchangeRates['TRY']?.ratePerUsd;
    if (liveRate != null && liveRate.isFinite && liveRate > 0) {
      return liveRate;
    }
    final baseline = resolveBaselineExchangeRate('TRY')?.ratePerUsd;
    if (baseline != null && baseline.isFinite && baseline > 0) {
      return baseline;
    }
    return 34.5;
  }

  double _roundUsd2(double value) => (value * 100.0).roundToDouble() / 100.0;

  /// Bütçe filtresi aktifken alt sınırın USD karşılığı (2 ondalık).
  double? get selectedMinBudgetUsd {
    if (!isBudgetFilterActive) return null;
    return _roundUsd2(selectedMinBudgetTl / tryPerUsdRate);
  }

  /// Bütçe filtresi aktifken üst sınırın USD karşılığı (2 ondalık).
  double? get selectedMaxBudgetUsd {
    if (!isBudgetFilterActive) return null;
    return _roundUsd2(selectedMaxBudgetTl / tryPerUsdRate);
  }

  @override
  List<RouteContinentCatalogItem> get searchContinentsCatalog {
    final store = _geographyStore;
    if (store != null &&
        store.hasLoaded &&
        store.continentsCatalog.isNotEmpty) {
      return store.continentsCatalog;
    }
    return StaticHomeRoutesRepository.continentsCatalog;
  }

  @override
  List<RouteSearchSuggestion> buildSearchSuggestions(String query) {
    final store = _geographyStore;
    if (store != null && store.hasLoaded) {
      final dbSuggestions = store.buildSearchSuggestions(
        query,
        lang: store.lang,
      );
      if (dbSuggestions.isNotEmpty) {
        return dbSuggestions;
      }
    }
    return _repository.buildSearchSuggestions(query);
  }

  @override
  int countItemsForContinent(ContinentFilter continent) {
    final store = _geographyStore;
    if (store != null && store.hasLoaded) {
      return store.countRoutesForContinent(continent);
    }
    return _repository.countRoutesForContinent(continent);
  }

  @override
  int countItemsForRegion(RouteRegionCatalogItem region) {
    final store = _geographyStore;
    if (store != null && store.hasLoaded) {
      return store.countRoutesForRegion(region.id);
    }
    return _repository.countRoutesForRegion(region);
  }

  @override
  String get itemCountUnitLabel => 'Rota';

  @override
  void onSearchAndLocationFiltersChanged() {
    if (_suppressAutoReload || !isRemoteBackendEnabled) return;
    unawaited(loadInitialFeed());
  }

  @override
  void updateBudgetRange(double minTl, double maxTl) {
    final prevMin = selectedMinBudgetTl;
    final prevMax = selectedMaxBudgetTl;
    super.updateBudgetRange(minTl, maxTl);
    if ((selectedMinBudgetTl != prevMin || selectedMaxBudgetTl != prevMax) &&
        !_suppressAutoReload &&
        isRemoteBackendEnabled) {
      unawaited(loadInitialFeed());
    }
  }

  @override
  void resetBudgetFilter() {
    final wasActive = isBudgetFilterActive;
    super.resetBudgetFilter();
    if (wasActive && !_suppressAutoReload && isRemoteBackendEnabled) {
      unawaited(loadInitialFeed());
    }
  }

  @override
  void resetToGlobal() {
    final hadFilters =
        isBudgetFilterActive || filterPills.isNotEmpty || !isGlobalSelected;
    _suppressAutoReload = true;
    try {
      if (isBudgetFilterActive) {
        super.resetBudgetFilter();
      }
      super.resetToGlobal();
    } finally {
      _suppressAutoReload = false;
    }
    if (hadFilters && isRemoteBackendEnabled) {
      unawaited(loadInitialFeed());
    }
  }

  @override
  List<CountryFilterOption> getCountriesForContinent(
    ContinentFilter continent,
  ) {
    final store = _geographyStore;
    if (store != null && store.hasLoaded) {
      return store.getCountriesForContinent(continent, useRoutesCount: true);
    }
    return _repository.getCountriesForContinent(continent);
  }

  @override
  List<String> getCitiesForCountry(String countryCode) {
    final store = _geographyStore;
    if (store != null && store.hasLoaded) {
      return store.getCitiesForCountry(countryCode);
    }
    return _repository.getCitiesForCountry(countryCode);
  }

  ({
    List<String> continents,
    List<String> regions,
    List<String> countries,
    List<String> cities,
    String? query,
  })
  _collectRemoteFeedFilters() {
    final continents = <String>{
      for (final c in selectedFullContinents)
        if (c != ContinentFilter.global) c.code,
    };
    final regions = <String>{};
    final countries = <String>{
      for (final code in selectedFullCountryCodes) code.trim().toUpperCase(),
    };
    final cities = <String>{
      for (final city in selectedCities)
        if (city.trim().isNotEmpty) city.trim(),
    };
    final keywords = <String>[];

    if (committedSearchQuery.trim().isNotEmpty) {
      keywords.add(committedSearchQuery.trim());
    }

    for (final pill in enabledFilterPills) {
      switch (pill.type) {
        case RouteFilterPillType.continent:
          if (pill.continent != null &&
              pill.continent != ContinentFilter.global) {
            continents.add(pill.continent!.code);
          }
          break;
        case RouteFilterPillType.region:
          final regionId = pill.regionId?.trim() ?? '';
          if (regionId.isNotEmpty) {
            regions.add(regionId);
          }
          break;
        case RouteFilterPillType.country:
          final code = pill.countryCode?.trim().toUpperCase() ?? '';
          if (code.isNotEmpty) {
            countries.add(code);
          }
          break;
        case RouteFilterPillType.city:
          final city = pill.cityName?.trim() ?? '';
          if (city.isNotEmpty) {
            cities.add(city);
          }
          break;
        case RouteFilterPillType.district:
          final city = pill.cityName?.trim() ?? '';
          final district = pill.districtName?.trim() ?? '';
          if (city.isNotEmpty) {
            cities.add(city);
          }
          if (district.isNotEmpty) {
            keywords.add(district);
          }
          break;
        case RouteFilterPillType.keyword:
          final kw = (pill.keyword ?? pill.label).trim();
          if (kw.isNotEmpty) {
            keywords.add(kw);
          }
          break;
      }
    }

    final joinedQuery = keywords.isEmpty ? null : keywords.join(' ');
    return (
      continents: continents.toList(growable: false),
      regions: regions.toList(growable: false),
      countries: countries.toList(growable: false),
      cities: cities.toList(growable: false),
      query: joinedQuery,
    );
  }

  /// Canlı anasayfa rota akışının ilk sayfasını (`offset: 0, limit: pageSize`) yükler.
  ///
  /// Kural 3 (Zero Mock Fallback): Canlı mod aktifken DB boş dönerse veya hata
  /// verirse asla statik mock verilere düşmez.
  Future<void> loadInitialFeed() async {
    final api = _routesApiService;
    if (!isRemoteBackendEnabled || api == null) return;

    final generation = ++_feedRequestGeneration;
    _isLoadingFeed = true;
    _isLoadingMoreFeed = false;
    _feedErrorMessage = null;
    _nextOffset = 0;
    _hasMoreFeedRoutes = false;
    if (!_isDisposed) {
      notifyListeners();
    }

    final filters = _collectRemoteFeedFilters();

    try {
      final page = await api.fetchHomeRoutesFeed(
        offset: 0,
        limit: _pageSize,
        continents: filters.continents,
        regions: filters.regions,
        countries: filters.countries,
        cities: filters.cities,
        query: filters.query,
        minBudgetUsd: selectedMinBudgetUsd,
        maxBudgetUsd: selectedMaxBudgetUsd,
      );

      if (_isDisposed || generation != _feedRequestGeneration) return;

      _remoteFeedRoutes
        ..clear()
        ..addAll(_dedupeRoutes(page.items));
      _remoteTotalCount = page.totalCount;
      _hasMoreFeedRoutes = page.hasMore;
      _nextOffset = page.nextOffset ?? _remoteFeedRoutes.length;
      _hasCompletedInitialLoad = true;
      _isLoadingFeed = false;
      _feedErrorMessage = null;
      notifyListeners();
    } on BeenHereApiException catch (error) {
      if (_isDisposed || generation != _feedRequestGeneration) return;
      _remoteFeedRoutes.clear();
      _remoteTotalCount = 0;
      _hasMoreFeedRoutes = false;
      _nextOffset = 0;
      _hasCompletedInitialLoad = true;
      _isLoadingFeed = false;
      _feedErrorMessage = error.message;
      notifyListeners();
    } catch (_) {
      if (_isDisposed || generation != _feedRequestGeneration) return;
      _remoteFeedRoutes.clear();
      _remoteTotalCount = 0;
      _hasMoreFeedRoutes = false;
      _nextOffset = 0;
      _hasCompletedInitialLoad = true;
      _isLoadingFeed = false;
      _feedErrorMessage = 'Rotalar yüklenirken bir sorun oluştu.';
      notifyListeners();
    }
  }

  /// Canlı rota akışını baştan yeniler.
  Future<void> refreshFeed() => loadInitialFeed();

  /// Sonsuz kaydırmada bir sonraki 10'lu rota sayfasını (`offset: _nextOffset`) yükler.
  /// Mükerrer rota ID'leri otomatik ayıklanır ve filtre değişirse eski yanıt yok sayılır.
  Future<void> loadMoreFeedRoutes() async {
    final api = _routesApiService;
    if (!isRemoteBackendEnabled ||
        api == null ||
        _isLoadingFeed ||
        _isLoadingMoreFeed ||
        !_hasMoreFeedRoutes) {
      return;
    }

    final generation = _feedRequestGeneration;
    _isLoadingMoreFeed = true;
    if (!_isDisposed) {
      notifyListeners();
    }

    final filters = _collectRemoteFeedFilters();

    try {
      final page = await api.fetchHomeRoutesFeed(
        offset: _nextOffset,
        limit: _pageSize,
        continents: filters.continents,
        regions: filters.regions,
        countries: filters.countries,
        cities: filters.cities,
        query: filters.query,
        minBudgetUsd: selectedMinBudgetUsd,
        maxBudgetUsd: selectedMaxBudgetUsd,
      );

      if (_isDisposed || generation != _feedRequestGeneration) return;

      final existingIds = _remoteFeedRoutes.map((r) => r.id).toSet();
      for (final route in page.items) {
        if (existingIds.add(route.id)) {
          _remoteFeedRoutes.add(route);
        }
      }
      _remoteTotalCount = page.totalCount;
      _hasMoreFeedRoutes = page.hasMore;
      _nextOffset = page.nextOffset ?? (_nextOffset + page.items.length);
      _isLoadingMoreFeed = false;
      notifyListeners();
    } catch (_) {
      if (_isDisposed || generation != _feedRequestGeneration) return;
      _isLoadingMoreFeed = false;
      notifyListeners();
    }
  }

  List<PublishedRouteFeedItem> _dedupeRoutes(
    Iterable<PublishedRouteFeedItem> routes,
  ) {
    final seen = <String>{};
    final result = <PublishedRouteFeedItem>[];
    for (final route in routes) {
      if (seen.add(route.id)) {
        result.add(route);
      }
    }
    return result;
  }

  List<PublishedRouteFeedItem> get feedRoutes {
    if (isRemoteBackendEnabled) {
      return List<PublishedRouteFeedItem>.unmodifiable(_remoteFeedRoutes);
    }

    return _repository.getFilteredFeedRoutesByPills(
      activePills: filterPills,
      minBudgetUsd: selectedMinBudgetUsd,
      maxBudgetUsd: selectedMaxBudgetUsd,
    );
  }

  /// Aktif filtre hapları ve USD bütçe aralığına göre eşleşen rota sayısını döndürür.
  int get geographyFilteredRoutesCount {
    if (isRemoteBackendEnabled) {
      return _remoteTotalCount;
    }
    return feedRoutes.length;
  }

  /// Özet kart verisini, lazy-load ile yüklenmiş tam detay (`stops`, `stays`, `questions`)
  /// verisiyle birleştirip döndürür.
  PublishedRouteFeedItem resolvedRouteDetail(PublishedRouteFeedItem summary) {
    return _routeDetailsById[summary.id] ?? summary;
  }

  bool isRouteDetailLoading(String routeId) =>
      _loadingDetailRouteIds.contains(routeId);

  String? routeDetailError(String routeId) => _detailErrorsByRouteId[routeId];

  /// Canlı modda `GET /routes/:id` çağırarak rotanın durak, konaklama ve Q&A
  /// detaylarını önbelleğe yükler.
  Future<void> ensureRouteDetailLoaded(
    String routeId, {
    bool forceRefresh = false,
  }) async {
    final api = _routesApiService;
    final trimmedId = routeId.trim();
    if (!isRemoteBackendEnabled || api == null || trimmedId.isEmpty) return;

    if (!forceRefresh &&
        (_routeDetailsById.containsKey(trimmedId) ||
            _loadingDetailRouteIds.contains(trimmedId))) {
      return;
    }

    _loadingDetailRouteIds.add(trimmedId);
    _detailErrorsByRouteId.remove(trimmedId);
    if (!_isDisposed) {
      notifyListeners();
    }

    try {
      final detail = await api.fetchRouteDetailModel(trimmedId);
      if (_isDisposed) return;
      _routeDetailsById[trimmedId] = detail;
      _loadingDetailRouteIds.remove(trimmedId);
      _detailErrorsByRouteId.remove(trimmedId);
      notifyListeners();
    } on BeenHereApiException catch (error) {
      if (_isDisposed) return;
      _loadingDetailRouteIds.remove(trimmedId);
      _detailErrorsByRouteId[trimmedId] = error.message;
      notifyListeners();
    } catch (_) {
      if (_isDisposed) return;
      _loadingDetailRouteIds.remove(trimmedId);
      _detailErrorsByRouteId[trimmedId] = 'Rota detayları yüklenemedi.';
      notifyListeners();
    }
  }

  List<RouteQuestionItem> getQuestionsForRoute(PublishedRouteFeedItem route) {
    final resolved = resolvedRouteDetail(route);
    final extra = _sessionQuestionsByRoute[route.id] ?? const [];
    if (extra.isEmpty) return resolved.questions;

    final seenIds = <String>{};
    final merged = <RouteQuestionItem>[];
    for (final q in <RouteQuestionItem>[...extra, ...resolved.questions]) {
      final key = q.id.isNotEmpty ? q.id : '${q.askerUsername}:${q.questionText}';
      if (seenIds.add(key)) {
        merged.add(q);
      }
    }
    return merged;
  }

  /// Rotaya yeni soru ekler; canlı modda `POST /routes/:id/questions` çağırıp
  /// sonucu detay önbelleğine yazar, offline modda oturum içi listeye ekler.
  Future<void> addQuestionToRoute(String routeId, String questionText) async {
    final trimmed = questionText.trim();
    if (trimmed.isEmpty) return;

    final api = _routesApiService;
    if (isRemoteBackendEnabled && api != null) {
      try {
        final created = await api.askRouteQuestion(routeId, trimmed);
        if (_isDisposed) return;
        if (created != null) {
          final cached = _routeDetailsById[routeId];
          if (cached != null) {
            _routeDetailsById[routeId] = cached.copyWith(
              questions: <RouteQuestionItem>[created, ...cached.questions],
            );
          } else {
            final existing = List<RouteQuestionItem>.from(
              _sessionQuestionsByRoute[routeId] ?? const [],
            );
            existing.insert(0, created);
            _sessionQuestionsByRoute[routeId] = existing;
          }
          notifyListeners();
        }
      } catch (_) {
        // Hata anında sessizce yut (UI çökmesin).
      }
      return;
    }

    final existing = List<RouteQuestionItem>.from(
      _sessionQuestionsByRoute[routeId] ?? const [],
    );
    existing.insert(
      0,
      RouteQuestionItem(
        id: 'q-local-${DateTime.now().millisecondsSinceEpoch}',
        askerUsername: 'sen_gezgin',
        questionText: trimmed,
        createdAtLabel: 'Az önce',
      ),
    );
    _sessionQuestionsByRoute[routeId] = existing;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _geographyStore?.removeListener(_handleGeographyStoreChanged);
    disposeSearchDebounce();
    super.dispose();
  }
}
