import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../../data/services/been_here_api_client.dart';
import '../../../../data/services/media_api_service.dart';
import '../../../../data/services/places_api_service.dart';
import '../../../../data/services/routes_api_service.dart';
import '../../../../data/stores/geography_store.dart';
import '../../../../domain/models/geography_models.dart';
import '../../../../domain/models/place_discovery_models.dart';
import '../../../../domain/models/route_builder_deck_models.dart';
import '../../../../domain/models/route_feed_models.dart';
import '../../../core/filters/been_here_search_filter_controller.dart';

export '../../../../domain/models/route_builder_deck_models.dart';

/// Üstteki 4'lü İlerleme Ağacı
enum RouteWizardStep {
  locations(0, 'Seçili Konumlar'),
  dates(1, 'Seçili Tarih'),
  budget(2, 'Seçili Bütçe'),
  travelers(3, 'Seçili Ziyaretçi');

  const RouteWizardStep(this.stepIndex, this.label);
  final int stepIndex;
  final String label;
}

/// 4. Adım ("Rotayı Oluşturmaya Başla") sonrası devreye giren Rota Kurgulama aşamaları
enum RouteCreationStage {
  /// Wireframe 1: 3'lü Rota Kurgulama Modu Seçim Ekranı (Özgün Rota, Gezgin Rotaları, Özel Turlar)
  modeSelection,

  /// Wireframe 2: İnteraktif Swipe & Pick (Mekan Kaydırma) Ekranı
  swipeDeck,

  /// Wireframe 3: Günlük / Esnek Rota Planlama Ekranı
  dayPlanning,

  /// Aşama 3: Gereksinimler Ekranı (Konaklama, Ulaşım & Kişiye Özel Evraklar)
  requirements,

  /// Wireframe 2 İstisna Kuralı: Özel Turlar (Tur Şirketleri) özel yönlendirme görünümü
  privateToursRedirect,
}

/// Günlük / Esnek Rota Planlama ekranındaki planlama modu
enum RoutePlanningMode {
  daily('DAILY', 'Günlük Planlama'),
  flexible('FLEXIBLE', 'Esnek Planlama');

  const RoutePlanningMode(this.apiValue, this.labelTr);
  final String apiValue;
  final String labelTr;
}

/// Günlük rota planındaki tek bir günün durum modeli
class RoutePlanDay {
  const RoutePlanDay({
    required this.id,
    required this.placeIds,
  });

  final String id;
  final List<String> placeIds;

  RoutePlanDay copyWith({
    String? id,
    List<String>? placeIds,
  }) {
    return RoutePlanDay(
      id: id ?? this.id,
      placeIds: placeIds ?? this.placeIds,
    );
  }
}

/// Geri Al (Undo) butonu için yapılan sağa/sola kaydırma geçmiş kaydı
class SwipeDeckHistoryEntry {
  const SwipeDeckHistoryEntry({
    required this.place,
    required this.wasSwipedRight,
  });

  final SwipeDeckPlaceItem place;
  final bool wasSwipedRight;
}

/// Özel Turlar (Tur Şirketleri) özel yönlendirme ekranındaki kurumsal tur paketi modeli
class CorporateTourPackagePreview {
  const CorporateTourPackagePreview({
    required this.id,
    required this.title,
    required this.operatorName,
    required this.countryCode,
    required this.locationSummary,
    required this.durationLabel,
    required this.priceLabel,
    required this.highlights,
  });

  final String id;
  final String title;
  final String operatorName;
  final String countryCode;
  final String locationSummary;
  final String durationLabel;
  final String priceLabel;
  final List<String> highlights;
}

class BuilderCityCatalogItem {
  const BuilderCityCatalogItem({
    required this.name,
    required this.countryCode,
    required this.countryName,
    required this.imageUrl,
  });

  final String name;
  final String countryCode;
  final String countryName;
  final String imageUrl;
}

/// Elle Mekan Arama'da kullanıcı onaylı Google Places aramasının durumu.
enum ManualGoogleSearchStatus { idle, searching, done, error }

class BuilderCountryCatalogItem {
  const BuilderCountryCatalogItem({
    required this.code,
    required this.name,
    required this.flagEmoji,
    required this.imageUrl,
    required this.cities,
    this.hemisphere = GeographyHemisphere.northern,
    String currencyCode = '',
    String currencySymbol = '',
    String currencyNameTr = '',
  })  : _rawCurrencyCode = currencyCode,
        _rawCurrencySymbol = currencySymbol,
        _rawCurrencyNameTr = currencyNameTr;

  final String code;
  final String name;
  final String flagEmoji;
  final String imageUrl;
  final List<BuilderCityCatalogItem> cities;
  final GeographyHemisphere hemisphere;
  final String _rawCurrencyCode;
  final String _rawCurrencySymbol;
  final String _rawCurrencyNameTr;

  String get currencyCode {
    final raw = _rawCurrencyCode.trim().toUpperCase();
    if (raw.isNotEmpty) return raw;
    return resolveCountryCurrencyFallback(code).code;
  }

  String get currencySymbol {
    final raw = _rawCurrencySymbol.trim();
    if (raw.isNotEmpty) return raw;
    final resolvedCode = currencyCode;
    final fallback = resolveCountryCurrencyFallback(code);
    if (resolvedCode == fallback.code) return fallback.symbol;
    return resolveBaselineExchangeRate(resolvedCode)?.symbol ?? resolvedCode;
  }

  String get currencyNameTr {
    final raw = _rawCurrencyNameTr.trim();
    if (raw.isNotEmpty) return raw;
    final resolvedCode = currencyCode;
    final fallback = resolveCountryCurrencyFallback(code);
    if (resolvedCode == fallback.code) return fallback.nameTr;
    return resolveBaselineExchangeRate(resolvedCode)?.nameTr ?? resolvedCode;
  }
}

/// Seçili ülkelerden veya popüler katalogdan türetilen tekilleştirilmiş para birimi seçeneği
class BuilderCountryCurrencyOption {
  const BuilderCountryCurrencyOption({
    required this.code,
    required this.symbol,
    required this.nameTr,
    required this.countryNames,
    required this.flagEmojis,
  });

  final String code;
  final String symbol;
  final String nameTr;
  final List<String> countryNames;
  final List<String> flagEmojis;

  String get flagsText => flagEmojis.join();
  String get countriesSummary => countryNames.join(', ');
}

/// Kıtaların Alt Bölgeleri (Örn: Batı Avrupa, Doğu Avrupa, İskandinavya)
class BuilderSubRegionCatalogItem {
  const BuilderSubRegionCatalogItem({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.countries,
  });

  final String id;
  final String name;
  final String imageUrl;
  final List<BuilderCountryCatalogItem> countries;
}

class BuilderContinentCatalogItem {
  const BuilderContinentCatalogItem({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.subRegions,
  });

  final String id;
  final String name;
  final String imageUrl;
  final List<BuilderSubRegionCatalogItem> subRegions;

  List<BuilderCountryCatalogItem> get allCountries => [
        for (final sr in subRegions) ...sr.countries,
      ];
}

enum RouteDateMode {
  flexible('FLEXIBLE', 'Esnek Tarihler'),
  instantTrip('CURRENT_OR_PAST_TRIP', 'Anlık Gezi'),
  seasons('SEASONS', 'Mevsimler'),
  customRange('CUSTOM_RANGE', 'Belirli Tarihler');

  const RouteDateMode(this.apiValue, this.labelTr);
  final String apiValue;
  final String labelTr;
}

/// Adım 2 (Tarih Aralığı Seçimi) içindeki alt ekran durumu
enum RouteDateSubView {
  hub,
  flexibleMonths,
  instantCalendar,
  seasons,
  specificCalendar,
}

/// Mevsimler modundaki 4 mevsim (2x2 sıra: Yaz | İlkbahar, Sonbahar | Kış)
enum RouteSeason {
  summer('SUMMER', 'Yaz'),
  spring('SPRING', 'İlkbahar'),
  autumn('AUTUMN', 'Sonbahar'),
  winter('WINTER', 'Kış');

  const RouteSeason(this.apiValue, this.labelTr);
  final String apiValue;
  final String labelTr;
}

/// Backend rota oluşturma / sihirbaz API gönderimi için tarih özeti modeli
class RouteDateSelectionPayload {
  const RouteDateSelectionPayload({
    required this.dateMode,
    this.startDate,
    this.endDate,
    this.flexiblePeriod,
    required this.dateRangeLabel,
  });

  final String dateMode;
  final String? startDate;
  final String? endDate;
  final String? flexiblePeriod;
  final String dateRangeLabel;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'date_mode': dateMode,
      if (startDate != null) 'start_date': startDate,
      if (endDate != null) 'end_date': endDate,
      if (flexiblePeriod != null) 'flexible_period': flexiblePeriod,
      'date_range_label': dateRangeLabel,
    };
  }
}

enum RouteBudgetCurrency {
  tryCurrency('₺', 'TRY', 100000),
  eurCurrency('€', 'EUR', 5000),
  usdCurrency('\$', 'USD', 5000);

  const RouteBudgetCurrency(this.symbol, this.code, this.maxLimit);
  final String symbol;
  final String code;
  final double maxLimit;
}

class RouteBuilderViewModel extends ChangeNotifier
    implements BeenHereSearchFilterController {
  RouteBuilderViewModel({
    this._geographyStore,
    RoutesApiService? routesApiService,
    this._mediaApiService,
    this._placesApiService,
    bool? enableRemoteBackend,
    DateTime Function()? clock,
  })  : _routesApiService = routesApiService,
        _enableRemoteBackend = enableRemoteBackend ?? (routesApiService != null),
        _clock = clock ?? DateTime.now {
    _geographyStore?.addListener(_handleGeographyStoreChanged);
  }

  final GeographyStore? _geographyStore;
  final RoutesApiService? _routesApiService;
  final MediaApiService? _mediaApiService;
  final PlacesApiService? _placesApiService;
  final bool _enableRemoteBackend;
  final DateTime Function() _clock;
  bool _isDisposed = false;

  // Mekan bazlı on-demand ✨ AI Bakışı bellek önbelleği & durum haritaları
  final Map<String, PlaceAiOverview> _aiOverviewCache =
      <String, PlaceAiOverview>{};
  final Set<String> _loadingAiOverviewPlaceIds = <String>{};
  final Map<String, String> _aiOverviewErrorByPlaceId = <String, String>{};
  final Map<String, Future<PlaceAiOverview?>> _inFlightAiOverviewRequests =
      <String, Future<PlaceAiOverview?>>{};

  /// Swipe & Pick Mekan Destesi ve Gezgin Filtresi canlı DB'ye bağlı mı?
  bool get isSwipeDeckRemoteEnabled =>
      _enableRemoteBackend && _routesApiService != null;

  /// Mekan AI Bakışı (`GET /places/:id/ai-overview`) canlı servise bağlı mı?
  bool get isPlaceAiOverviewRemoteEnabled => _placesApiService != null;

  /// Belirtilen mekan için bellek önbelleğindeki `PlaceAiOverview` kaydını döndürür.
  PlaceAiOverview? aiOverviewForPlace(String placeId) {
    final key = placeId.trim();
    if (key.isEmpty) return null;
    return _aiOverviewCache[key];
  }

  /// Belirtilen mekan için AI Bakışı yükleniyor mu?
  bool isLoadingAiOverviewForPlace(String placeId) {
    final key = placeId.trim();
    if (key.isEmpty) return false;
    return _loadingAiOverviewPlaceIds.contains(key);
  }

  /// Belirtilen mekan için son AI Bakışı ağ/API hatasını döndürür.
  String? aiOverviewErrorForPlace(String placeId) {
    final key = placeId.trim();
    if (key.isEmpty) return null;
    return _aiOverviewErrorByPlaceId[key];
  }

  /// Mekan özet penceresi açıldığında on-demand `GET /places/:id/ai-overview` çağrısını
  /// yürütür; önbellekte varsa mükerrer HTTP isteği atmadan doğrudan önbellekten döner.
  Future<PlaceAiOverview?> loadPlaceAiOverview(
    String placeId, {
    String lang = 'tr',
    bool forceRefresh = false,
  }) async {
    final api = _placesApiService;
    final key = placeId.trim();
    if (api == null || key.isEmpty) return null;

    if (!forceRefresh && _aiOverviewCache.containsKey(key)) {
      return _aiOverviewCache[key];
    }

    final existingInFlight = _inFlightAiOverviewRequests[key];
    if (existingInFlight != null) {
      return existingInFlight;
    }

    _loadingAiOverviewPlaceIds.add(key);
    _aiOverviewErrorByPlaceId.remove(key);
    if (!_isDisposed) {
      notifyListeners();
    }

    final Future<PlaceAiOverview?> requestFuture = () async {
      try {
        final overview = await api.fetchPlaceAiOverview(key, lang: lang);
        _aiOverviewCache[key] = overview;
        _aiOverviewErrorByPlaceId.remove(key);
        return overview;
      } on BeenHereApiException catch (err) {
        final msg = err.message.trim();
        _aiOverviewErrorByPlaceId[key] = msg.isNotEmpty
            ? msg
            : 'AI Bakışı şu anda yüklenemedi. Lütfen tekrar deneyin.';
        return null;
      } catch (_) {
        _aiOverviewErrorByPlaceId[key] =
            'AI Bakışı şu anda yüklenemedi. Lütfen bağlantınızı kontrol edip tekrar deneyin.';
        return null;
      } finally {
        _loadingAiOverviewPlaceIds.remove(key);
        _inFlightAiOverviewRequests.remove(key);
        if (!_isDisposed) {
          notifyListeners();
        }
      }
    }();

    _inFlightAiOverviewRequests[key] = requestFuture;
    return requestFuture;
  }

  // Kart arka yüzü kapak galerisi (`GET /places/:id/gallery`) önbelleği.
  final Map<String, List<PlaceGalleryPhoto>> _galleryCache =
      <String, List<PlaceGalleryPhoto>>{};
  final Set<String> _inFlightGalleryPlaceIds = <String>{};

  /// Backend'den tamamlanmış galeri geldiyse onu döndürür.
  List<PlaceGalleryPhoto>? galleryForPlace(String placeId) =>
      _galleryCache[placeId.trim()];

  /// Kart çevrilince bir kez çağrılır; hata sessizce yutulur (mevcut
  /// fotoğraflar gösterilmeye devam eder).
  Future<void> loadPlaceGallery(String placeId) async {
    final api = _placesApiService;
    final key = placeId.trim();
    if (api == null || key.isEmpty) return;
    if (_galleryCache.containsKey(key) || !_inFlightGalleryPlaceIds.add(key)) {
      return;
    }
    try {
      final photos = await api.fetchPlaceGallery(key);
      _galleryCache[key] = photos;
      if (!_isDisposed) notifyListeners();
    } catch (_) {
      // Galeri tamamlanamazsa kart mevcut fotoğraflarla kalır.
    } finally {
      _inFlightGalleryPlaceIds.remove(key);
    }
  }

  void _handleGeographyStoreChanged() {
    _invalidateCatalogCache();
    _syncRecommendedHemisphere();
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _geographyStore?.removeListener(_handleGeographyStoreChanged);
    super.dispose();
  }

  RouteWizardStep _currentStep = RouteWizardStep.locations;
  RouteWizardStep get currentStep => _currentStep;

  /// Ortak arama paneli ve filtre çubuğunda kullanılan toggle/kaldırılabilir filtre hapları
  /// (Rota için seçilen _selectedCountryCodes / _selectedCityKeys alanlarından tamamen bağımsızdır)
  final List<RouteFeedFilterPill> _filterPills = <RouteFeedFilterPill>[];

  /// 1. Satır: Aktif Seçili Kıta (Varsayılan: null — tüm ülkeler doğrudan listelenir)
  /// Null olduğunda tüm ülkeler doğrudan listelenir.
  String? _activeContinentId;
  String? get activeContinentId => _activeContinentId;

  /// 2. Satır: Aktif Seçili Alt Bölge
  String? _activeSubRegionId;
  String? get activeSubRegionId => _activeSubRegionId;

  /// 3. Satır: Ülke ve Şehir Adı Filtresi
  String _searchFilterQuery = '';
  String get searchFilterQuery => _searchFilterQuery;

  // ---------------------------------------------------------------------------
  // Çoklu Seçimli Kademeli Konum Filtresi & Manuel Arama İstisnası Durumu
  // (Mevcut _selectedCountryCodes / _selectedCityKeys rota seçimlerinden bağımsız)
  // ---------------------------------------------------------------------------
  final Set<String> _selectedFilterContinentIds = <String>{};
  Set<String> get selectedFilterContinentIds =>
      Set<String>.unmodifiable(_selectedFilterContinentIds);

  final Set<String> _selectedFilterRegionIds = <String>{};
  Set<String> get selectedFilterRegionIds =>
      Set<String>.unmodifiable(_selectedFilterRegionIds);

  final Set<String> _selectedFilterCountryCodes = <String>{};
  Set<String> get selectedFilterCountryCodes =>
      Set<String>.unmodifiable(_selectedFilterCountryCodes);

  String _manualLocationSearchQuery = '';
  String get manualLocationSearchQuery => _manualLocationSearchQuery;
  bool get isManualLocationSearchActive =>
      _manualLocationSearchQuery.trim().isNotEmpty;

  GeographyRegionsResponse? _remoteFilterRegionsResponse;
  GeographyCountriesResponse? _remoteFilterCountriesResponse;
  GeographyCountriesResponse? _remoteManualSearchResponse;
  String _remoteManualSearchQuery = '';
  int _filterRegionsRequestGeneration = 0;
  int _filterCountriesRequestGeneration = 0;
  int _manualSearchRequestGeneration = 0;
  bool _isLoadingFilterRegions = false;
  bool _isLoadingFilterCountries = false;
  bool _isLoadingManualLocationSearch = false;

  bool get isLoadingFilterRegions => _isLoadingFilterRegions;
  bool get isLoadingFilterCountries => _isLoadingFilterCountries;
  bool get isLoadingManualLocationSearch => _isLoadingManualLocationSearch;

  /// Uzak yanıtlardan veya aktif seçimlerden gelen bölge/ülke/şehir üstverisi önbelleği
  /// (yerel statik katalogda bulunmayan uzak kayıtların da Seçimleriniz / prune işlemlerinde
  /// eksiksiz çözülebilmesi için tutulur).
  final Map<String, String> _knownRegionContinentById = <String, String>{};
  final Map<String, String> _knownRegionNameById = <String, String>{};
  final Map<String, Set<String>> _knownCountryRegionsByCode =
      <String, Set<String>>{};
  final Map<String, BuilderCountryCatalogItem> _knownCountriesByCode =
      <String, BuilderCountryCatalogItem>{};
  final Map<String, ({String name, String flagEmoji})> _knownCountryMetaByCode =
      <String, ({String name, String flagEmoji})>{};
  final Map<String, BuilderCityCatalogItem> _knownCitiesByKey =
      <String, BuilderCityCatalogItem>{};

  /// Seçili ülke kodları
  final Set<String> _selectedCountryCodes = <String>{};
  Set<String> get selectedCountryCodes =>
      Set<String>.unmodifiable(_selectedCountryCodes);

  /// Seçili şehir anahtarları ('countryCode:cityName')
  final Set<String> _selectedCityKeys = <String>{};
  Set<String> get selectedCityKeys =>
      Set<String>.unmodifiable(_selectedCityKeys);

  // Tarih, Bütçe, Ziyaretçi state'leri
  RouteDateMode _dateMode = RouteDateMode.flexible;
  RouteDateMode get dateMode => _dateMode;

  RouteDateSubView _dateSubView = RouteDateSubView.hub;
  RouteDateSubView get dateSubView => _dateSubView;

  // Mod 1: Esnek Tarihler (Ay Aralığı)
  DateTime? _flexibleStartMonth;
  DateTime? get flexibleStartMonth => _flexibleStartMonth;
  DateTime? _flexibleEndMonth;
  DateTime? get flexibleEndMonth => _flexibleEndMonth;

  // Mod 2: Anlık Gezi (Bugünü kapsayan aralık)
  DateTimeRange? _instantTripRange;
  DateTimeRange? get instantTripRange => _instantTripRange;
  DateTime? _instantTripPendingDate;
  DateTime? get instantTripPendingDate => _instantTripPendingDate;
  String? _instantTripValidationError;
  String? get instantTripValidationError => _instantTripValidationError;

  // Mod 3: Mevsimler
  GeographyHemisphere _selectedHemisphere = GeographyHemisphere.northern;
  GeographyHemisphere get selectedHemisphere => _selectedHemisphere;
  bool _hasManualHemisphereOverride = false;
  bool get hasManualHemisphereOverride => _hasManualHemisphereOverride;
  final Set<RouteSeason> _selectedSeasons = <RouteSeason>{};
  Set<RouteSeason> get selectedSeasons => Set<RouteSeason>.unmodifiable(_selectedSeasons);

  // Mod 4: Belirli Tarihler (Bugün ve ileri tarihler)
  DateTimeRange? _customDateRange;
  DateTime? _specificPendingStartDate;
  DateTime? get specificPendingStartDate => _specificPendingStartDate;
  bool _isInstantTripEnabled = false;

  /// Seçili belirli tarih aralığı bugünü kapsıyorsa "Anlık gezi" olarak işaretlenebilir.
  bool get isInstantTripEligible =>
      _customDateRange != null && isDateRangeIncludingToday(_customDateRange!);

  /// Kullanıcı bugünü kapsayan tarih aralığını "Anlık Gezi" olarak işaretledi mi?
  bool get isInstantTripEnabled =>
      isInstantTripEligible && _isInstantTripEnabled;

  /// 2 sekmeli tarih görünümünde `Belirli Tarihler` sekmesi aktif mi?
  bool get isSpecificDateTabActive =>
      _dateMode == RouteDateMode.customRange ||
      _dateMode == RouteDateMode.instantTrip;

  DateTimeRange? get customDateRange =>
      _dateMode == RouteDateMode.instantTrip ? _instantTripRange : _customDateRange;
  DateTimeRange? get specificDateRange => _customDateRange;

  bool _isBudgetEnabled = true;
  bool get isBudgetEnabled => _isBudgetEnabled;

  String _userCurrencyCode = 'TRY';
  String get userCurrencyCode => _userCurrencyCode;
  String get secondaryCurrencyCode => 'USD';

  RouteBudgetCurrency get currency {
    switch (_userCurrencyCode) {
      case 'EUR':
        return RouteBudgetCurrency.eurCurrency;
      case 'USD':
        return RouteBudgetCurrency.usdCurrency;
      default:
        return RouteBudgetCurrency.tryCurrency;
    }
  }

  double _minBudget = 0.0;
  double? _maxBudget;
  double get minBudget => _minBudget;
  double? get maxBudget => _maxBudget;
  bool get isMaxBudgetOpenEnded => _maxBudget == null;

  final List<String> _addedCountryCurrencyCodes = <String>[];
  List<String> get addedCountryCurrencyCodes =>
      List<String>.unmodifiable(_addedCountryCurrencyCodes);

  int _adultsCount = 2;
  int _childrenCount = 0;
  int get adultsCount => _adultsCount;
  int get childrenCount => _childrenCount;
  int get totalTravelersCount => _adultsCount + _childrenCount;

  /// Fotoğrafı bulunmayan şehir ve ülke kartlarında kullanılacak yerel yer tutucu görsel.
  static const String cityPlaceholderAsset =
      'assets/images/city_placeholder_skyline.jpg';

  /// Türkçe karakter duyarlı arama normalizasyonu
  static String _normalizeTr(String input) {
    return input
        .trim()
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .toLowerCase();
  }

  /// Türkçe karakterleri ASCII karşılıklarına katlayan esnek arama normalizasyonu
  /// (Örn: `'Istanbul'` ve `'İstanbul'` ikisi de `'istanbul'` olur).
  static String _normalizeSearchFolded(String input) {
    return _normalizeTr(input)
        .replaceAll('ı', 'i')
        .replaceAll('ş', 's')
        .replaceAll('ğ', 'g')
        .replaceAll('ü', 'u')
        .replaceAll('ö', 'o')
        .replaceAll('ç', 'c');
  }

  // ===========================================================================
  // KITA -> ALT BÖLGE -> ÜLKE -> ŞEHİR KATALOĞU
  // ===========================================================================
  static const List<BuilderContinentCatalogItem> continentsCatalog = [
    // 1. AVRUPA
    BuilderContinentCatalogItem(
      id: 'europe',
      name: 'Avrupa',
      imageUrl:
          'https://images.unsplash.com/photo-1499856871958-5b9627545d1a?auto=format&fit=crop&w=700&q=80',
      subRegions: [
        // 1.1 BATI AVRUPA (Taslaktaki örnek ülke/şehirlerle uyumlu)
        BuilderSubRegionCatalogItem(
          id: 'western_europe',
          name: 'Batı Avrupa',
          imageUrl:
              'https://images.unsplash.com/photo-1502602898657-3e91760cbb34?auto=format&fit=crop&w=700&q=80',
          countries: [
            BuilderCountryCatalogItem(
              code: 'ES',
              name: 'İspanya',
              flagEmoji: '🇪🇸',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Sevilla',
                  countryCode: 'ES',
                  countryName: 'İspanya',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Cadiz',
                  countryCode: 'ES',
                  countryName: 'İspanya',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Madrid',
                  countryCode: 'ES',
                  countryName: 'İspanya',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Barselona',
                  countryCode: 'ES',
                  countryName: 'İspanya',
                  imageUrl: '',
                ),
              ],
            ),
            BuilderCountryCatalogItem(
              code: 'TR',
              name: 'Türkiye',
              flagEmoji: '🇹🇷',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'İstanbul',
                  countryCode: 'TR',
                  countryName: 'Türkiye',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'İzmir',
                  countryCode: 'TR',
                  countryName: 'Türkiye',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Ankara',
                  countryCode: 'TR',
                  countryName: 'Türkiye',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Fethiye',
                  countryCode: 'TR',
                  countryName: 'Türkiye',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Marmaris',
                  countryCode: 'TR',
                  countryName: 'Türkiye',
                  imageUrl: '',
                ),
              ],
            ),
            BuilderCountryCatalogItem(
              code: 'FR',
              name: 'Fransa',
              flagEmoji: '🇫🇷',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Paris',
                  countryCode: 'FR',
                  countryName: 'Fransa',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Lyon',
                  countryCode: 'FR',
                  countryName: 'Fransa',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Marsilya',
                  countryCode: 'FR',
                  countryName: 'Fransa',
                  imageUrl: '',
                ),
              ],
            ),
            BuilderCountryCatalogItem(
              code: 'GB',
              name: 'İngiltere',
              flagEmoji: '🇬🇧',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Londra',
                  countryCode: 'GB',
                  countryName: 'İngiltere',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Manchester',
                  countryCode: 'GB',
                  countryName: 'İngiltere',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'York',
                  countryCode: 'GB',
                  countryName: 'İngiltere',
                  imageUrl: '',
                ),
              ],
            ),
            BuilderCountryCatalogItem(
              code: 'IT',
              name: 'İtalya',
              flagEmoji: '🇮🇹',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Roma',
                  countryCode: 'IT',
                  countryName: 'İtalya',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Floransa',
                  countryCode: 'IT',
                  countryName: 'İtalya',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Venedik',
                  countryCode: 'IT',
                  countryName: 'İtalya',
                  imageUrl: '',
                ),
              ],
            ),
            BuilderCountryCatalogItem(
              code: 'BE',
              name: 'Belçika',
              flagEmoji: '🇧🇪',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Brugge',
                  countryCode: 'BE',
                  countryName: 'Belçika',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Brüksel',
                  countryCode: 'BE',
                  countryName: 'Belçika',
                  imageUrl: '',
                ),
              ],
            ),
            BuilderCountryCatalogItem(
              code: 'NL',
              name: 'Hollanda',
              flagEmoji: '🇳🇱',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Amsterdam',
                  countryCode: 'NL',
                  countryName: 'Hollanda',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Rotterdam',
                  countryCode: 'NL',
                  countryName: 'Hollanda',
                  imageUrl: '',
                ),
              ],
            ),
          ],
        ),

        // 1.2 DOĞU AVRUPA
        BuilderSubRegionCatalogItem(
          id: 'eastern_europe',
          name: 'Doğu Avrupa',
          imageUrl:
              'https://images.unsplash.com/photo-1541849546-216549ae216d?auto=format&fit=crop&w=700&q=80',
          countries: [
            BuilderCountryCatalogItem(
              code: 'CZ',
              name: 'Çekya',
              flagEmoji: '🇨🇿',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Prag',
                  countryCode: 'CZ',
                  countryName: 'Çekya',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Cesky Krumlov',
                  countryCode: 'CZ',
                  countryName: 'Çekya',
                  imageUrl: '',
                ),
              ],
            ),
            BuilderCountryCatalogItem(
              code: 'HU',
              name: 'Macaristan',
              flagEmoji: '🇭🇺',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Budapeşte',
                  countryCode: 'HU',
                  countryName: 'Macaristan',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Estergon',
                  countryCode: 'HU',
                  countryName: 'Macaristan',
                  imageUrl: '',
                ),
              ],
            ),
            BuilderCountryCatalogItem(
              code: 'PL',
              name: 'Polonya',
              flagEmoji: '🇵🇱',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Krakov',
                  countryCode: 'PL',
                  countryName: 'Polonya',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Varşova',
                  countryCode: 'PL',
                  countryName: 'Polonya',
                  imageUrl: '',
                ),
              ],
            ),
          ],
        ),

        // 1.3 İSKANDİNAVYA
        BuilderSubRegionCatalogItem(
          id: 'scandinavia',
          name: 'İskandinavya',
          imageUrl:
              'https://images.unsplash.com/photo-1509356843151-3e7d96241e11?auto=format&fit=crop&w=700&q=80',
          countries: [
            BuilderCountryCatalogItem(
              code: 'NO',
              name: 'Norveç',
              flagEmoji: '🇳🇴',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Oslo',
                  countryCode: 'NO',
                  countryName: 'Norveç',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Bergen',
                  countryCode: 'NO',
                  countryName: 'Norveç',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Tromsø',
                  countryCode: 'NO',
                  countryName: 'Norveç',
                  imageUrl: '',
                ),
              ],
            ),
            BuilderCountryCatalogItem(
              code: 'SE',
              name: 'İsveç',
              flagEmoji: '🇸🇪',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Stockholm',
                  countryCode: 'SE',
                  countryName: 'İsveç',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Göteborg',
                  countryCode: 'SE',
                  countryName: 'İsveç',
                  imageUrl: '',
                ),
              ],
            ),
          ],
        ),
      ],
    ),

    // 2. ASYA
    BuilderContinentCatalogItem(
      id: 'asia',
      name: 'Asya',
      imageUrl:
          'https://images.unsplash.com/photo-1493976040374-85c8e12f0c0e?auto=format&fit=crop&w=700&q=80',
      subRegions: [
        BuilderSubRegionCatalogItem(
          id: 'east_asia',
          name: 'Doğu Asya',
          imageUrl:
              'https://images.unsplash.com/photo-1503899036084-c55cdd92da26?auto=format&fit=crop&w=700&q=80',
          countries: [
            BuilderCountryCatalogItem(
              code: 'JP',
              name: 'Japonya',
              flagEmoji: '🇯🇵',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Tokyo',
                  countryCode: 'JP',
                  countryName: 'Japonya',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Kyoto',
                  countryCode: 'JP',
                  countryName: 'Japonya',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Osaka',
                  countryCode: 'JP',
                  countryName: 'Japonya',
                  imageUrl: '',
                ),
              ],
            ),
            BuilderCountryCatalogItem(
              code: 'RU',
              name: 'Rusya',
              flagEmoji: '🇷🇺',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Moskova',
                  countryCode: 'RU',
                  countryName: 'Rusya',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'St. Petersburg',
                  countryCode: 'RU',
                  countryName: 'Rusya',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Kazan',
                  countryCode: 'RU',
                  countryName: 'Rusya',
                  imageUrl: '',
                ),
              ],
            ),
          ],
        ),
        BuilderSubRegionCatalogItem(
          id: 'southeast_asia',
          name: 'Güneydoğu Asya',
          imageUrl:
              'https://images.unsplash.com/photo-1552465011-b4e21bf6e79a?auto=format&fit=crop&w=700&q=80',
          countries: [
            BuilderCountryCatalogItem(
              code: 'TH',
              name: 'Tayland',
              flagEmoji: '🇹🇭',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Phuket',
                  countryCode: 'TH',
                  countryName: 'Tayland',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Bangkok',
                  countryCode: 'TH',
                  countryName: 'Tayland',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Chiang Mai',
                  countryCode: 'TH',
                  countryName: 'Tayland',
                  imageUrl: '',
                ),
              ],
            ),
          ],
        ),
      ],
    ),

    // 3. AFRİKA
    BuilderContinentCatalogItem(
      id: 'africa',
      name: 'Afrika',
      imageUrl:
          'https://images.unsplash.com/photo-1539020140153-e479b8c22e70?auto=format&fit=crop&w=700&q=80',
      subRegions: [
        BuilderSubRegionCatalogItem(
          id: 'north_africa',
          name: 'Kuzey Afrika',
          imageUrl:
              'https://images.unsplash.com/photo-1539020140153-e479b8c22e70?auto=format&fit=crop&w=700&q=80',
          countries: [
            BuilderCountryCatalogItem(
              code: 'MA',
              name: 'Fas',
              flagEmoji: '🇲🇦',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Marakeş',
                  countryCode: 'MA',
                  countryName: 'Fas',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Kazablanka',
                  countryCode: 'MA',
                  countryName: 'Fas',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Şafşavan',
                  countryCode: 'MA',
                  countryName: 'Fas',
                  imageUrl: '',
                ),
              ],
            ),
          ],
        ),
        BuilderSubRegionCatalogItem(
          id: 'south_africa_region',
          name: 'Güney Afrika',
          imageUrl:
              'https://images.unsplash.com/photo-1580060839134-75a5edca2e99?auto=format&fit=crop&w=700&q=80',
          countries: [
            BuilderCountryCatalogItem(
              code: 'ZA',
              name: 'Güney Afrika',
              flagEmoji: '🇿🇦',
              hemisphere: GeographyHemisphere.southern,
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Cape Town',
                  countryCode: 'ZA',
                  countryName: 'Güney Afrika',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Johannesburg',
                  countryCode: 'ZA',
                  countryName: 'Güney Afrika',
                  imageUrl: '',
                ),
              ],
            ),
          ],
        ),
      ],
    ),

    // 4. KUZEY AMERİKA
    BuilderContinentCatalogItem(
      id: 'north_america',
      name: 'Kuzey Amerika',
      imageUrl:
          'https://images.unsplash.com/photo-1485738422979-f5c462d49f74?auto=format&fit=crop&w=700&q=80',
      subRegions: [
        BuilderSubRegionCatalogItem(
          id: 'usa_canada',
          name: 'ABD & Kanada',
          imageUrl:
              'https://images.unsplash.com/photo-1485738422979-f5c462d49f74?auto=format&fit=crop&w=700&q=80',
          countries: [
            BuilderCountryCatalogItem(
              code: 'US',
              name: 'ABD',
              flagEmoji: '🇺🇸',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'New York',
                  countryCode: 'US',
                  countryName: 'ABD',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'San Francisco',
                  countryCode: 'US',
                  countryName: 'ABD',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Los Angeles',
                  countryCode: 'US',
                  countryName: 'ABD',
                  imageUrl: '',
                ),
              ],
            ),
            BuilderCountryCatalogItem(
              code: 'CA',
              name: 'Kanada',
              flagEmoji: '🇨🇦',
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Toronto',
                  countryCode: 'CA',
                  countryName: 'Kanada',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Vancouver',
                  countryCode: 'CA',
                  countryName: 'Kanada',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Montreal',
                  countryCode: 'CA',
                  countryName: 'Kanada',
                  imageUrl: '',
                ),
              ],
            ),
          ],
        ),
      ],
    ),

    // 5. OKYANUSYA
    BuilderContinentCatalogItem(
      id: 'oceania',
      name: 'Okyanusya',
      imageUrl:
          'https://images.unsplash.com/photo-1506973035872-a4ec16b8e8d9?auto=format&fit=crop&w=700&q=80',
      subRegions: [
        BuilderSubRegionCatalogItem(
          id: 'australia_nz',
          name: 'Avustralya & Yeni Zelanda',
          imageUrl:
              'https://images.unsplash.com/photo-1506973035872-a4ec16b8e8d9?auto=format&fit=crop&w=700&q=80',
          countries: [
            BuilderCountryCatalogItem(
              code: 'AU',
              name: 'Avustralya',
              flagEmoji: '🇦🇺',
              hemisphere: GeographyHemisphere.southern,
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Sidney',
                  countryCode: 'AU',
                  countryName: 'Avustralya',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Melbourne',
                  countryCode: 'AU',
                  countryName: 'Avustralya',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Brisbane',
                  countryCode: 'AU',
                  countryName: 'Avustralya',
                  imageUrl: '',
                ),
              ],
            ),
            BuilderCountryCatalogItem(
              code: 'NZ',
              name: 'Yeni Zelanda',
              flagEmoji: '🇳🇿',
              hemisphere: GeographyHemisphere.southern,
              imageUrl: '',
              cities: [
                BuilderCityCatalogItem(
                  name: 'Queenstown',
                  countryCode: 'NZ',
                  countryName: 'Yeni Zelanda',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Auckland',
                  countryCode: 'NZ',
                  countryName: 'Yeni Zelanda',
                  imageUrl: '',
                ),
                BuilderCityCatalogItem(
                  name: 'Wellington',
                  countryCode: 'NZ',
                  countryName: 'Yeni Zelanda',
                  imageUrl: '',
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ];

  static String cityKey(String countryCode, String cityName) =>
      '$countryCode:$cityName';

  static String _canonicalContinentId(ContinentFilter filter, String rawCode) {
    switch (filter) {
      case ContinentFilter.europe:
        return 'europe';
      case ContinentFilter.asia:
        return 'asia';
      case ContinentFilter.africa:
        return 'africa';
      case ContinentFilter.northAmerica:
        return 'north_america';
      case ContinentFilter.southAmerica:
        return 'south_america';
      case ContinentFilter.oceania:
        return 'oceania';
      case ContinentFilter.global:
        return rawCode.trim().toLowerCase();
    }
  }

  static String _sanitizeLocationImageUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      return '';
    }
    if (trimmed.toLowerCase().contains('images.unsplash.com')) {
      return '';
    }
    return trimmed;
  }

  static BuilderCountryCatalogItem _mapCountryNodeToBuilder(
    GeographyCountryNode country,
    String lang,
  ) {
    final countryName = country.localizedName(lang).isNotEmpty
        ? country.localizedName(lang)
        : country.name;
    final mappedCities = country.cities.map((city) {
      final cityName = city.localizedName(lang).isNotEmpty
          ? city.localizedName(lang)
          : city.name;
      return BuilderCityCatalogItem(
        name: cityName,
        countryCode: country.code,
        countryName: countryName,
        imageUrl: _sanitizeLocationImageUrl(city.imageUrl),
      );
    }).toList(growable: false);

    var resolvedCountryImage = _sanitizeLocationImageUrl(country.imageUrl);
    if (resolvedCountryImage.isEmpty) {
      for (final city in mappedCities) {
        if (city.imageUrl.trim().isNotEmpty) {
          resolvedCountryImage = city.imageUrl;
          break;
        }
      }
    }

    return BuilderCountryCatalogItem(
      code: country.code,
      name: countryName,
      flagEmoji: country.flagEmoji,
      imageUrl: resolvedCountryImage,
      hemisphere: country.hemisphere,
      currencyCode: country.currencyCode,
      currencySymbol: country.currencySymbol,
      currencyNameTr: country.currencyNameTr,
      cities: mappedCities,
    );
  }

  /// Statik `continentsCatalog` ülkelerine O(1) kod erişimi için önbellek haritası
  static final Map<String, BuilderCountryCatalogItem> _staticCountriesByCode =
      Map<String, BuilderCountryCatalogItem>.unmodifiable(
    <String, BuilderCountryCatalogItem>{
      for (final continent in continentsCatalog)
        for (final subRegion in continent.subRegions)
          for (final country in subRegion.countries)
            country.code.toUpperCase(): country,
    },
  );

  /// Statik katalogdan ülke koduna göre O(1) fallback ülke erişimi
  static BuilderCountryCatalogItem? findStaticCountryByCode(String code) =>
      _staticCountriesByCode[code.trim().toUpperCase()];

  List<BuilderContinentCatalogItem>? _cachedActiveCatalog;
  Map<
      String,
      ({
        BuilderContinentCatalogItem continent,
        BuilderSubRegionCatalogItem subRegion,
        BuilderCountryCatalogItem country,
      })>? _cachedCountryLocationsByCode;
  GeographyTreeResponse? _cachedGeographyTreeRef;
  String? _cachedGeographyLang;
  bool _cachedGeographyLoaded = false;
  int _cachedGeographyContinentsLength = -1;

  List<BuilderCountryCatalogItem>? _cachedDisplayedCountries;
  List<BuilderContinentCatalogItem>? _cachedDisplayedCountriesCatalogRef;
  String? _cachedDisplayedCountriesFilterSig;

  void _invalidateCatalogCache() {
    _cachedActiveCatalog = null;
    _cachedCountryLocationsByCode = null;
    _cachedGeographyTreeRef = null;
    _cachedGeographyLang = null;
    _cachedGeographyLoaded = false;
    _cachedGeographyContinentsLength = -1;
    _cachedDisplayedCountries = null;
    _cachedDisplayedCountriesCatalogRef = null;
    _cachedDisplayedCountriesFilterSig = null;
  }

  bool _isCatalogCacheValid() {
    if (_cachedActiveCatalog == null || _cachedCountryLocationsByCode == null) {
      return false;
    }
    final store = _geographyStore;
    if (store == null || !store.hasLoaded || store.continents.isEmpty) {
      return !_cachedGeographyLoaded;
    }
    return _cachedGeographyLoaded &&
        identical(store.tree, _cachedGeographyTreeRef) &&
        store.lang == _cachedGeographyLang &&
        store.continents.length == _cachedGeographyContinentsLength;
  }

  void _ensureCatalogCache() {
    if (_isCatalogCacheValid()) return;

    final store = _geographyStore;
    final List<BuilderContinentCatalogItem> catalog;
    if (store == null || !store.hasLoaded || store.continents.isEmpty) {
      catalog = continentsCatalog;
      _cachedGeographyLoaded = false;
      _cachedGeographyTreeRef = null;
      _cachedGeographyLang = null;
      _cachedGeographyContinentsLength = -1;
    } else {
      final lang = store.lang;
      catalog = List<BuilderContinentCatalogItem>.unmodifiable(
        store.continents.map((continentNode) {
          final continentId = _canonicalContinentId(
            continentNode.continentFilter,
            continentNode.code,
          );
          final continentName = continentNode.localizedName(lang).isNotEmpty
              ? continentNode.localizedName(lang)
              : continentNode.name;

          final countriesByCode = <String, GeographyCountryNode>{
            for (final country in continentNode.countries)
              country.code.toUpperCase(): country,
          };
          final assignedCodes = <String>{};

          final subRegions = <BuilderSubRegionCatalogItem>[];
          for (final regionNode in continentNode.regions) {
            final regionId =
                regionNode.id.isNotEmpty ? regionNode.id : regionNode.code;
            final regionName = regionNode.localizedName(lang).isNotEmpty
                ? regionNode.localizedName(lang)
                : regionNode.name;
            final regionCountries = <BuilderCountryCatalogItem>[];
            for (final rawCode in regionNode.countryCodes) {
              final upperCode = rawCode.trim().toUpperCase();
              final countryNode = countriesByCode[upperCode];
              if (countryNode != null) {
                assignedCodes.add(upperCode);
                regionCountries
                    .add(_mapCountryNodeToBuilder(countryNode, lang));
              }
            }
            subRegions.add(
              BuilderSubRegionCatalogItem(
                id: regionId,
                name: regionName,
                imageUrl: regionNode.imageUrl,
                countries: regionCountries,
              ),
            );
          }

          final unassignedCountries = continentNode.countries
              .where((c) => !assignedCodes.contains(c.code.toUpperCase()))
              .map((c) => _mapCountryNodeToBuilder(c, lang))
              .toList(growable: false);
          if (unassignedCountries.isNotEmpty) {
            subRegions.add(
              BuilderSubRegionCatalogItem(
                id: continentNode.regions.isEmpty
                    ? '${continentId}_all'
                    : '${continentId}_other',
                name: continentNode.regions.isEmpty ? continentName : 'Diğer',
                imageUrl: continentNode.imageUrl,
                countries: unassignedCountries,
              ),
            );
          }

          return BuilderContinentCatalogItem(
            id: continentId,
            name: continentName,
            imageUrl: continentNode.imageUrl,
            subRegions: subRegions,
          );
        }),
      );
      _cachedGeographyLoaded = true;
      _cachedGeographyTreeRef = store.tree;
      _cachedGeographyLang = lang;
      _cachedGeographyContinentsLength = store.continents.length;
    }

    final locationIndex = <String,
        ({
          BuilderContinentCatalogItem continent,
          BuilderSubRegionCatalogItem subRegion,
          BuilderCountryCatalogItem country,
        })>{};
    for (final continent in catalog) {
      for (final subRegion in continent.subRegions) {
        for (final country in subRegion.countries) {
          locationIndex.putIfAbsent(
            country.code,
            () => (
              continent: continent,
              subRegion: subRegion,
              country: country,
            ),
          );
        }
      }
    }

    _cachedActiveCatalog = catalog;
    _cachedCountryLocationsByCode = locationIndex;
    _cachedDisplayedCountries = null;
    _cachedDisplayedCountriesCatalogRef = null;
    _cachedDisplayedCountriesFilterSig = null;
  }

  /// Yüklü `GeographyStore` varsa DB coğrafya ağacını, aksi halde statik kataloğu döndürür.
  /// Sonuç önbelleklenir ve yalnızca `GeographyStore` verisi/dili değiştiğinde yeniden üretilir.
  @protected
  List<BuilderContinentCatalogItem> get activeContinentsCatalog {
    _ensureCatalogCache();
    return _cachedActiveCatalog!;
  }

  /// Aktif seçili kıta objesi (Null ise tüm dünyayı listeler)
  BuilderContinentCatalogItem? get activeContinent {
    if (_activeContinentId == null) return null;
    for (final c in activeContinentsCatalog) {
      if (c.id == _activeContinentId) return c;
    }
    return null;
  }

  /// Aktif seçili alt bölge objesi
  BuilderSubRegionCatalogItem? get activeSubRegion {
    final cont = activeContinent;
    if (cont == null || _activeSubRegionId == null) return null;
    for (final sr in cont.subRegions) {
      if (sr.id == _activeSubRegionId) return sr;
    }
    return null;
  }

  /// Seçili kıtanın alt bölgeleri (Batı Avrupa, Doğu Avrupa, İskandinavya...)
  List<BuilderSubRegionCatalogItem> get currentSubRegions {
    final cont = activeContinent;
    if (cont == null) return const [];
    return cont.subRegions;
  }

  /// Herhangi bir filtre (kıta, bölge veya arama metni) aktif mi?
  bool get hasActiveFilter =>
      _activeContinentId != null ||
      _activeSubRegionId != null ||
      _searchFilterQuery.isNotEmpty;

  /// Kıta çipine tıklandığında:
  /// Tekrar aynı kıtaya basılırsa kaldırılır (toggle). Farklı kıta seçilirse alt bölge null yapılır.
  void selectContinent(String? continentId) {
    if (_activeContinentId == continentId) {
      _activeContinentId = null;
      _activeSubRegionId = null;
    } else {
      _activeContinentId = continentId;
      _activeSubRegionId = null;
    }
    notifyListeners();
  }

  /// Kıta filtresini kaldırır
  void clearContinentFilter() {
    _activeContinentId = null;
    _activeSubRegionId = null;
    notifyListeners();
  }

  /// Alt bölge çipine tıklandığında:
  /// Tekrar tıklanırsa kaldırılır (toggle).
  void selectSubRegion(String? subRegionId) {
    if (_activeSubRegionId == subRegionId) {
      _activeSubRegionId = null;
    } else {
      _activeSubRegionId = subRegionId;
    }
    notifyListeners();
  }

  /// Alt bölge filtresini kaldırır
  void clearSubRegionFilter() {
    _activeSubRegionId = null;
    notifyListeners();
  }

  /// Arama kutusu metnini günceller
  void updateSearchFilterQuery(String query) {
    _searchFilterQuery = _normalizeTr(query);
    notifyListeners();
  }

  /// Arama filtresini temizler
  void clearSearchFilter() {
    _searchFilterQuery = '';
    notifyListeners();
  }

  /// Tüm görüntüleme filtrelerini sıfırlar (kullanıcının seçtiği rota ülke/şehirlerine dokunmaz)
  void clearAllFilters() {
    _activeContinentId = null;
    _activeSubRegionId = null;
    _searchFilterQuery = '';
    _filterPills.clear();
    notifyListeners();
  }

  // ===========================================================================
  // ÇOKLU SEÇİMLİ KADEMELİ KONUM FİLTRESİ (AIRBNB CLICK-FOCUS) & MANUEL ARAMA
  // ===========================================================================

  /// Kıta ID → Backend API kodu dönüşümü (`'europe' -> 'EUROPE'`, vb.)
  static String _continentIdToApiCode(String continentId) {
    switch (continentId.trim().toLowerCase()) {
      case 'europe':
        return 'EUROPE';
      case 'asia':
        return 'ASIA';
      case 'africa':
        return 'AFRICA';
      case 'north_america':
        return 'NORTH_AMERICA';
      case 'south_america':
        return 'SOUTH_AMERICA';
      case 'oceania':
        return 'OCEANIA';
      default:
        return continentId.trim().toUpperCase();
    }
  }

  static String _normalizeFilterContinentId(String rawId) {
    final trimmed = rawId.trim();
    if (trimmed.isEmpty) return '';
    final filter = ContinentFilter.fromCode(trimmed.toUpperCase());
    if (filter != ContinentFilter.global) {
      return _canonicalContinentId(filter, trimmed);
    }
    return trimmed.toLowerCase();
  }

  static String _countryCodeToFlagEmoji(String countryCode) {
    final upper = countryCode.trim().toUpperCase();
    if (upper.length != 2) return '🌍';
    final c1 = upper.codeUnitAt(0);
    final c2 = upper.codeUnitAt(1);
    if (c1 < 0x41 || c1 > 0x5A || c2 < 0x41 || c2 > 0x5A) return '🌍';
    return String.fromCharCodes(<int>[
      0x1F1E6 + (c1 - 0x41),
      0x1F1E6 + (c2 - 0x41),
    ]);
  }

  static String _formatSummaryNames(
    List<String> names, {
    int maxVisible = 2,
  }) {
    if (names.isEmpty) return '';
    if (names.length <= maxVisible) return names.join(', ');
    return '${names.take(maxVisible).join(', ')} +${names.length - maxVisible}';
  }

  /// `Seçimleriniz` akordiyon başlığındaki seçili şehir özeti formatlayıcısı:
  /// 1 şehir → `İstanbul`, 2 şehir → `İstanbul, İzmir`,
  /// 3 şehir → `İstanbul, İzmir, Ankara`, 5 şehir → `İstanbul, İzmir, Ankara +2`.
  static String formatSelectedCitiesSummary(
    List<BuilderCityCatalogItem> cities, {
    int maxVisible = 3,
  }) {
    final names = cities
        .map((c) => c.name.trim())
        .where((n) => n.isNotEmpty)
        .toList(growable: false);
    return _formatSummaryNames(names, maxVisible: maxVisible);
  }

  /// Kademeli ön koşul kilidi: Bölge seçimi için en az 1 kıta seçili olmalıdır.
  bool get canSelectFilterRegions => _selectedFilterContinentIds.isNotEmpty;

  /// Kademeli ön koşul kilidi: Ülke seçimi için en az 1 kıta ve 1 bölge seçili olmalıdır.
  bool get canSelectFilterCountries =>
      _selectedFilterContinentIds.isNotEmpty &&
      _selectedFilterRegionIds.isNotEmpty;

  /// 3 kademeli filtrenin (Kıtalar, Bölgeler, Ülkeler) tamamı seçili mi?
  bool get areAllCascadingFiltersSelected =>
      _selectedFilterContinentIds.isNotEmpty &&
      _selectedFilterRegionIds.isNotEmpty &&
      _selectedFilterCountryCodes.isNotEmpty;

  /// Alttaki bağımsız "Ülkeler ve Şehirler" bölümünün görünürlük koşulu:
  /// Yalnızca manuel arama aktifken veya 3 kademeli filtrenin tamamı işaretliyken görünür.
  bool get shouldShowCountryCitiesResults =>
      isManualLocationSearchActive || areAllCascadingFiltersSelected;

  /// Çoklu seçimli kıta dropdown seçenekleri.
  List<BuilderContinentCatalogItem> get availableFilterContinents =>
      activeContinentsCatalog;

  List<String> _selectedFilterContinentApiCodes() {
    return _selectedFilterContinentIds
        .map(_continentIdToApiCode)
        .where((c) => c.isNotEmpty)
        .toList(growable: false);
  }

  String _resolveContinentDisplayName(String continentId) {
    final normalized = _normalizeFilterContinentId(continentId);
    for (final c in activeContinentsCatalog) {
      if (c.id == normalized) return c.name;
    }
    for (final c in continentsCatalog) {
      if (c.id == normalized) return c.name;
    }
    return GeographyStore.continentDisplayName(_mapContinentId(normalized));
  }

  String getFilterContinentDisplayName(String continentId) =>
      _resolveContinentDisplayName(continentId);

  String getFilterRegionDisplayName(String regionId) {
    for (final group in groupedAvailableFilterRegions) {
      for (final r in group.regions) {
        if (r.id == regionId) return r.name;
      }
    }
    final cached = _knownRegionNameById[regionId];
    if (cached != null && cached.isNotEmpty) return cached;
    for (final c in activeContinentsCatalog) {
      for (final sr in c.subRegions) {
        if (sr.id == regionId) return sr.name;
      }
    }
    return regionId;
  }

  ({String code, String name, String flagEmoji}) getFilterCountryDisplayMeta(
    String countryCode,
  ) {
    final upper = countryCode.trim().toUpperCase();
    final meta = _resolveCountryMeta(upper);
    return (code: upper, name: meta.name, flagEmoji: meta.flagEmoji);
  }

  ({String name, String flagEmoji}) _resolveCountryMeta(
    String countryCode, {
    String? fallbackName,
  }) {
    final upper = countryCode.trim().toUpperCase();
    _ensureCatalogCache();
    final catalogCountry = _cachedCountryLocationsByCode?[upper]?.country;
    if (catalogCountry != null) {
      return (
        name: catalogCountry.name,
        flagEmoji: catalogCountry.flagEmoji.isNotEmpty
            ? catalogCountry.flagEmoji
            : _countryCodeToFlagEmoji(upper),
      );
    }
    final knownCountry = _knownCountriesByCode[upper];
    if (knownCountry != null) {
      return (
        name: knownCountry.name,
        flagEmoji: knownCountry.flagEmoji.isNotEmpty
            ? knownCountry.flagEmoji
            : _countryCodeToFlagEmoji(upper),
      );
    }
    final store = _geographyStore;
    final storeCountry = store?.findCountry(upper);
    if (storeCountry != null) {
      final localized = storeCountry.localizedName(store!.lang);
      return (
        name: localized.isNotEmpty ? localized : storeCountry.name,
        flagEmoji: storeCountry.flagEmoji.isNotEmpty
            ? storeCountry.flagEmoji
            : _countryCodeToFlagEmoji(upper),
      );
    }
    final staticCountry = _staticCountriesByCode[upper];
    if (staticCountry != null) {
      return (
        name: staticCountry.name,
        flagEmoji: staticCountry.flagEmoji.isNotEmpty
            ? staticCountry.flagEmoji
            : _countryCodeToFlagEmoji(upper),
      );
    }
    final cachedMeta = _knownCountryMetaByCode[upper];
    if (cachedMeta != null) {
      return cachedMeta;
    }
    final resolvedName = (fallbackName != null && fallbackName.trim().isNotEmpty)
        ? fallbackName.trim()
        : upper;
    return (
      name: resolvedName,
      flagEmoji: _countryCodeToFlagEmoji(upper),
    );
  }

  BuilderCityCatalogItem _resolveCityItemForKey(
    String countryCode,
    String cityName,
  ) {
    final upper = countryCode.trim().toUpperCase();
    final key = cityKey(upper, cityName);
    final cachedCity = _knownCitiesByKey[key];
    if (cachedCity != null) return cachedCity;

    final normTarget = _normalizeTr(cityName);
    _ensureCatalogCache();
    final catalogCountry = _cachedCountryLocationsByCode?[upper]?.country;
    if (catalogCountry != null) {
      for (final city in catalogCountry.cities) {
        if (_normalizeTr(city.name) == normTarget) return city;
      }
    }
    final knownCountry = _knownCountriesByCode[upper];
    if (knownCountry != null) {
      for (final city in knownCountry.cities) {
        if (_normalizeTr(city.name) == normTarget) return city;
      }
    }
    final staticCountry = _staticCountriesByCode[upper];
    if (staticCountry != null) {
      for (final city in staticCountry.cities) {
        if (_normalizeTr(city.name) == normTarget) return city;
      }
    }
    final meta = _resolveCountryMeta(upper);
    return BuilderCityCatalogItem(
      name: cityName,
      countryCode: upper,
      countryName: meta.name,
      imageUrl: '',
    );
  }

  List<BuilderCountryCatalogItem> _resolveKnownCountriesForCodes(
    List<String> countryCodes,
  ) {
    if (countryCodes.isEmpty) return const <BuilderCountryCatalogItem>[];
    _ensureCatalogCache();
    final countries = <BuilderCountryCatalogItem>[];
    final seen = <String>{};
    for (final rawCode in countryCodes) {
      final upper = rawCode.trim().toUpperCase();
      if (upper.isEmpty || !seen.add(upper)) continue;
      final found = _cachedCountryLocationsByCode?[upper]?.country ??
          _knownCountriesByCode[upper] ??
          _staticCountriesByCode[upper];
      if (found != null) {
        countries.add(found);
      }
    }
    return List<BuilderCountryCatalogItem>.unmodifiable(countries);
  }

  void _cacheKnownCountry(
    BuilderCountryCatalogItem country, {
    Iterable<String> regionIds = const <String>[],
  }) {
    final upper = country.code.trim().toUpperCase();
    if (upper.isEmpty) return;
    _knownCountriesByCode[upper] = country;
    _knownCountryMetaByCode[upper] = (
      name: country.name,
      flagEmoji: country.flagEmoji.isNotEmpty
          ? country.flagEmoji
          : _countryCodeToFlagEmoji(upper),
    );
    for (final city in country.cities) {
      _knownCitiesByKey[cityKey(upper, city.name)] = city;
    }
    if (regionIds.isNotEmpty) {
      final set = _knownCountryRegionsByCode.putIfAbsent(
        upper,
        () => <String>{},
      );
      for (final rId in regionIds) {
        final trimmed = rId.trim();
        if (trimmed.isNotEmpty) set.add(trimmed);
      }
    }
  }

  String? _resolveContinentIdForRegion(String regionId) {
    final trimmed = regionId.trim();
    if (trimmed.isEmpty) return null;

    final remoteResponse = _remoteFilterRegionsResponse;
    if (remoteResponse != null) {
      for (final group in remoteResponse.grouped) {
        for (final r in group.regions) {
          final rId = r.id.isNotEmpty ? r.id : r.code;
          if (rId == trimmed || r.code == trimmed) {
            return _canonicalContinentId(
              group.continentFilter,
              group.continentCode,
            );
          }
        }
      }
      for (final r in remoteResponse.regions) {
        final rId = r.id.isNotEmpty ? r.id : r.code;
        if (rId == trimmed || r.code == trimmed) {
          return _canonicalContinentId(r.continentFilter, r.continentCode);
        }
      }
    }

    final cached = _knownRegionContinentById[trimmed];
    if (cached != null && cached.isNotEmpty) return cached;

    for (final continent in activeContinentsCatalog) {
      for (final subRegion in continent.subRegions) {
        if (subRegion.id == trimmed) {
          return continent.id;
        }
      }
    }
    return null;
  }

  bool _countryBelongsToSelectedRegions(String countryCode) {
    if (_selectedFilterRegionIds.isEmpty) return false;
    final upper = countryCode.trim().toUpperCase();

    for (final group in groupedAvailableFilterCountries) {
      if (!_selectedFilterRegionIds.contains(group.regionId)) continue;
      if (group.countries.any((c) => c.code.toUpperCase() == upper)) {
        return true;
      }
    }

    final knownRegions = _knownCountryRegionsByCode[upper];
    if (knownRegions != null &&
        knownRegions.any(_selectedFilterRegionIds.contains)) {
      return true;
    }

    for (final continent in activeContinentsCatalog) {
      if (!_selectedFilterContinentIds.contains(continent.id)) continue;
      for (final sr in continent.subRegions) {
        if (!_selectedFilterRegionIds.contains(sr.id)) continue;
        if (sr.countries.any((c) => c.code.toUpperCase() == upper)) {
          return true;
        }
      }
    }
    return false;
  }

  /// Yalnızca `selectedFilterContinentIds` içindeki kıtaların bölgelerini kıta
  /// bazında gruplanmış olarak döndürür (seçilmeyen kıtadaki bölgeler ASLA bulunmaz).
  List<({
    String continentId,
    String continentName,
    List<BuilderSubRegionCatalogItem> regions,
  })> get groupedAvailableFilterRegions {
    if (_selectedFilterContinentIds.isEmpty) {
      return const [];
    }

    final lang = _geographyStore?.lang ?? 'tr';
    final remoteGroupsByContinentId = <String, GeographyRegionsGroup>{};
    final remoteResponse = _remoteFilterRegionsResponse;
    if (remoteResponse != null) {
      if (remoteResponse.grouped.isNotEmpty) {
        for (final group in remoteResponse.grouped) {
          final cid = _canonicalContinentId(
            group.continentFilter,
            group.continentCode,
          );
          if (_selectedFilterContinentIds.contains(cid) &&
              group.regions.isNotEmpty) {
            remoteGroupsByContinentId[cid] = group;
          }
        }
      } else if (remoteResponse.regions.isNotEmpty) {
        final byCid = <String, List<GeographyRegionNode>>{};
        final namesByCid = <String, String>{};
        for (final region in remoteResponse.regions) {
          final cid = _canonicalContinentId(
            region.continentFilter,
            region.continentCode,
          );
          if (!_selectedFilterContinentIds.contains(cid)) continue;
          byCid.putIfAbsent(cid, () => <GeographyRegionNode>[]).add(region);
          if (region.continentName.isNotEmpty) {
            namesByCid[cid] = region.continentName;
          }
        }
        for (final entry in byCid.entries) {
          remoteGroupsByContinentId[entry.key] = GeographyRegionsGroup(
            continentCode: _continentIdToApiCode(entry.key),
            continentName:
                namesByCid[entry.key] ?? _resolveContinentDisplayName(entry.key),
            regions: entry.value,
          );
        }
      }
    }

    final orderedContinentIds = <String>[
      for (final c in activeContinentsCatalog)
        if (_selectedFilterContinentIds.contains(c.id)) c.id,
      for (final id in _selectedFilterContinentIds)
        if (!activeContinentsCatalog.any((c) => c.id == id)) id,
    ];

    final result = <({
      String continentId,
      String continentName,
      List<BuilderSubRegionCatalogItem> regions,
    })>[];

    for (final continentId in orderedContinentIds) {
      final remoteGroup = remoteGroupsByContinentId[continentId];
      if (remoteGroup != null && remoteGroup.regions.isNotEmpty) {
        final mappedRegions = remoteGroup.regions.map((region) {
          final rId = region.id.isNotEmpty ? region.id : region.code;
          final rName = region.localizedName(lang).isNotEmpty
              ? region.localizedName(lang)
              : region.name;
          return BuilderSubRegionCatalogItem(
            id: rId,
            name: rName,
            imageUrl: region.imageUrl,
            countries: _resolveKnownCountriesForCodes(region.countryCodes),
          );
        }).toList(growable: false);
        final continentName = remoteGroup.continentName.isNotEmpty
            ? remoteGroup.continentName
            : _resolveContinentDisplayName(continentId);
        result.add((
          continentId: continentId,
          continentName: continentName,
          regions: mappedRegions,
        ));
        continue;
      }

      BuilderContinentCatalogItem? localContinent;
      for (final c in activeContinentsCatalog) {
        if (c.id == continentId) {
          localContinent = c;
          break;
        }
      }
      if (localContinent != null && localContinent.subRegions.isNotEmpty) {
        result.add((
          continentId: localContinent.id,
          continentName: localContinent.name,
          regions: localContinent.subRegions,
        ));
      }
    }

    return List.unmodifiable(result);
  }

  /// Yalnızca `selectedFilterRegionIds` içindeki bölgelerin ülkelerini bölge
  /// bazında gruplanmış olarak döndürür.
  List<({
    String regionId,
    String regionName,
    String continentName,
    List<BuilderCountryCatalogItem> countries,
  })> get groupedAvailableFilterCountries {
    if (!canSelectFilterCountries) {
      return const [];
    }

    final lang = _geographyStore?.lang ?? 'tr';
    final remoteResponse = _remoteFilterCountriesResponse;
    final remoteGroups = remoteResponse?.grouped ?? const <GeographyCountriesGroup>[];

    GeographyCountriesGroup? findRemoteGroup(String regionId) {
      final lower = regionId.toLowerCase();
      for (final group in remoteGroups) {
        if (group.regionId == regionId ||
            group.regionCode == regionId ||
            group.regionId.toLowerCase() == lower ||
            group.regionCode.toLowerCase() == lower) {
          return group;
        }
      }
      return null;
    }

    // Seçili bölgeleri kıta/bölge sırasına göre diz
    final orderedRegions = <({
      String regionId,
      String regionName,
      String continentName,
      BuilderSubRegionCatalogItem? localSubRegion,
    })>[];
    final seenRegionIds = <String>{};

    for (final continentGroup in groupedAvailableFilterRegions) {
      for (final region in continentGroup.regions) {
        if (_selectedFilterRegionIds.contains(region.id) &&
            seenRegionIds.add(region.id)) {
          orderedRegions.add((
            regionId: region.id,
            regionName: region.name,
            continentName: continentGroup.continentName,
            localSubRegion: region,
          ));
        }
      }
    }
    for (final regionId in _selectedFilterRegionIds) {
      if (!seenRegionIds.add(regionId)) continue;
      final cid = _resolveContinentIdForRegion(regionId);
      orderedRegions.add((
        regionId: regionId,
        regionName: _knownRegionNameById[regionId] ?? regionId,
        continentName: cid != null ? _resolveContinentDisplayName(cid) : '',
        localSubRegion: null,
      ));
    }

    final result = <({
      String regionId,
      String regionName,
      String continentName,
      List<BuilderCountryCatalogItem> countries,
    })>[];

    for (final entry in orderedRegions) {
      final remoteGroup = findRemoteGroup(entry.regionId);
      if (remoteGroup != null && remoteGroup.countries.isNotEmpty) {
        final mappedCountries = remoteGroup.countries
            .map((c) => _mapCountryNodeToBuilder(c, lang))
            .toList(growable: false);
        result.add((
          regionId: entry.regionId,
          regionName: remoteGroup.regionName.isNotEmpty
              ? remoteGroup.regionName
              : entry.regionName,
          continentName: remoteGroup.continentName.isNotEmpty
              ? remoteGroup.continentName
              : entry.continentName,
          countries: mappedCountries,
        ));
        continue;
      }

      // Uzak yanıtta grouped boş ama flat countries geldiyse eşleşenleri bağla
      if (remoteResponse != null &&
          remoteResponse.grouped.isEmpty &&
          remoteResponse.countries.isNotEmpty) {
        final matchingRemoteFlat = remoteResponse.countries.where((c) {
          if (c.regionIds.isNotEmpty) {
            return c.regionIds.any(
              (r) => r.toLowerCase() == entry.regionId.toLowerCase(),
            );
          }
          return _selectedFilterRegionIds.length == 1;
        }).map((c) => _mapCountryNodeToBuilder(c, lang)).toList(growable: false);
        if (matchingRemoteFlat.isNotEmpty) {
          result.add((
            regionId: entry.regionId,
            regionName: entry.regionName,
            continentName: entry.continentName,
            countries: matchingRemoteFlat,
          ));
          continue;
        }
      }

      // Yerel katalog fallback
      List<BuilderCountryCatalogItem> localCountries =
          entry.localSubRegion?.countries ?? const <BuilderCountryCatalogItem>[];
      if (localCountries.isEmpty) {
        for (final continent in activeContinentsCatalog) {
          if (!_selectedFilterContinentIds.contains(continent.id)) continue;
          for (final sr in continent.subRegions) {
            if (sr.id == entry.regionId) {
              localCountries = sr.countries;
              break;
            }
          }
        }
      }
      if (localCountries.isNotEmpty) {
        result.add((
          regionId: entry.regionId,
          regionName: entry.regionName,
          continentName: entry.continentName,
          countries: localCountries,
        ));
      }
    }

    return List.unmodifiable(result);
  }

  bool _countryDirectlyMatchesManualQuery(
    BuilderCountryCatalogItem country,
    String normalizedQuery, {
    GeographyCountryNode? remoteNode,
  }) {
    if (_normalizeTr(country.name).contains(normalizedQuery) ||
        _normalizeTr(country.code) == normalizedQuery) {
      return true;
    }
    if (remoteNode != null &&
        remoteNode.matchesQuery(normalizedQuery, _normalizeTr)) {
      return true;
    }
    final store = _geographyStore;
    if (store != null && store.hasLoaded) {
      if (store
              .findCountry(country.code)
              ?.matchesQuery(normalizedQuery, _normalizeTr) ??
          false) {
        return true;
      }
    }
    return false;
  }

  bool _cityDirectlyMatchesManualQuery(
    BuilderCityCatalogItem city,
    String normalizedQuery, {
    GeographyCountryNode? remoteCountryNode,
  }) {
    if (_cityMatchesQuery(city, normalizedQuery)) return true;
    if (remoteCountryNode != null) {
      final normCityName = _normalizeTr(city.name);
      final lang = _geographyStore?.lang ?? 'tr';
      for (final remoteCity in remoteCountryNode.cities) {
        if (_normalizeTr(remoteCity.localizedName(lang)) == normCityName ||
            _normalizeTr(remoteCity.name) == normCityName) {
          if (remoteCity.matchesQuery(normalizedQuery, _normalizeTr)) {
            return true;
          }
        }
      }
    }
    return false;
  }

  GeographyCountryNode? _findRemoteManualCountryNode(String countryCode) {
    final response = _remoteManualSearchResponse;
    if (response == null) return null;
    final q = _normalizeTr(_manualLocationSearchQuery);
    if (_remoteManualSearchQuery != q) return null;
    final upper = countryCode.trim().toUpperCase();
    for (final node in response.countries) {
      if (node.code.toUpperCase() == upper) return node;
    }
    for (final group in response.grouped) {
      for (final node in group.countries) {
        if (node.code.toUpperCase() == upper) return node;
      }
    }
    return null;
  }

  /// Alttaki bağımsız "Ülkeler ve Şehirler" bölümü için görüntülenecek ülkeler listesi:
  /// - Manuel arama aktifse: kıta/bölge kilidi devre dışıdır; tüm dünyadan eşleşen
  ///   yerel + uzak ülke ve şehirler birleştirilir.
  /// - Manuel arama boşsa: yalnızca 3 filtrenin tamamı (`areAllCascadingFiltersSelected`)
  ///   seçiliyse `_selectedFilterCountryCodes` içindeki ülkeler döner; aksi halde boş liste döner.
  List<BuilderCountryCatalogItem> get cascadingDisplayedCountries {
    if (isManualLocationSearchActive) {
      final q = _normalizeTr(_manualLocationSearchQuery);
      final mergedByCode = <String, BuilderCountryCatalogItem>{};
      final orderedCodes = <String>[];
      final lang = _geographyStore?.lang ?? 'tr';

      // 1. Uzak manuel arama sonuçları (varsa ve güncel sorguya aitse)
      final remoteResponse = _remoteManualSearchResponse;
      if (remoteResponse != null && _remoteManualSearchQuery == q) {
        final remoteNodes = remoteResponse.countries.isNotEmpty
            ? remoteResponse.countries
            : remoteResponse.grouped
                .expand((g) => g.countries)
                .toList(growable: false);
        for (final node in remoteNodes) {
          final upper = node.code.trim().toUpperCase();
          if (upper.isEmpty) continue;
          final mapped = _mapCountryNodeToBuilder(node, lang);
          if (!mergedByCode.containsKey(upper)) {
            orderedCodes.add(upper);
          }
          mergedByCode[upper] = mapped;
        }
      }

      // 2. Yerel katalogda tüm dünyadan anında eşleşen ülkeler ve şehirler
      for (final continent in activeContinentsCatalog) {
        for (final subRegion in continent.subRegions) {
          for (final country in subRegion.countries) {
            final upper = country.code.trim().toUpperCase();
            final countryMatch = _countryDirectlyMatchesManualQuery(country, q);
            final cityMatch = country.cities.any(
              (city) => _cityDirectlyMatchesManualQuery(city, q),
            );
            if (!countryMatch && !cityMatch) continue;
            if (!mergedByCode.containsKey(upper)) {
              orderedCodes.add(upper);
              mergedByCode[upper] = country;
            }
          }
        }
      }

      return List<BuilderCountryCatalogItem>.unmodifiable(
        orderedCodes.map((code) => mergedByCode[code]!),
      );
    }

    if (!areAllCascadingFiltersSelected) {
      return const <BuilderCountryCatalogItem>[];
    }

    final seenCodes = <String>{};
    final countries = <BuilderCountryCatalogItem>[];
    for (final group in groupedAvailableFilterCountries) {
      for (final country in group.countries) {
        final upper = country.code.trim().toUpperCase();
        if (!_selectedFilterCountryCodes.contains(upper)) continue;
        if (!seenCodes.add(upper)) continue;
        countries.add(country);
      }
    }

    // Uzak manuel aramadan otomatik işaretlenip henüz yerel/bölge yanıtına düşmemiş
    // ülkeleri önbellekten (`_knownCountriesByCode` / katalog) tamamla.
    if (seenCodes.length < _selectedFilterCountryCodes.length) {
      _ensureCatalogCache();
      for (final rawCode in _selectedFilterCountryCodes) {
        final upper = rawCode.trim().toUpperCase();
        if (upper.isEmpty || !seenCodes.add(upper)) continue;
        final fallbackCountry = _knownCountriesByCode[upper] ??
            _cachedCountryLocationsByCode?[upper]?.country ??
            _staticCountriesByCode[upper];
        if (fallbackCountry != null) {
          countries.add(fallbackCountry);
        }
      }
    }

    return List<BuilderCountryCatalogItem>.unmodifiable(countries);
  }

  /// Yeni konum filtresinde tek bir ülke banner'ının altında gösterilecek şehirler:
  /// - Manuel arama aktifken ülke adı eşleştiyse tüm şehirler, yalnızca şehir adı
  ///   eşleştiyse eşleşen şehirler döner (uzak fuzzy eşleşmelerde boş kalmaz).
  /// - Kademeli modda ülkenin tüm şehirleri döner.
  List<BuilderCityCatalogItem> getCascadingDisplayedCitiesForCountry(
    BuilderCountryCatalogItem country,
  ) {
    if (!isManualLocationSearchActive) {
      return country.cities;
    }
    final q = _normalizeTr(_manualLocationSearchQuery);
    final remoteNode = _findRemoteManualCountryNode(country.code);
    if (_countryDirectlyMatchesManualQuery(
      country,
      q,
      remoteNode: remoteNode,
    )) {
      return country.cities;
    }
    final matchingCities = country.cities
        .where(
          (city) => _cityDirectlyMatchesManualQuery(
            city,
            q,
            remoteCountryNode: remoteNode,
          ),
        )
        .toList(growable: false);
    if (matchingCities.isNotEmpty) {
      return matchingCities;
    }
    // Uzak trigram/fuzzy eşleşmede yerel alt-dize yakalamasa da backend'in döndüğü şehirleri koru
    if (remoteNode != null) {
      return country.cities;
    }
    return const <BuilderCityCatalogItem>[];
  }

  void _pruneInvalidFilterRegionsAndCountries() {
    if (_selectedFilterContinentIds.isEmpty) {
      _selectedFilterRegionIds.clear();
      _selectedFilterCountryCodes.clear();
      return;
    }

    final validRegionIds = <String>{
      for (final group in groupedAvailableFilterRegions)
        for (final r in group.regions) r.id,
    };

    _selectedFilterRegionIds.removeWhere((regionId) {
      if (validRegionIds.contains(regionId)) return false;
      final continentId = _resolveContinentIdForRegion(regionId);
      return continentId == null ||
          !_selectedFilterContinentIds.contains(continentId);
    });

    _pruneInvalidFilterCountries();
  }

  void _pruneInvalidFilterCountries() {
    if (_selectedFilterContinentIds.isEmpty || _selectedFilterRegionIds.isEmpty) {
      _selectedFilterCountryCodes.clear();
      return;
    }
    _selectedFilterCountryCodes.removeWhere(
      (code) => !_countryBelongsToSelectedRegions(code),
    );
  }

  void _clearRemoteFilterRegionsState() {
    _filterRegionsRequestGeneration++;
    _isLoadingFilterRegions = false;
    _remoteFilterRegionsResponse = null;
  }

  void _clearRemoteFilterCountriesState() {
    _filterCountriesRequestGeneration++;
    _isLoadingFilterCountries = false;
    _remoteFilterCountriesResponse = null;
  }

  void _refreshRemoteFilterRegions() {
    final store = _geographyStore;
    if (store == null || _selectedFilterContinentIds.isEmpty) {
      _clearRemoteFilterRegionsState();
      return;
    }

    final generation = ++_filterRegionsRequestGeneration;
    final apiCodes = _selectedFilterContinentApiCodes();
    _isLoadingFilterRegions = true;

    unawaited(
      _executeFetchFilterRegionsRemote(
        store: store,
        continents: apiCodes,
        generation: generation,
      ),
    );
  }

  Future<void> _executeFetchFilterRegionsRemote({
    required GeographyStore store,
    required List<String> continents,
    required int generation,
  }) async {
    try {
      final response = await store.fetchRegionsRemote(
        continents: continents,
        lang: store.lang,
      );
      if (_isDisposed || generation != _filterRegionsRequestGeneration) return;
      if (response.grouped.isNotEmpty || response.regions.isNotEmpty) {
        _remoteFilterRegionsResponse = response;
        final lang = store.lang;
        for (final group in response.grouped) {
          final cid = _canonicalContinentId(
            group.continentFilter,
            group.continentCode,
          );
          for (final region in group.regions) {
            final rId = region.id.isNotEmpty ? region.id : region.code;
            if (rId.isEmpty) continue;
            _knownRegionContinentById[rId] = cid;
            final rName = region.localizedName(lang);
            if (rName.isNotEmpty) _knownRegionNameById[rId] = rName;
          }
        }
        for (final region in response.regions) {
          final cid = _canonicalContinentId(
            region.continentFilter,
            region.continentCode,
          );
          final rId = region.id.isNotEmpty ? region.id : region.code;
          if (rId.isEmpty) continue;
          _knownRegionContinentById[rId] = cid;
          final rName = region.localizedName(lang);
          if (rName.isNotEmpty) _knownRegionNameById[rId] = rName;
        }
      }
    } catch (_) {
      // Uzak çağrı başarısızsa yerel activeContinentsCatalog fallback ile devam edilir.
    } finally {
      if (!_isDisposed && generation == _filterRegionsRequestGeneration) {
        _isLoadingFilterRegions = false;
        notifyListeners();
      }
    }
  }

  void _refreshRemoteFilterCountries() {
    final store = _geographyStore;
    if (store == null || !canSelectFilterCountries) {
      _clearRemoteFilterCountriesState();
      return;
    }

    final generation = ++_filterCountriesRequestGeneration;
    final apiCodes = _selectedFilterContinentApiCodes();
    final regions = _selectedFilterRegionIds.toList(growable: false);
    _isLoadingFilterCountries = true;

    unawaited(
      _executeFetchFilterCountriesRemote(
        store: store,
        continents: apiCodes,
        regions: regions,
        generation: generation,
      ),
    );
  }

  Future<void> _executeFetchFilterCountriesRemote({
    required GeographyStore store,
    required List<String> continents,
    required List<String> regions,
    required int generation,
  }) async {
    try {
      final response = await store.fetchCountriesRemote(
        continents: continents,
        regions: regions,
        includeCities: true,
        lang: store.lang,
      );
      if (_isDisposed || generation != _filterCountriesRequestGeneration) return;
      if (response.grouped.isNotEmpty || response.countries.isNotEmpty) {
        _remoteFilterCountriesResponse = response;
        final lang = store.lang;
        for (final group in response.grouped) {
          final groupRegionKeys = <String>{
            if (group.regionId.isNotEmpty) group.regionId,
            if (group.regionCode.isNotEmpty) group.regionCode,
          };
          for (final country in group.countries) {
            _cacheKnownCountry(
              _mapCountryNodeToBuilder(country, lang),
              regionIds: <String>{...groupRegionKeys, ...country.regionIds},
            );
          }
        }
        for (final country in response.countries) {
          _cacheKnownCountry(
            _mapCountryNodeToBuilder(country, lang),
            regionIds: country.regionIds,
          );
        }
      }
    } catch (_) {
      // Uzak çağrı başarısızsa yerel activeContinentsCatalog fallback ile devam edilir.
    } finally {
      if (!_isDisposed && generation == _filterCountriesRequestGeneration) {
        _isLoadingFilterCountries = false;
        notifyListeners();
      }
    }
  }

  /// Çoklu kıta filtresi ekle/çıkar. Çıkarma işleminde alt bölge ve ülke
  /// filtreleri otomatik temizlenir; `_selectedCityKeys` ASLA silinmez.
  void toggleFilterContinent(String continentId) {
    final normalized = _normalizeFilterContinentId(continentId);
    if (normalized.isEmpty) return;

    if (_selectedFilterContinentIds.contains(normalized)) {
      removeFilterContinent(normalized);
      return;
    }

    _selectedFilterContinentIds.add(normalized);
    _refreshRemoteFilterRegions();
    notifyListeners();
  }

  /// Seçili kıta filtresini kaldırır ve geçersiz alt bölge/ülke filtrelerini
  /// kademeli temizler (`_selectedCityKeys` korunur).
  void removeFilterContinent(String continentId) {
    final normalized = _normalizeFilterContinentId(continentId);
    if (!_selectedFilterContinentIds.remove(normalized)) return;

    final previousRegions = Set<String>.of(_selectedFilterRegionIds);
    _pruneInvalidFilterRegionsAndCountries();

    if (_selectedFilterContinentIds.isEmpty) {
      _clearRemoteFilterRegionsState();
      _clearRemoteFilterCountriesState();
    } else {
      _refreshRemoteFilterRegions();
      if (_selectedFilterRegionIds.isEmpty) {
        _clearRemoteFilterCountriesState();
      } else if (previousRegions.length != _selectedFilterRegionIds.length ||
          !previousRegions.containsAll(_selectedFilterRegionIds)) {
        _refreshRemoteFilterCountries();
      }
    }

    notifyListeners();
  }

  /// Çoklu bölge filtresi ekle/çıkar. Kıta seçili değilse veya seçili kıtalarda
  /// bulunmayan bir bölge verilirse strict no-op (kilitli).
  void toggleFilterRegion(String regionId) {
    if (!canSelectFilterRegions) return;
    final trimmed = regionId.trim();
    if (trimmed.isEmpty) return;

    if (_selectedFilterRegionIds.contains(trimmed)) {
      removeFilterRegion(trimmed);
      return;
    }

    String? matchedContinentId;
    String? matchedRegionName;
    for (final group in groupedAvailableFilterRegions) {
      for (final r in group.regions) {
        if (r.id == trimmed) {
          matchedContinentId = group.continentId;
          matchedRegionName = r.name;
          break;
        }
      }
      if (matchedContinentId != null) break;
    }
    if (matchedContinentId == null) return;

    _selectedFilterRegionIds.add(trimmed);
    _knownRegionContinentById[trimmed] = matchedContinentId;
    if (matchedRegionName != null && matchedRegionName.isNotEmpty) {
      _knownRegionNameById[trimmed] = matchedRegionName;
    }
    _refreshRemoteFilterCountries();
    notifyListeners();
  }

  /// Seçili bölge filtresini kaldırır ve yalnızca o bölgeye ait filtre ülke
  /// kodlarını temizler (`_selectedCityKeys` korunur).
  void removeFilterRegion(String regionId) {
    final trimmed = regionId.trim();
    if (!_selectedFilterRegionIds.remove(trimmed)) return;

    _pruneInvalidFilterCountries();
    if (_selectedFilterRegionIds.isEmpty) {
      _clearRemoteFilterCountriesState();
    } else {
      _refreshRemoteFilterCountries();
    }
    notifyListeners();
  }

  /// Çoklu ülke filtresi ekle/çıkar (yalnızca görünümü daraltır, rota seçimi
  /// değildir). Kıta + bölge seçili değilse veya seçili bölgelerde bulunmayan
  /// ülke verilirse strict no-op (kilitli).
  void toggleFilterCountry(String countryCode) {
    if (!canSelectFilterCountries) return;
    final upper = countryCode.trim().toUpperCase();
    if (upper.isEmpty) return;

    if (_selectedFilterCountryCodes.contains(upper)) {
      removeFilterCountry(upper);
      return;
    }

    BuilderCountryCatalogItem? matchedCountry;
    String? matchedRegionId;
    for (final group in groupedAvailableFilterCountries) {
      for (final country in group.countries) {
        if (country.code.toUpperCase() == upper) {
          matchedCountry = country;
          matchedRegionId = group.regionId;
          break;
        }
      }
      if (matchedCountry != null) break;
    }
    if (matchedCountry == null) return;

    _selectedFilterCountryCodes.add(upper);
    _cacheKnownCountry(
      matchedCountry,
      regionIds: matchedRegionId != null ? <String>[matchedRegionId] : const [],
    );
    notifyListeners();
  }

  /// Seçili ülke filtresini kaldırır (`_selectedCityKeys` korunur).
  void removeFilterCountry(String countryCode) {
    final upper = countryCode.trim().toUpperCase();
    if (!_selectedFilterCountryCodes.remove(upper)) return;
    notifyListeners();
  }

  /// Kademeli kıta/bölge/ülke filtrelerini sıfırlar (`_selectedCityKeys` korunur).
  void clearCascadingLocationFilters() {
    final hadAny = _selectedFilterContinentIds.isNotEmpty ||
        _selectedFilterRegionIds.isNotEmpty ||
        _selectedFilterCountryCodes.isNotEmpty ||
        _remoteFilterRegionsResponse != null ||
        _remoteFilterCountriesResponse != null;
    _selectedFilterContinentIds.clear();
    _selectedFilterRegionIds.clear();
    _selectedFilterCountryCodes.clear();
    _clearRemoteFilterRegionsState();
    _clearRemoteFilterCountriesState();
    if (hadAny) {
      notifyListeners();
    }
  }

  /// Üst manuel arama çubuğu metnini günceller.
  /// Boş olmayan sorguda üst kademe kıta/bölge kilidi tamamen devre dışı kalır
  /// ve tüm dünyadan (`continents` / `regions` parametresi GÖNDERMEDEN) arama yapılır.
  void updateManualLocationSearchQuery(String query) {
    if (_manualLocationSearchQuery == query) return;
    _manualLocationSearchQuery = query;
    final trimmed = query.trim();

    if (trimmed.isEmpty) {
      _manualSearchRequestGeneration++;
      _isLoadingManualLocationSearch = false;
      _remoteManualSearchResponse = null;
      _remoteManualSearchQuery = '';
      if (!_isDisposed) {
        notifyListeners();
      }
      return;
    }

    final store = _geographyStore;
    if (store != null) {
      final generation = ++_manualSearchRequestGeneration;
      _isLoadingManualLocationSearch = true;
      if (!_isDisposed) {
        notifyListeners();
      }
      unawaited(
        _executeManualLocationSearchRemote(
          store: store,
          query: trimmed,
          generation: generation,
        ),
      );
      return;
    }

    if (!_isDisposed) {
      notifyListeners();
    }
  }

  Future<void> _executeManualLocationSearchRemote({
    required GeographyStore store,
    required String query,
    required int generation,
  }) async {
    try {
      final response = await store.fetchCountriesRemote(
        query: query,
        includeCities: true,
        lang: store.lang,
      );
      if (_isDisposed || generation != _manualSearchRequestGeneration) return;
      _remoteManualSearchResponse = response;
      _remoteManualSearchQuery = _normalizeTr(query);
      final lang = store.lang;
      for (final country in response.countries) {
        _cacheKnownCountry(
          _mapCountryNodeToBuilder(country, lang),
          regionIds: country.regionIds,
        );
      }
      for (final group in response.grouped) {
        final cid = group.continentCode.isNotEmpty
            ? _canonicalContinentId(group.continentFilter, group.continentCode)
            : '';
        final rId =
            group.regionId.isNotEmpty ? group.regionId : group.regionCode;
        if (rId.isNotEmpty) {
          if (cid.isNotEmpty) _knownRegionContinentById[rId] = cid;
          if (group.regionName.isNotEmpty) {
            _knownRegionNameById[rId] = group.regionName;
          }
        }
        final groupRegionKeys = <String>{
          if (group.regionId.isNotEmpty) group.regionId,
          if (group.regionCode.isNotEmpty) group.regionCode,
        };
        for (final country in group.countries) {
          _cacheKnownCountry(
            _mapCountryNodeToBuilder(country, lang),
            regionIds: <String>{...groupRegionKeys, ...country.regionIds},
          );
        }
      }
    } catch (_) {
      // Uzak arama başarısızsa yerel katalog sonuçlarıyla devam edilir.
    } finally {
      if (!_isDisposed && generation == _manualSearchRequestGeneration) {
        _isLoadingManualLocationSearch = false;
        notifyListeners();
      }
    }
  }

  /// Manuel arama metnini temizler; kademeli filtre görünümü ve mevcut
  /// kıta/bölge seçimleri kaldığı yerden geri gelir.
  void clearManualLocationSearch() {
    updateManualLocationSearchQuery('');
  }

  /// En az 1 şehri seçilmiş olan ülke sayısı.
  int get selectedCountriesWithCitiesCount =>
      selectedCitiesGroupedByCountry.length;

  /// Üstteki `Seçimleriniz` akordiyon kartları için seçili şehirlerin ülke
  /// bazında gruplanmış listesi. Uzak/manuel aramadan seçilmiş şehirler de
  /// yerel katalogda olmasa dahi eksiksiz listelenir.
  List<({
    String countryCode,
    String countryName,
    String flagEmoji,
    List<BuilderCityCatalogItem> cities,
  })> get selectedCitiesGroupedByCountry {
    if (_selectedCityKeys.isEmpty) {
      return const [];
    }

    final grouped = <String, List<BuilderCityCatalogItem>>{};
    final countryOrder = <String>[];

    for (final key in _selectedCityKeys) {
      final idx = key.indexOf(':');
      if (idx <= 0 || idx + 1 >= key.length) continue;
      final code = key.substring(0, idx).trim().toUpperCase();
      final cityName = key.substring(idx + 1).trim();
      if (code.isEmpty || cityName.isEmpty) continue;

      final cityItem = _resolveCityItemForKey(code, cityName);
      if (!grouped.containsKey(code)) {
        grouped[code] = <BuilderCityCatalogItem>[];
        countryOrder.add(code);
      }
      grouped[code]!.add(cityItem);
    }

    return countryOrder.map((code) {
      final cities = List<BuilderCityCatalogItem>.unmodifiable(grouped[code]!);
      final meta = _resolveCountryMeta(
        code,
        fallbackName: cities.first.countryName,
      );
      return (
        countryCode: code,
        countryName: meta.name,
        flagEmoji: meta.flagEmoji,
        cities: cities,
      );
    }).toList(growable: false);
  }

  /// Airbnb Kapalı Kart 1 (`Kıtalar`) sağ özet metni.
  String get filterContinentsSummary {
    if (_selectedFilterContinentIds.isEmpty) return 'Kıta seçin';
    final names = _selectedFilterContinentIds
        .map(getFilterContinentDisplayName)
        .toList(growable: false);
    return _formatSummaryNames(names);
  }

  /// Airbnb Kapalı Kart 2 (`Bölgeler`) sağ özet metni.
  String get filterRegionsSummary {
    if (!canSelectFilterRegions) return 'Önce kıta seçin';
    if (_selectedFilterRegionIds.isEmpty) return 'Bölge seçin';
    final names = _selectedFilterRegionIds
        .map(getFilterRegionDisplayName)
        .toList(growable: false);
    return _formatSummaryNames(names);
  }

  /// Airbnb Kapalı Kart 3 (`Ülkeler`) sağ özet metni.
  String get filterCountriesSummary {
    if (!canSelectFilterCountries) return 'Önce bölge seçin';
    if (_selectedFilterCountryCodes.isEmpty) return 'Ülke seçin';
    final names = _selectedFilterCountryCodes
        .map((code) => getFilterCountryDisplayMeta(code).name)
        .toList(growable: false);
    return _formatSummaryNames(names);
  }

  /// Geriye dönük uyumluluk alias'ı (`filterCountriesSummary` ile aynı özeti döndürür).
  String get filterCountriesAndCitiesSummary => filterCountriesSummary;

  String _resolveCanonicalRegionId(String rawRegionId, {String? continentId}) {
    final trimmed = rawRegionId.trim();
    if (trimmed.isEmpty) return '';
    final lower = trimmed.toLowerCase();

    final store = _geographyStore;
    if (store != null && store.hasLoaded) {
      for (final c in store.continents) {
        if (continentId != null &&
            continentId.isNotEmpty &&
            _canonicalContinentId(c.continentFilter, c.code) != continentId) {
          continue;
        }
        for (final r in c.regions) {
          if (r.id == trimmed ||
              r.code == trimmed ||
              r.uuid == trimmed ||
              r.id.toLowerCase() == lower ||
              r.code.toLowerCase() == lower ||
              r.uuid.toLowerCase() == lower) {
            return r.id.isNotEmpty ? r.id : r.code;
          }
        }
      }
    }

    for (final c in activeContinentsCatalog) {
      if (continentId != null &&
          continentId.isNotEmpty &&
          c.id != continentId) {
        continue;
      }
      for (final sr in c.subRegions) {
        if (sr.id == trimmed || sr.id.toLowerCase() == lower) {
          return sr.id;
        }
      }
    }

    final remoteRegions = _remoteFilterRegionsResponse;
    if (remoteRegions != null) {
      for (final g in remoteRegions.grouped) {
        for (final r in g.regions) {
          if (r.id == trimmed ||
              r.code == trimmed ||
              r.uuid == trimmed ||
              r.id.toLowerCase() == lower ||
              r.code.toLowerCase() == lower ||
              r.uuid.toLowerCase() == lower) {
            return r.id.isNotEmpty ? r.id : r.code;
          }
        }
      }
    }

    return trimmed;
  }

  /// Elle arama (`isManualLocationSearchActive`) aktifken seçilen ülke/şehir için
  /// ilgili ülkenin kıta, bölge ve ülke filtrelerini kademeli filtrelere otomatik
  /// işaretler (önceki seçili kıta/bölge/ülkeleri koruyarak çoklu ekler).
  void _autoMarkCascadingFiltersForCountry(
    String countryCode, {
    BuilderCountryCatalogItem? countryItem,
  }) {
    final upperCode = countryCode.trim().toUpperCase();
    if (upperCode.isEmpty) return;

    final lang = _geographyStore?.lang ?? 'tr';
    String? resolvedContinentId;
    final resolvedRegionIds = <String>[];
    BuilderCountryCatalogItem? resolvedCountryItem = countryItem;

    void addRegionId(
      String rawId, {
      String? continentId,
      String? regionName,
    }) {
      final canonical = _resolveCanonicalRegionId(
        rawId,
        continentId: continentId,
      );
      if (canonical.isEmpty) return;
      if (!resolvedRegionIds.contains(canonical)) {
        resolvedRegionIds.add(canonical);
      }
      if (continentId != null && continentId.isNotEmpty) {
        _knownRegionContinentById[canonical] = continentId;
      }
      if (regionName != null && regionName.trim().isNotEmpty) {
        _knownRegionNameById[canonical] = regionName.trim();
      }
    }

    // 1. Öncelik: Uzak manuel arama yanıtının gruplu (`grouped`) sonuçları
    final remoteManual = _remoteManualSearchResponse;
    if (remoteManual != null) {
      for (final group in remoteManual.grouped) {
        for (final node in group.countries) {
          if (node.code.trim().toUpperCase() != upperCode) continue;
          final cid = group.continentCode.isNotEmpty
              ? _canonicalContinentId(
                  group.continentFilter,
                  group.continentCode,
                )
              : (node.continentCode.isNotEmpty
                  ? _canonicalContinentId(
                      node.continentFilter,
                      node.continentCode,
                    )
                  : '');
          if (cid.isNotEmpty) {
            resolvedContinentId ??= cid;
          }
          final rawRegionId =
              group.regionId.isNotEmpty ? group.regionId : group.regionCode;
          addRegionId(
            rawRegionId,
            continentId: cid.isNotEmpty ? cid : resolvedContinentId,
            regionName: group.regionName,
          );
          resolvedCountryItem ??= _mapCountryNodeToBuilder(node, lang);
        }
      }

      // 2. Öncelik: Uzak manuel arama yanıtının düz (`countries`) listesi
      if (resolvedRegionIds.isEmpty || resolvedContinentId == null) {
        for (final node in remoteManual.countries) {
          if (node.code.trim().toUpperCase() != upperCode) continue;
          final cid = node.continentCode.isNotEmpty
              ? _canonicalContinentId(node.continentFilter, node.continentCode)
              : '';
          if (cid.isNotEmpty) {
            resolvedContinentId ??= cid;
          }
          for (int i = 0; i < node.regionIds.length; i++) {
            final rawRegionId = node.regionIds[i];
            final regionName =
                i < node.regionNames.length ? node.regionNames[i] : null;
            addRegionId(
              rawRegionId,
              continentId: cid.isNotEmpty ? cid : resolvedContinentId,
              regionName: regionName,
            );
          }
          resolvedCountryItem ??= _mapCountryNodeToBuilder(node, lang);
        }
      }
    }

    // 3. Öncelik: Yerel `activeContinentsCatalog` (DB yüklüyse DB ağacı, değilse statik katalog)
    if (resolvedContinentId == null || resolvedRegionIds.isEmpty) {
      for (final continent in activeContinentsCatalog) {
        for (final subRegion in continent.subRegions) {
          for (final country in subRegion.countries) {
            if (country.code.trim().toUpperCase() != upperCode) continue;
            resolvedContinentId ??= continent.id;
            addRegionId(
              subRegion.id,
              continentId: continent.id,
              regionName: subRegion.name,
            );
            resolvedCountryItem ??= country;
          }
        }
      }
    }

    // 4. Ek güvenlik: Yüklü GeographyStore.continents içindeki bölge ülke kodlarından çözümle
    if (resolvedRegionIds.isEmpty) {
      final store = _geographyStore;
      if (store != null && store.hasLoaded) {
        for (final continent in store.continents) {
          final cid = _canonicalContinentId(
            continent.continentFilter,
            continent.code,
          );
          for (final region in continent.regions) {
            if (region.countryCodes.any(
              (c) => c.trim().toUpperCase() == upperCode,
            )) {
              resolvedContinentId ??= cid;
              final rId = region.id.isNotEmpty ? region.id : region.code;
              addRegionId(
                rId,
                continentId: cid,
                regionName: region.localizedName(lang),
              );
            }
          }
        }
      }
    }

    final continentsChanged = resolvedContinentId != null &&
        resolvedContinentId.isNotEmpty &&
        _selectedFilterContinentIds.add(resolvedContinentId);

    var regionsChanged = false;
    for (final rId in resolvedRegionIds) {
      if (_selectedFilterRegionIds.add(rId)) {
        regionsChanged = true;
      }
    }

    _selectedFilterCountryCodes.add(upperCode);
    if (resolvedCountryItem != null) {
      _cacheKnownCountry(resolvedCountryItem, regionIds: resolvedRegionIds);
    } else if (resolvedRegionIds.isNotEmpty) {
      _knownCountryRegionsByCode
          .putIfAbsent(upperCode, () => <String>{})
          .addAll(resolvedRegionIds);
    }

    if (_geographyStore != null) {
      if (continentsChanged ||
          (_remoteFilterRegionsResponse == null &&
              _selectedFilterContinentIds.isNotEmpty)) {
        _refreshRemoteFilterRegions();
      }
      if ((regionsChanged ||
              continentsChanged ||
              _remoteFilterCountriesResponse == null) &&
          canSelectFilterCountries) {
        _refreshRemoteFilterCountries();
      }
    }
  }

  // ===========================================================================
  // BeenHereSearchFilterController SÖZLEŞMESİ
  // ===========================================================================

  @override
  Future<void> triggerRemoteGeographySearch(String query) async {
    final store = _geographyStore;
    if (store == null || (store.hasLoaded && store.tree != null)) return;
    await store.searchRemote(query, lang: store.lang);
  }

  static ContinentFilter _mapContinentId(String id) {
    switch (id) {
      case 'europe':
        return ContinentFilter.europe;
      case 'asia':
        return ContinentFilter.asia;
      case 'africa':
        return ContinentFilter.africa;
      case 'north_america':
        return ContinentFilter.northAmerica;
      case 'south_america':
        return ContinentFilter.southAmerica;
      case 'oceania':
        return ContinentFilter.oceania;
      default:
        return ContinentFilter.global;
    }
  }

  ({
    BuilderContinentCatalogItem continent,
    BuilderSubRegionCatalogItem subRegion,
  })? _findLocationForCountry(String countryCode) {
    _ensureCatalogCache();
    final found = _cachedCountryLocationsByCode?[countryCode];
    if (found == null) return null;
    return (continent: found.continent, subRegion: found.subRegion);
  }

  @override
  List<RouteFeedFilterPill> get filterPills =>
      List<RouteFeedFilterPill>.unmodifiable(_filterPills);

  @override
  bool get hasFilterPills => _filterPills.isNotEmpty;

  @override
  int get enabledFilterPillsCount =>
      _filterPills.where((p) => p.isEnabled).length;

  @override
  int get activeFilterCount => enabledFilterPillsCount;

  @override
  List<RouteContinentCatalogItem> get searchContinentsCatalog {
    return activeContinentsCatalog.map((c) {
      final continentFilter = _mapContinentId(c.id);
      return RouteContinentCatalogItem(
        continent: continentFilter,
        name: c.name,
        imageUrl: c.imageUrl,
        regions: c.subRegions.map((sr) {
          return RouteRegionCatalogItem(
            id: sr.id,
            name: sr.name,
            continent: continentFilter,
            countryCodes:
                sr.countries.map((country) => country.code).toList(growable: false),
            countryTags:
                sr.countries.map((country) => country.name).toList(growable: false),
            imageUrl: sr.imageUrl,
          );
        }).toList(growable: false),
      );
    }).toList(growable: false);
  }

  @override
  int countItemsForContinent(ContinentFilter continent) {
    for (final c in activeContinentsCatalog) {
      if (_mapContinentId(c.id) == continent) {
        return c.allCountries.map((country) => country.code).toSet().length;
      }
    }
    return 0;
  }

  @override
  int countItemsForRegion(RouteRegionCatalogItem region) {
    for (final c in activeContinentsCatalog) {
      for (final sr in c.subRegions) {
        if (sr.id == region.id) {
          return sr.countries.length;
        }
      }
    }
    return region.countryCodes.length;
  }

  @override
  String get itemCountUnitLabel => 'Ülke';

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

    final trimmed = query.trim();
    final q = _normalizeTr(trimmed);

    if (q.isEmpty) {
      return const [
        RouteSearchSuggestion(
          id: 'popular:city:marmaris',
          type: RouteSearchSuggestionType.city,
          title: 'Marmaris',
          subtitle: 'Avrupa - Türkiye',
          pill: RouteFeedFilterPill(
            id: 'city:marmaris',
            type: RouteFilterPillType.city,
            label: 'Marmaris',
            cityName: 'Marmaris',
            countryCode: 'TR',
          ),
        ),
        RouteSearchSuggestion(
          id: 'popular:city:roma',
          type: RouteSearchSuggestionType.city,
          title: 'Roma',
          subtitle: 'Avrupa - İtalya',
          pill: RouteFeedFilterPill(
            id: 'city:roma',
            type: RouteFilterPillType.city,
            label: 'Roma',
            cityName: 'Roma',
            countryCode: 'IT',
          ),
        ),
        RouteSearchSuggestion(
          id: 'popular:city:madrid',
          type: RouteSearchSuggestionType.city,
          title: 'Madrid',
          subtitle: 'Avrupa - İspanya',
          pill: RouteFeedFilterPill(
            id: 'city:madrid',
            type: RouteFilterPillType.city,
            label: 'Madrid',
            cityName: 'Madrid',
            countryCode: 'ES',
          ),
        ),
        RouteSearchSuggestion(
          id: 'popular:region:western_europe',
          type: RouteSearchSuggestionType.region,
          title: 'Batı Avrupa',
          subtitle: 'Avrupa - Bölge',
          pill: RouteFeedFilterPill(
            id: 'region:western_europe',
            type: RouteFilterPillType.region,
            label: 'Batı Avrupa',
            regionId: 'western_europe',
            continent: ContinentFilter.europe,
          ),
        ),
        RouteSearchSuggestion(
          id: 'popular:continent:EUROPE',
          type: RouteSearchSuggestionType.continent,
          title: 'Avrupa',
          subtitle: 'Kıta',
          pill: RouteFeedFilterPill(
            id: 'continent:EUROPE',
            type: RouteFilterPillType.continent,
            label: 'Avrupa',
            continent: ContinentFilter.europe,
          ),
        ),
      ];
    }

    final suggestions = <RouteSearchSuggestion>[
      RouteSearchSuggestion(
        id: 'keyword:$q',
        type: RouteSearchSuggestionType.keyword,
        title: '$trimmed ile arama yap',
        subtitle: '(kelime ile arama)',
        pill: RouteFeedFilterPill(
          id: 'keyword:$q',
          type: RouteFilterPillType.keyword,
          label: '"$trimmed"',
          keyword: trimmed,
        ),
      ),
    ];

    final seenCityIds = <String>{};
    final seenCountryCodes = <String>{};
    final catalog = activeContinentsCatalog;

    // 1. Eşleşen şehirler
    for (final continent in catalog) {
      for (final subRegion in continent.subRegions) {
        for (final country in subRegion.countries) {
          for (final city in country.cities) {
            final normCity = _normalizeTr(city.name);
            if (normCity.contains(q) && seenCityIds.add(normCity)) {
              suggestions.add(
                RouteSearchSuggestion(
                  id: 'city:$normCity',
                  type: RouteSearchSuggestionType.city,
                  title: city.name,
                  subtitle: '${continent.name} - ${country.name}',
                  pill: RouteFeedFilterPill(
                    id: 'city:$normCity',
                    type: RouteFilterPillType.city,
                    label: city.name,
                    cityName: city.name,
                    countryCode: country.code,
                  ),
                ),
              );
            }
          }
        }
      }
    }

    // 2. Eşleşen ülkeler
    for (final continent in catalog) {
      for (final subRegion in continent.subRegions) {
        for (final country in subRegion.countries) {
          if ((_normalizeTr(country.name).contains(q) ||
                  _normalizeTr(country.code) == q) &&
              seenCountryCodes.add(country.code)) {
            suggestions.add(
              RouteSearchSuggestion(
                id: 'country:${country.code}',
                type: RouteSearchSuggestionType.country,
                title: country.name,
                subtitle: '${continent.name} - Ülke',
                pill: RouteFeedFilterPill(
                  id: 'country:${country.code}',
                  type: RouteFilterPillType.country,
                  label: country.name,
                  countryCode: country.code,
                ),
              ),
            );
          }
        }
      }
    }

    // 3. Eşleşen alt bölgeler ve kıtalar
    for (final continent in catalog) {
      final continentFilter = _mapContinentId(continent.id);
      for (final subRegion in continent.subRegions) {
        if (_normalizeTr(subRegion.name).contains(q)) {
          suggestions.add(
            RouteSearchSuggestion(
              id: 'region:${subRegion.id}',
              type: RouteSearchSuggestionType.region,
              title: subRegion.name,
              subtitle: '${continent.name} - Bölge',
              pill: RouteFeedFilterPill(
                id: 'region:${subRegion.id}',
                type: RouteFilterPillType.region,
                label: subRegion.name,
                regionId: subRegion.id,
                continent: continentFilter,
              ),
            ),
          );
        }
      }
      if (_normalizeTr(continent.name).contains(q)) {
        suggestions.add(
          RouteSearchSuggestion(
            id: 'continent:${continentFilter.code}',
            type: RouteSearchSuggestionType.continent,
            title: continent.name,
            subtitle: 'Kıta',
            pill: RouteFeedFilterPill(
              id: 'continent:${continentFilter.code}',
              type: RouteFilterPillType.continent,
              label: continent.name,
              continent: continentFilter,
            ),
          ),
        );
      }
    }

    return suggestions;
  }

  @override
  void applyFilterPills(List<RouteFeedFilterPill> pills) {
    _filterPills.clear();
    final seenIds = <String>{};
    for (final pill in pills) {
      if (!seenIds.add(pill.id)) continue;
      if (pill.type == RouteFilterPillType.keyword) {
        _filterPills.removeWhere((p) => p.type == RouteFilterPillType.keyword);
      }
      _filterPills.add(pill);
    }
    notifyListeners();
  }

  @override
  void toggleFilterPill(String pillId) {
    final index = _filterPills.indexWhere((p) => p.id == pillId);
    if (index == -1) return;
    _filterPills[index] = _filterPills[index].copyWith(
      isEnabled: !_filterPills[index].isEnabled,
    );
    notifyListeners();
  }

  @override
  void removeFilterPill(String pillId) {
    final before = _filterPills.length;
    _filterPills.removeWhere((p) => p.id == pillId);
    if (_filterPills.length != before) {
      notifyListeners();
    }
  }

  /// Yalnızca görüntüleme filtre haplarını temizler; kullanıcının rota için seçtiği
  /// ülke ve şehir seçimlerini (_selectedCountryCodes / _selectedCityKeys) ASLA silmez.
  @override
  void clearAllFilterPills() {
    if (_filterPills.isEmpty) return;
    _filterPills.clear();
    notifyListeners();
  }

  @override
  bool get isNearbyMode => false;

  @override
  String get detectedLocationLabel => '';

  @override
  void toggleNearbySearch() {}

  @override
  double get selectedMinBudgetTl => 0;

  @override
  double get selectedMaxBudgetTl => 0;

  @override
  bool get isBudgetFilterActive => false;

  @override
  String get budgetFilterCompactLabel => '';

  @override
  void updateBudgetRange(double minTl, double maxTl) {}

  @override
  void resetBudgetFilter() {}

  bool _countryMatchesWholeLocationPill(
    BuilderCountryCatalogItem country,
    RouteFeedFilterPill pill,
  ) {
    switch (pill.type) {
      case RouteFilterPillType.continent:
        final loc = _findLocationForCountry(country.code);
        return loc != null &&
            pill.continent != null &&
            _mapContinentId(loc.continent.id) == pill.continent;
      case RouteFilterPillType.region:
        final loc = _findLocationForCountry(country.code);
        return loc != null &&
            pill.regionId != null &&
            loc.subRegion.id == pill.regionId;
      case RouteFilterPillType.country:
        return pill.countryCode != null && country.code == pill.countryCode;
      case RouteFilterPillType.city:
      case RouteFilterPillType.district:
      case RouteFilterPillType.keyword:
        return false;
    }
  }

  GeographyCityNode? _findCityNode(String countryCode, String cityName) {
    final store = _geographyStore;
    if (store == null || !store.hasLoaded) return null;
    final normTarget = _normalizeTr(cityName);
    for (final city in store.getCityNodesForCountry(countryCode)) {
      if (_normalizeTr(city.localizedName(store.lang)) == normTarget ||
          _normalizeTr(city.name) == normTarget) {
        return city;
      }
    }
    return null;
  }

  bool _countryOrAncestorsMatchQuery(
    BuilderCountryCatalogItem country,
    String normalizedQuery,
  ) {
    final loc = _findLocationForCountry(country.code);
    if (_normalizeTr(country.name).contains(normalizedQuery) ||
        _normalizeTr(country.code) == normalizedQuery ||
        (loc != null &&
            (_normalizeTr(loc.subRegion.name).contains(normalizedQuery) ||
                _normalizeTr(loc.continent.name).contains(normalizedQuery)))) {
      return true;
    }

    final store = _geographyStore;
    if (store == null || !store.hasLoaded) return false;

    if (store.findCountry(country.code)?.matchesQuery(
          normalizedQuery,
          _normalizeTr,
        ) ??
        false) {
      return true;
    }
    if (loc != null) {
      if (store.findRegion(loc.subRegion.id)?.matchesQuery(
            normalizedQuery,
            _normalizeTr,
          ) ??
          false) {
        return true;
      }
      if (store
              .findContinent(_mapContinentId(loc.continent.id))
              ?.matchesQuery(normalizedQuery, _normalizeTr) ??
          false) {
        return true;
      }
    }
    return false;
  }

  bool _cityMatchesQuery(
    BuilderCityCatalogItem city,
    String normalizedQuery,
  ) {
    if (_normalizeTr(city.name).contains(normalizedQuery)) return true;
    return _findCityNode(city.countryCode, city.name)?.matchesQuery(
          normalizedQuery,
          _normalizeTr,
        ) ??
        false;
  }

  bool _cityMatchesCityPill(
    BuilderCityCatalogItem city,
    RouteFeedFilterPill pill,
  ) {
    if (pill.type != RouteFilterPillType.city &&
        pill.type != RouteFilterPillType.district) {
      return false;
    }
    final target = _normalizeTr(pill.cityName ?? '');
    if (target.isEmpty) return false;
    final countryOk =
        pill.countryCode == null || pill.countryCode == city.countryCode;
    if (!countryOk) return false;
    if (_normalizeTr(city.name) == target) return true;
    final cityNode = _findCityNode(city.countryCode, city.name);
    if (cityNode == null) return false;
    if (_normalizeTr(cityNode.name) == target ||
        _normalizeTr(cityNode.defaultName) == target) {
      return true;
    }
    return cityNode.nameTranslations.values
        .any((translated) => _normalizeTr(translated) == target);
  }

  String _computeDisplayedCountriesFilterSignature() {
    if (_filterPills.isEmpty) {
      return '$_activeContinentId|$_activeSubRegionId|$_searchFilterQuery|';
    }
    final pillsSig = _filterPills
        .map((p) => '${p.id}:${p.isEnabled}')
        .join(',');
    return '$_activeContinentId|$_activeSubRegionId|$_searchFilterQuery|$pillsSig';
  }

  /// Alt tarafta satır satır ([Ülke] -> [Şehir1] [Şehir2] [Şehir3]) listelenecek ülkeler
  /// (Katalog referansı ve filtre imzasına göre önbelleklenir).
  List<BuilderCountryCatalogItem> get displayedCountries {
    final catalog = activeContinentsCatalog;
    final filterSig = _computeDisplayedCountriesFilterSignature();
    if (_cachedDisplayedCountries != null &&
        identical(_cachedDisplayedCountriesCatalogRef, catalog) &&
        _cachedDisplayedCountriesFilterSig == filterSig) {
      return _cachedDisplayedCountries!;
    }

    List<BuilderCountryCatalogItem> rawSource;

    if (_activeContinentId == null) {
      // 1. Kıta seçili değil: Tüm kıtalardaki ülkeler listelenir
      rawSource = [
        for (final c in catalog) ...c.allCountries,
      ];
    } else if (_activeSubRegionId == null) {
      // 2. Kıta seçili ama alt bölge seçili değil: o kıtanın tüm ülkeleri
      final cont = activeContinent;
      rawSource = cont != null
          ? cont.allCountries
          : [for (final c in catalog) ...c.allCountries];
    } else {
      // 3. Hem kıta hem alt bölge seçili: o alt bölgenin ülkeleri
      final cont = activeContinent;
      if (cont != null && cont.subRegions.isNotEmpty) {
        final sub = cont.subRegions.firstWhere(
          (sr) => sr.id == _activeSubRegionId,
          orElse: () => cont.subRegions.first,
        );
        rawSource = sub.countries;
      } else {
        rawSource = [for (final c in catalog) ...c.allCountries];
      }
    }

    final seenCodes = <String>{};
    final source = rawSource
        .where((country) => seenCodes.add(country.code))
        .toList(growable: false);

    final enabledPills = _filterPills.where((p) => p.isEnabled).toList();
    final locationPills = enabledPills
        .where((p) => p.type != RouteFilterPillType.keyword)
        .toList();
    final keywordPills = enabledPills
        .where((p) => p.type == RouteFilterPillType.keyword)
        .toList();

    final result = List<BuilderCountryCatalogItem>.unmodifiable(
      source.where((country) {
        if (locationPills.isNotEmpty) {
          final matchesWholeCountry = locationPills.any(
            (pill) => _countryMatchesWholeLocationPill(country, pill),
          );
          final matchesAnyCity = country.cities.any(
            (city) =>
                locationPills.any((pill) => _cityMatchesCityPill(city, pill)),
          );
          if (!matchesWholeCountry && !matchesAnyCity) {
            return false;
          }
        }

        if (keywordPills.isNotEmpty) {
          final displayedCities = getDisplayedCitiesForCountry(country);
          for (final pill in keywordPills) {
            final kw = _normalizeTr(pill.keyword ?? pill.label);
            if (kw.isEmpty) continue;
            final matchesCountryOrRegion =
                _countryOrAncestorsMatchQuery(country, kw);
            final matchesDisplayedCity =
                displayedCities.any((city) => _cityMatchesQuery(city, kw));
            if (!matchesCountryOrRegion && !matchesDisplayedCity) {
              return false;
            }
          }
        }

        if (_searchFilterQuery.isNotEmpty) {
          final countryOrRegionMatch =
              _countryOrAncestorsMatchQuery(country, _searchFilterQuery);
          final cityMatch = country.cities.any(
            (city) => _cityMatchesQuery(city, _searchFilterQuery),
          );
          if (!countryOrRegionMatch && !cityMatch) {
            return false;
          }
        }

        return true;
      }),
    );

    _cachedDisplayedCountries = result;
    _cachedDisplayedCountriesCatalogRef = catalog;
    _cachedDisplayedCountriesFilterSig = filterSig;
    return result;
  }

  /// Bir ülke satırının sağ tarafında gösterilecek şehirler
  /// (Aktif şehir/kelime hapı varsa eşleşen şehirler, ülke/bölge/kıta eşleştiyse tüm şehirleri gelir)
  List<BuilderCityCatalogItem> getDisplayedCitiesForCountry(
    BuilderCountryCatalogItem country,
  ) {
    final enabledPills = _filterPills.where((p) => p.isEnabled).toList();
    final locationPills = enabledPills
        .where((p) => p.type != RouteFilterPillType.keyword)
        .toList();
    final keywordPills = enabledPills
        .where((p) => p.type == RouteFilterPillType.keyword)
        .toList();

    List<BuilderCityCatalogItem> cities = country.cities;

    if (locationPills.isNotEmpty) {
      final matchesWholeCountry = locationPills.any(
        (pill) => _countryMatchesWholeLocationPill(country, pill),
      );
      if (!matchesWholeCountry) {
        final cityPills = locationPills
            .where(
              (p) =>
                  p.type == RouteFilterPillType.city ||
                  p.type == RouteFilterPillType.district,
            )
            .toList();
        cities = cities
            .where(
              (city) =>
                  cityPills.any((pill) => _cityMatchesCityPill(city, pill)),
            )
            .toList();
      }
    }

    if (keywordPills.isNotEmpty) {
      for (final pill in keywordPills) {
        final kw = _normalizeTr(pill.keyword ?? pill.label);
        if (kw.isEmpty) continue;
        if (!_countryOrAncestorsMatchQuery(country, kw)) {
          cities = cities.where((city) => _cityMatchesQuery(city, kw)).toList();
        }
      }
    }

    if (_searchFilterQuery.isNotEmpty &&
        !_countryOrAncestorsMatchQuery(country, _searchFilterQuery)) {
      cities = cities
          .where((city) => _cityMatchesQuery(city, _searchFilterQuery))
          .toList();
    }

    return cities;
  }

  // --- Seçim İşlemleri (Tekil Seçim / Long Press / Sağ Üst Toggle) ---

  bool isCountrySelected(String countryCode) =>
      _selectedCountryCodes.contains(countryCode);

  bool isCitySelected(BuilderCityCatalogItem city) =>
      _selectedCityKeys.contains(cityKey(city.countryCode, city.name));

  /// İlgili ülkede seçilmiş olan şehirlerin adlarını liste olarak döndürür
  List<String> getSelectedCityNamesForCountry(BuilderCountryCatalogItem country) {
    return country.cities
        .where((c) => isCitySelected(c))
        .map((c) => c.name)
        .toList();
  }

  /// İlgili ülkenin tüm şehirleri seçili mi?
  bool areAllCitiesInCountrySelected(BuilderCountryCatalogItem country) {
    if (country.cities.isEmpty) return false;
    return country.cities.every(
      (c) => _selectedCityKeys.contains(cityKey(country.code, c.name)),
    );
  }

  /// Ülke kartına tıklandığında ülkeyi seçer/bırakır
  void toggleCountrySelection(BuilderCountryCatalogItem country) {
    final normalizedCode = country.code.trim().toUpperCase();
    if (_selectedCountryCodes.contains(country.code)) {
      _selectedCountryCodes.remove(country.code);
      for (final city in country.cities) {
        _selectedCityKeys.remove(cityKey(country.code, city.name));
      }
    } else {
      _selectedCountryCodes.add(country.code);
      if (isManualLocationSearchActive) {
        _autoMarkCascadingFiltersForCountry(
          normalizedCode,
          countryItem: country,
        );
      }
    }
    _syncRecommendedHemisphere();
    notifyListeners();
  }

  /// Şehir kartına tıklandığında şehri seçer/bırakır (bağlı olduğu ülkeyi
  /// otomatik işaretler; ülkenin son şehri kaldırıldığında ülke kodunu da siler).
  void toggleCitySelection(BuilderCityCatalogItem city) {
    final normalizedCode = city.countryCode.trim().toUpperCase();
    final key = cityKey(normalizedCode, city.name);
    if (_selectedCityKeys.contains(key)) {
      _selectedCityKeys.remove(key);
      final hasOtherCityInCountry = _selectedCityKeys.any(
        (k) => k.startsWith('$normalizedCode:'),
      );
      if (!hasOtherCityInCountry) {
        _selectedCountryCodes.remove(normalizedCode);
      }
    } else {
      _selectedCityKeys.add(key);
      _selectedCountryCodes.add(normalizedCode);
      _knownCitiesByKey[key] = city;
      _knownCountryMetaByCode.putIfAbsent(
        normalizedCode,
        () => _resolveCountryMeta(
          normalizedCode,
          fallbackName: city.countryName,
        ),
      );
      if (isManualLocationSearchActive) {
        _autoMarkCascadingFiltersForCountry(normalizedCode);
      }
    }
    _syncRecommendedHemisphere();
    notifyListeners();
  }

  /// Seçili tek bir şehri (`Seçimleriniz` çipinden) kaldırır; o ülkede başka
  /// seçili şehir kalmadıysa ülke kodunu da temizler.
  void removeSelectedCity(String countryCode, String cityName) {
    final normalizedCode = countryCode.trim().toUpperCase();
    final key = cityKey(normalizedCode, cityName);
    if (!_selectedCityKeys.remove(key)) return;
    final hasOtherCityInCountry = _selectedCityKeys.any(
      (k) => k.startsWith('$normalizedCode:'),
    );
    if (!hasOtherCityInCountry) {
      _selectedCountryCodes.remove(normalizedCode);
    }
    _syncRecommendedHemisphere();
    notifyListeners();
  }

  /// Belirtilen ülkeye ait tüm seçili şehirleri ve ülke işaretini temizler.
  void removeAllSelectedCitiesForCountry(String countryCode) {
    final normalizedCode = countryCode.trim().toUpperCase();
    final removedCountry = _selectedCountryCodes.remove(normalizedCode);
    final beforeCount = _selectedCityKeys.length;
    _selectedCityKeys.removeWhere((k) => k.startsWith('$normalizedCode:'));
    if (!removedCountry && _selectedCityKeys.length == beforeCount) return;
    _syncRecommendedHemisphere();
    notifyListeners();
  }

  /// Ülke kartına tıklandığında (şehir odaklı mod) veya basılı tutulduğunda
  /// o ülkenin tüm şehirlerini tek seferde seçer veya temizler!
  void toggleSelectAllCitiesOfCountry(BuilderCountryCatalogItem country) {
    final normalizedCode = country.code.trim().toUpperCase();
    final allSelected = areAllCitiesInCountrySelected(country);

    if (allSelected) {
      _selectedCountryCodes.remove(normalizedCode);
      for (final c in country.cities) {
        _selectedCityKeys.remove(cityKey(normalizedCode, c.name));
      }
    } else {
      if (country.cities.isEmpty) return;
      _cacheKnownCountry(country);
      _selectedCountryCodes.add(normalizedCode);
      for (final c in country.cities) {
        _selectedCityKeys.add(cityKey(normalizedCode, c.name));
      }
      if (isManualLocationSearchActive) {
        _autoMarkCascadingFiltersForCountry(
          normalizedCode,
          countryItem: country,
        );
      }
    }
    _syncRecommendedHemisphere();
    notifyListeners();
  }

  /// Alt bölge kartına basılı tutulduğunda o alt bölgedeki tüm ülke ve şehirleri seçer/temizler
  void toggleSelectAllInSubRegion(BuilderSubRegionCatalogItem subRegion) {
    final allSelected = subRegion.countries.every(areAllCitiesInCountrySelected);
    for (final country in subRegion.countries) {
      if (allSelected) {
        _selectedCountryCodes.remove(country.code);
        for (final c in country.cities) {
          _selectedCityKeys.remove(cityKey(country.code, c.name));
        }
      } else {
        _selectedCountryCodes.add(country.code);
        for (final c in country.cities) {
          _selectedCityKeys.add(cityKey(country.code, c.name));
        }
      }
    }
    _syncRecommendedHemisphere();
    notifyListeners();
  }

  /// Bir ülkenin seçim özet metnini döndürür:
  /// Örn: "Türkiye -> Tümü" veya "Türkiye -> İzmir, Ankara"
  String getCountrySelectionSummaryText(BuilderCountryCatalogItem country) {
    final selectedInCountry = country.cities
        .where((c) => _selectedCityKeys.contains(cityKey(country.code, c.name)))
        .map((c) => c.name)
        .toList();

    final allCitiesSelected = country.cities.isNotEmpty &&
        country.cities.every(
          (c) => _selectedCityKeys.contains(cityKey(country.code, c.name)),
        );

    final isCountryMarked = _selectedCountryCodes.contains(country.code);

    if (allCitiesSelected || (isCountryMarked && selectedInCountry.isEmpty)) {
      return '${country.name} -> Tümü';
    } else if (selectedInCountry.isNotEmpty) {
      return '${country.name} -> ${selectedInCountry.join(', ')}';
    } else {
      return '';
    }
  }

  bool isCountryOrAnyCitySelected(BuilderCountryCatalogItem country) {
    if (_selectedCountryCodes.contains(country.code)) return true;
    return country.cities.any(
      (c) => _selectedCityKeys.contains(cityKey(country.code, c.name)),
    );
  }

  /// Aktif görüntülenen tüm ülke ve şehirler seçili mi? (Filtre barı sağındaki hızlı toggle için)
  bool get areAllCurrentLocationsSelected {
    final countries = displayedCountries;
    if (countries.isEmpty) return false;
    return countries.every(areAllCitiesInCountrySelected);
  }

  void toggleSelectAllInCurrentView() {
    final countries = displayedCountries;
    if (countries.isEmpty) return;

    final allSelected = areAllCurrentLocationsSelected;
    for (final c in countries) {
      if (allSelected) {
        _selectedCountryCodes.remove(c.code);
        for (final city in c.cities) {
          _selectedCityKeys.remove(cityKey(c.code, city.name));
        }
      } else {
        _selectedCountryCodes.add(c.code);
        for (final city in c.cities) {
          _selectedCityKeys.add(cityKey(c.code, city.name));
        }
      }
    }
    _syncRecommendedHemisphere();
    notifyListeners();
  }

  int get totalSelectedCountryCount => _selectedCountryCodes.length;
  int get totalSelectedCityCount => _selectedCityKeys.length;
  bool get hasAnyDestinationSelected =>
      _selectedCountryCodes.isNotEmpty || _selectedCityKeys.isNotEmpty;

  /// Tüm seçili ülke ve şehirleri tek seferde sıfırlar
  void clearAllDestinationSelections() {
    _selectedCountryCodes.clear();
    _selectedCityKeys.clear();
    _addedCountryCurrencyCodes.clear();
    _hasManualHemisphereOverride = false;
    _isRouteCreationFlowActive = false;
    _syncRecommendedHemisphere();
    notifyListeners();
  }

  String get bottomButtonLabel {
    if (!hasAnyDestinationSelected) {
      return '0 Ülke, 0 Şehir Seçildi';
    }
    return '$totalSelectedCountryCount Ülke, $totalSelectedCityCount Şehir Seçildi';
  }

  // --- Sihirbaz Adım Geçişleri ---

  void goToStep(RouteWizardStep step) {
    _currentStep = step;
    _isRouteCreationFlowActive = false;
    notifyListeners();
  }

  void goToNextStep() {
    final nextIdx = _currentStep.stepIndex + 1;
    if (nextIdx < RouteWizardStep.values.length) {
      _currentStep = RouteWizardStep.values[nextIdx];
      notifyListeners();
    }
  }

  void goToPreviousStep() {
    final prevIdx = _currentStep.stepIndex - 1;
    if (prevIdx >= 0) {
      _currentStep = RouteWizardStep.values[prevIdx];
      notifyListeners();
    }
  }

  // --- Tarih & Bütçe & Ziyaretçi Yardımcıları ---

  static const List<String> turkishMonthNames = <String>[
    'Ocak',
    'Şubat',
    'Mart',
    'Nisan',
    'Mayıs',
    'Haziran',
    'Temmuz',
    'Ağustos',
    'Eylül',
    'Ekim',
    'Kasım',
    'Aralık',
  ];

  static const List<String> turkishShortMonthNames = <String>[
    'Oca',
    'Şub',
    'Mar',
    'Nis',
    'May',
    'Haz',
    'Tem',
    'Ağu',
    'Eyl',
    'Eki',
    'Kas',
    'Ara',
  ];

  static const List<String> turkishWeekdayNames = <String>[
    'Pazartesi',
    'Salı',
    'Çarşamba',
    'Perşembe',
    'Cuma',
    'Cumartesi',
    'Pazar',
  ];

  DateTime get _today {
    final now = _clock();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime get todayDate => _today;

  static String formatMonthYear(DateTime month) {
    return '${turkishMonthNames[month.month - 1]} ${month.year}';
  }

  static String formatIsoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Tarih formatlayıcı: `GG.AA.YYYY` (Örn: `01.01.2027`)
  static String formatDotDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final y = date.year.toString().padLeft(4, '0');
    return '$d.$m.$y';
  }

  /// Türkçe gün adlı tarih formatlayıcı: `GG.AA.YYYY GünAdı` (Örn: `01.01.2027 Cuma`)
  static String formatDotDateWithWeekday(DateTime date) {
    final weekday = turkishWeekdayNames[date.weekday - 1];
    return '${formatDotDate(date)} $weekday';
  }

  /// Türkçe tahmini gezi süresi formatlayıcı:
  /// `0 -> 0 dk`, `45 -> 45 dk`, `60 -> 1 sa`, `120 -> 2 sa`, `225 -> 3 sa 45 dk`
  static String formatDurationTr(int totalMinutes) {
    final safe = totalMinutes < 0 ? 0 : totalMinutes;
    if (safe == 0) return '0 dk';
    final hours = safe ~/ 60;
    final minutes = safe % 60;
    if (hours == 0) return '$minutes dk';
    if (minutes == 0) return '$hours sa';
    return '$hours sa $minutes dk';
  }

  static String _truncate(String value, int maxLen) {
    if (value.length <= maxLen) return value;
    return value.substring(0, maxLen).trimRight();
  }

  void setDateMode(RouteDateMode mode) {
    if (mode == RouteDateMode.flexible) {
      _dateMode = RouteDateMode.flexible;
      _isInstantTripEnabled = false;
      _instantTripRange = null;
    } else if (mode == RouteDateMode.customRange) {
      if (isInstantTripEligible && _isInstantTripEnabled) {
        _dateMode = RouteDateMode.instantTrip;
        _instantTripRange = _customDateRange;
      } else {
        _isInstantTripEnabled = false;
        _instantTripRange = null;
        _dateMode = RouteDateMode.customRange;
      }
    } else {
      _dateMode = mode;
      if (mode == RouteDateMode.seasons && !_hasManualHemisphereOverride) {
        _syncRecommendedHemisphere();
      }
    }
    notifyListeners();
  }

  void openDateModeSubView(RouteDateMode mode) {
    _instantTripValidationError = null;
    switch (mode) {
      case RouteDateMode.flexible:
        _dateMode = RouteDateMode.flexible;
        _isInstantTripEnabled = false;
        _instantTripRange = null;
        _dateSubView = RouteDateSubView.flexibleMonths;
        break;
      case RouteDateMode.instantTrip:
        _dateMode = RouteDateMode.instantTrip;
        _instantTripPendingDate = null;
        _dateSubView = RouteDateSubView.instantCalendar;
        break;
      case RouteDateMode.seasons:
        _dateMode = RouteDateMode.seasons;
        if (!_hasManualHemisphereOverride) {
          _syncRecommendedHemisphere();
        }
        _dateSubView = RouteDateSubView.seasons;
        break;
      case RouteDateMode.customRange:
        _specificPendingStartDate = null;
        if (isInstantTripEligible && _isInstantTripEnabled) {
          _dateMode = RouteDateMode.instantTrip;
          _instantTripRange = _customDateRange;
        } else {
          _isInstantTripEnabled = false;
          _instantTripRange = null;
          _dateMode = RouteDateMode.customRange;
        }
        _dateSubView = RouteDateSubView.specificCalendar;
        break;
    }
    notifyListeners();
  }

  void setInstantTripEnabled(bool enabled) {
    if (!isInstantTripEligible) {
      _isInstantTripEnabled = false;
      return;
    }
    _isInstantTripEnabled = enabled;
    _dateMode =
        enabled ? RouteDateMode.instantTrip : RouteDateMode.customRange;
    _instantTripRange = enabled ? _customDateRange : null;
    _instantTripValidationError = null;
    notifyListeners();
  }

  void _syncSpecificRangeAndInstantFlag() {
    final range = _customDateRange;
    if (range != null && isDateRangeIncludingToday(range)) {
      if (_isInstantTripEnabled) {
        _instantTripRange = range;
        _dateMode = RouteDateMode.instantTrip;
      } else {
        _instantTripRange = null;
        _dateMode = RouteDateMode.customRange;
      }
    } else {
      _isInstantTripEnabled = false;
      _instantTripRange = null;
      _dateMode = RouteDateMode.customRange;
    }
    _instantTripValidationError = null;
  }

  void returnToDateHub() {
    _dateSubView = RouteDateSubView.hub;
    _instantTripPendingDate = null;
    _instantTripValidationError = null;
    _specificPendingStartDate = null;
    notifyListeners();
  }

  bool get hasSelectedDateValue {
    switch (_dateMode) {
      case RouteDateMode.flexible:
        return _flexibleStartMonth != null;
      case RouteDateMode.instantTrip:
        return _instantTripRange != null;
      case RouteDateMode.seasons:
        return _selectedSeasons.isNotEmpty;
      case RouteDateMode.customRange:
        return _customDateRange != null;
    }
  }

  void clearDateSelection() {
    _flexibleStartMonth = null;
    _flexibleEndMonth = null;
    _instantTripRange = null;
    _instantTripPendingDate = null;
    _instantTripValidationError = null;
    _isInstantTripEnabled = false;
    _selectedSeasons.clear();
    _customDateRange = null;
    _specificPendingStartDate = null;
    _dateMode = RouteDateMode.flexible;
    notifyListeners();
  }

  // --- Mod 1: Esnek Tarihler (12 aylık görünüm) ---

  List<DateTime> get flexibleMonthOptions {
    final t = _today;
    return List<DateTime>.generate(
      12,
      (index) => DateTime(t.year, t.month + index),
      growable: false,
    );
  }

  void selectFlexibleMonth(DateTime month) {
    final normalized = DateTime(month.year, month.month);
    _dateMode = RouteDateMode.flexible;
    _isInstantTripEnabled = false;
    _instantTripRange = null;
    if (_flexibleStartMonth == null || _flexibleEndMonth != null) {
      _flexibleStartMonth = normalized;
      _flexibleEndMonth = null;
    } else if (normalized == _flexibleStartMonth) {
      _flexibleStartMonth = normalized;
      _flexibleEndMonth = null;
    } else if (normalized.isBefore(_flexibleStartMonth!)) {
      _flexibleEndMonth = _flexibleStartMonth;
      _flexibleStartMonth = normalized;
    } else {
      _flexibleEndMonth = normalized;
    }
    notifyListeners();
  }

  void clearFlexibleMonths() {
    _flexibleStartMonth = null;
    _flexibleEndMonth = null;
    notifyListeners();
  }

  /// Hızlı esnek dönem kısayolu ("Tek Ay", "2 Ay", "3 Ay")
  void applyFlexibleDurationShortcut(int monthCount) {
    final options = flexibleMonthOptions;
    if (options.isEmpty) return;
    final clampedCount = monthCount.clamp(1, options.length);
    _dateMode = RouteDateMode.flexible;
    _isInstantTripEnabled = false;
    _instantTripRange = null;

    if (clampedCount == 1) {
      _flexibleStartMonth ??= options.first;
      _flexibleEndMonth = null;
      notifyListeners();
      return;
    }

    int startIdx = 0;
    if (_flexibleStartMonth != null) {
      final foundIdx = options.indexOf(_flexibleStartMonth!);
      if (foundIdx >= 0) {
        startIdx = foundIdx;
      }
    }
    if (startIdx + clampedCount - 1 >= options.length) {
      startIdx = options.length - clampedCount;
    }

    _flexibleStartMonth = options[startIdx];
    _flexibleEndMonth = options[startIdx + clampedCount - 1];
    notifyListeners();
  }

  String get formattedFlexiblePeriod {
    final start = _flexibleStartMonth;
    if (start == null) return '';
    final end = _flexibleEndMonth;
    if (end == null || end == start) {
      return formatMonthYear(start);
    }
    return '${formatMonthYear(start)} - ${formatMonthYear(end)}';
  }

  // --- Mod 2: Anlık Gezi (Bugünü kapsama zorunluluğu) ---

  List<DateTime> get instantCalendarMonths {
    final t = _today;
    final minDate = t.subtract(const Duration(days: 14));
    final firstMonth = DateTime(minDate.year, minDate.month);
    final lastMonth = DateTime(t.year, t.month + 6);
    final totalMonths = (lastMonth.year - firstMonth.year) * 12 +
        (lastMonth.month - firstMonth.month) +
        1;
    return List<DateTime>.generate(
      totalMonths,
      (i) => DateTime(firstMonth.year, firstMonth.month + i),
      growable: false,
    );
  }

  bool isDateRangeIncludingToday(DateTimeRange range) {
    final s = DateTime(range.start.year, range.start.month, range.start.day);
    final e = DateTime(range.end.year, range.end.month, range.end.day);
    return !s.isAfter(_today) && !e.isBefore(_today);
  }

  bool validateAndSetInstantTripRange(DateTimeRange range) {
    final s = DateTime(range.start.year, range.start.month, range.start.day);
    final e = DateTime(range.end.year, range.end.month, range.end.day);
    final ordered = s.isAfter(e)
        ? DateTimeRange(start: e, end: s)
        : DateTimeRange(start: s, end: e);

    _dateMode = RouteDateMode.instantTrip;
    _instantTripPendingDate = null;

    if (!isDateRangeIncludingToday(ordered)) {
      _instantTripValidationError =
          'Anlık gezi için seçilen tarih aralığı bugünü kapsamalıdır.';
      notifyListeners();
      return false;
    }

    _instantTripRange = ordered;
    _instantTripValidationError = null;
    notifyListeners();
    return true;
  }

  void selectInstantTripDay(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    final t = _today;
    _dateMode = RouteDateMode.instantTrip;

    if (_instantTripPendingDate == null) {
      _instantTripPendingDate = d;
      _instantTripValidationError = null;
      if (d == t) {
        _instantTripRange = DateTimeRange(start: d, end: d);
      } else {
        _instantTripRange = null;
      }
      notifyListeners();
      return;
    }

    final first = _instantTripPendingDate!;
    final ordered = d.isBefore(first)
        ? DateTimeRange(start: d, end: first)
        : DateTimeRange(start: first, end: d);
    validateAndSetInstantTripRange(ordered);
  }

  void clearInstantTripRange() {
    _instantTripRange = null;
    _instantTripPendingDate = null;
    _instantTripValidationError = null;
    _isInstantTripEnabled = false;
    notifyListeners();
  }

  /// `CalendarDatePicker2` (`CalendarDatePicker2Type.range`) callback adaptörü: Anlık Gezi
  ///
  /// Tek gün `[d]` geldiğinde `d == today` ise doğrudan `[today, today]` olarak onaylar;
  /// `d != today` ise `instantTripPendingDate = d` olarak bekletir.
  /// İki gün `[d1, d2]` geldiğinde bugünü kapsayıp kapsamadığını doğrular;
  /// kapsamıyorsa `instantTripValidationError` ayarlanır ve aralık reddedilir.
  void applyInstantTripCalendarDates(List<DateTime?> dates) {
    final normalized = dates
        .whereType<DateTime>()
        .map((d) => DateTime(d.year, d.month, d.day))
        .toList(growable: false)
      ..sort();

    if (normalized.isEmpty) {
      clearInstantTripRange();
      return;
    }

    _dateMode = RouteDateMode.instantTrip;
    if (normalized.length == 1) {
      final d = normalized.first;
      _instantTripPendingDate = d;
      _instantTripValidationError = null;
      if (d == _today) {
        _instantTripRange = DateTimeRange(start: d, end: d);
      } else {
        _instantTripRange = null;
      }
      notifyListeners();
      return;
    }

    final range = DateTimeRange(start: normalized.first, end: normalized.last);
    validateAndSetInstantTripRange(range);
  }

  DateTimeRange instantTodayRange() => DateTimeRange(start: _today, end: _today);

  DateTimeRange instantLastDaysRange(int days) {
    final count = days < 1 ? 1 : days;
    return DateTimeRange(
      start: _today.subtract(Duration(days: count - 1)),
      end: _today,
    );
  }

  DateTimeRange instantThisWeekRange() {
    final t = _today;
    final monday = t.subtract(Duration(days: t.weekday - DateTime.monday));
    final sunday = monday.add(const Duration(days: 6));
    return DateTimeRange(start: monday, end: sunday);
  }

  void applyInstantTodayShortcut() {
    validateAndSetInstantTripRange(instantTodayRange());
  }

  void applyInstantLastDaysShortcut(int days) {
    validateAndSetInstantTripRange(instantLastDaysRange(days));
  }

  void applyInstantThisWeekShortcut() {
    validateAndSetInstantTripRange(instantThisWeekRange());
  }

  // --- Mod 3: Mevsimler (Yarım Küre Algılama + Çoklu Seçim) ---

  /// Seçili ülke kodları ile seçili şehirlerden türetilen benzersiz ülke kodları
  Set<String> get selectedDestinationCountryCodes {
    final codes = <String>{..._selectedCountryCodes};
    for (final key in _selectedCityKeys) {
      final idx = key.indexOf(':');
      if (idx > 0) {
        codes.add(key.substring(0, idx).toUpperCase());
      }
    }
    return codes;
  }

  GeographyHemisphere _resolveCountryHemisphere(String countryCode) {
    final upper = countryCode.trim().toUpperCase();
    for (final continent in activeContinentsCatalog) {
      for (final subRegion in continent.subRegions) {
        for (final country in subRegion.countries) {
          if (country.code.toUpperCase() == upper) {
            return country.hemisphere;
          }
        }
      }
    }
    return GeographyHemisphere.fromApi(
      null,
      countryCode: upper,
      continentCode: '',
    );
  }

  /// Seçili destinasyonlardaki ülkelerin yarım küre çoğunluğuna göre önerilen yarım küre
  GeographyHemisphere get recommendedHemisphere {
    int northernCount = 0;
    int southernCount = 0;
    for (final code in selectedDestinationCountryCodes) {
      if (_resolveCountryHemisphere(code) == GeographyHemisphere.southern) {
        southernCount++;
      } else {
        northernCount++;
      }
    }
    if (southernCount > northernCount) {
      return GeographyHemisphere.southern;
    }
    return GeographyHemisphere.northern;
  }

  void _syncRecommendedHemisphere() {
    if (!_hasManualHemisphereOverride) {
      _selectedHemisphere = recommendedHemisphere;
    }
  }

  void setHemisphere(GeographyHemisphere hemisphere) {
    _selectedHemisphere = hemisphere;
    _hasManualHemisphereOverride = true;
    notifyListeners();
  }

  void toggleSeason(RouteSeason season) {
    _dateMode = RouteDateMode.seasons;
    if (_selectedSeasons.contains(season)) {
      _selectedSeasons.remove(season);
    } else {
      _selectedSeasons.add(season);
    }
    notifyListeners();
  }

  ({int startMonth, int endMonth, int startYear, int endYear})
      seasonMonthRange(RouteSeason season, [GeographyHemisphere? hemisphere]) {
    final hemi = hemisphere ?? _selectedHemisphere;
    final int startMonth;
    final int endMonth;
    switch ((hemi, season)) {
      case (GeographyHemisphere.northern, RouteSeason.spring):
        startMonth = 3;
        endMonth = 5;
      case (GeographyHemisphere.northern, RouteSeason.summer):
        startMonth = 6;
        endMonth = 8;
      case (GeographyHemisphere.northern, RouteSeason.autumn):
        startMonth = 9;
        endMonth = 11;
      case (GeographyHemisphere.northern, RouteSeason.winter):
        startMonth = 12;
        endMonth = 2;
      case (GeographyHemisphere.southern, RouteSeason.spring):
        startMonth = 9;
        endMonth = 11;
      case (GeographyHemisphere.southern, RouteSeason.summer):
        startMonth = 12;
        endMonth = 2;
      case (GeographyHemisphere.southern, RouteSeason.autumn):
        startMonth = 3;
        endMonth = 5;
      case (GeographyHemisphere.southern, RouteSeason.winter):
        startMonth = 6;
        endMonth = 8;
    }

    final t = _today;
    if (startMonth > endMonth) {
      // Yıl geçişli mevsim (Aralık - Şubat)
      if (t.month <= endMonth) {
        return (
          startMonth: startMonth,
          endMonth: endMonth,
          startYear: t.year - 1,
          endYear: t.year,
        );
      }
      return (
        startMonth: startMonth,
        endMonth: endMonth,
        startYear: t.year,
        endYear: t.year + 1,
      );
    }

    final year = endMonth < t.month ? t.year + 1 : t.year;
    return (
      startMonth: startMonth,
      endMonth: endMonth,
      startYear: year,
      endYear: year,
    );
  }

  String formatSeasonMonthRange(
    RouteSeason season, [
    GeographyHemisphere? hemisphere,
  ]) {
    final range = seasonMonthRange(season, hemisphere);
    final startName = turkishMonthNames[range.startMonth - 1];
    final endName = turkishMonthNames[range.endMonth - 1];
    if (range.startYear == range.endYear) {
      return '$startName - $endName ${range.endYear}';
    }
    return '$startName ${range.startYear} - $endName ${range.endYear}';
  }

  String get formattedSelectedSeasonsTitle {
    if (_selectedSeasons.isEmpty) return '';
    final ordered = RouteSeason.values
        .where(_selectedSeasons.contains)
        .map((s) => s.labelTr)
        .toList(growable: false);
    if (ordered.length == 1) return ordered.first;
    if (ordered.length == 2) return '${ordered[0]} ve ${ordered[1]}';
    return '${ordered.sublist(0, ordered.length - 1).join(', ')} ve ${ordered.last}';
  }

  String get formattedSelectedSeasonRanges {
    if (_selectedSeasons.isEmpty) return '';
    final ordered = RouteSeason.values.where(_selectedSeasons.contains).toList()
      ..sort((a, b) {
        final ra = seasonMonthRange(a);
        final rb = seasonMonthRange(b);
        final cmpYear = ra.startYear.compareTo(rb.startYear);
        if (cmpYear != 0) return cmpYear;
        return ra.startMonth.compareTo(rb.startMonth);
      });
    return ordered.map(formatSeasonMonthRange).join(' / ');
  }

  // --- Mod 4: Belirli Tarihler (Yalnızca bugün ve ileri tarihler) ---

  List<DateTime> get specificCalendarMonths {
    final t = _today;
    return List<DateTime>.generate(
      12,
      (i) => DateTime(t.year, t.month + i),
      growable: false,
    );
  }

  bool isSpecificDateSelectable(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    return !d.isBefore(_today);
  }

  void selectSpecificDateDay(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    if (d.isBefore(_today)) {
      return;
    }
    if (_specificPendingStartDate == null) {
      _specificPendingStartDate = d;
      _customDateRange = DateTimeRange(start: d, end: d);
    } else {
      final first = _specificPendingStartDate!;
      _customDateRange = d.isBefore(first)
          ? DateTimeRange(start: d, end: first)
          : DateTimeRange(start: first, end: d);
      _specificPendingStartDate = null;
    }
    _syncSpecificRangeAndInstantFlag();
    notifyListeners();
  }

  void clearSpecificDateRange() {
    _customDateRange = null;
    _specificPendingStartDate = null;
    _isInstantTripEnabled = false;
    _instantTripRange = null;
    _instantTripValidationError = null;
    if (_dateMode == RouteDateMode.instantTrip) {
      _dateMode = RouteDateMode.customRange;
    }
    notifyListeners();
  }

  void setCustomDateRange(DateTimeRange range) {
    final s = DateTime(range.start.year, range.start.month, range.start.day);
    final e = DateTime(range.end.year, range.end.month, range.end.day);
    if (s.isBefore(_today) || e.isBefore(_today)) {
      return;
    }
    _customDateRange = s.isAfter(e)
        ? DateTimeRange(start: e, end: s)
        : DateTimeRange(start: s, end: e);
    _specificPendingStartDate = null;
    _syncSpecificRangeAndInstantFlag();
    notifyListeners();
  }

  /// `CalendarDatePicker2` (`CalendarDatePicker2Type.range`) callback adaptörü: Belirli Tarihler
  void applySpecificCalendarDates(List<DateTime?> dates) {
    final normalized = dates
        .whereType<DateTime>()
        .map((d) => DateTime(d.year, d.month, d.day))
        .where((d) => !d.isBefore(_today))
        .toList(growable: false)
      ..sort();

    if (normalized.isEmpty) {
      clearSpecificDateRange();
      return;
    }

    if (normalized.length == 1) {
      final d = normalized.first;
      _specificPendingStartDate = d;
      _customDateRange = DateTimeRange(start: d, end: d);
      _syncSpecificRangeAndInstantFlag();
      notifyListeners();
      return;
    }

    _customDateRange = DateTimeRange(
      start: normalized.first,
      end: normalized.last,
    );
    _specificPendingStartDate = null;
    _syncSpecificRangeAndInstantFlag();
    notifyListeners();
  }

  DateTimeRange specificWeekendRange() {
    final t = _today;
    if (t.weekday == DateTime.sunday) {
      return DateTimeRange(start: t, end: t);
    }
    final saturday = t.add(Duration(days: DateTime.saturday - t.weekday));
    final sunday = saturday.add(const Duration(days: 1));
    return DateTimeRange(start: saturday, end: sunday);
  }

  DateTimeRange specificDurationRange(int days) {
    final count = days < 1 ? 1 : days;
    return DateTimeRange(
      start: _today,
      end: _today.add(Duration(days: count - 1)),
    );
  }

  void applySpecificTodayShortcut() {
    setCustomDateRange(specificDurationRange(1));
  }

  void applySpecificWeekendShortcut() {
    setCustomDateRange(specificWeekendRange());
  }

  void applySpecificDurationShortcut(int days) {
    setCustomDateRange(specificDurationRange(days));
  }

  static String formatDayMonthYearShort(DateTime date) {
    return '${date.day} ${turkishShortMonthNames[date.month - 1]} ${date.year}';
  }

  static String formatShortDateRange(DateTimeRange range) {
    final s = DateTime(range.start.year, range.start.month, range.start.day);
    final e = DateTime(range.end.year, range.end.month, range.end.day);
    final days = e.difference(s).inDays + 1;
    if (s == e) {
      return '${s.day} ${turkishMonthNames[s.month - 1]} ${s.year}';
    }
    if (s.year == e.year && s.month == e.month) {
      return '${s.day} - ${e.day} ${turkishMonthNames[e.month - 1]} ($days Gün)';
    }
    if (s.year == e.year) {
      return '${s.day} ${turkishShortMonthNames[s.month - 1]} - '
          '${e.day} ${turkishShortMonthNames[e.month - 1]} ($days Gün)';
    }
    return '${s.day} ${turkishShortMonthNames[s.month - 1]} ${s.year} - '
        '${e.day} ${turkishShortMonthNames[e.month - 1]} ${e.year} ($days Gün)';
  }

  String get formattedDateSummary {
    switch (_dateMode) {
      case RouteDateMode.flexible:
        if (_flexibleStartMonth == null) return 'Tarih Esnek';
        return formattedFlexiblePeriod;
      case RouteDateMode.instantTrip:
        if (_instantTripRange == null) return 'Anlık Gezi';
        return formatShortDateRange(_instantTripRange!);
      case RouteDateMode.seasons:
        if (_selectedSeasons.isEmpty) return 'Mevsimler';
        return formattedSelectedSeasonsTitle;
      case RouteDateMode.customRange:
        if (_customDateRange == null) return 'Belirli Tarihler';
        return formatShortDateRange(_customDateRange!);
    }
  }

  /// Backend API ile uyumlu tarih payload'ı üretir
  RouteDateSelectionPayload get datePayload => buildDatePayload();

  RouteDateSelectionPayload buildDatePayload() {
    final label = _truncate(formattedDateSummary, 140);
    switch (_dateMode) {
      case RouteDateMode.flexible:
        final period = formattedFlexiblePeriod;
        return RouteDateSelectionPayload(
          dateMode: _dateMode.apiValue,
          flexiblePeriod: period.isEmpty ? null : _truncate(period, 120),
          dateRangeLabel: label,
        );
      case RouteDateMode.seasons:
        final title = formattedSelectedSeasonsTitle;
        final ranges = formattedSelectedSeasonRanges;
        final rawPeriod = title.isEmpty
            ? ''
            : '${_selectedHemisphere.labelTr}: $title ($ranges)';
        return RouteDateSelectionPayload(
          dateMode: _dateMode.apiValue,
          flexiblePeriod: rawPeriod.isEmpty ? null : _truncate(rawPeriod, 120),
          dateRangeLabel: label,
        );
      case RouteDateMode.instantTrip:
        final r = _instantTripRange;
        return RouteDateSelectionPayload(
          dateMode: _dateMode.apiValue,
          startDate: r == null ? null : formatIsoDate(r.start),
          endDate: r == null ? null : formatIsoDate(r.end),
          dateRangeLabel: label,
        );
      case RouteDateMode.customRange:
        final r = _customDateRange;
        return RouteDateSelectionPayload(
          dateMode: _dateMode.apiValue,
          startDate: r == null ? null : formatIsoDate(r.start),
          endDate: r == null ? null : formatIsoDate(r.end),
          dateRangeLabel: label,
        );
    }
  }

  static const Map<String, String> _popularCurrencyFlags = <String, String>{
    'TRY': '🇹🇷',
    'USD': '🇺🇸',
    'EUR': '🇪🇺',
    'GBP': '🇬🇧',
    'THB': '🇹🇭',
    'JPY': '🇯🇵',
    'CHF': '🇨🇭',
    'AED': '🇦🇪',
    'SAR': '🇸🇦',
    'CAD': '🇨🇦',
    'AUD': '🇦🇺',
    'KRW': '🇰🇷',
    'IDR': '🇮🇩',
    'GEL': '🇬🇪',
    'AZN': '🇦🇿',
    'RSD': '🇷🇸',
    'BAM': '🇧🇦',
    'BGN': '🇧🇬',
    'PLN': '🇵🇱',
    'CZK': '🇨🇿',
    'HUF': '🇭🇺',
    'NOK': '🇳🇴',
    'SEK': '🇸🇪',
    'DKK': '🇩🇰',
    'CNY': '🇨🇳',
    'INR': '🇮🇳',
    'SGD': '🇸🇬',
    'MYR': '🇲🇾',
    'EGP': '🇪🇬',
    'MAD': '🇲🇦',
    'BRL': '🇧🇷',
    'MXN': '🇲🇽',
  };

  static const List<String> _popularCurrencyOrder = <String>[
    'EUR',
    'GBP',
    'THB',
    'JPY',
    'CHF',
    'AED',
    'SAR',
    'CAD',
    'AUD',
    'KRW',
    'IDR',
    'GEL',
    'AZN',
    'RSD',
    'BAM',
    'BGN',
    'PLN',
    'CZK',
    'HUF',
    'NOK',
    'SEK',
    'DKK',
    'CNY',
    'INR',
    'SGD',
    'EGP',
    'MAD',
    'BRL',
    'MXN',
  ];

  void setBudgetEnabled(bool enabled) {
    if (_isBudgetEnabled == enabled) return;
    _isBudgetEnabled = enabled;
    notifyListeners();
  }

  void toggleBudgetEnabled() {
    setBudgetEnabled(!_isBudgetEnabled);
  }

  void setUserCurrencyCode(String code) {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty || normalized == _userCurrencyCode) return;
    if (exchangeRateFor(normalized) == null) return;
    final previousCode = _userCurrencyCode;
    _minBudget = _minBudget <= 0
        ? 0.0
        : convertCurrencyAmount(
            _minBudget,
            fromCode: previousCode,
            toCode: normalized,
          );
    _maxBudget = _maxBudget == null
        ? null
        : convertCurrencyAmount(
            _maxBudget!,
            fromCode: previousCode,
            toCode: normalized,
          );
    _userCurrencyCode = normalized;
    _addedCountryCurrencyCodes.remove(normalized);
    notifyListeners();
  }

  void setBudgetCurrency(RouteBudgetCurrency newCurrency) {
    setUserCurrencyCode(newCurrency.code);
  }

  GeographyExchangeRate? exchangeRateFor(String code) {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) return null;
    final storeRate = _geographyStore?.rateFor(normalized);
    if (storeRate != null && storeRate.ratePerUsd > 0) {
      return storeRate;
    }
    return resolveBaselineExchangeRate(normalized);
  }

  double convertCurrencyAmount(
    double amount, {
    required String fromCode,
    required String toCode,
  }) {
    final from = fromCode.trim().toUpperCase();
    final to = toCode.trim().toUpperCase();
    if (from.isEmpty || to.isEmpty || from == to) {
      return amount;
    }
    if (_geographyStore != null) {
      return _geographyStore.convertAmount(
        amount,
        fromCode: from,
        toCode: to,
      );
    }
    final fromRate = resolveBaselineExchangeRate(from)?.ratePerUsd;
    final toRate = resolveBaselineExchangeRate(to)?.ratePerUsd;
    if (fromRate == null || fromRate <= 0 || toRate == null || toRate <= 0) {
      return amount;
    }
    return (amount / fromRate) * toRate;
  }

  String currencySymbolFor(String code) {
    final normalized = code.trim().toUpperCase();
    final rate = exchangeRateFor(normalized);
    if (rate != null && rate.symbol.trim().isNotEmpty) {
      return rate.symbol;
    }
    for (final continent in activeContinentsCatalog) {
      for (final country in continent.allCountries) {
        if (country.currencyCode == normalized &&
            country.currencySymbol.isNotEmpty) {
          return country.currencySymbol;
        }
      }
    }
    return normalized;
  }

  String currencyNameTrFor(String code) {
    final normalized = code.trim().toUpperCase();
    final rate = exchangeRateFor(normalized);
    if (rate != null && rate.nameTr.trim().isNotEmpty) {
      return rate.nameTr;
    }
    for (final continent in activeContinentsCatalog) {
      for (final country in continent.allCountries) {
        if (country.currencyCode == normalized &&
            country.currencyNameTr.isNotEmpty) {
          return country.currencyNameTr;
        }
      }
    }
    return normalized;
  }

  String currencyFlagFor(String code) {
    final normalized = code.trim().toUpperCase();
    return _popularCurrencyFlags[normalized] ?? '💱';
  }

  BuilderCountryCatalogItem? _findBuilderCountryByCode(String countryCode) {
    final upper = countryCode.trim().toUpperCase();
    if (upper.isEmpty) return null;
    for (final continent in activeContinentsCatalog) {
      for (final country in continent.allCountries) {
        if (country.code.toUpperCase() == upper) {
          return country;
        }
      }
    }
    final storeNode = _geographyStore?.findCountry(upper);
    if (storeNode != null) {
      return _mapCountryNodeToBuilder(storeNode, _geographyStore?.lang ?? 'tr');
    }
    return null;
  }

  /// Seçili ülkelerin (`selectedCountryCodes` + seçili şehirlerin ülkeleri)
  /// `userCurrencyCode` ve `secondaryCurrencyCode` dışındaki tekilleştirilmiş para birimleri.
  List<BuilderCountryCurrencyOption> get availableSelectedCountryCurrencies {
    final excludedCodes = <String>{_userCurrencyCode, secondaryCurrencyCode};
    final grouped = <String, _MutableCurrencyGroup>{};

    for (final countryCode in selectedDestinationCountryCodes) {
      final upperCountry = countryCode.trim().toUpperCase();
      if (upperCountry.isEmpty) continue;

      final builderCountry = _findBuilderCountryByCode(upperCountry);
      final fallback = resolveCountryCurrencyFallback(upperCountry);

      final currencyCode =
          (builderCountry?.currencyCode ?? fallback.code).trim().toUpperCase();
      if (currencyCode.isEmpty || excludedCodes.contains(currencyCode)) {
        continue;
      }

      final symbol = (builderCountry?.currencySymbol ?? '').isNotEmpty
          ? builderCountry!.currencySymbol
          : currencySymbolFor(currencyCode);
      final nameTr = (builderCountry?.currencyNameTr ?? '').isNotEmpty
          ? builderCountry!.currencyNameTr
          : currencyNameTrFor(currencyCode);
      final countryName = (builderCountry?.name ?? '').isNotEmpty
          ? builderCountry!.name
          : upperCountry;
      final flagEmoji = builderCountry?.flagEmoji ?? '';

      final group = grouped.putIfAbsent(
        currencyCode,
        () => _MutableCurrencyGroup(
          code: currencyCode,
          symbol: symbol,
          nameTr: nameTr,
        ),
      );
      if (countryName.isNotEmpty && !group.countryNames.contains(countryName)) {
        group.countryNames.add(countryName);
      }
      if (flagEmoji.isNotEmpty && !group.flagEmojis.contains(flagEmoji)) {
        group.flagEmojis.add(flagEmoji);
      }
    }

    return List<BuilderCountryCurrencyOption>.unmodifiable(
      grouped.values.map((g) => g.toOption()),
    );
  }

  /// Seçili ülke para birimleri dışında eklenebilecek popüler dünya para birimleri
  List<BuilderCountryCurrencyOption> get popularExtraCurrencies {
    final excluded = <String>{
      _userCurrencyCode,
      secondaryCurrencyCode,
      for (final opt in availableSelectedCountryCurrencies) opt.code,
    };

    final options = <BuilderCountryCurrencyOption>[];
    for (final code in _popularCurrencyOrder) {
      if (excluded.contains(code)) continue;
      final rate = exchangeRateFor(code);
      if (rate == null) continue;
      final flag = _popularCurrencyFlags[code];
      options.add(
        BuilderCountryCurrencyOption(
          code: code,
          symbol: rate.symbol.isNotEmpty ? rate.symbol : code,
          nameTr: rate.nameTr.isNotEmpty ? rate.nameTr : code,
          countryNames: const <String>[],
          flagEmojis: flag != null ? <String>[flag] : const <String>[],
        ),
      );
    }
    return List<BuilderCountryCurrencyOption>.unmodifiable(options);
  }

  /// Kullanıcının açıkça eklediği ülke para birimleri (varsayılan olarak boştur)
  List<BuilderCountryCurrencyOption> get addedCountryCurrencies {
    final selectedMap = <String, BuilderCountryCurrencyOption>{
      for (final opt in availableSelectedCountryCurrencies) opt.code: opt,
    };

    final result = <BuilderCountryCurrencyOption>[];
    for (final code in _addedCountryCurrencyCodes) {
      final fromSelected = selectedMap[code];
      if (fromSelected != null) {
        result.add(fromSelected);
        continue;
      }
      final rate = exchangeRateFor(code);
      final flag = _popularCurrencyFlags[code];
      result.add(
        BuilderCountryCurrencyOption(
          code: code,
          symbol: rate?.symbol ?? currencySymbolFor(code),
          nameTr: rate?.nameTr ?? currencyNameTrFor(code),
          countryNames: const <String>[],
          flagEmojis: flag != null ? <String>[flag] : const <String>[],
        ),
      );
    }
    return List<BuilderCountryCurrencyOption>.unmodifiable(result);
  }

  bool isCountryCurrencyAdded(String code) {
    final normalized = code.trim().toUpperCase();
    return _addedCountryCurrencyCodes.contains(normalized);
  }

  void addCountryCurrency(String code) {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty ||
        normalized == _userCurrencyCode ||
        normalized == secondaryCurrencyCode) {
      return;
    }
    if (exchangeRateFor(normalized) == null) return;
    if (_addedCountryCurrencyCodes.contains(normalized)) return;
    _addedCountryCurrencyCodes.add(normalized);
    notifyListeners();
  }

  void removeCountryCurrency(String code) {
    final normalized = code.trim().toUpperCase();
    if (_addedCountryCurrencyCodes.remove(normalized)) {
      notifyListeners();
    }
  }

  void toggleCountryCurrency(String code) {
    if (isCountryCurrencyAdded(code)) {
      removeCountryCurrency(code);
    } else {
      addCountryCurrency(code);
    }
  }

  void clearAddedCountryCurrencies() {
    if (_addedCountryCurrencyCodes.isEmpty) return;
    _addedCountryCurrencyCodes.clear();
    notifyListeners();
  }

  void updateBudgetRangeForCurrency({
    required String currencyCode,
    double? minAmount,
    double? maxAmount,
    bool clearMaxAmount = false,
  }) {
    if (minAmount == null && maxAmount == null && !clearMaxAmount) return;
    final normalized = currencyCode.trim().toUpperCase();
    final effectiveCode = normalized.isEmpty ? _userCurrencyCode : normalized;

    double toUserCurrency(double value) {
      final nonNegative = value.isNaN || value.isInfinite || value < 0
          ? 0.0
          : value;
      if (effectiveCode == _userCurrencyCode) {
        return nonNegative;
      }
      return convertCurrencyAmount(
        nonNegative,
        fromCode: effectiveCode,
        toCode: _userCurrencyCode,
      );
    }

    if (!_isBudgetEnabled) {
      _isBudgetEnabled = true;
    }

    if (clearMaxAmount) {
      if (minAmount != null) {
        _minBudget = toUserCurrency(minAmount);
      }
      _maxBudget = null;
    } else if (minAmount != null && maxAmount != null) {
      final convertedMin = toUserCurrency(minAmount);
      final convertedMax = toUserCurrency(maxAmount);
      _minBudget = math.min(convertedMin, convertedMax);
      _maxBudget = math.max(convertedMin, convertedMax);
    } else if (minAmount != null) {
      final convertedMin = toUserCurrency(minAmount);
      _minBudget = convertedMin;
      if (_maxBudget != null && _minBudget > _maxBudget!) {
        _maxBudget = _minBudget;
      }
    } else if (maxAmount != null) {
      final convertedMax = toUserCurrency(maxAmount);
      _maxBudget = convertedMax;
      if (_maxBudget! < _minBudget) {
        _minBudget = _maxBudget!;
      }
    }

    notifyListeners();
  }

  void updateRouteBudgetRange(double minVal, double? maxVal) {
    updateBudgetRangeForCurrency(
      currencyCode: _userCurrencyCode,
      minAmount: minVal,
      maxAmount: maxVal,
      clearMaxAmount: maxVal == null,
    );
  }

  ({double min, double? max}) budgetAmountForCurrency(String code) {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty || normalized == _userCurrencyCode) {
      return (min: _minBudget, max: _maxBudget);
    }
    return (
      min: convertCurrencyAmount(
        _minBudget,
        fromCode: _userCurrencyCode,
        toCode: normalized,
      ),
      max: _maxBudget == null
          ? null
          : convertCurrencyAmount(
              _maxBudget!,
              fromCode: _userCurrencyCode,
              toCode: normalized,
            ),
    );
  }

  static String formatGroupedInteger(double value) {
    final safeValue = value.isNaN || value.isInfinite || value < 0 ? 0.0 : value;
    final rounded = safeValue.round();
    final str = rounded.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(str[i]);
    }
    return buffer.toString();
  }

  static double? parseBudgetAmountInput(String raw) {
    final cleaned = raw.trim().replaceAll(' ', '');
    if (cleaned.isEmpty) return null;

    final digitsAndSeps = cleaned.replaceAll(RegExp(r'[^0-9.,]'), '');
    if (digitsAndSeps.isEmpty) return null;

    String normalized;
    final hasDot = digitsAndSeps.contains('.');
    final hasComma = digitsAndSeps.contains(',');
    if (hasDot && hasComma) {
      if (digitsAndSeps.lastIndexOf(',') > digitsAndSeps.lastIndexOf('.')) {
        normalized = digitsAndSeps.replaceAll('.', '').replaceAll(',', '.');
      } else {
        normalized = digitsAndSeps.replaceAll(',', '');
      }
    } else if (hasDot) {
      if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(digitsAndSeps)) {
        normalized = digitsAndSeps.replaceAll('.', '');
      } else {
        normalized = digitsAndSeps;
      }
    } else if (hasComma) {
      if (RegExp(r'^\d{1,3}(,\d{3})+$').hasMatch(digitsAndSeps)) {
        normalized = digitsAndSeps.replaceAll(',', '');
      } else {
        normalized = digitsAndSeps.replaceAll(',', '.');
      }
    } else {
      normalized = digitsAndSeps;
    }

    final parsed = double.tryParse(normalized);
    if (parsed == null || parsed.isNaN || parsed.isInfinite || parsed < 0) {
      return null;
    }
    return parsed;
  }

  String formatAmountForCurrency(double value, String code) {
    final normalized = code.trim().toUpperCase();
    final grouped = formatGroupedInteger(value);
    final symbol = currencySymbolFor(normalized);
    final needsSpace =
        symbol.length >= 3 && RegExp(r'^[A-Za-z.]+$').hasMatch(symbol);
    return needsSpace ? '$symbol $grouped' : '$symbol$grouped';
  }

  String formatCurrencyAmount(double value) =>
      formatAmountForCurrency(value, _userCurrencyCode);

  static String _formatExchangeRateValue(double value) {
    if (value >= 100) {
      return formatGroupedInteger(value);
    }
    return value.toStringAsFixed(2).replaceAll('.', ',');
  }

  String exchangeRateSummary(String fromCode, String toCode) {
    final from = fromCode.trim().toUpperCase();
    final to = toCode.trim().toUpperCase();
    final fromSymbol = currencySymbolFor(from);
    final toSymbol = currencySymbolFor(to);
    if (from.isEmpty || to.isEmpty || from == to) {
      return '1 $fromSymbol = 1 $toSymbol';
    }
    final unitRate = convertCurrencyAmount(1, fromCode: from, toCode: to);
    if (unitRate < 0.1) {
      final perThousand = convertCurrencyAmount(
        1000,
        fromCode: from,
        toCode: to,
      );
      return '1.000 $fromSymbol ≈ ${_formatExchangeRateValue(perThousand)} $toSymbol';
    }
    return '1 $fromSymbol ≈ ${_formatExchangeRateValue(unitRate)} $toSymbol';
  }

  String get formattedBudgetSummary {
    if (!_isBudgetEnabled) return 'Bütçe Sınırı Yok';
    final maxVal = _maxBudget;
    if (maxVal == null) {
      if (_minBudget <= 0) {
        return '${formatAmountForCurrency(0, _userCurrencyCode)} – Sınırsız';
      }
      final primaryPlus =
          '${formatAmountForCurrency(_minBudget, _userCurrencyCode)}+';
      if (_userCurrencyCode == secondaryCurrencyCode) {
        return primaryPlus;
      }
      final secondaryRange = budgetAmountForCurrency(secondaryCurrencyCode);
      final secondaryPlus =
          '${formatAmountForCurrency(secondaryRange.min, secondaryCurrencyCode)}+';
      return '$primaryPlus ($secondaryPlus)';
    }

    final primaryText =
        '${formatAmountForCurrency(_minBudget, _userCurrencyCode)} – ${formatAmountForCurrency(maxVal, _userCurrencyCode)}';
    if (_userCurrencyCode == secondaryCurrencyCode) {
      return primaryText;
    }
    final secondaryRange = budgetAmountForCurrency(secondaryCurrencyCode);
    final secondaryText =
        '${formatAmountForCurrency(secondaryRange.min, secondaryCurrencyCode)} – ${formatAmountForCurrency(secondaryRange.max!, secondaryCurrencyCode)}';
    return '$primaryText ($secondaryText)';
  }

  void updateAdultsCount(int delta) {
    final next = (_adultsCount + delta).clamp(1, 16);
    if (next == _adultsCount) return;
    _adultsCount = next;
    notifyListeners();
  }

  void updateChildrenCount(int delta) {
    final next = (_childrenCount + delta).clamp(0, 12);
    if (next == _childrenCount) return;
    _childrenCount = next;
    notifyListeners();
  }

  // ===========================================================================
  // 4. ADIM SONRASI ROTA KURGULAMA & SWIPE & PICK MEKAN DESTESİ DURUM YÖNETİMİ
  // ===========================================================================

  bool _isRouteCreationFlowActive = true;
  bool get isRouteCreationFlowActive => _isRouteCreationFlowActive;

  RouteCreationStage _creationStage = RouteCreationStage.swipeDeck;
  RouteCreationStage get creationStage => _creationStage;

  /// Rota Oluşturma 3 aşamalı üst başlık metni (`Mekanlar` -> `Planlama` -> `Gereksinimler`).
  String get currentStageHeaderTitle {
    switch (_creationStage) {
      case RouteCreationStage.dayPlanning:
        return 'Planlama';
      case RouteCreationStage.requirements:
        return 'Gereksinimler';
      case RouteCreationStage.swipeDeck:
      case RouteCreationStage.modeSelection:
      case RouteCreationStage.privateToursRedirect:
        return 'Mekanlar';
    }
  }

  final Set<RouteDeckSourceMode> _activeDeckSourceModes = <RouteDeckSourceMode>{
    RouteDeckSourceMode.originalRoute,
  };
  Set<RouteDeckSourceMode> get activeDeckSourceModes =>
      Set<RouteDeckSourceMode>.unmodifiable(_activeDeckSourceModes);

  final Set<String> _activeDeckTravelers = <String>{};
  Set<String> get activeDeckTravelers =>
      Set<String>.unmodifiable(_activeDeckTravelers);

  DeckTravelerScope _deckTravelerScope = DeckTravelerScope.local;
  DeckTravelerScope get deckTravelerScope => _deckTravelerScope;

  final List<SwipeDeckPlaceItem> _selectedDeckPlaces = <SwipeDeckPlaceItem>[];
  List<SwipeDeckPlaceItem> get selectedDeckPlaces =>
      List<SwipeDeckPlaceItem>.unmodifiable(_selectedDeckPlaces);

  final List<SwipeDeckPlaceItem> _dismissedDeckPlaces = <SwipeDeckPlaceItem>[];
  List<SwipeDeckPlaceItem> get dismissedDeckPlaces =>
      List<SwipeDeckPlaceItem>.unmodifiable(_dismissedDeckPlaces);

  final List<SwipeDeckHistoryEntry> _swipeHistory = <SwipeDeckHistoryEntry>[];
  List<SwipeDeckHistoryEntry> get swipeHistory =>
      List<SwipeDeckHistoryEntry>.unmodifiable(_swipeHistory);

  bool get canUndoSwipe => _swipeHistory.isNotEmpty;

  /// Kullanıcının Swipe & Pick ekranında sağa/sola kaydırarak değerlendirdiği
  /// en az 1 mekan bulunup bulunmadığını döndürür.
  bool get hasSwipedDeckProgress =>
      _selectedDeckPlaces.isNotEmpty ||
      _dismissedDeckPlaces.isNotEmpty ||
      _swipeHistory.isNotEmpty;

  /// Swipe & Pick ekranında sağa veya sola kaydırılan toplam mekan sayısı.
  int get totalEvaluatedDeckPlacesCount =>
      _selectedDeckPlaces.length + _dismissedDeckPlaces.length;

  /// Birleşik sol üst başlık 1. satırı:
  /// - Şehir seçiliyse yalnızca seçili şehirler (`'Sevilla, Cadiz'`)
  /// - Şehir yok ama ülke seçiliyse seçili ülke adları (`'İngiltere, İspanya'`)
  /// - Hiç konum seçilmediyse `'Konum Seç'`
  String get swipeDeckHeaderCitiesLabel {
    if (_selectedCityKeys.isNotEmpty) {
      final cities = <String>[];
      final seen = <String>{};
      for (final key in _selectedCityKeys) {
        final idx = key.indexOf(':');
        if (idx >= 0 && idx + 1 < key.length) {
          final cityName = key.substring(idx + 1).trim();
          if (cityName.isNotEmpty && seen.add(_normalizeTr(cityName))) {
            cities.add(cityName);
          }
        }
      }
      if (cities.isNotEmpty) {
        return cities.join(', ');
      }
    }

    if (_selectedCountryCodes.isNotEmpty) {
      final nameByCode = <String, String>{};
      for (final continent in activeContinentsCatalog) {
        for (final sub in continent.subRegions) {
          for (final country in sub.countries) {
            nameByCode[country.code.toUpperCase()] = country.name;
          }
        }
      }
      final names = <String>[];
      final seen = <String>{};
      for (final code in _selectedCountryCodes) {
        final upper = code.trim().toUpperCase();
        if (upper.isEmpty) continue;
        final label = nameByCode[upper] ?? upper;
        if (seen.add(upper)) {
          names.add(label);
        }
      }
      if (names.isNotEmpty) {
        return names.join(', ');
      }
    }

    return 'Konum Seç';
  }

  /// Deste kartı konum başlığı 1. satırı: seçili ülke adları
  /// (`'Avusturya, Macaristan'`). Ülke seçilmediyse `null`.
  String? get swipeDeckHeaderCountriesLabel {
    if (_selectedCountryCodes.isEmpty) return null;
    final nameByCode = <String, String>{};
    for (final continent in activeContinentsCatalog) {
      for (final sub in continent.subRegions) {
        for (final country in sub.countries) {
          nameByCode[country.code.toUpperCase()] = country.name;
        }
      }
    }
    final names = <String>[];
    final seen = <String>{};
    for (final code in _selectedCountryCodes) {
      final upper = code.trim().toUpperCase();
      if (upper.isEmpty || !seen.add(upper)) continue;
      names.add(nameByCode[upper] ?? upper);
    }
    return names.isEmpty ? null : names.join(', ');
  }

  /// Deste kartı konum başlığı 2. satırı: seçili şehirler (`'Viyana, Budapeşte'`).
  /// Şehir seçilmediyse `null`.
  String? get swipeDeckHeaderSelectedCitiesLabel {
    final cities = <String>[];
    final seen = <String>{};
    for (final key in _selectedCityKeys) {
      final idx = key.indexOf(':');
      if (idx >= 0 && idx + 1 < key.length) {
        final cityName = key.substring(idx + 1).trim();
        if (cityName.isNotEmpty && seen.add(_normalizeTr(cityName))) {
          cities.add(cityName);
        }
      }
    }
    return cities.isEmpty ? null : cities.join(', ');
  }

  /// Sol üst başlık 1. satır alias'ı (`swipeDeckHeaderCitiesLabel`).
  String get swipeDeckHeaderTitleLabel => swipeDeckHeaderCitiesLabel;

  /// Sadeleştirilmiş sol üst başlık 2. satırı: yalnızca aktif kaynak özeti
  /// (`'Özgün Rota'`, `'Gezgin Rotaları'` veya `'Özgün + Gezgin Rotaları'`).
  String get compactDeckSourceSummaryLabel {
    final hasOriginal =
        _activeDeckSourceModes.contains(RouteDeckSourceMode.originalRoute);
    final hasTraveler =
        _activeDeckSourceModes.contains(RouteDeckSourceMode.travelerRoutes);
    if (hasOriginal && hasTraveler) {
      return 'Özgün + Gezgin Rotaları';
    }
    if (hasTraveler) {
      return RouteDeckSourceMode.travelerRoutes.titleTr;
    }
    return RouteDeckSourceMode.originalRoute.titleTr;
  }

  /// Birleşik sol üst başlık 2. satırı için kompakt tarih özeti.
  String get compactDateSummaryLabel {
    switch (_dateMode) {
      case RouteDateMode.customRange:
      case RouteDateMode.instantTrip:
        final range = _dateMode == RouteDateMode.instantTrip
            ? _instantTripRange
            : _customDateRange;
        if (range == null) return 'Esnek';
        final s = DateTime(range.start.year, range.start.month, range.start.day);
        final e = DateTime(range.end.year, range.end.month, range.end.day);
        if (s == e) {
          return '${s.day} ${turkishShortMonthNames[s.month - 1]}';
        }
        if (s.year == e.year && s.month == e.month) {
          return '${s.day}–${e.day} ${turkishShortMonthNames[e.month - 1]}';
        }
        return '${s.day} ${turkishShortMonthNames[s.month - 1]}–${e.day} ${turkishShortMonthNames[e.month - 1]}';
      case RouteDateMode.seasons:
        if (_selectedSeasons.isEmpty) return 'Esnek';
        final labels = <String>[
          for (final season in RouteSeason.values)
            if (_selectedSeasons.contains(season)) season.labelTr,
        ];
        return labels.isEmpty ? 'Esnek' : labels.join(', ');
      case RouteDateMode.flexible:
        final start = _flexibleStartMonth;
        if (start == null) return 'Esnek';
        final end = _flexibleEndMonth;
        if (end == null || (end.year == start.year && end.month == start.month)) {
          return turkishShortMonthNames[start.month - 1];
        }
        return '${turkishShortMonthNames[start.month - 1]}–${turkishShortMonthNames[end.month - 1]}';
    }
  }

  /// Birleşik sol üst başlık 2. satırı için kompakt bütçe özeti.
  String get compactBudgetSummaryLabel {
    if (!_isBudgetEnabled) return 'Bütçe Yok';
    final maxVal = _maxBudget;
    if (maxVal == null && _minBudget <= 0) {
      return '${formatAmountForCurrency(0, _userCurrencyCode)}–Sınırsız';
    }
    if (maxVal == null && _minBudget > 0) {
      return '${formatAmountForCurrency(_minBudget, _userCurrencyCode)}+';
    }
    return '${formatAmountForCurrency(_minBudget, _userCurrencyCode)}–${formatAmountForCurrency(maxVal!, _userCurrencyCode)}';
  }

  /// Birleşik sol üst başlık 2. satırı için kompakt ziyaretçi özeti.
  String get compactTravelersSummaryLabel => '$totalTravelersCount Kişi';

  /// Birleşik sol üst başlık 2. satırı: tam sırayla Tarih • Bütçe • Kişi Sayısı.
  String get swipeDeckHeaderCompactMetaLabel =>
      '$compactDateSummaryLabel • $compactBudgetSummaryLabel • $compactTravelersSummaryLabel';

  int _currentPhotoIndex = 0;
  int get currentPhotoIndex => _currentPhotoIndex;

  int _currentDeckIndex = 0;

  /// Kategorize edilmemiş (`remainingDeckPlaces`) mekanlar arasındaki aktif konum imleci.
  int get currentDeckIndex {
    final list = remainingDeckPlaces;
    if (list.isEmpty) return 0;
    return _currentDeckIndex.clamp(0, list.length - 1);
  }

  /// Birden fazla kategorize edilmemiş mekan kaldığında dikey kaydırma aktif olur.
  bool get hasMultipleRemainingDeckPlaces => remainingDeckPlaces.length > 1;

  bool _didJustLoopUncategorized = false;

  /// Son işlemde liste sonuna gelinip kategorize edilmemiş mekanların başına sarıldı mı?
  bool get didJustLoopUncategorized => _didJustLoopUncategorized;

  String? _prioritizedRestoredPlaceId;

  // --- Canlı DB Swipe & Pick Mekan Destesi Durumları ---
  List<SwipeDeckPlaceItem> _remoteSwipeDeckPlaces = <SwipeDeckPlaceItem>[];
  bool _isLoadingSwipeDeck = false;
  bool get isLoadingSwipeDeck => _isLoadingSwipeDeck;
  String? _swipeDeckErrorMessage;
  String? get swipeDeckErrorMessage => _swipeDeckErrorMessage;
  bool _hasLoadedRemoteSwipeDeck = false;
  bool get hasLoadedRemoteSwipeDeck => _hasLoadedRemoteSwipeDeck;
  int _swipeDeckLoadGeneration = 0;

  /// Keşif destesindeki seçili kategoriler (boş = Tümü). Çoklu seçimlidir.
  final Set<DeckPlaceCategory> _deckPlaceCategories = <DeckPlaceCategory>{};

  /// Seçili kategoriler, enum sırasıyla.
  List<DeckPlaceCategory> get deckPlaceCategories => DeckPlaceCategory.values
      .where(_deckPlaceCategories.contains)
      .toList(growable: false);

  bool isDeckPlaceCategorySelected(DeckPlaceCategory category) =>
      _deckPlaceCategories.contains(category);

  /// Kart üstündeki hap: kategoriyi seçer / seçimden çıkarır.
  void toggleDeckPlaceCategory(DeckPlaceCategory category) {
    final next = Set<DeckPlaceCategory>.of(_deckPlaceCategories);
    if (!next.remove(category)) next.add(category);
    setDeckPlaceCategories(next);
  }

  /// Seçimi topluca uygular (boş küme = Tümü). Değişince deste backend'den
  /// `deck_categories` ile yeniden yüklenir.
  void setDeckPlaceCategories(Iterable<DeckPlaceCategory> categories) {
    final next = Set<DeckPlaceCategory>.of(categories);
    if (next.length == _deckPlaceCategories.length &&
        next.containsAll(_deckPlaceCategories)) {
      return;
    }
    _deckPlaceCategories
      ..clear()
      ..addAll(next);
    notifyListeners();
    if (isSwipeDeckRemoteEnabled) {
      unawaited(loadSwipeDeckPlaces());
    }
  }

  // --- Canlı DB Gezgin Filtresi Durumları ---
  List<DeckTravelerItem> _remoteLocalDeckTravelers = <DeckTravelerItem>[];
  List<DeckTravelerItem> _remoteGlobalDeckTravelers = <DeckTravelerItem>[];
  final Map<String, DeckTravelerItem> _remoteTravelersByDisplayName =
      <String, DeckTravelerItem>{};
  bool _isLoadingDeckTravelers = false;
  bool get isLoadingDeckTravelers => _isLoadingDeckTravelers;
  String? _deckTravelersErrorMessage;
  String? get deckTravelersErrorMessage => _deckTravelersErrorMessage;
  bool _hasLoadedLocalDeckTravelers = false;
  bool _hasLoadedGlobalDeckTravelers = false;
  String? _loadedLocalTravelersCountriesSignature;
  bool get hasLoadedRemoteDeckTravelers =>
      _deckTravelerScope == DeckTravelerScope.local
          ? _hasLoadedLocalDeckTravelers
          : _hasLoadedGlobalDeckTravelers;
  int _deckTravelersLoadGeneration = 0;

  // --- Canlı DB Elle Mekan Arama Durumları ---
  List<SwipeDeckPlaceItem> _remoteManualSearchResults = <SwipeDeckPlaceItem>[];
  List<SwipeDeckPlaceItem> get remoteManualSearchResults =>
      List<SwipeDeckPlaceItem>.unmodifiable(_remoteManualSearchResults);
  bool _isSearchingRemoteDeckPlaces = false;
  bool get isSearchingRemoteDeckPlaces => _isSearchingRemoteDeckPlaces;
  String? _remoteManualSearchErrorMessage;
  String? get remoteManualSearchErrorMessage =>
      _remoteManualSearchErrorMessage;
  bool _hasExecutedRemoteManualSearch = false;
  bool get hasExecutedRemoteManualSearch => _hasExecutedRemoteManualSearch;
  int _manualSearchGeneration = 0;

  /// Son tamamlanan canlı DB elle aramasının metni (sonuçların hangi sorguya ait olduğunu bilmek için).
  String? _lastCompletedRemoteManualSearchQuery;

  /// Biriken canlı sonuçların ait olduğu metin ve sayfalama durumu.
  String? _deckManualSearchQuery;
  bool _remoteManualSearchHasMore = true;

  // --- Elle Mekan Arama: Google Places (arama motoru) araması ---
  /// Google araması için gereken en kısa metin (backend ile aynı kural).
  static const int minManualGoogleSearchQueryLength = 3;

  ManualGoogleSearchStatus _manualGoogleSearchStatus =
      ManualGoogleSearchStatus.idle;
  ManualGoogleSearchStatus get manualGoogleSearchStatus =>
      _manualGoogleSearchStatus;
  String? _manualGoogleSearchQuery;
  String? get manualGoogleSearchQuery => _manualGoogleSearchQuery;
  List<SwipeDeckPlaceItem> _manualGoogleSearchResults =
      const <SwipeDeckPlaceItem>[];
  List<SwipeDeckPlaceItem> get manualGoogleSearchResults =>
      _manualGoogleSearchResults;
  String? _manualGoogleSearchErrorMessage;
  String? get manualGoogleSearchErrorMessage => _manualGoogleSearchErrorMessage;
  List<String> _manualGoogleSearchedCountryLabels = const <String>[];
  int _manualGoogleSearchGeneration = 0;

  // --- Keşif Destesi: Keşif Listelerin (kart arka yüzü, bayrak butonu) ---
  List<DeckFlaggedPlace> _flaggedDeckPlaces = const <DeckFlaggedPlace>[];

  /// Kullanıcının listelerine kaydettiği, destede seçili ülkelerdeki mekanlar
  /// (en son kaydedilen önce).
  List<DeckFlaggedPlace> get flaggedDeckPlaces => _flaggedDeckPlaces;
  List<DeckSavedList> _flaggedDeckLists = const <DeckSavedList>[];

  /// Kullanıcının tüm kişisel listeleri (liste hapları).
  List<DeckSavedList> get flaggedDeckLists => _flaggedDeckLists;
  bool _isLoadingFlaggedDeckPlaces = false;
  bool get isLoadingFlaggedDeckPlaces => _isLoadingFlaggedDeckPlaces;
  String? _flaggedDeckPlacesErrorMessage;
  String? get flaggedDeckPlacesErrorMessage => _flaggedDeckPlacesErrorMessage;
  int _flaggedDeckPlacesGeneration = 0;

  /// Mekan kaydırma destesi için yerel ve global gezgin kataloğu
  static const List<DeckTravelerItem> deckTravelersCatalog = <DeckTravelerItem>[
    DeckTravelerItem(
      id: 'oliver-bennett',
      displayName: 'Oliver Bennett',
      homeCountryCode: 'GB',
      homeCountryName: 'İngiltere',
      homeCityName: 'Londra',
      flagEmoji: '🇬🇧',
      rankTitle: 'Yerel Kaşif',
      routesCount: 18,
      isGlobalExplorer: true,
    ),
    DeckTravelerItem(
      id: 'charlotte-davies',
      displayName: 'Charlotte Davies',
      homeCountryCode: 'GB',
      homeCountryName: 'İngiltere',
      homeCityName: 'Londra',
      flagEmoji: '🇬🇧',
      rankTitle: 'Şehir Rehberi',
      routesCount: 14,
      isGlobalExplorer: false,
    ),
    DeckTravelerItem(
      id: 'elena-morales',
      displayName: 'Elena Morales',
      homeCountryCode: 'ES',
      homeCountryName: 'İspanya',
      homeCityName: 'Sevilla',
      flagEmoji: '🇪🇸',
      rankTitle: 'Endülüs Uzmanı',
      routesCount: 22,
      isGlobalExplorer: true,
    ),
    DeckTravelerItem(
      id: 'carlos-mendoza',
      displayName: 'Carlos Mendoza',
      homeCountryCode: 'ES',
      homeCountryName: 'İspanya',
      homeCityName: 'Cadiz',
      flagEmoji: '🇪🇸',
      rankTitle: 'Yerel Kaşif',
      routesCount: 11,
      isGlobalExplorer: false,
    ),
    DeckTravelerItem(
      id: 'furkan-guner',
      displayName: 'Furkan Güner',
      homeCountryCode: 'TR',
      homeCountryName: 'Türkiye',
      homeCityName: 'İzmir',
      flagEmoji: '🇹🇷',
      rankTitle: 'Bölge Öncüsü',
      routesCount: 27,
      isGlobalExplorer: true,
    ),
    DeckTravelerItem(
      id: 'elif-yilmaz',
      displayName: 'Elif Yılmaz',
      homeCountryCode: 'TR',
      homeCountryName: 'Türkiye',
      homeCityName: 'İstanbul',
      flagEmoji: '🇹🇷',
      rankTitle: 'Kültür Gezgini',
      routesCount: 19,
      isGlobalExplorer: true,
    ),
    DeckTravelerItem(
      id: 'zeynep-kaya',
      displayName: 'Zeynep Kaya',
      homeCountryCode: 'TR',
      homeCountryName: 'Türkiye',
      homeCityName: 'İzmir',
      flagEmoji: '🇹🇷',
      rankTitle: 'Yerel Kaşif',
      routesCount: 15,
      isGlobalExplorer: true,
    ),
    DeckTravelerItem(
      id: 'camille-laurent',
      displayName: 'Camille Laurent',
      homeCountryCode: 'FR',
      homeCountryName: 'Fransa',
      homeCityName: 'Paris',
      flagEmoji: '🇫🇷',
      rankTitle: 'Paris Uzmanı',
      routesCount: 24,
      isGlobalExplorer: true,
    ),
    DeckTravelerItem(
      id: 'marco-polo',
      displayName: 'Marco Polo',
      homeCountryCode: 'IT',
      homeCountryName: 'İtalya',
      homeCityName: 'Venedik',
      flagEmoji: '🇮🇹',
      rankTitle: 'Global Efsane',
      routesCount: 64,
      isGlobalExplorer: true,
    ),
    DeckTravelerItem(
      id: 'sofia-rossi',
      displayName: 'Sofia Rossi',
      homeCountryCode: 'IT',
      homeCountryName: 'İtalya',
      homeCityName: 'Roma',
      flagEmoji: '🇮🇹',
      rankTitle: 'Sanat & Tarih Gezgini',
      routesCount: 21,
      isGlobalExplorer: true,
    ),
    DeckTravelerItem(
      id: 'kenji-takahashi',
      displayName: 'Kenji Takahashi',
      homeCountryCode: 'JP',
      homeCountryName: 'Japonya',
      homeCityName: 'Tokyo',
      flagEmoji: '🇯🇵',
      rankTitle: 'Asya Kaşifi',
      routesCount: 31,
      isGlobalExplorer: true,
    ),
    DeckTravelerItem(
      id: 'lukas-weber',
      displayName: 'Lukas Weber',
      homeCountryCode: 'DE',
      homeCountryName: 'Almanya',
      homeCityName: 'Berlin',
      flagEmoji: '🇩🇪',
      rankTitle: 'Avrupa Kaşifi',
      routesCount: 16,
      isGlobalExplorer: true,
    ),
  ];

  /// Geriye uyumlu gezgin adları listesi (katalogdaki tüm gezginler)
  static List<String> get availableDeckTravelers =>
      deckTravelersCatalog.map((t) => t.displayName).toList(growable: false);

  static const List<CorporateTourPackagePreview> corporateTourPackagesCatalog =
      <CorporateTourPackagePreview>[
    CorporateTourPackagePreview(
      id: 'tour-uk-royal',
      title: 'Britanya & Londra Kraliyet Rotaları',
      operatorName: 'Compass Signature Tours',
      countryCode: 'GB',
      locationSummary: 'İngiltere • Londra, York, Manchester',
      durationLabel: '5 Gün / 4 Gece',
      priceLabel: '€1.290 / Kişi',
      highlights: <String>[
        'Big Ben & Westminster VIP Rehberli Yürüyüş',
        'Thames Nehri Akşam Yemeği Kruvaziyeri',
        'British Museum Özel Koleksiyon Turu',
      ],
    ),
    CorporateTourPackagePreview(
      id: 'tour-es-andalusia',
      title: 'Endülüs & İspanya Kültür Mirası Paketi',
      operatorName: 'Iberia Heritage Travel',
      countryCode: 'ES',
      locationSummary: 'İspanya • Sevilla, Cadiz, Madrid, Barselona',
      durationLabel: '6 Gün / 5 Gece',
      priceLabel: '€1.150 / Kişi',
      highlights: <String>[
        'Plaza de España & Real Alcázar Hızlı Geçiş',
        'Sevilla Otantik Flamenko & Tapas Gecesi',
        'Sagrada Família Mimari Rehberlik',
      ],
    ),
    CorporateTourPackagePreview(
      id: 'tour-tr-aegean',
      title: 'Ege & Antik İyonya Keşif Turu',
      operatorName: 'Anatolia Grand Expeditions',
      countryCode: 'TR',
      locationSummary: 'Türkiye • İzmir, İstanbul, Fethiye',
      durationLabel: '4 Gün / 3 Gece',
      priceLabel: '₺24.500 / Kişi',
      highlights: <String>[
        'Efes Antik Kenti Arkeolog Eşliğinde Gezi',
        'Kordon & Kemeraltı Gastronomi Durakları',
        'Ölüdeniz Tekne ve Koy Rotası',
      ],
    ),
  ];

  static const List<SwipeDeckPlaceItem> mockSwipeDeckPlacesCatalog =
      <SwipeDeckPlaceItem>[
    SwipeDeckPlaceItem(
      id: 'gb-london-big-ben',
      name: 'Big Ben',
      countryCode: 'GB',
      countryName: 'İngiltere',
      cityName: 'Londra',
      photoUrls: <String>[
        'https://images.unsplash.com/photo-1513635269975-59663e0ac1ad?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1529655683826-aba9b3e77383?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1486299267070-83823f5448dd?auto=format&fit=crop&w=900&q=80',
      ],
      photoCaptions: <String>[
        'Westminster Köprüsü Kadrajı',
        'Thames Nehri Gün Batımı',
        'Saat Kulesi Mimari Detay',
      ],
      supportedModes: <RouteDeckSourceMode>{
        RouteDeckSourceMode.originalRoute,
        RouteDeckSourceMode.travelerRoutes,
      },
      travelerAuthor: 'Oliver Bennett',
      estimatedDurationMinutes: 60,
    ),
    SwipeDeckPlaceItem(
      id: 'gb-london-tower-bridge',
      name: 'Tower Bridge',
      countryCode: 'GB',
      countryName: 'İngiltere',
      cityName: 'Londra',
      photoUrls: <String>[
        'https://images.unsplash.com/photo-1513635269975-59663e0ac1ad?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1533929736458-ca588d08c8be?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1505761671935-60b3a7427bad?auto=format&fit=crop&w=900&q=80',
      ],
      photoCaptions: <String>[
        'Kule Köprüsü Panoraması',
        'Gece Işıklandırması',
        'Yürüyüş Yolu Görünümü',
      ],
      supportedModes: <RouteDeckSourceMode>{
        RouteDeckSourceMode.originalRoute,
        RouteDeckSourceMode.travelerRoutes,
      },
      travelerAuthor: 'Charlotte Davies',
      estimatedDurationMinutes: 75,
    ),
    SwipeDeckPlaceItem(
      id: 'gb-london-british-museum',
      name: 'British Museum',
      countryCode: 'GB',
      countryName: 'İngiltere',
      cityName: 'Londra',
      photoUrls: <String>[
        'https://images.unsplash.com/photo-1574359411659-15573a27fd0c?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1518998053901-5348d3961a04?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1544967082-d9d25d867d66?auto=format&fit=crop&w=900&q=80',
      ],
      photoCaptions: <String>[
        'Büyük Avlu Kubbesi',
        'Antik Koleksiyon Galerisi',
        'Giriş Sütunları',
      ],
      supportedModes: <RouteDeckSourceMode>{
        RouteDeckSourceMode.originalRoute,
      },
      travelerAuthor: 'Marco Polo',
      estimatedDurationMinutes: 180,
    ),
    SwipeDeckPlaceItem(
      id: 'es-sevilla-plaza-espana',
      name: 'Plaza de España',
      countryCode: 'ES',
      countryName: 'İspanya',
      cityName: 'Sevilla',
      photoUrls: <String>[
        'https://images.unsplash.com/photo-1558642084-fd07fae5282e?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1509840841025-9088ba78a826?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1543783207-ec64e4d95325?auto=format&fit=crop&w=900&q=80',
      ],
      photoCaptions: <String>[
        'Yarım Ay Meydan Panoraması',
        'Seramik Köprü ve Kanal',
        'Endülüs Kemerleri',
      ],
      supportedModes: <RouteDeckSourceMode>{
        RouteDeckSourceMode.originalRoute,
        RouteDeckSourceMode.travelerRoutes,
      },
      travelerAuthor: 'Elena Morales',
      estimatedDurationMinutes: 90,
    ),
    SwipeDeckPlaceItem(
      id: 'es-sevilla-real-alcazar',
      name: 'Real Alcázar Sarayı',
      countryCode: 'ES',
      countryName: 'İspanya',
      cityName: 'Sevilla',
      photoUrls: <String>[
        'https://images.unsplash.com/photo-1539037116277-4db20889f2d4?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1558642084-fd07fae5282e?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1512753360435-329c4535a9a7?auto=format&fit=crop&w=900&q=80',
      ],
      photoCaptions: <String>[
        'Mudejar Avlusu',
        'Kraliyet Bahçeleri',
        'Elçiler Salonu Kubbesi',
      ],
      supportedModes: <RouteDeckSourceMode>{
        RouteDeckSourceMode.travelerRoutes,
      },
      travelerAuthor: 'Carlos Mendoza',
      estimatedDurationMinutes: 150,
    ),
    SwipeDeckPlaceItem(
      id: 'es-cadiz-cathedral',
      name: 'Cadiz Katedrali',
      countryCode: 'ES',
      countryName: 'İspanya',
      cityName: 'Cadiz',
      photoUrls: <String>[
        'https://images.unsplash.com/photo-1509840841025-9088ba78a826?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1543783207-ec64e4d95325?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1558642084-fd07fae5282e?auto=format&fit=crop&w=900&q=80',
      ],
      photoCaptions: <String>[
        'Altın Kubbe ve Okyanus Kıyısı',
        'Katedral Meydanı',
        'Çan Kulesi Manzarası',
      ],
      supportedModes: <RouteDeckSourceMode>{
        RouteDeckSourceMode.originalRoute,
      },
      travelerAuthor: 'Elif Yılmaz',
      estimatedDurationMinutes: 60,
    ),
    SwipeDeckPlaceItem(
      id: 'tr-izmir-efes',
      name: 'Efes Antik Kenti',
      countryCode: 'TR',
      countryName: 'Türkiye',
      cityName: 'İzmir',
      photoUrls: <String>[
        'https://images.unsplash.com/photo-1589561454226-796a8aa89b05?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1524231757912-21f4fe3a7200?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1541432901042-2d8bd64b4a9b?auto=format&fit=crop&w=900&q=80',
      ],
      photoCaptions: <String>[
        'Celsus Kütüphanesi Cephesi',
        'Büyük Antik Tiyatro',
        'Kuretler Caddesi',
      ],
      supportedModes: <RouteDeckSourceMode>{
        RouteDeckSourceMode.originalRoute,
        RouteDeckSourceMode.travelerRoutes,
      },
      travelerAuthor: 'Furkan Güner',
      estimatedDurationMinutes: 180,
    ),
    SwipeDeckPlaceItem(
      id: 'tr-izmir-saat-kulesi',
      name: 'İzmir Saat Kulesi',
      countryCode: 'TR',
      countryName: 'Türkiye',
      cityName: 'İzmir',
      photoUrls: <String>[
        'https://images.unsplash.com/photo-1569336415962-a4bd9f69cd83?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1524231757912-21f4fe3a7200?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1541432901042-2d8bd64b4a9b?auto=format&fit=crop&w=900&q=80',
      ],
      photoCaptions: <String>[
        'Konak Meydanı Görünümü',
        'Körfez Gün Batımı',
        'Taş İşlemeli Kemer Detayı',
      ],
      supportedModes: <RouteDeckSourceMode>{
        RouteDeckSourceMode.travelerRoutes,
      },
      travelerAuthor: 'Zeynep Kaya',
      estimatedDurationMinutes: 45,
    ),
    SwipeDeckPlaceItem(
      id: 'fr-paris-eiffel',
      name: 'Eyfel Kulesi',
      countryCode: 'FR',
      countryName: 'Fransa',
      cityName: 'Paris',
      photoUrls: <String>[
        'https://images.unsplash.com/photo-1502602898657-3e91760cbb34?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1499856871958-5b9627545d1a?auto=format&fit=crop&w=900&q=80',
        'https://images.unsplash.com/photo-1511739001486-6bfe10ce785f?auto=format&fit=crop&w=900&q=80',
      ],
      photoCaptions: <String>[
        'Champ de Mars Görünümü',
        'Seine Nehri Kıyısı',
        'Gece Işıltısı',
      ],
      supportedModes: <RouteDeckSourceMode>{
        RouteDeckSourceMode.originalRoute,
        RouteDeckSourceMode.travelerRoutes,
      },
      travelerAuthor: 'Camille Laurent',
      estimatedDurationMinutes: 120,
    ),
  ];

  /// 4. Adımda "Rotayı Oluşturmaya Başla" butonuna basıldığında çağrılır
  void enterRouteCreationFlow() {
    _isRouteCreationFlowActive = true;
    _creationStage = RouteCreationStage.modeSelection;
    _currentPhotoIndex = 0;
    _currentDeckIndex = 0;
    _didJustLoopUncategorized = false;
    notifyListeners();
  }

  /// Mod seçim ekranından tekrar 4 adımlı parametre sihirbazına döner
  void exitRouteCreationFlow() {
    if (!_isRouteCreationFlowActive) return;
    _isRouteCreationFlowActive = false;
    notifyListeners();
  }

  /// Yalnızca Swipe & Pick mekan seçimi ve gün planı durumlarını sıfırlar.
  /// Adım 1–4 parametrelerine (ülke, şehir, tarih, bütçe, ziyaretçi sayıları) dokunmaz.
  void resetSwipeDeckProgress() {
    _selectedDeckPlaces.clear();
    _dismissedDeckPlaces.clear();
    _swipeHistory.clear();
    _planDays.clear();
    _selectedPlanEntries.clear();
    _flexiblePlaceOrderIds.clear();
    _initializedFixedRangeSignature = null;
    _prioritizedRestoredPlaceId = null;
    _currentDeckIndex = 0;
    _currentPhotoIndex = 0;
    _didJustLoopUncategorized = false;
    _activeDraftRouteId = null;
    _draftSyncErrorMessage = null;
    _lastDraftSavedAt = null;
    notifyListeners();
  }

  /// Swipe & Pick mekan seçimlerini sıfırlayarak kullanıcıyı kaldığı
  /// parametre adımına (Adım 4 — Ziyaretçi sayısı) geri döndürür.
  void resetSwipeDeckAndReturnToParameters() {
    resetSwipeDeckProgress();
    _isRouteCreationFlowActive = false;
    _creationStage = RouteCreationStage.modeSelection;
    notifyListeners();
  }

  bool _cityKeyMatchesPlace(String key, SwipeDeckPlaceItem place) {
    final idx = key.indexOf(':');
    if (idx <= 0 || idx + 1 >= key.length) return false;
    final code = key.substring(0, idx).trim().toUpperCase();
    final city = _normalizeTr(key.substring(idx + 1));
    return code == place.countryCode.trim().toUpperCase() &&
        city == _normalizeTr(place.cityName);
  }

  bool _placeMatchesLocationSelection(
    SwipeDeckPlaceItem place, {
    required Set<String> countryCodes,
    required Set<String> cityKeys,
  }) {
    if (countryCodes.isEmpty && cityKeys.isEmpty) {
      return true;
    }
    final placeCountry = place.countryCode.trim().toUpperCase();
    final placeCity = _normalizeTr(place.cityName);

    final citiesInCountry = <String>{};
    for (final key in cityKeys) {
      final idx = key.indexOf(':');
      if (idx > 0 && idx + 1 < key.length) {
        final code = key.substring(0, idx).trim().toUpperCase();
        final city = _normalizeTr(key.substring(idx + 1));
        if (code == placeCountry && city.isNotEmpty) {
          citiesInCountry.add(city);
        }
      }
    }

    if (citiesInCountry.isNotEmpty) {
      return citiesInCountry.contains(placeCity);
    }
    return countryCodes.contains(placeCountry);
  }

  bool _isPlaceAffectedByLocationChange(
    SwipeDeckPlaceItem place, {
    required Set<String> previousCountryCodes,
    required Set<String> previousCityKeys,
    required Set<String> nextCountryCodes,
    required Set<String> nextCityKeys,
  }) {
    final hasNextSelection =
        nextCountryCodes.isNotEmpty || nextCityKeys.isNotEmpty;
    if (hasNextSelection &&
        !_placeMatchesLocationSelection(
          place,
          countryCodes: nextCountryCodes,
          cityKeys: nextCityKeys,
        )) {
      return true;
    }

    final removedCountries = previousCountryCodes.difference(nextCountryCodes);
    if (removedCountries.contains(place.countryCode.trim().toUpperCase())) {
      return true;
    }

    final removedCities = previousCityKeys.difference(nextCityKeys);
    for (final removedCityKey in removedCities) {
      if (_cityKeyMatchesPlace(removedCityKey, place)) {
        return true;
      }
    }

    return false;
  }

  /// Verilen yeni ülke/şehir seçiminin dışında kalan (sağa veya sola kaydırılmış)
  /// mekan sayısını döndürür.
  int countEvaluatedPlacesOutsideSelection(
    Set<String> nextCountryCodes,
    Set<String> nextCityKeys,
  ) {
    final normalizedNextCountries =
        nextCountryCodes.map((c) => c.trim().toUpperCase()).toSet();
    final evaluated = <SwipeDeckPlaceItem>[
      ..._selectedDeckPlaces,
      ..._dismissedDeckPlaces,
    ];
    int count = 0;
    for (final place in evaluated) {
      if (!_placeMatchesLocationSelection(
        place,
        countryCodes: normalizedNextCountries,
        cityKeys: nextCityKeys,
      )) {
        count++;
      }
    }
    return count;
  }

  /// Önceki konum seçimine kıyasla kaldırılan ülke/şehirlere ait sağa veya sola
  /// kaydırılmış mekan sayısını döndürür.
  int countAffectedSwipedPlacesForRemovedLocations({
    required Set<String> previousCountryCodes,
    required Set<String> previousCityKeys,
  }) {
    final prevCountries =
        previousCountryCodes.map((c) => c.trim().toUpperCase()).toSet();
    final currentCountries =
        effectiveSelectedCountryCodes.map((c) => c.trim().toUpperCase()).toSet();
    final evaluated = <SwipeDeckPlaceItem>[
      ..._selectedDeckPlaces,
      ..._dismissedDeckPlaces,
    ];
    int count = 0;
    for (final place in evaluated) {
      if (_isPlaceAffectedByLocationChange(
        place,
        previousCountryCodes: prevCountries,
        previousCityKeys: previousCityKeys,
        nextCountryCodes: currentCountries,
        nextCityKeys: _selectedCityKeys,
      )) {
        count++;
      }
    }
    return count;
  }

  /// Konum değişikliği uyarısında "Vazgeç" seçildiğinde önceki ülke ve şehir
  /// seçimlerini eksiksiz geri yükler.
  void restoreLocationSelectionSnapshot({
    required Set<String> countryCodes,
    required Set<String> cityKeys,
  }) {
    _selectedCountryCodes
      ..clear()
      ..addAll(countryCodes);
    _selectedCityKeys
      ..clear()
      ..addAll(cityKeys);
    _syncRecommendedHemisphere();
    notifyListeners();
  }

  /// Güncel konum seçimine uymayan (veya kaldırılan konumlara ait) sağa/sola
  /// kaydırılmış mekanları temizler; kalan mekanları korur ve canlı modda
  /// desteyi yeniler.
  void pruneSwipedPlacesForCurrentLocations({
    Set<String>? previousCountryCodes,
    Set<String>? previousCityKeys,
  }) {
    final prevCountries = (previousCountryCodes ?? const <String>{})
        .map((c) => c.trim().toUpperCase())
        .toSet();
    final prevCities = previousCityKeys ?? const <String>{};
    final currentCountries =
        effectiveSelectedCountryCodes.map((c) => c.trim().toUpperCase()).toSet();

    bool shouldRemove(SwipeDeckPlaceItem place) {
      if (prevCountries.isNotEmpty || prevCities.isNotEmpty) {
        return _isPlaceAffectedByLocationChange(
          place,
          previousCountryCodes: prevCountries,
          previousCityKeys: prevCities,
          nextCountryCodes: currentCountries,
          nextCityKeys: _selectedCityKeys,
        );
      }
      return !_placeMatchesLocationSelection(
        place,
        countryCodes: currentCountries,
        cityKeys: _selectedCityKeys,
      );
    }

    final removedIds = <String>{};
    _selectedDeckPlaces.removeWhere((p) {
      if (shouldRemove(p)) {
        removedIds.add(p.id);
        return true;
      }
      return false;
    });
    _dismissedDeckPlaces.removeWhere((p) {
      if (shouldRemove(p)) {
        removedIds.add(p.id);
        return true;
      }
      return false;
    });

    if (removedIds.isNotEmpty) {
      _swipeHistory.removeWhere((entry) => removedIds.contains(entry.place.id));
      _syncDayPlanWithSelectedPlaces();
    }

    _currentDeckIndex = 0;
    _currentPhotoIndex = 0;
    _didJustLoopUncategorized = false;
    notifyListeners();

    if (isSwipeDeckRemoteEnabled) {
      unawaited(loadSwipeDeckPlaces());
    }
  }

  /// 3'lü Mod Seçim Ekranına (Wireframe 1) geri döner
  void backToCreationModeSelection() {
    _creationStage = RouteCreationStage.modeSelection;
    _currentPhotoIndex = 0;
    _currentDeckIndex = 0;
    _didJustLoopUncategorized = false;
    notifyListeners();
  }

  /// 1. adımda seçili şehir anahtarlarından ('countryCode:cityName') şehir adlarını çıkarır
  List<String> get effectiveSelectedCityNames {
    final cities = <String>{};
    for (final key in _selectedCityKeys) {
      final idx = key.indexOf(':');
      if (idx >= 0 && idx + 1 < key.length) {
        final name = key.substring(idx + 1).trim();
        if (name.isNotEmpty) cities.add(name);
      }
    }
    return List<String>.unmodifiable(cities);
  }

  List<String> _resolveSelectedTravelerApiTokens() {
    if (_activeDeckTravelers.isEmpty) return const <String>[];
    final tokens = <String>[];
    for (final displayName in _activeDeckTravelers) {
      final known = _remoteTravelersByDisplayName[displayName];
      if (known != null && known.id.isNotEmpty) {
        tokens.add(known.id);
      } else {
        tokens.add(displayName);
      }
    }
    return tokens;
  }

  String _computeLocalTravelersCountriesSignature() {
    final sorted = effectiveSelectedCountryCodes.toList()..sort();
    return sorted.join(',');
  }

  /// Canlı Swipe & Pick destesi için en az bir şehir seçili mi?
  bool get hasSelectedCityForDeck => _selectedCityKeys.isNotEmpty;

  /// Canlı DB'den (`GET /routes/discovery-deck?mode=PLACES&sort=RANDOM`) Swipe & Pick
  /// mekan destesini yükler. Race-condition koruması için generation sayacı kullanır.
  Future<void> loadSwipeDeckPlaces({bool clearExisting = true}) async {
    if (!isSwipeDeckRemoteEnabled) return;
    if (!hasSelectedCityForDeck) {
      ++_swipeDeckLoadGeneration;
      _isLoadingSwipeDeck = false;
      _swipeDeckErrorMessage = null;
      _hasLoadedRemoteSwipeDeck = false;
      _remoteSwipeDeckPlaces = const <SwipeDeckPlaceItem>[];
      if (!_isDisposed) {
        notifyListeners();
      }
      return;
    }
    final generation = ++_swipeDeckLoadGeneration;
    _isLoadingSwipeDeck = true;
    _swipeDeckErrorMessage = null;
    // Konum/deste değişti: elle aramanın biriken canlı sonuçları geçersiz.
    if (_deckManualSearchQuery != null) {
      ++_manualSearchGeneration;
      _deckManualSearchQuery = null;
      _remoteManualSearchResults = const <SwipeDeckPlaceItem>[];
      _remoteManualSearchHasMore = true;
      _isSearchingRemoteDeckPlaces = false;
      _remoteManualSearchErrorMessage = null;
      _lastCompletedRemoteManualSearchQuery = null;
    }
    if (clearExisting) {
      _remoteSwipeDeckPlaces = const <SwipeDeckPlaceItem>[];
    }
    if (!_isDisposed) {
      notifyListeners();
    }

    try {
      final lang = _geographyStore?.lang ?? 'tr';
      final places = await _routesApiService!.fetchSwipeDeckPlaces(
        countries: effectiveSelectedCountryCodes,
        cities: effectiveSelectedCityNames,
        sourceModes: _activeDeckSourceModes,
        travelerIds: _resolveSelectedTravelerApiTokens(),
        deckCategories: deckPlaceCategories.map((c) => c.apiValue),
        sort: 'RANDOM',
        lang: lang,
        limit: 40,
      );
      if (_isDisposed || generation != _swipeDeckLoadGeneration) return;
      _remoteSwipeDeckPlaces = List<SwipeDeckPlaceItem>.unmodifiable(places);
      _hasLoadedRemoteSwipeDeck = true;
      _isLoadingSwipeDeck = false;
      _swipeDeckErrorMessage = null;
      _currentDeckIndex = 0;
      _currentPhotoIndex = 0;
      _didJustLoopUncategorized = false;
      notifyListeners();
    } on BeenHereApiException catch (error) {
      if (_isDisposed || generation != _swipeDeckLoadGeneration) return;
      _isLoadingSwipeDeck = false;
      _swipeDeckErrorMessage = error.message;
      notifyListeners();
    } catch (_) {
      if (_isDisposed || generation != _swipeDeckLoadGeneration) return;
      _isLoadingSwipeDeck = false;
      _swipeDeckErrorMessage = 'Mekan destesi yüklenirken bir hata oluştu.';
      notifyListeners();
    }
  }

  /// Hata durumunda Swipe & Pick mekan destesini yeniden yükler
  Future<void> retryLoadSwipeDeck() => loadSwipeDeckPlaces(clearExisting: true);

  /// Canlı DB'den (`GET /routes/deck-travelers`) yerel veya global gezginleri yükler.
  Future<void> loadDeckTravelers({DeckTravelerScope? scope}) async {
    if (!isSwipeDeckRemoteEnabled) return;
    final targetScope = scope ?? _deckTravelerScope;
    if (targetScope == DeckTravelerScope.local && !hasSelectedCityForDeck) {
      ++_deckTravelersLoadGeneration;
      _remoteLocalDeckTravelers = const <DeckTravelerItem>[];
      _isLoadingDeckTravelers = false;
      _hasLoadedLocalDeckTravelers = false;
      _deckTravelersErrorMessage = null;
      if (!_isDisposed) {
        notifyListeners();
      }
      return;
    }
    final generation = ++_deckTravelersLoadGeneration;
    final countriesSig = _computeLocalTravelersCountriesSignature();

    _isLoadingDeckTravelers = true;
    _deckTravelersErrorMessage = null;
    if (!_isDisposed) {
      notifyListeners();
    }

    try {
      final travelers = await _routesApiService!.fetchDeckTravelers(
        scope: targetScope,
        countries: targetScope == DeckTravelerScope.local
            ? effectiveSelectedCountryCodes
            : null,
        limit: 50,
      );
      if (_isDisposed || generation != _deckTravelersLoadGeneration) return;
      for (final traveler in travelers) {
        _remoteTravelersByDisplayName[traveler.displayName] = traveler;
      }
      if (targetScope == DeckTravelerScope.local) {
        _remoteLocalDeckTravelers = List<DeckTravelerItem>.unmodifiable(travelers);
        _hasLoadedLocalDeckTravelers = true;
        _loadedLocalTravelersCountriesSignature = countriesSig;
      } else {
        _remoteGlobalDeckTravelers = List<DeckTravelerItem>.unmodifiable(travelers);
        _hasLoadedGlobalDeckTravelers = true;
      }
      _isLoadingDeckTravelers = false;
      _deckTravelersErrorMessage = null;
      notifyListeners();
    } on BeenHereApiException catch (error) {
      if (_isDisposed || generation != _deckTravelersLoadGeneration) return;
      _isLoadingDeckTravelers = false;
      _deckTravelersErrorMessage = error.message;
      notifyListeners();
    } catch (_) {
      if (_isDisposed || generation != _deckTravelersLoadGeneration) return;
      _isLoadingDeckTravelers = false;
      _deckTravelersErrorMessage = 'Gezgin listesi yüklenirken bir hata oluştu.';
      notifyListeners();
    }
  }

  /// Gezgin çekmecesi açıldığında henüz yüklenmediyse (veya ülke seçimi değiştiyse)
  /// canlı DB'den gezginleri getirir.
  Future<void> ensureDeckTravelersLoaded() async {
    if (!isSwipeDeckRemoteEnabled) return;
    if (_deckTravelerScope == DeckTravelerScope.local) {
      final sig = _computeLocalTravelersCountriesSignature();
      if (_hasLoadedLocalDeckTravelers &&
          _loadedLocalTravelersCountriesSignature == sig &&
          _deckTravelersErrorMessage == null) {
        return;
      }
    } else {
      if (_hasLoadedGlobalDeckTravelers && _deckTravelersErrorMessage == null) {
        return;
      }
    }
    await loadDeckTravelers(scope: _deckTravelerScope);
  }

  /// Elle Mekan Arama "Daha fazla sonuç gör": her çağrıda bir sonraki sayfa.
  static const int manualSearchPageSize = 20;

  /// "Daha fazla sonuç gör" isteğinde hariç tutulacak en fazla mekan sayısı
  /// (URL uzunluğunu sınırlar).
  static const int maxManualSearchExcludeIds = 300;

  /// Arama metni değişince eski metnin canlı sonuçlarını ve süren isteğini
  /// bırakır (ağ isteği atmaz). Yazarken liste yalnızca destede eldeki
  /// mekanlar üzerinden yerel olarak filtrelenir.
  void resetManualSearchForQuery(String query) {
    final trimmed = query.trim();
    if (_deckManualSearchQuery == trimmed) return;
    ++_manualSearchGeneration;
    _deckManualSearchQuery = null;
    _remoteManualSearchResults = const <SwipeDeckPlaceItem>[];
    _remoteManualSearchHasMore = true;
    _isSearchingRemoteDeckPlaces = false;
    _remoteManualSearchErrorMessage = null;
    _lastCompletedRemoteManualSearchQuery = null;
    if (_manualGoogleSearchQuery != null &&
        _manualGoogleSearchQuery != trimmed) {
      _resetManualGoogleSearch();
    }
    if (!_isDisposed) notifyListeners();
  }

  /// Bu metin için veritabanından alınabilecek başka sonuç var mı?
  /// (Henüz istenmediyse `true`.)
  bool canLoadMoreManualSearchResults(String query) {
    if (!isSwipeDeckRemoteEnabled || !hasSelectedCityForDeck) return false;
    if (_deckManualSearchQuery != query.trim()) return true;
    return _remoteManualSearchHasMore;
  }

  /// Bu metin için veritabanındaki tüm sonuçlar alındı mı?
  bool isManualSearchExhausted(String query) =>
      isSwipeDeckRemoteEnabled &&
      _deckManualSearchQuery == query.trim() &&
      _lastCompletedRemoteManualSearchQuery == query.trim() &&
      !_remoteManualSearchHasMore;

  /// Elle Mekan Arama "Daha fazla sonuç gör": seçili ülke/şehir ve metinle
  /// canlı DB'den destede olmayan bir sonraki grubu (`sort=HYPE`,
  /// `exclude_ids`) çeker; sonuçlara ve deste listesine ekler.
  Future<void> searchDeckPlacesRemote(String query) async {
    if (!isSwipeDeckRemoteEnabled) return;
    if (!hasSelectedCityForDeck) {
      ++_manualSearchGeneration;
      _deckManualSearchQuery = null;
      _remoteManualSearchResults = const <SwipeDeckPlaceItem>[];
      _isSearchingRemoteDeckPlaces = false;
      _remoteManualSearchErrorMessage = null;
      if (!_isDisposed) {
        notifyListeners();
      }
      return;
    }
    final trimmed = query.trim();
    if (_deckManualSearchQuery != trimmed) {
      resetManualSearchForQuery(trimmed);
    } else if (_isSearchingRemoteDeckPlaces || !_remoteManualSearchHasMore) {
      return;
    }
    final generation = ++_manualSearchGeneration;
    // Destede (ve bu aramada) zaten olan mekanlar tekrar istenmez; böylece her
    // "Daha fazla sonuç gör" yalnızca yeni mekan getirir.
    final excludeIds = <String>{
      for (final p in _remoteManualSearchResults) p.id,
      for (final p in _remoteSwipeDeckPlaces) p.id,
    }.take(maxManualSearchExcludeIds).toList(growable: false);
    _deckManualSearchQuery = trimmed;
    _isSearchingRemoteDeckPlaces = true;
    _remoteManualSearchErrorMessage = null;
    if (!_isDisposed) {
      notifyListeners();
    }

    try {
      final lang = _geographyStore?.lang ?? 'tr';
      // Arama destedeki konum filtresiyle aynıdır: seçili ülkeler ve
      // (seçildiyse) seçili şehirler.
      final page = await _routesApiService!.fetchSwipeDeckPlacesPage(
        countries: effectiveSelectedCountryCodes,
        cities: effectiveSelectedCityNames,
        query: trimmed.isNotEmpty ? trimmed : null,
        sort: 'HYPE',
        lang: lang,
        limit: manualSearchPageSize,
        excludeIds: excludeIds,
      );
      if (_isDisposed || generation != _manualSearchGeneration) return;
      final seen = _remoteManualSearchResults.map((p) => p.id).toSet();
      _remoteManualSearchResults = List<SwipeDeckPlaceItem>.unmodifiable([
        ..._remoteManualSearchResults,
        ...page.places.where((p) => seen.add(p.id)),
      ]);
      // Gelen mekanlar Keşif Destesi'nin listesine de eklenir (sona).
      final deckIds = _remoteSwipeDeckPlaces.map((p) => p.id).toSet();
      final newDeckPlaces =
          page.places.where((p) => deckIds.add(p.id)).toList();
      if (newDeckPlaces.isNotEmpty) {
        _remoteSwipeDeckPlaces = List<SwipeDeckPlaceItem>.unmodifiable([
          ..._remoteSwipeDeckPlaces,
          ...newDeckPlaces,
        ]);
      }
      _remoteManualSearchHasMore = page.hasMore;
      _lastCompletedRemoteManualSearchQuery = trimmed;
      _hasExecutedRemoteManualSearch = true;
      _isSearchingRemoteDeckPlaces = false;
      _remoteManualSearchErrorMessage = null;
      notifyListeners();
    } on BeenHereApiException catch (error) {
      if (_isDisposed || generation != _manualSearchGeneration) return;
      _isSearchingRemoteDeckPlaces = false;
      _remoteManualSearchErrorMessage = error.message;
      notifyListeners();
    } catch (_) {
      if (_isDisposed || generation != _manualSearchGeneration) return;
      _isSearchingRemoteDeckPlaces = false;
      _remoteManualSearchErrorMessage = 'Mekan araması sırasında bir hata oluştu.';
      notifyListeners();
    }
  }

  /// Google araması yapılacak şehirler: destede seçili şehirler. Boş değilse
  /// arama ülke geneli yerine yalnızca bu şehirlerde yapılır.
  List<DeckSearchCity> get manualGoogleSearchCities {
    final cities = <DeckSearchCity>[];
    final seen = <String>{};
    for (final key in _selectedCityKeys) {
      final idx = key.indexOf(':');
      if (idx <= 0 || idx + 1 >= key.length) continue;
      final code = key.substring(0, idx).trim().toUpperCase();
      final name = key.substring(idx + 1).trim();
      if (code.isEmpty || name.isEmpty) continue;
      if (seen.add('$code:${_normalizeTr(name)}')) {
        cities.add(DeckSearchCity(countryCode: code, name: name));
      }
    }
    return List<DeckSearchCity>.unmodifiable(cities);
  }

  /// Google araması yapılacak ülkeler: destede seçili ülkeler.
  List<DeckSearchCountry> get manualGoogleSearchCountries {
    _ensureCatalogCache();
    final codes = effectiveSelectedCountryCodes.toList()..sort();
    return List<DeckSearchCountry>.unmodifiable(
      codes.map(
        (code) => DeckSearchCountry(
          countryCode: code,
          label: _resolveCountryMeta(code).name,
        ),
      ),
    );
  }

  /// "Aranan konumlar: İstanbul, Roma" satırı için şehir (şehir yoksa ülke)
  /// adları: arama sürerken seçimden, tamamlanınca backend'in gerçekten
  /// aradığı konumlardan.
  String get manualGoogleSearchLocationsLabel {
    final selectedCities = manualGoogleSearchCities;
    final labels = _manualGoogleSearchStatus == ManualGoogleSearchStatus.done &&
            _manualGoogleSearchedCountryLabels.isNotEmpty
        ? _manualGoogleSearchedCountryLabels
        : selectedCities.isNotEmpty
            ? selectedCities.map((c) => c.name).toList()
            : manualGoogleSearchCountries.map((c) => c.label).toList();
    return labels.join(', ');
  }

  /// "Daha fazla sonuç gör" ile DB'deki tüm sonuçlar alındıktan sonra
  /// "Google Haritalar'da Ara" gösterilir mi? Google araması kendiliğinden başlamaz.
  bool shouldOfferManualGoogleSearch(String query) {
    if (!BeenHereApiConfig.googlePlacesEnabled) return false;
    if (!isSwipeDeckRemoteEnabled || !hasSelectedCityForDeck) return false;
    final trimmed = query.trim();
    if (trimmed.length < minManualGoogleSearchQueryLength) return false;
    if (_isSearchingRemoteDeckPlaces) return false;
    if (_remoteManualSearchErrorMessage != null) return false;
    // "Daha fazla sonuç gör" ile veritabanındaki tüm sonuçlar alınmış olmalı.
    if (!isManualSearchExhausted(trimmed)) return false;
    return _manualGoogleSearchStatus == ManualGoogleSearchStatus.idle ||
        _manualGoogleSearchQuery != trimmed;
  }

  /// Kullanıcı "Ara" butonuna bastığında seçili konumlarda Google Places araması yapar.
  Future<void> searchDeckPlacesOnGoogle(String query) async {
    final trimmed = query.trim();
    if (!isSwipeDeckRemoteEnabled ||
        trimmed.length < minManualGoogleSearchQueryLength) {
      return;
    }
    final countries = manualGoogleSearchCountries;
    if (countries.isEmpty) return;

    final generation = ++_manualGoogleSearchGeneration;
    _manualGoogleSearchQuery = trimmed;
    _manualGoogleSearchStatus = ManualGoogleSearchStatus.searching;
    _manualGoogleSearchErrorMessage = null;
    _manualGoogleSearchResults = const <SwipeDeckPlaceItem>[];
    _manualGoogleSearchedCountryLabels = const <String>[];
    if (!_isDisposed) notifyListeners();

    try {
      final result = await _routesApiService!.searchDeckPlacesOnGoogle(
        query: trimmed,
        countryCodes: countries.map((c) => c.countryCode),
        cities: manualGoogleSearchCities,
        lang: _geographyStore?.lang ?? 'tr',
      );
      if (_isDisposed || generation != _manualGoogleSearchGeneration) return;
      _manualGoogleSearchResults =
          List<SwipeDeckPlaceItem>.unmodifiable(result.places);
      _manualGoogleSearchedCountryLabels =
          List<String>.unmodifiable(result.searchedCountryLabels);
      _manualGoogleSearchStatus = ManualGoogleSearchStatus.done;
      notifyListeners();
    } on BeenHereApiException catch (error) {
      if (_isDisposed || generation != _manualGoogleSearchGeneration) return;
      _manualGoogleSearchStatus = ManualGoogleSearchStatus.error;
      _manualGoogleSearchErrorMessage = error.message;
      notifyListeners();
    } catch (_) {
      if (_isDisposed || generation != _manualGoogleSearchGeneration) return;
      _manualGoogleSearchStatus = ManualGoogleSearchStatus.error;
      _manualGoogleSearchErrorMessage =
          'Arama motorunda arama yapılırken bir hata oluştu.';
      notifyListeners();
    }
  }

  /// Keşif Listelerin görünümü canlı servise bağlı mı?
  bool get isFlaggedDeckRemoteEnabled => isSwipeDeckRemoteEnabled;

  /// Kart arka yüzündeki "Keşif Listelerin" görünümü için destede seçili
  /// ülkelerdeki kaydedilmiş mekanları ve kullanıcının listelerini yükler.
  Future<void> loadFlaggedDeckPlaces() async {
    if (!isFlaggedDeckRemoteEnabled) return;
    final generation = ++_flaggedDeckPlacesGeneration;
    _isLoadingFlaggedDeckPlaces = true;
    _flaggedDeckPlacesErrorMessage = null;
    if (!_isDisposed) notifyListeners();
    try {
      final result = await _routesApiService!.fetchFlaggedDeckPlaces(
        countries: effectiveSelectedCountryCodes,
        lang: _geographyStore?.lang ?? 'tr',
      );
      if (_isDisposed || generation != _flaggedDeckPlacesGeneration) return;
      _flaggedDeckPlaces = List<DeckFlaggedPlace>.unmodifiable(result.places);
      _flaggedDeckLists = List<DeckSavedList>.unmodifiable(result.lists);
      _isLoadingFlaggedDeckPlaces = false;
      notifyListeners();
    } on BeenHereApiException catch (error) {
      if (_isDisposed || generation != _flaggedDeckPlacesGeneration) return;
      _isLoadingFlaggedDeckPlaces = false;
      _flaggedDeckPlacesErrorMessage = error.statusCode == 401
          ? 'Kaydettiğin mekanları görmek için giriş yapmalısın.'
          : error.message;
      notifyListeners();
    } catch (_) {
      if (_isDisposed || generation != _flaggedDeckPlacesGeneration) return;
      _isLoadingFlaggedDeckPlaces = false;
      _flaggedDeckPlacesErrorMessage =
          'Kaydedilen mekanlar yüklenirken bir hata oluştu.';
      notifyListeners();
    }
  }

  void _resetManualGoogleSearch() {
    ++_manualGoogleSearchGeneration;
    _manualGoogleSearchStatus = ManualGoogleSearchStatus.idle;
    _manualGoogleSearchQuery = null;
    _manualGoogleSearchResults = const <SwipeDeckPlaceItem>[];
    _manualGoogleSearchErrorMessage = null;
    _manualGoogleSearchedCountryLabels = const <String>[];
  }

  /// Seçili kaynak modu ile Swipe & Pick mekan destesini açar ve canlı DB bağlıysa yükler
  void selectDeckSourceModeAndOpenDeck(RouteDeckSourceMode mode) {
    _activeDeckSourceModes
      ..clear()
      ..add(mode);
    openSwipeDeckStage();
  }

  /// Swipe & Pick mekan destesi aşamasına geçer ve canlı DB bağlıysa mekanları çeker
  void openSwipeDeckStage() {
    if (_activeDeckSourceModes.isEmpty) {
      _activeDeckSourceModes.add(RouteDeckSourceMode.originalRoute);
    }
    _currentPhotoIndex = 0;
    _currentDeckIndex = 0;
    _didJustLoopUncategorized = false;
    _creationStage = RouteCreationStage.swipeDeck;
    notifyListeners();
    if (isSwipeDeckRemoteEnabled) {
      unawaited(loadSwipeDeckPlaces());
    }
  }

  /// Wireframe 1: "Özgün Rota" kartına tıklandığında
  void openOriginalRouteSwipeDeck() {
    selectDeckSourceModeAndOpenDeck(RouteDeckSourceMode.originalRoute);
  }

  /// Wireframe 1: "Gezgin Rotaları" kartına tıklandığında
  void openTravelerRoutesSwipeDeck() {
    selectDeckSourceModeAndOpenDeck(RouteDeckSourceMode.travelerRoutes);
  }

  /// Wireframe 1 veya Filtre Paneli: "Özel Turlar" seçildiğinde özel yönlendirme açılır
  void openPrivateToursRedirect() {
    _creationStage = RouteCreationStage.privateToursRedirect;
    notifyListeners();
  }

  /// Özel Turlar ekranından "Özgün Rota & Gezgin Rotalarına Geç" ile Swipe ekranına döner
  void switchFromPrivateToursToSwipeDeck() {
    openSwipeDeckStage();
  }

  /// Çoklu kaynak modu seçimi (Özgün Rota / Gezgin Rotaları)
  void toggleDeckSourceMode(RouteDeckSourceMode mode) {
    bool changed = false;
    if (_activeDeckSourceModes.contains(mode)) {
      if (_activeDeckSourceModes.length > 1) {
        _activeDeckSourceModes.remove(mode);
        changed = true;
      }
    } else {
      _activeDeckSourceModes.add(mode);
      changed = true;
    }
    _currentPhotoIndex = 0;
    _currentDeckIndex = 0;
    _didJustLoopUncategorized = false;
    notifyListeners();
    if (changed && isSwipeDeckRemoteEnabled) {
      unawaited(loadSwipeDeckPlaces());
    }
  }

  /// Gezgin filtresi kapsamını (Yerel / Global) değiştirir
  void setDeckTravelerScope(DeckTravelerScope scope) {
    if (_deckTravelerScope == scope) return;
    _deckTravelerScope = scope;
    notifyListeners();
    if (isSwipeDeckRemoteEnabled) {
      unawaited(loadDeckTravelers(scope: scope));
    }
  }

  /// 1. adımda seçilen ülkeler ile seçili şehirlerden türetilen ülke kodlarının birleşimi
  Set<String> get effectiveSelectedCountryCodes {
    final codes = <String>{
      for (final code in _selectedCountryCodes) code.trim().toUpperCase(),
    };
    for (final key in _selectedCityKeys) {
      final idx = key.indexOf(':');
      if (idx > 0) {
        codes.add(key.substring(0, idx).trim().toUpperCase());
      }
    }
    return Set<String>.unmodifiable(codes);
  }

  /// Seçili ülkelerin yerel gezginleri (canlı DB bağlıysa yalnızca gerçek DB verisi döner)
  List<DeckTravelerItem> get localDeckTravelers {
    if (isSwipeDeckRemoteEnabled) {
      return List<DeckTravelerItem>.unmodifiable(_remoteLocalDeckTravelers);
    }
    final countryCodes = effectiveSelectedCountryCodes;
    if (countryCodes.isEmpty) {
      return List<DeckTravelerItem>.unmodifiable(deckTravelersCatalog);
    }
    return List<DeckTravelerItem>.unmodifiable(
      deckTravelersCatalog.where(
        (traveler) =>
            countryCodes.contains(traveler.homeCountryCode.toUpperCase()),
      ),
    );
  }

  /// Global gezginler listesi (canlı DB bağlıysa yalnızca gerçek DB verisi döner)
  List<DeckTravelerItem> get globalDeckTravelers {
    if (isSwipeDeckRemoteEnabled) {
      return List<DeckTravelerItem>.unmodifiable(_remoteGlobalDeckTravelers);
    }
    final globals = deckTravelersCatalog
        .where((traveler) => traveler.isGlobalExplorer)
        .toList()
      ..sort((a, b) => b.routesCount.compareTo(a.routesCount));
    final others = deckTravelersCatalog
        .where((traveler) => !traveler.isGlobalExplorer)
        .toList();
    return List<DeckTravelerItem>.unmodifiable(<DeckTravelerItem>[
      ...globals,
      ...others,
    ]);
  }

  /// Aktif kapsama göre (Yerel / Global) gezgin seçim çekmecesinde listelenen gezginler
  List<DeckTravelerItem> get displayedDeckTravelers =>
      _deckTravelerScope == DeckTravelerScope.local
          ? localDeckTravelers
          : globalDeckTravelers;

  /// Seçili ülkelerin bayrak + ad özeti (ör. '🇬🇧 İngiltere, 🇪🇸 İspanya')
  String get selectedLocalCountriesLabel {
    final codes = effectiveSelectedCountryCodes;
    if (codes.isEmpty) return '';

    final countryByCode = <String, BuilderCountryCatalogItem>{};
    for (final continent in activeContinentsCatalog) {
      for (final subRegion in continent.subRegions) {
        for (final country in subRegion.countries) {
          countryByCode.putIfAbsent(
            country.code.trim().toUpperCase(),
            () => country,
          );
        }
      }
    }

    final labels = <String>[];
    for (final code in codes) {
      final country = countryByCode[code];
      if (country != null) {
        labels.add('${country.flagEmoji} ${country.name}'.trim());
      } else {
        labels.add(code);
      }
    }
    return labels.join(', ');
  }

  /// Aktif seçili gezgin adlarına karşılık gelen gezgin modelleri
  List<DeckTravelerItem> get selectedDeckTravelerItems {
    if (_activeDeckTravelers.isEmpty) return const <DeckTravelerItem>[];
    if (isSwipeDeckRemoteEnabled) {
      final items = <DeckTravelerItem>[];
      for (final displayName in _activeDeckTravelers) {
        final item = _remoteTravelersByDisplayName[displayName];
        if (item != null) items.add(item);
      }
      return List<DeckTravelerItem>.unmodifiable(items);
    }
    return List<DeckTravelerItem>.unmodifiable(
      deckTravelersCatalog.where(
        (traveler) => _activeDeckTravelers.contains(traveler.displayName),
      ),
    );
  }

  /// Ayrı gezgin filtresi butonunun yanındaki kompakt özet etiketi
  /// (Örn. tek seçiliyse 'Oliver Bennett', çokluysa 'Oliver Bennett +1')
  String get activeDeckTravelerSummaryLabel {
    if (_activeDeckTravelers.isEmpty) return '';
    final list = _activeDeckTravelers.toList(growable: false);
    if (list.length == 1) return list.first;
    return '${list.first} +${list.length - 1}';
  }

  /// Çoklu gezgin filtresi seçimi
  void toggleDeckTravelerFilter(String traveler) {
    if (_activeDeckTravelers.contains(traveler)) {
      _activeDeckTravelers.remove(traveler);
    } else {
      _activeDeckTravelers.add(traveler);
    }
    _currentPhotoIndex = 0;
    _currentDeckIndex = 0;
    _didJustLoopUncategorized = false;
    notifyListeners();
    if (isSwipeDeckRemoteEnabled) {
      unawaited(loadSwipeDeckPlaces());
    }
  }

  /// Yalnızca seçili gezgin filtrelerini temizler
  void clearDeckTravelerFilters() {
    if (_activeDeckTravelers.isEmpty) return;
    _activeDeckTravelers.clear();
    _currentPhotoIndex = 0;
    _currentDeckIndex = 0;
    _didJustLoopUncategorized = false;
    notifyListeners();
    if (isSwipeDeckRemoteEnabled) {
      unawaited(loadSwipeDeckPlaces());
    }
  }

  /// Kaynak filtresi panelindeki seçimleri varsayılan 'Özgün Rota'ya sıfırlar
  void resetDeckFilters() {
    _activeDeckSourceModes
      ..clear()
      ..add(RouteDeckSourceMode.originalRoute);
    _currentPhotoIndex = 0;
    _currentDeckIndex = 0;
    _didJustLoopUncategorized = false;
    notifyListeners();
    if (isSwipeDeckRemoteEnabled) {
      unawaited(loadSwipeDeckPlaces());
    }
  }

  /// Sol üst filtre butonunun yanındaki aktif filtre özeti metni (yalnızca kaynak modları)
  String get activeDeckFilterSummaryLabel {
    final modeLabels =
        _activeDeckSourceModes.map((m) => m.titleTr).join(' + ');
    return modeLabels.isNotEmpty ? modeLabels : 'Özgün Rota';
  }

  /// Aktif filtrelere göre kalan (henüz sağa/sola kaydırılmamış) mekan destesi.
  /// - Canlı DB bağlıysa (`isSwipeDeckRemoteEnabled == true`) backend'in `sort=RANDOM`
  ///   sırasını aynen korur (yalnızca Undo/Restore edilen mekan en öne gelir) ve
  ///   ASLA statik mock verilere düşmez.
  /// - Çevrimdışı/test modunda statik katalog üzerinden `isHeroShowcase` sabitlemesi
  ///   olmadan çalışır.
  List<SwipeDeckPlaceItem> get remainingDeckPlaces {
    final selectedIds = _selectedDeckPlaces.map((p) => p.id).toSet();
    final dismissedIds = _dismissedDeckPlaces.map((p) => p.id).toSet();

    if (isSwipeDeckRemoteEnabled) {
      final filtered = _remoteSwipeDeckPlaces.where((place) {
        return !selectedIds.contains(place.id) &&
            !dismissedIds.contains(place.id);
      }).toList();

      if (_prioritizedRestoredPlaceId != null) {
        final restoredIdx = filtered.indexWhere(
          (p) => p.id == _prioritizedRestoredPlaceId,
        );
        if (restoredIdx > 0) {
          final restored = filtered.removeAt(restoredIdx);
          filtered.insert(0, restored);
        }
      }
      return List<SwipeDeckPlaceItem>.unmodifiable(filtered);
    }

    final filtered = mockSwipeDeckPlacesCatalog.where((place) {
      if (selectedIds.contains(place.id) || dismissedIds.contains(place.id)) {
        return false;
      }
      if (_activeDeckSourceModes.isNotEmpty &&
          !place.supportedModes.any(_activeDeckSourceModes.contains)) {
        return false;
      }
      if (_activeDeckTravelers.isNotEmpty &&
          (place.travelerAuthor == null ||
              !_activeDeckTravelers.contains(place.travelerAuthor))) {
        return false;
      }
      return true;
    }).toList();

    // Sıralama (isHeroShowcase sabitlemesi yok):
    // 1. Geri Al (Undo) ile az önce sahneye geri döndürülen mekan
    // 2. Kullanıcının 1. adımda seçtiği şehir ve ülkelerle eşleşen mekanlar
    // 3. Diğer mekanlar
    int scoreFor(SwipeDeckPlaceItem item) {
      if (_prioritizedRestoredPlaceId != null &&
          item.id == _prioritizedRestoredPlaceId) {
        return 1000;
      }
      final cityKey = '${item.countryCode}:${item.cityName}';
      if (_selectedCityKeys.contains(cityKey)) {
        return 300;
      }
      if (_selectedCountryCodes.contains(item.countryCode)) {
        return 200;
      }
      return 100;
    }

    filtered.sort((a, b) => scoreFor(b).compareTo(scoreFor(a)));
    return filtered;
  }

  /// Şu anda sahnede aktif olan mekan kartı
  SwipeDeckPlaceItem? get currentDeckPlace {
    final list = remainingDeckPlaces;
    if (list.isEmpty) return null;
    return list[_currentDeckIndex.clamp(0, list.length - 1)];
  }

  /// Aktif mekanı kategorize etmeden (sonraya bırakarak) sıradaki mekana geçer.
  /// Liste sonuna gelinip kategorize edilmemiş mekanların başına sarıldıysa `true` döndürür.
  bool moveToNextDeckPlace() {
    final list = remainingDeckPlaces;
    if (list.length <= 1) {
      _didJustLoopUncategorized = false;
      return false;
    }
    final int currentIdx = _currentDeckIndex.clamp(0, list.length - 1);
    _prioritizedRestoredPlaceId = null;
    final bool wrapped = currentIdx >= list.length - 1;
    _currentDeckIndex = wrapped ? 0 : currentIdx + 1;
    _currentPhotoIndex = 0;
    _didJustLoopUncategorized = wrapped;
    notifyListeners();
    return wrapped;
  }

  /// Aktif mekanı kategorize etmeden önceki kategorize edilmemiş mekana geri döner.
  /// Listenin başından sonuna sarıldıysa `true` döndürür.
  bool moveToPreviousDeckPlace() {
    final list = remainingDeckPlaces;
    if (list.length <= 1) {
      _didJustLoopUncategorized = false;
      return false;
    }
    final int currentIdx = _currentDeckIndex.clamp(0, list.length - 1);
    _prioritizedRestoredPlaceId = null;
    final bool wrapped = currentIdx <= 0;
    _currentDeckIndex = wrapped ? list.length - 1 : currentIdx - 1;
    _currentPhotoIndex = 0;
    _didJustLoopUncategorized = false;
    notifyListeners();
    return wrapped;
  }

  /// Karta dokunulduğunda (Tap) ilgili mekanın fotoğrafları arasında geçiş yapar
  void cycleCurrentPlacePhoto() {
    final current = currentDeckPlace;
    if (current == null || current.photoUrls.isEmpty) return;
    _currentPhotoIndex = (_currentPhotoIndex + 1) % current.photoUrls.length;
    notifyListeners();
  }

  /// Kartı sağa kaydırma (Swipe Right) -> Seçili mekanlar listesine ekler.
  /// Listenin sonundaki mekan kategorize edildiyse başta sonraya bırakılmış
  /// kategorize edilmemiş mekanlara otomatik geri sarar.
  void swipeCurrentPlaceRight() {
    final current = currentDeckPlace;
    if (current == null) return;
    _prioritizedRestoredPlaceId = null;
    _dismissedDeckPlaces.removeWhere((p) => p.id == current.id);
    if (!_selectedDeckPlaces.any((p) => p.id == current.id)) {
      _selectedDeckPlaces.add(current);
    }
    _syncDayPlanWithSelectedPlaces();
    _swipeHistory.add(
      SwipeDeckHistoryEntry(place: current, wasSwipedRight: true),
    );
    final remainingAfter = remainingDeckPlaces;
    if (remainingAfter.isEmpty) {
      _currentDeckIndex = 0;
      _didJustLoopUncategorized = false;
    } else if (_currentDeckIndex >= remainingAfter.length) {
      _currentDeckIndex = 0;
      _didJustLoopUncategorized = true;
    } else {
      _didJustLoopUncategorized = false;
    }
    _currentPhotoIndex = 0;
    notifyListeners();
  }

  /// Kartı sola kaydırma (Swipe Left) -> Seçilmemiş mekanlar listesine ekler.
  /// Listenin sonundaki mekan kategorize edildiyse başta sonraya bırakılmış
  /// kategorize edilmemiş mekanlara otomatik geri sarar.
  void swipeCurrentPlaceLeft() {
    final current = currentDeckPlace;
    if (current == null) return;
    _prioritizedRestoredPlaceId = null;
    _selectedDeckPlaces.removeWhere((p) => p.id == current.id);
    _syncDayPlanWithSelectedPlaces();
    if (!_dismissedDeckPlaces.any((p) => p.id == current.id)) {
      _dismissedDeckPlaces.add(current);
    }
    _swipeHistory.add(
      SwipeDeckHistoryEntry(place: current, wasSwipedRight: false),
    );
    final remainingAfter = remainingDeckPlaces;
    if (remainingAfter.isEmpty) {
      _currentDeckIndex = 0;
      _didJustLoopUncategorized = false;
    } else if (_currentDeckIndex >= remainingAfter.length) {
      _currentDeckIndex = 0;
      _didJustLoopUncategorized = true;
    } else {
      _didJustLoopUncategorized = false;
    }
    _currentPhotoIndex = 0;
    notifyListeners();
  }

  /// Sol alt buton: Önceki sağa veya sola kaydırma işlemini geri alır (Undo)
  void undoLastSwipe() {
    if (_swipeHistory.isEmpty) return;
    final last = _swipeHistory.removeLast();
    if (last.wasSwipedRight) {
      _selectedDeckPlaces.removeWhere((p) => p.id == last.place.id);
      _syncDayPlanWithSelectedPlaces();
    } else {
      _dismissedDeckPlaces.removeWhere((p) => p.id == last.place.id);
    }
    if (isSwipeDeckRemoteEnabled &&
        !_remoteSwipeDeckPlaces.any((p) => p.id == last.place.id)) {
      _remoteSwipeDeckPlaces = List<SwipeDeckPlaceItem>.unmodifiable(
        <SwipeDeckPlaceItem>[last.place, ..._remoteSwipeDeckPlaces],
      );
    }
    _prioritizedRestoredPlaceId = last.place.id;
    _currentDeckIndex = 0;
    _didJustLoopUncategorized = false;
    _currentPhotoIndex = 0;
    notifyListeners();
  }

  /// Sağ üst "Elle Mekan Arama" panelinden mekanı doğrudan seçili listeye ekler
  void addPlaceToSelectedManually(SwipeDeckPlaceItem place) {
    _prioritizedRestoredPlaceId = null;
    _dismissedDeckPlaces.removeWhere((p) => p.id == place.id);
    if (!_selectedDeckPlaces.any((p) => p.id == place.id)) {
      _selectedDeckPlaces.add(place);
      _swipeHistory.add(
        SwipeDeckHistoryEntry(place: place, wasSwipedRight: true),
      );
    }
    _syncDayPlanWithSelectedPlaces();
    final remainingAfter = remainingDeckPlaces;
    if (remainingAfter.isEmpty || _currentDeckIndex >= remainingAfter.length) {
      _currentDeckIndex = 0;
    }
    _didJustLoopUncategorized = false;
    _currentPhotoIndex = 0;
    notifyListeners();
  }

  /// Sol orta "Seçilmemiş Mekanlar" çekmecesinden bir mekanı Seçili Listeye taşır
  void moveDismissedPlaceToSelected(SwipeDeckPlaceItem place) {
    _dismissedDeckPlaces.removeWhere((p) => p.id == place.id);
    if (!_selectedDeckPlaces.any((p) => p.id == place.id)) {
      _selectedDeckPlaces.add(place);
    }
    _syncDayPlanWithSelectedPlaces();
    notifyListeners();
  }

  /// Sol orta "Seçilmemiş Mekanlar" çekmecesinden bir mekanı desteye geri döndürür
  void restoreDismissedPlaceToDeck(SwipeDeckPlaceItem place) {
    _dismissedDeckPlaces.removeWhere((p) => p.id == place.id);
    if (isSwipeDeckRemoteEnabled &&
        !_remoteSwipeDeckPlaces.any((p) => p.id == place.id)) {
      _remoteSwipeDeckPlaces = List<SwipeDeckPlaceItem>.unmodifiable(
        <SwipeDeckPlaceItem>[place, ..._remoteSwipeDeckPlaces],
      );
    }
    _prioritizedRestoredPlaceId = place.id;
    _currentDeckIndex = 0;
    _didJustLoopUncategorized = false;
    _currentPhotoIndex = 0;
    notifyListeners();
  }

  /// Mini kart seçki ekranında seçili bir mekanı "Seçilmeyenler"e taşır.
  void moveSelectedPlaceToDismissed(SwipeDeckPlaceItem place) {
    _selectedDeckPlaces.removeWhere((p) => p.id == place.id);
    _swipeHistory.removeWhere((h) => h.place.id == place.id);
    if (!_dismissedDeckPlaces.any((p) => p.id == place.id)) {
      _dismissedDeckPlaces.add(place);
    }
    _syncDayPlanWithSelectedPlaces();
    notifyListeners();
  }

  /// Arama / flaglenen mekan satırındaki rotaya ekle butonu: seçili değilse
  /// ekler, seçiliyse rotadan çıkarır.
  void toggleManualPlaceSelection(SwipeDeckPlaceItem place) {
    if (_selectedDeckPlaces.any((p) => p.id == place.id)) {
      removeSelectedDeckPlace(place);
    } else {
      addPlaceToSelectedManually(place);
    }
  }

  /// Sağ orta "Seçili Mekanlar" çekmecesinden bir mekanı listeden çıkarır
  void removeSelectedDeckPlace(SwipeDeckPlaceItem place) {
    _selectedDeckPlaces.removeWhere((p) => p.id == place.id);
    _swipeHistory.removeWhere((h) => h.place.id == place.id);
    _syncDayPlanWithSelectedPlaces();
    notifyListeners();
  }

  /// Arama görünümündeki "Keşif Listesi" grubu: destede yüklü mekanlardan
  /// (kalan, seçilen ve pas geçilenler dahil; aramadan eklenenler hariç) ad,
  /// şehir, semt veya türü metinle eşleşenler.
  List<SwipeDeckPlaceItem> searchLoadedDeckPlaces(String query) {
    final normalized = _normalizeTr(query);
    final seen = <String>{};
    final result = <SwipeDeckPlaceItem>[];
    for (final place in isSwipeDeckRemoteEnabled
        ? _remoteSwipeDeckPlaces
        : mockSwipeDeckPlacesCatalog) {
      if (!seen.add(place.id)) continue;
      if (normalized.isNotEmpty &&
          !<String>[
            place.name,
            place.cityName,
            place.detail.district,
            place.detail.categoryLabel ?? '',
            for (final c in place.deckCategories) c.label,
          ].any((field) => _normalizeTr(field).contains(normalized))) {
        continue;
      }
      result.add(place);
    }
    return result;
  }

  /// Elle mekan arama sonuçlarını döndürür (canlı DB bağlıysa yalnızca canlı arama sonuçları)
  List<SwipeDeckPlaceItem> searchCatalogPlaces(String query) {
    if (isSwipeDeckRemoteEnabled) {
      return _deckManualSearchQuery == query.trim()
          ? remoteManualSearchResults
          : const <SwipeDeckPlaceItem>[];
    }
    final normalized = _normalizeTr(query);
    if (normalized.isEmpty) {
      return mockSwipeDeckPlacesCatalog;
    }
    return mockSwipeDeckPlacesCatalog.where((place) {
      return _normalizeTr(place.name).contains(normalized) ||
          _normalizeTr(place.cityName).contains(normalized) ||
          _normalizeTr(place.countryName).contains(normalized);
    }).toList();
  }

  // ===========================================================================
  // AŞAMA 3 (WIREFRAME 3): GÜNLÜK / ESNEK ROTA PLANLAMA DURUM YÖNETİMİ
  // ===========================================================================

  /// Seçili konumlar havuzu üst kota sınırı (Örn: `14 / 20`)
  static const int maxSelectedPlacesQuota = 20;

  /// Planlanabilecek maksimum gün sayısı
  static const int maxPlanDays = 30;

  /// Esnek tarih modunda başlangıç gün sayısı (Wireframe: Gün 1..Gün 4)
  static const int defaultFlexiblePlanDays = 4;

  RoutePlanningMode _planningMode = RoutePlanningMode.daily;
  RoutePlanningMode get planningMode => _planningMode;

  final List<RoutePlanDay> _planDays = <RoutePlanDay>[];
  List<RoutePlanDay> get planDays => List<RoutePlanDay>.unmodifiable(_planDays);
  int get planDaysCount => _planDays.length;

  /// `Seçtiğin Konumlar` havuzundan veya belirli bir günden çoklu seçimle işaretlenmiş
  /// mekan referansları (seçim sırasıyla, gün bazlı izole).
  final List<_DayPlanSelectionRef> _selectedPlanEntries = <_DayPlanSelectionRef>[];

  /// Seçili mekan kimlikleri (geriye dönük uyumlu getter — seçim sırasıyla)
  List<String> get selectedPoolPlaceIds => List<String>.unmodifiable(
        _selectedPlanEntries.map((e) => e.placeId),
      );

  /// `Esnek Planlama` modundaki serbest sıralı mekan kimlikleri
  final List<String> _flexiblePlaceOrderIds = <String>[];

  int _planDayIdCounter = 0;
  String? _initializedFixedRangeSignature;

  RoutePlanDay _createEmptyPlanDay() {
    _planDayIdCounter++;
    return RoutePlanDay(
      id: 'plan-day-$_planDayIdCounter',
      placeIds: const <String>[],
    );
  }

  /// 2. adımda sabit tarih aralığı seçildiyse (`customRange` veya `instantTrip`) geçerli aralığı döndürür.
  DateTimeRange? get activeFixedDateRange {
    if (_dateMode == RouteDateMode.customRange && _customDateRange != null) {
      return _customDateRange;
    }
    if (_dateMode == RouteDateMode.instantTrip && _instantTripRange != null) {
      return _instantTripRange;
    }
    return null;
  }

  /// Sabit başlangıç/bitiş takvim tarihi modu aktif mi?
  bool get hasFixedDateRangeForPlanning => activeFixedDateRange != null;

  /// Sabit tarih modunda planın başlangıç tarihi
  DateTime? get planStartDate {
    final range = activeFixedDateRange;
    if (range == null) return null;
    return DateTime(range.start.year, range.start.month, range.start.day);
  }

  /// Sabit tarih modunda mevcut gün sayısına göre dinamik bitiş tarihi
  DateTime? get planEndDate {
    final start = planStartDate;
    if (start == null) return null;
    final count = _planDays.isEmpty
        ? (activeFixedDateRange!.end.difference(start).inDays + 1)
            .clamp(1, maxPlanDays)
        : _planDays.length;
    return start.add(Duration(days: count - 1));
  }

  /// Sabit tarih modunda `dayIndex` (0 tabanlı) gününün kronolojik takvim tarihi
  DateTime? dateForPlanDay(int dayIndex) {
    final start = planStartDate;
    if (start == null || dayIndex < 0) return null;
    return start.add(Duration(days: dayIndex));
  }

  void _ensureDayPlanInitialized() {
    final range = activeFixedDateRange;
    final String? signature = range == null
        ? null
        : '${formatIsoDate(range.start)}..${formatIsoDate(range.end)}';

    if (range != null) {
      final start = DateTime(range.start.year, range.start.month, range.start.day);
      final end = DateTime(range.end.year, range.end.month, range.end.day);
      final expectedDays = (end.difference(start).inDays + 1).clamp(1, maxPlanDays);
      if (_planDays.isEmpty || _initializedFixedRangeSignature != signature) {
        _resizePlanDaysInternal(expectedDays);
        _initializedFixedRangeSignature = signature;
      }
    } else {
      if (_initializedFixedRangeSignature != null) {
        _initializedFixedRangeSignature = null;
      }
      if (_planDays.isEmpty) {
        _resizePlanDaysInternal(defaultFlexiblePlanDays);
      }
    }
    _syncDayPlanWithSelectedPlaces();
  }

  void _resizePlanDaysInternal(int targetCount) {
    final clamped = targetCount.clamp(1, maxPlanDays);
    if (_planDays.length < clamped) {
      while (_planDays.length < clamped) {
        _planDays.add(_createEmptyPlanDay());
      }
    } else if (_planDays.length > clamped) {
      _planDays.removeRange(clamped, _planDays.length);
    }
  }

  void _syncDayPlanWithSelectedPlaces() {
    final validIds = _selectedDeckPlaces.map((p) => p.id).toSet();

    for (int i = 0; i < _planDays.length; i++) {
      final day = _planDays[i];
      final filtered =
          day.placeIds.where(validIds.contains).toList(growable: false);
      if (filtered.length != day.placeIds.length) {
        _planDays[i] = day.copyWith(placeIds: filtered);
      }
    }

    final daysById = <String, RoutePlanDay>{
      for (final day in _planDays) day.id: day,
    };
    final assignedIds = _allAssignedPlaceIds;
    _selectedPlanEntries.removeWhere((entry) {
      if (!validIds.contains(entry.placeId)) return true;
      final sourceDayId = entry.sourceDayId;
      if (sourceDayId == null) {
        // Havuzdan seçilen mekan herhangi bir güne yerleştiyse havuz seçiminden düşer
        return assignedIds.contains(entry.placeId);
      }
      final day = daysById[sourceDayId];
      return day == null || !day.placeIds.contains(entry.placeId);
    });

    _flexiblePlaceOrderIds.removeWhere((id) => !validIds.contains(id));
    for (final place in _selectedDeckPlaces) {
      if (!_flexiblePlaceOrderIds.contains(place.id)) {
        _flexiblePlaceOrderIds.add(place.id);
      }
    }
  }

  Set<String> get _allAssignedPlaceIds {
    final result = <String>{};
    for (final day in _planDays) {
      result.addAll(day.placeIds);
    }
    return result;
  }

  SwipeDeckPlaceItem? _findSelectedPlaceById(String id) {
    for (final place in _selectedDeckPlaces) {
      if (place.id == id) return place;
    }
    return null;
  }

  /// Swipe & Pick ekranından sağ alttaki `→` butonuna basıldığında Günlük Planlama aşamasını açar
  void openDayPlanningStage() {
    _ensureDayPlanInitialized();
    _creationStage = RouteCreationStage.dayPlanning;
    notifyListeners();
  }

  /// Günlük Planlama ekranından sol alttaki `←` ile Swipe & Pick ekranına geri döner
  void backFromDayPlanningToSwipeDeck() {
    _selectedPlanEntries.clear();
    _creationStage = RouteCreationStage.swipeDeck;
    notifyListeners();
  }

  /// Planlama ekranından sağ alttaki `Sonraki Adım` ile 3. Aşama (`Gereksinimler`) ekranına geçer
  void openRequirementsStage() {
    _ensureDayPlanInitialized();
    _selectedPlanEntries.clear();
    _creationStage = RouteCreationStage.requirements;
    notifyListeners();
  }

  /// Gereksinimler ekranından sol alttaki `←` ile 2. Aşama (`Planlama`) ekranına geri döner
  void returnToDayPlanningFromRequirements() {
    _creationStage = RouteCreationStage.dayPlanning;
    notifyListeners();
  }

  /// Planlama ekranı içinden Tarih değiştirildiğinde gün sayısını güncel tarihlerle hizalar
  void syncDayPlanWithCurrentDates() {
    _ensureDayPlanInitialized();
    notifyListeners();
  }

  // ===========================================================================
  // PLANLAMA: YOLCULUK BAŞLANGIÇ NOKTASI (OPSİYONEL)
  // ===========================================================================

  String? _departureCountryCode;
  String? get departureCountryCode => _departureCountryCode;

  String? _departureCity;
  String? get departureCity => _departureCity;

  bool get hasDepartureLocation => (_departureCity?.trim().isNotEmpty ?? false);

  /// Ülke kodundan bayrak emojisi çözer (Başlangıç noktası arama listesi için).
  String countryFlagEmojiForCode(String countryCode) {
    final upper = countryCode.trim().toUpperCase();
    if (upper.isEmpty) return '';
    return _resolveCountryMeta(upper).flagEmoji;
  }

  /// Planlama üst kartında gösterilecek yolculuk başlangıç noktası özeti
  /// (Örn. `'🇹🇷 İstanbul'`, ülke kodu yoksa `'İstanbul'`, boşsa `'Başlangıç noktası seç'`).
  String get departureLocationLabel {
    final city = _departureCity?.trim() ?? '';
    if (city.isEmpty) return 'Başlangıç noktası seç';
    final code = _departureCountryCode?.trim().toUpperCase() ?? '';
    if (code.isNotEmpty) {
      final flag = _resolveCountryMeta(code).flagEmoji;
      if (flag.isNotEmpty) {
        return '$flag $city';
      }
    }
    return city;
  }

  /// Yolculuk başlangıç noktasını günceller (boş şehir adı verilirse temizler).
  void setDepartureLocation({
    String? countryCode,
    required String cityName,
  }) {
    final trimmedCity = cityName.trim();
    if (trimmedCity.isEmpty) {
      clearDepartureLocation();
      return;
    }
    final normalizedCode = countryCode?.trim().toUpperCase();
    final nextCode =
        (normalizedCode != null && normalizedCode.isNotEmpty)
            ? normalizedCode
            : null;
    if (_departureCity == trimmedCity && _departureCountryCode == nextCode) {
      return;
    }
    _departureCountryCode = nextCode;
    _departureCity = trimmedCity;
    notifyListeners();
  }

  /// Yolculuk başlangıç noktasını temizler.
  void clearDepartureLocation() {
    if (_departureCountryCode == null && _departureCity == null) return;
    _departureCountryCode = null;
    _departureCity = null;
    notifyListeners();
  }

  /// `activeContinentsCatalog` üzerinden Türkçe duyarlı normalizasyonla
  /// başlangıç şehri araması yapar (boş sorguda Türkiye & popüler şehirleri öne alır).
  List<BuilderCityCatalogItem> searchDepartureCities(String query) {
    final trimmed = query.trim();
    final normQuery = _normalizeTr(trimmed);
    final foldedQuery = _normalizeSearchFolded(trimmed);

    final allCities = <BuilderCityCatalogItem>[];
    final seenKeys = <String>{};
    for (final continent in activeContinentsCatalog) {
      for (final subRegion in continent.subRegions) {
        for (final country in subRegion.countries) {
          for (final city in country.cities) {
            final dedupKey =
                '${city.countryCode.trim().toUpperCase()}:${_normalizeTr(city.name)}';
            if (seenKeys.add(dedupKey)) {
              allCities.add(city);
            }
          }
        }
      }
    }

    if (normQuery.isEmpty) {
      // Türkiye şehirlerini üstte göster, ardından diğer katalog şehirlerini ekle
      final trCities = <BuilderCityCatalogItem>[];
      final otherCities = <BuilderCityCatalogItem>[];
      for (final city in allCities) {
        if (city.countryCode.toUpperCase() == 'TR') {
          trCities.add(city);
        } else {
          otherCities.add(city);
        }
      }
      return List<BuilderCityCatalogItem>.unmodifiable(<BuilderCityCatalogItem>[
        ...trCities,
        ...otherCities,
      ]);
    }

    final store = _geographyStore;
    final exactOrPrefix = <BuilderCityCatalogItem>[];
    final containsMatches = <BuilderCityCatalogItem>[];

    for (final city in allCities) {
      final normCity = _normalizeTr(city.name);
      final foldedCity = _normalizeSearchFolded(city.name);
      final normCountry = _normalizeTr(city.countryName);
      final foldedCountry = _normalizeSearchFolded(city.countryName);
      final normCode = _normalizeTr(city.countryCode);

      bool matches = normCity.contains(normQuery) ||
          foldedCity.contains(foldedQuery) ||
          normCountry.contains(normQuery) ||
          foldedCountry.contains(foldedQuery) ||
          normCode == normQuery;

      if (!matches && store != null && store.hasLoaded) {
        final storeCountry = store.findCountry(city.countryCode);
        if (storeCountry != null) {
          if (storeCountry.matchesQuery(normQuery, _normalizeTr)) {
            matches = true;
          } else {
            for (final sc in storeCountry.cities) {
              if (_normalizeTr(sc.localizedName(store.lang)) == normCity ||
                  _normalizeTr(sc.name) == normCity) {
                if (sc.matchesQuery(normQuery, _normalizeTr)) {
                  matches = true;
                  break;
                }
              }
            }
          }
        }
      }

      if (!matches) continue;

      if (normCity.startsWith(normQuery) ||
          foldedCity.startsWith(foldedQuery)) {
        exactOrPrefix.add(city);
      } else {
        containsMatches.add(city);
      }
    }

    return List<BuilderCityCatalogItem>.unmodifiable(<BuilderCityCatalogItem>[
      ...exactOrPrefix,
      ...containsMatches,
    ]);
  }

  // ===========================================================================
  // AŞAMA 3: GEREKSİNİMLER (KONAKLAMA TÜRLERİ, ULAŞIM TÜRLERİ, KİŞİYE ÖZEL EVRAKLAR)
  // ===========================================================================

  static const Set<String> allowedPrivateDocumentMimeTypes = <String>{
    'application/pdf',
    'image/jpeg',
    'image/png',
    'image/webp',
  };

  static const int maxPrivateDocumentFileSizeBytes = 25 * 1024 * 1024;

  final Set<RouteAccommodationType> _selectedAccommodationTypes =
      <RouteAccommodationType>{};
  Set<RouteAccommodationType> get selectedAccommodationTypes =>
      Set<RouteAccommodationType>.unmodifiable(_selectedAccommodationTypes);

  void toggleAccommodationType(RouteAccommodationType type) {
    if (_selectedAccommodationTypes.contains(type)) {
      _selectedAccommodationTypes.remove(type);
    } else {
      _selectedAccommodationTypes.add(type);
    }
    notifyListeners();
  }

  String get selectedAccommodationSummaryLabel {
    if (_selectedAccommodationTypes.isEmpty) return 'Belirtilmedi';
    final labels = <String>[
      for (final type in RouteAccommodationType.values)
        if (_selectedAccommodationTypes.contains(type)) type.labelTr,
    ];
    return _formatSummaryNames(labels, maxVisible: 3);
  }

  final Set<RouteTransportType> _selectedTransportTypes =
      <RouteTransportType>{};
  Set<RouteTransportType> get selectedTransportTypes =>
      Set<RouteTransportType>.unmodifiable(_selectedTransportTypes);

  void toggleTransportType(RouteTransportType type) {
    if (_selectedTransportTypes.contains(type)) {
      _selectedTransportTypes.remove(type);
    } else {
      _selectedTransportTypes.add(type);
    }
    notifyListeners();
  }

  String get selectedTransportSummaryLabel {
    if (_selectedTransportTypes.isEmpty) return 'Belirtilmedi';
    final labels = <String>[
      for (final type in RouteTransportType.values)
        if (_selectedTransportTypes.contains(type)) type.labelTr,
    ];
    return _formatSummaryNames(labels, maxVisible: 3);
  }

  final List<RoutePrivateDocumentItem> _privateDocuments =
      <RoutePrivateDocumentItem>[];
  List<RoutePrivateDocumentItem> get privateDocuments =>
      List<RoutePrivateDocumentItem>.unmodifiable(_privateDocuments);

  final Set<String> _pendingDeletedRemoteDocumentIds = <String>{};
  int _privateDocumentLocalIdCounter = 0;

  bool _isSyncingPrivateDocuments = false;
  bool get isSyncingPrivateDocuments => _isSyncingPrivateDocuments;

  /// Kişiye özel seyahat evrakı ekler (`isPrivate: true`).
  /// Doğrulama başarısızsa Türkçe hata mesajı, başarılıysa `null` döndürür.
  String? addPrivateDocument({
    required String title,
    required PickedRouteDocumentFile file,
  }) {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      return 'Lütfen evrak adını girin.';
    }
    if (trimmedTitle.length > 150) {
      return 'Evrak adı en fazla 150 karakter olabilir.';
    }

    final trimmedFileName = file.fileName.trim();
    if (trimmedFileName.isEmpty) {
      return 'Lütfen geçerli bir evrak dosyası seçin.';
    }

    var normalizedMime = file.mimeType.trim().toLowerCase();
    if (normalizedMime.isEmpty) {
      normalizedMime =
          MediaApiService.resolveDocumentMimeType(trimmedFileName) ?? '';
    }
    if (!allowedPrivateDocumentMimeTypes.contains(normalizedMime)) {
      return 'Yalnızca PDF, JPG, PNG veya WEBP formatında evrak ekleyebilirsiniz.';
    }

    final resolvedSize = file.sizeBytes ?? file.bytes?.length;
    if (resolvedSize != null && resolvedSize > maxPrivateDocumentFileSizeBytes) {
      return 'Evrak boyutu en fazla 25 MB olabilir.';
    }

    _privateDocumentLocalIdCounter++;
    _privateDocuments.add(
      RoutePrivateDocumentItem(
        localId: 'local-doc-$_privateDocumentLocalIdCounter',
        title: trimmedTitle,
        fileName: trimmedFileName,
        mimeType: normalizedMime,
        fileSizeBytes: resolvedSize,
        localBytes: file.bytes,
        isPrivate: true,
        createdAt: _clock(),
      ),
    );
    notifyListeners();
    return null;
  }

  /// Kişiye özel seyahat evrakını listeden kaldırır; backend'de kayıtlıysa
  /// bir sonraki senkronizasyonda `DELETE /routes/:id/documents/:docId` için işaretler.
  void removePrivateDocument(String localId) {
    final idx = _privateDocuments.indexWhere(
      (doc) => doc.localId == localId || doc.remoteId == localId,
    );
    if (idx < 0) return;
    final removed = _privateDocuments.removeAt(idx);
    final remoteId = removed.remoteId?.trim();
    if (remoteId != null && remoteId.isNotEmpty) {
      _pendingDeletedRemoteDocumentIds.add(remoteId);
    }
    notifyListeners();
  }

  /// Üst 2'li Planlama Modu seçicisi (`Günlük Planlama` / `Esnek Planlama`)
  void setPlanningMode(RoutePlanningMode mode) {
    if (_planningMode == mode) return;
    _planningMode = mode;
    if (mode == RoutePlanningMode.flexible) {
      _selectedPlanEntries.clear();
    }
    notifyListeners();
  }

  /// Esnek tarih dropdown'ından gün sayısını doğrudan ayarlar (`1..30`)
  void setPlanDayCount(int count) {
    _ensureDayPlanInitialized();
    final clamped = count.clamp(1, maxPlanDays);
    if (_planDays.length == clamped) return;
    _resizePlanDaysInternal(clamped);
    _syncDayPlanWithSelectedPlaces();
    notifyListeners();
  }

  /// `Gün Ekle` butonu: yeni bir boş gün ekler (sabit tarihli planda bitiş tarihini 1 gün uzatır)
  void addPlanDay() {
    _ensureDayPlanInitialized();
    if (_planDays.length >= maxPlanDays) return;
    _planDays.add(_createEmptyPlanDay());
    notifyListeners();
  }

  /// Gün kartındaki `-` (silme) butonu:
  /// - Birden fazla gün varsa ilgili günü kaldırır; başka bir günde bulunmayan mekanlar havuza döner.
  /// - Son 1 gün kaldıysa günü korur, içindeki mekanları havuza iade eder.
  void removePlanDay(int dayIndex) {
    _ensureDayPlanInitialized();
    if (dayIndex < 0 || dayIndex >= _planDays.length) return;
    final removedDayId = _planDays[dayIndex].id;
    if (_planDays.length > 1) {
      _planDays.removeAt(dayIndex);
    } else {
      _planDays[0] = _planDays[0].copyWith(placeIds: const <String>[]);
    }
    _selectedPlanEntries.removeWhere((e) => e.sourceDayId == removedDayId);
    _syncDayPlanWithSelectedPlaces();
    notifyListeners();
  }

  /// Gün sırasını değiştirir (`oldIndex -> newIndex`, örn. 3. günü 1. güne alır).
  /// İçerik yeni pozisyona taşınır, diğer günler kayar, sabit takvim tarihleri kronolojik kalır.
  void reorderPlanDay(int oldIndex, int newIndex) {
    _ensureDayPlanInitialized();
    if (oldIndex < 0 ||
        oldIndex >= _planDays.length ||
        newIndex < 0 ||
        newIndex >= _planDays.length ||
        oldIndex == newIndex) {
      return;
    }
    final moved = _planDays.removeAt(oldIndex);
    _planDays.insert(newIndex, moved);
    notifyListeners();
  }

  /// Henüz hiçbir güne atanmamış seçili mekanlar (`Seçtiğin Konumlar` havuzu)
  List<SwipeDeckPlaceItem> get unassignedPoolPlaces {
    final assigned = _allAssignedPlaceIds;
    return List<SwipeDeckPlaceItem>.unmodifiable(
      _selectedDeckPlaces.where((place) => !assigned.contains(place.id)),
    );
  }

  /// Belirli bir mekanın atanmış olduğu gün indekslerini (0 tabanlı, artan sırada) döndürür.
  List<int> assignedDayIndicesForPlace(String placeId) {
    final indices = <int>[];
    for (int i = 0; i < _planDays.length; i++) {
      if (_planDays[i].placeIds.contains(placeId)) {
        indices.add(i);
      }
    }
    return List<int>.unmodifiable(indices);
  }

  /// Belirli bir mekan birden fazla güne atanmış mı?
  bool isPlaceAssignedToMultipleDays(String placeId) =>
      assignedDayIndicesForPlace(placeId).length > 1;

  /// Birden fazla güne atanmış seçili mekanların listesi
  List<SwipeDeckPlaceItem> get multiDayAssignedPlaces {
    final result = <SwipeDeckPlaceItem>[];
    for (final place in _selectedDeckPlaces) {
      if (isPlaceAssignedToMultipleDays(place.id)) {
        result.add(place);
      }
    }
    return List<SwipeDeckPlaceItem>.unmodifiable(result);
  }

  /// Havuzdaki (veya geriye dönük uyumluluk için herhangi bir gündeki) mekanın seçili olup olmadığı
  bool isPoolPlaceSelected(String placeId) =>
      _selectedPlanEntries.any((e) => e.placeId == placeId);

  /// Havuzdaki mekanın çoklu seçim sıra numarası (1 tabanlı; seçili değilse 0)
  int poolPlaceSelectionOrder(String placeId) {
    final poolIdx = _selectedPlanEntries.indexWhere(
      (e) => e.placeId == placeId && e.sourceDayId == null,
    );
    if (poolIdx >= 0) return poolIdx + 1;
    final anyIdx =
        _selectedPlanEntries.indexWhere((e) => e.placeId == placeId);
    return anyIdx + 1;
  }

  /// Belirli bir gün (`dayIndex`) içindeki mekan örneğinin seçili olup olmadığı
  bool isDayPlaceSelected(int dayIndex, String placeId) {
    if (dayIndex < 0 || dayIndex >= _planDays.length) return false;
    final dayId = _planDays[dayIndex].id;
    return _selectedPlanEntries.contains(
      _DayPlanSelectionRef(placeId: placeId, sourceDayId: dayId),
    );
  }

  /// Belirli bir gün (`dayIndex`) içindeki mekan örneğinin çoklu seçim sıra numarası (1 tabanlı; seçili değilse 0)
  int dayPlaceSelectionOrder(int dayIndex, String placeId) {
    if (dayIndex < 0 || dayIndex >= _planDays.length) return 0;
    final dayId = _planDays[dayIndex].id;
    return _selectedPlanEntries.indexOf(
          _DayPlanSelectionRef(placeId: placeId, sourceDayId: dayId),
        ) +
        1;
  }

  /// Belirli bir gün (`dayIndex`) içindeki mekan örneğini çoklu seçime ekler/çıkarır
  /// (Aynı mekan başka bir günde de varsa diğer gündeki kopyası etkilenmez).
  void toggleDayPlaceSelection(int dayIndex, String placeId) {
    if (dayIndex < 0 || dayIndex >= _planDays.length) return;
    final isValidPlace = _selectedDeckPlaces.any((p) => p.id == placeId);
    final day = _planDays[dayIndex];
    if (!isValidPlace || !day.placeIds.contains(placeId)) return;

    final ref = _DayPlanSelectionRef(placeId: placeId, sourceDayId: day.id);
    if (_selectedPlanEntries.contains(ref)) {
      _selectedPlanEntries.remove(ref);
    } else {
      _selectedPlanEntries.add(ref);
    }
    notifyListeners();
  }

  /// Seçili mekanlar arasında `targetDayIndex` gününde henüz bulunmayan
  /// (aktarılabilecek/taşınabilecek) benzersiz mekan sayısını döndürür.
  int transferableSelectedCountForDay(int targetDayIndex) {
    if (targetDayIndex < 0 ||
        targetDayIndex >= _planDays.length ||
        _selectedPlanEntries.isEmpty) {
      return 0;
    }
    final validIds = _selectedDeckPlaces.map((p) => p.id).toSet();
    final targetDay = _planDays[targetDayIndex];
    final targetDayIds = targetDay.placeIds.toSet();
    final seenTransferIds = <String>{};
    for (final entry in _selectedPlanEntries) {
      if (!validIds.contains(entry.placeId)) continue;
      if (entry.sourceDayId == targetDay.id) continue;
      if (targetDayIds.contains(entry.placeId)) continue;
      seenTransferIds.add(entry.placeId);
    }
    return seenTransferIds.length;
  }

  /// Seçili mekanlar arasında halihazırda bir güne atanmış mekan olup olmadığını döndürür
  bool get hasSelectedDayAssignedPlaces =>
      _selectedPlanEntries.any((e) => e.isFromDay);

  /// Seçili mekanlar arasında henüz hiçbir güne atanmamış (havuzda bekleyen) mekan olup olmadığını döndürür
  bool get hasSelectedUnassignedPoolPlaces =>
      _selectedPlanEntries.any((e) => !e.isFromDay);

  /// `targetDayIndex` gününe aktarılacak seçili mekanların tamamı başka günlerden
  /// taşınıyorsa `true` döndürür (havuzdan yeni eklenen yoksa).
  bool isMoveOnlyTransferForDay(int targetDayIndex) {
    if (targetDayIndex < 0 ||
        targetDayIndex >= _planDays.length ||
        _selectedPlanEntries.isEmpty) {
      return false;
    }
    final validIds = _selectedDeckPlaces.map((p) => p.id).toSet();
    final targetDay = _planDays[targetDayIndex];
    final targetDayIds = targetDay.placeIds.toSet();
    bool hasAnyTransferable = false;
    for (final entry in _selectedPlanEntries) {
      if (!validIds.contains(entry.placeId)) continue;
      if (entry.sourceDayId == targetDay.id) continue;
      if (targetDayIds.contains(entry.placeId)) continue;
      hasAnyTransferable = true;
      if (!entry.isFromDay) {
        return false;
      }
    }
    return hasAnyTransferable;
  }

  /// `targetDayIndex` gününe aktarılacak seçili mekanlar hem havuzdan hem başka
  /// günlerden karma şekilde geliyorsa `true` döndürür.
  bool isMixedTransferForDay(int targetDayIndex) {
    if (targetDayIndex < 0 ||
        targetDayIndex >= _planDays.length ||
        _selectedPlanEntries.isEmpty) {
      return false;
    }
    final validIds = _selectedDeckPlaces.map((p) => p.id).toSet();
    final targetDay = _planDays[targetDayIndex];
    final targetDayIds = targetDay.placeIds.toSet();
    bool hasFromPool = false;
    bool hasFromOtherDay = false;
    for (final entry in _selectedPlanEntries) {
      if (!validIds.contains(entry.placeId)) continue;
      if (entry.sourceDayId == targetDay.id) continue;
      if (targetDayIds.contains(entry.placeId)) continue;
      if (entry.isFromDay) {
        hasFromOtherDay = true;
      } else {
        hasFromPool = true;
      }
      if (hasFromPool && hasFromOtherDay) return true;
    }
    return false;
  }

  /// Havuzdaki mekanı (veya geriye dönük uyumluluk için tekil bir gündeki mekanı) çoklu seçime ekler/çıkarır
  void togglePoolPlaceSelection(String placeId) {
    final isValidSelectedPlace =
        _selectedDeckPlaces.any((p) => p.id == placeId);
    if (!isValidSelectedPlace) return;

    final assignedDayIndices = assignedDayIndicesForPlace(placeId);
    if (assignedDayIndices.isEmpty) {
      final poolRef = _DayPlanSelectionRef(placeId: placeId);
      if (_selectedPlanEntries.contains(poolRef)) {
        _selectedPlanEntries.remove(poolRef);
      } else {
        _selectedPlanEntries.add(poolRef);
      }
      notifyListeners();
      return;
    }

    // Mekan bir veya daha fazla günde ekliyse: zaten seçiliyse kaldır, değilse ilk bulunduğu günden seç
    final alreadySelected =
        _selectedPlanEntries.any((e) => e.placeId == placeId);
    if (alreadySelected) {
      _selectedPlanEntries.removeWhere((e) => e.placeId == placeId);
    } else {
      final firstDayId = _planDays[assignedDayIndices.first].id;
      _selectedPlanEntries.add(
        _DayPlanSelectionRef(placeId: placeId, sourceDayId: firstDayId),
      );
    }
    notifyListeners();
  }

  /// Havuz/gün çoklu seçimini temizler
  void clearPoolPlaceSelection() {
    if (_selectedPlanEntries.isEmpty) return;
    _selectedPlanEntries.clear();
    notifyListeners();
  }

  /// Çoklu seçili tüm mekanları (havuzdan veya seçilen kaynak günlerden) seçim sırasını
  /// koruyarak tek seferde hedef güne aktarır/taşır ve seçimi temizler.
  /// Aynı mekan başka bir günde (seçilmemiş kopya olarak) bulunuyorsa o kopyaya dokunmaz.
  void assignSelectedPoolPlacesToDay(int targetDayIndex) {
    _ensureDayPlanInitialized();
    if (targetDayIndex < 0 ||
        targetDayIndex >= _planDays.length ||
        _selectedPlanEntries.isEmpty) {
      return;
    }

    final validIds = _selectedDeckPlaces.map((p) => p.id).toSet();
    final targetDay = _planDays[targetDayIndex];
    final validEntries = _selectedPlanEntries
        .where((e) => validIds.contains(e.placeId))
        .toList(growable: false);
    if (validEntries.isEmpty) {
      _selectedPlanEntries.clear();
      notifyListeners();
      return;
    }

    // 1. Sadece seçilmiş kaynak günlerden (hedef gün hariç) ilgili mekanı çıkar
    final removalsByDayId = <String, Set<String>>{};
    for (final entry in validEntries) {
      final srcId = entry.sourceDayId;
      if (srcId != null && srcId != targetDay.id) {
        removalsByDayId
            .putIfAbsent(srcId, () => <String>{})
            .add(entry.placeId);
      }
    }

    for (int d = 0; d < _planDays.length; d++) {
      final day = _planDays[d];
      final toRemove = removalsByDayId[day.id];
      if (toRemove != null && toRemove.isNotEmpty) {
        final remaining = day.placeIds
            .where((id) => !toRemove.contains(id))
            .toList(growable: false);
        _planDays[d] = day.copyWith(placeIds: remaining);
      }
    }

    // 2. Hedef günde henüz bulunmayan seçili mekanları seçim sırasıyla ekle
    final currentTargetDay = _planDays[targetDayIndex];
    final updatedPlaceIds = List<String>.from(currentTargetDay.placeIds);
    for (final entry in validEntries) {
      if (!updatedPlaceIds.contains(entry.placeId)) {
        updatedPlaceIds.add(entry.placeId);
      }
    }

    _planDays[targetDayIndex] = currentTargetDay.copyWith(
      placeIds: List<String>.unmodifiable(updatedPlaceIds),
    );
    _selectedPlanEntries.clear();
    notifyListeners();
  }

  /// Gün kartındaki `+` (Mekan Ekle) panelinden seçilen mekanları, başka günlerde
  /// ekli olsalar dahi diğer günlerden SİLMEDEN `dayIndex` gününe ekler.
  /// Aynı gün içinde kopya oluşturmaz.
  void addPlacesToPlanDay(int dayIndex, Iterable<String> placeIds) {
    _ensureDayPlanInitialized();
    if (dayIndex < 0 || dayIndex >= _planDays.length) return;

    final validIds = _selectedDeckPlaces.map((p) => p.id).toSet();
    final targetDay = _planDays[dayIndex];
    final updatedPlaceIds = List<String>.from(targetDay.placeIds);
    bool changed = false;

    for (final placeId in placeIds) {
      if (validIds.contains(placeId) && !updatedPlaceIds.contains(placeId)) {
        updatedPlaceIds.add(placeId);
        changed = true;
      }
    }
    if (!changed) return;

    _planDays[dayIndex] = targetDay.copyWith(
      placeIds: List<String>.unmodifiable(updatedPlaceIds),
    );
    _syncDayPlanWithSelectedPlaces();
    notifyListeners();
  }

  /// Bir günden tekil mekanı çıkarır (mekan başka bir günde ekli değilse üst havuza döner)
  void removePlaceFromDay(int dayIndex, String placeId) {
    if (dayIndex < 0 || dayIndex >= _planDays.length) return;
    final day = _planDays[dayIndex];
    if (!day.placeIds.contains(placeId)) return;
    final updated = day.placeIds
        .where((id) => id != placeId)
        .toList(growable: false);
    _planDays[dayIndex] = day.copyWith(placeIds: updated);
    _selectedPlanEntries.remove(
      _DayPlanSelectionRef(placeId: placeId, sourceDayId: day.id),
    );
    notifyListeners();
  }

  /// Belirli bir güne atanmış mekan modellerini döndürür
  List<SwipeDeckPlaceItem> placesForPlanDay(int dayIndex) {
    if (dayIndex < 0 || dayIndex >= _planDays.length) {
      return const <SwipeDeckPlaceItem>[];
    }
    final result = <SwipeDeckPlaceItem>[];
    for (final id in _planDays[dayIndex].placeIds) {
      final place = _findSelectedPlaceById(id);
      if (place != null) {
        result.add(place);
      }
    }
    return List<SwipeDeckPlaceItem>.unmodifiable(result);
  }

  /// Belirli bir günün toplam tahmini süresi (dakika)
  int durationMinutesForPlanDay(int dayIndex) {
    int total = 0;
    for (final place in placesForPlanDay(dayIndex)) {
      total += place.estimatedDurationMinutes;
    }
    return total;
  }

  /// Günlere atanmış toplam mekan sayısı
  int get totalAssignedPlanPlacesCount {
    int total = 0;
    for (int i = 0; i < _planDays.length; i++) {
      total += placesForPlanDay(i).length;
    }
    return total;
  }

  /// Günlere atanmış mekanların toplam tahmini süresi (dakika)
  int get totalAssignedPlanDurationMinutes {
    int total = 0;
    for (int i = 0; i < _planDays.length; i++) {
      total += durationMinutesForPlanDay(i);
    }
    return total;
  }

  /// Tüm seçili mekanların toplam tahmini süresi (dakika)
  int get totalSelectedPlacesDurationMinutes {
    int total = 0;
    for (final place in _selectedDeckPlaces) {
      total += place.estimatedDurationMinutes;
    }
    return total;
  }

  /// `Esnek Planlama` modundaki serbest sıralı mekan listesi
  List<SwipeDeckPlaceItem> get flexibleOrderedPlaces {
    final result = <SwipeDeckPlaceItem>[];
    for (final id in _flexiblePlaceOrderIds) {
      final place = _findSelectedPlaceById(id);
      if (place != null) {
        result.add(place);
      }
    }
    for (final place in _selectedDeckPlaces) {
      if (!result.any((p) => p.id == place.id)) {
        result.add(place);
      }
    }
    return List<SwipeDeckPlaceItem>.unmodifiable(result);
  }

  /// `Esnek Planlama` modunda bir mekanı `oldIndex` konumundan `newIndex` konumuna taşır
  void moveFlexiblePlace(int oldIndex, int newIndex) {
    _syncDayPlanWithSelectedPlaces();
    if (oldIndex < 0 ||
        oldIndex >= _flexiblePlaceOrderIds.length ||
        newIndex < 0 ||
        newIndex >= _flexiblePlaceOrderIds.length ||
        oldIndex == newIndex) {
      return;
    }
    final moved = _flexiblePlaceOrderIds.removeAt(oldIndex);
    _flexiblePlaceOrderIds.insert(newIndex, moved);
    notifyListeners();
  }

  /// `Esnek Planlama` modunda bir mekanı seçili rotadan tamamen çıkarır
  void removeFlexiblePlace(String placeId) {
    final target = _findSelectedPlaceById(placeId);
    if (target == null) return;
    removeSelectedDeckPlace(target);
  }

  // ===========================================================================
  // AŞAMA 3.4: TASLAK ROTA & GÜNLÜK/ESNEK PLAN CANLI BACKEND SENKRONİZASYONU
  // ===========================================================================

  String? _activeDraftRouteId;
  String? get activeDraftRouteId => _activeDraftRouteId;

  bool _isSavingDraftPlan = false;
  bool get isSavingDraftPlan => _isSavingDraftPlan;

  String? _draftSyncErrorMessage;
  String? get draftSyncErrorMessage => _draftSyncErrorMessage;

  DateTime? _lastDraftSavedAt;
  DateTime? get lastDraftSavedAt => _lastDraftSavedAt;

  String _draftRouteTitle = '';
  String get draftRouteTitle => _draftRouteTitle;

  /// Taslak rota başlığını günceller
  void updateDraftRouteTitle(String title) {
    final normalized = title.trim();
    if (_draftRouteTitle == normalized) return;
    _draftRouteTitle = normalized;
    notifyListeners();
  }

  /// Seçili şehir veya ülkelerden otomatik şık taslak rota başlığı önerir
  /// (Örn: `'Londra & Sevilla Rotası'`, `'İngiltere Gezi Planı'`, `'Yeni Gezi Planım'`).
  String get suggestedDraftRouteTitle {
    final cities = effectiveSelectedCityNames;
    if (cities.isNotEmpty) {
      if (cities.length == 1) return '${cities.first} Rotası';
      if (cities.length == 2) return '${cities[0]} & ${cities[1]} Rotası';
      return '${cities[0]}, ${cities[1]} +${cities.length - 2} Rotası';
    }

    final countryCodes = effectiveSelectedCountryCodes.toList(growable: false);
    if (countryCodes.isNotEmpty) {
      _ensureCatalogCache();
      final names = <String>[];
      for (final code in countryCodes) {
        final match = _cachedCountryLocationsByCode?[code];
        names.add(match?.country.name ?? code);
      }
      if (names.length == 1) return '${names.first} Gezi Planı';
      if (names.length == 2) return '${names[0]} & ${names[1]} Gezi Planı';
      return '${names[0]}, ${names[1]} +${names.length - 2} Gezi Planı';
    }

    final placeCities = <String>[];
    for (final place in _selectedDeckPlaces) {
      final c = place.cityName.trim();
      if (c.isNotEmpty && !placeCities.contains(c)) {
        placeCities.add(c);
      }
    }
    if (placeCities.isNotEmpty) {
      if (placeCities.length == 1) return '${placeCities.first} Rotası';
      if (placeCities.length == 2) {
        return '${placeCities[0]} & ${placeCities[1]} Rotası';
      }
      return '${placeCities[0]}, ${placeCities[1]} +${placeCities.length - 2} Rotası';
    }

    return 'Yeni Gezi Planım';
  }

  String _resolveDraftTitle(String? customTitle) {
    final custom = customTitle?.trim() ?? '';
    if (custom.isNotEmpty) return _truncate(custom, 150);
    if (_draftRouteTitle.trim().isNotEmpty) {
      return _truncate(_draftRouteTitle.trim(), 150);
    }
    return _truncate(suggestedDraftRouteTitle, 150);
  }

  Map<String, dynamic> _buildCommonDraftMetadataPayload({String? customTitle}) {
    final dateSelection = buildDatePayload();
    final hasFixed = hasFixedDateRangeForPlanning &&
        planStartDate != null &&
        planEndDate != null;
    final String? resolvedStartDate =
        hasFixed ? formatIsoDate(planStartDate!) : dateSelection.startDate;
    final String? resolvedEndDate =
        hasFixed ? formatIsoDate(planEndDate!) : dateSelection.endDate;

    return <String, dynamic>{
      'title': _resolveDraftTitle(customTitle),
      'countries': effectiveSelectedCountryCodes.toList(growable: false),
      'cities': effectiveSelectedCityNames,
      'departure_country_code': _departureCountryCode,
      'departure_city': _departureCity,
      'accommodation_types': <String>[
        for (final type in RouteAccommodationType.values)
          if (_selectedAccommodationTypes.contains(type)) type.apiValue,
      ],
      'transport_types': <String>[
        for (final type in RouteTransportType.values)
          if (_selectedTransportTypes.contains(type)) type.apiValue,
      ],
      'date_mode': _dateMode.apiValue,
      if (resolvedStartDate != null && resolvedStartDate.isNotEmpty)
        'start_date': resolvedStartDate,
      if (resolvedEndDate != null && resolvedEndDate.isNotEmpty)
        'end_date': resolvedEndDate,
      if (dateSelection.flexiblePeriod != null &&
          dateSelection.flexiblePeriod!.isNotEmpty)
        'flexible_period': dateSelection.flexiblePeriod,
      if (dateSelection.dateRangeLabel.isNotEmpty)
        'date_range_label': dateSelection.dateRangeLabel,
      'planning_mode': _planningMode.apiValue,
      'adults_count': _adultsCount,
      'children_count': _childrenCount,
      'travelers_count': totalTravelersCount,
      'duration_days': math.max(1, planDaysCount),
      'is_budget_enabled': _isBudgetEnabled,
      'currency': _userCurrencyCode,
      if (_isBudgetEnabled) 'estimated_min_budget': _minBudget,
      if (_isBudgetEnabled && _maxBudget != null)
        'estimated_total_budget': _maxBudget,
    };
  }

  /// `POST /routes` (`CreateRouteDto`) için tam taslak rota payload'ı üretir.
  /// `DAILY` modda gün duraklarını (`day_number: 1..N`) ve havuzdaki açıkta durakları
  /// (`day_number: null`) birlikte ekler; `FLEXIBLE` modda tüm durakları `day_number: null`
  /// ve serbest sıralamayla gönderir.
  Map<String, dynamic> buildCreateDraftRoutePayload({String? customTitle}) {
    final payload = _buildCommonDraftMetadataPayload(customTitle: customTitle);
    final stops = <Map<String, dynamic>>[];

    if (_planningMode == RoutePlanningMode.daily) {
      for (int dayIdx = 0; dayIdx < _planDays.length; dayIdx++) {
        final dayPlaceIds = _planDays[dayIdx].placeIds;
        for (int orderIdx = 0; orderIdx < dayPlaceIds.length; orderIdx++) {
          stops.add(<String, dynamic>{
            'place_id': dayPlaceIds[orderIdx],
            'day_number': dayIdx + 1,
            'order_index': orderIdx,
          });
        }
      }
      final unassigned = unassignedPoolPlaces;
      for (int idx = 0; idx < unassigned.length; idx++) {
        stops.add(<String, dynamic>{
          'place_id': unassigned[idx].id,
          'day_number': null,
          'order_index': idx,
        });
      }
    } else {
      final flexible = flexibleOrderedPlaces;
      for (int idx = 0; idx < flexible.length; idx++) {
        stops.add(<String, dynamic>{
          'place_id': flexible[idx].id,
          'day_number': null,
          'order_index': idx,
        });
      }
    }

    payload['stops'] = stops;
    return payload;
  }

  /// `POST /routes` (`CreateRouteDto`) payload üreticisi alias'ı.
  Map<String, dynamic> buildCreateRoutePayload({String? customTitle}) =>
      buildCreateDraftRoutePayload(customTitle: customTitle);

  /// `PATCH /routes/:id` (`UpdateRouteDto`) için meta veri güncelleme payload'ı üretir.
  Map<String, dynamic> buildUpdateRoutePayload({String? customTitle}) {
    return _buildCommonDraftMetadataPayload(customTitle: customTitle);
  }

  /// `PUT /routes/:id/day-plan` (`SyncRouteDayPlanDto`) için atomik günlük/esnek plan
  /// senkronizasyon payload'ı üretir.
  Map<String, dynamic> buildSyncDayPlanPayload() {
    final hasFixed = hasFixedDateRangeForPlanning &&
        planStartDate != null &&
        planEndDate != null;

    final List<Map<String, dynamic>> daysPayload;
    final List<Map<String, dynamic>> unassignedPayload;

    if (_planningMode == RoutePlanningMode.daily) {
      daysPayload = <Map<String, dynamic>>[
        for (int i = 0; i < _planDays.length; i++)
          <String, dynamic>{
            'day_number': i + 1,
            'stops': <Map<String, dynamic>>[
              for (int idx = 0; idx < _planDays[i].placeIds.length; idx++)
                <String, dynamic>{
                  'place_id': _planDays[i].placeIds[idx],
                  'order_index': idx,
                },
            ],
          },
      ];
      final pool = unassignedPoolPlaces;
      unassignedPayload = <Map<String, dynamic>>[
        for (int idx = 0; idx < pool.length; idx++)
          <String, dynamic>{
            'place_id': pool[idx].id,
            'order_index': idx,
          },
      ];
    } else {
      daysPayload = const <Map<String, dynamic>>[];
      final flexible = flexibleOrderedPlaces;
      unassignedPayload = <Map<String, dynamic>>[
        for (int idx = 0; idx < flexible.length; idx++)
          <String, dynamic>{
            'place_id': flexible[idx].id,
            'order_index': idx,
          },
      ];
    }

    return <String, dynamic>{
      'planning_mode': _planningMode.apiValue,
      'duration_days': math.max(1, planDaysCount),
      if (hasFixed) 'start_date': formatIsoDate(planStartDate!),
      if (hasFixed) 'end_date': formatIsoDate(planEndDate!),
      'departure_country_code': _departureCountryCode,
      'departure_city': _departureCity,
      'accommodation_types': <String>[
        for (final type in RouteAccommodationType.values)
          if (_selectedAccommodationTypes.contains(type)) type.apiValue,
      ],
      'transport_types': <String>[
        for (final type in RouteTransportType.values)
          if (_selectedTransportTypes.contains(type)) type.apiValue,
      ],
      'days': daysPayload,
      'unassigned_stops': unassignedPayload,
    };
  }

  /// `PUT /routes/:id/day-plan` payload üreticisi alias'ı.
  Map<String, dynamic> buildDayPlanSyncPayload() => buildSyncDayPlanPayload();

  /// Aktif taslağı kaydeder veya günceller (`saveDraftPlanToBackend` alias'ı).
  Future<bool> saveOrUpdateDraftRoute({String? customTitle}) =>
      saveDraftPlanToBackend(customTitle: customTitle);

  Future<void> _syncPrivateDocumentsForRoute(
    RoutesApiService api,
    String routeId,
  ) async {
    final hasDeletes = _pendingDeletedRemoteDocumentIds.isNotEmpty;
    final hasUnsynced = _privateDocuments.any((doc) => !doc.isSynced);
    if (!hasDeletes && !hasUnsynced) return;

    _isSyncingPrivateDocuments = true;
    if (!_isDisposed) {
      notifyListeners();
    }

    try {
      for (final docId in List<String>.from(_pendingDeletedRemoteDocumentIds)) {
        await api.deleteRouteDocument(routeId, docId);
        _pendingDeletedRemoteDocumentIds.remove(docId);
      }

      final mediaApi = _mediaApiService;
      for (int i = 0; i < _privateDocuments.length; i++) {
        final doc = _privateDocuments[i];
        if (doc.isSynced) continue;

        String? storageKey = doc.storageKey;
        if (storageKey == null || storageKey.trim().isEmpty) {
          if (mediaApi == null) {
            continue;
          }
          final presigned = await mediaApi.requestRouteDocumentUploadUrl(
            fileName: doc.fileName,
            mimeType: doc.mimeType,
            routeId: routeId,
          );
          if (doc.localBytes != null) {
            await mediaApi.uploadBytesToPresignedUrl(
              uploadUrl: presigned.uploadUrl,
              bytes: doc.localBytes!,
              mimeType: doc.mimeType,
            );
          }
          storageKey = presigned.objectKey;
        }

        final createdDoc = await api.createRouteDocument(
          routeId,
          title: doc.title,
          fileName: doc.fileName,
          mimeType: doc.mimeType,
          storageKey: storageKey,
          fileSizeBytes: doc.fileSizeBytes ?? doc.localBytes?.length,
        );
        if (_isDisposed) return;

        final updatedIndex =
            _privateDocuments.indexWhere((item) => item.localId == doc.localId);
        if (updatedIndex >= 0) {
          final current = _privateDocuments[updatedIndex];
          _privateDocuments[updatedIndex] = current.copyWith(
            remoteId: createdDoc.remoteId,
            storageKey: createdDoc.storageKey ?? storageKey,
            downloadUrl: createdDoc.downloadUrl,
            fileSizeBytes: createdDoc.fileSizeBytes ?? current.fileSizeBytes,
            isPrivate: createdDoc.isPrivate,
            createdAt: createdDoc.createdAt ?? current.createdAt,
          );
        }
      }
    } finally {
      _isSyncingPrivateDocuments = false;
    }
  }

  /// Aktif planı canlı backend'e taslak olarak kaydeder (`POST /routes`) veya
  /// mevcut taslağı günceller (`PATCH /routes/:id` + `PUT /routes/:id/day-plan`).
  Future<bool> saveDraftPlanToBackend({String? customTitle}) async {
    final trimmedCustom = customTitle?.trim() ?? '';
    if (trimmedCustom.isNotEmpty) {
      _draftRouteTitle = trimmedCustom;
    }

    final api = _routesApiService;
    if (api == null) {
      return true;
    }

    _ensureDayPlanInitialized();
    _isSavingDraftPlan = true;
    _draftSyncErrorMessage = null;
    if (!_isDisposed) {
      notifyListeners();
    }

    try {
      if (_activeDraftRouteId == null) {
        final created = await api.createDraftRoute(
          buildCreateDraftRoutePayload(customTitle: customTitle),
        );
        final createdId = created['id']?.toString().trim();
        _activeDraftRouteId =
            (createdId != null && createdId.isNotEmpty) ? createdId : null;
      } else {
        final routeId = _activeDraftRouteId!;
        await api.updateRoute(
          routeId,
          buildUpdateRoutePayload(customTitle: customTitle),
        );
        await api.syncRouteDayPlan(
          routeId,
          buildSyncDayPlanPayload(),
        );
      }

      final syncedRouteId = _activeDraftRouteId;
      if (isSwipeDeckRemoteEnabled &&
          syncedRouteId != null &&
          syncedRouteId.isNotEmpty) {
        await _syncPrivateDocumentsForRoute(api, syncedRouteId);
      }

      if (_isDisposed) return true;
      _lastDraftSavedAt = _clock();
      _isSavingDraftPlan = false;
      _draftSyncErrorMessage = null;
      notifyListeners();
      return true;
    } on BeenHereApiException catch (error) {
      if (_isDisposed) return false;
      _draftSyncErrorMessage = error.message;
      _isSavingDraftPlan = false;
      notifyListeners();
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _draftSyncErrorMessage = 'Taslak rota kaydedilirken bir hata oluştu.';
      _isSavingDraftPlan = false;
      notifyListeners();
      return false;
    }
  }

  /// Aktif taslak rotayı backend'den siler (`DELETE /routes/:id`) ve yerel kimliği temizler.
  Future<bool> deleteActiveDraftRoute() async {
    final routeId = _activeDraftRouteId;
    if (routeId == null) return true;
    if (!isSwipeDeckRemoteEnabled) {
      _activeDraftRouteId = null;
      _lastDraftSavedAt = null;
      if (!_isDisposed) notifyListeners();
      return true;
    }

    _isSavingDraftPlan = true;
    _draftSyncErrorMessage = null;
    if (!_isDisposed) notifyListeners();

    try {
      await _routesApiService!.deleteRoute(routeId);
      if (_isDisposed) return true;
      _activeDraftRouteId = null;
      _lastDraftSavedAt = null;
      _isSavingDraftPlan = false;
      _draftSyncErrorMessage = null;
      notifyListeners();
      return true;
    } on BeenHereApiException catch (error) {
      if (_isDisposed) return false;
      _draftSyncErrorMessage = error.message;
      _isSavingDraftPlan = false;
      notifyListeners();
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _draftSyncErrorMessage = 'Taslak rota silinirken bir hata oluştu.';
      _isSavingDraftPlan = false;
      notifyListeners();
      return false;
    }
  }
}

class _DayPlanSelectionRef {
  const _DayPlanSelectionRef({
    required this.placeId,
    this.sourceDayId,
  });

  final String placeId;
  final String? sourceDayId;

  bool get isFromDay => sourceDayId != null;

  @override
  bool operator ==(Object other) {
    return other is _DayPlanSelectionRef &&
        other.placeId == placeId &&
        other.sourceDayId == sourceDayId;
  }

  @override
  int get hashCode => Object.hash(placeId, sourceDayId);
}

class _MutableCurrencyGroup {
  _MutableCurrencyGroup({
    required this.code,
    required this.symbol,
    required this.nameTr,
  });

  final String code;
  final String symbol;
  final String nameTr;
  final List<String> countryNames = <String>[];
  final List<String> flagEmojis = <String>[];

  BuilderCountryCurrencyOption toOption() {
    return BuilderCountryCurrencyOption(
      code: code,
      symbol: symbol,
      nameTr: nameTr,
      countryNames: List<String>.unmodifiable(countryNames),
      flagEmojis: List<String>.unmodifiable(flagEmojis),
    );
  }
}
