import '../../domain/models/geography_models.dart';
import 'been_here_api_client.dart';

/// Backend `GeographyController` (`/geography/*`) ile iletişim kuran HTTP servis katmanı.
class GeographyApiService {
  const GeographyApiService({required this.apiClient});

  final BeenHereApiClient apiClient;

  /// `GET /geography/tree`
  ///
  /// Kıta, alt bölge, ülke ve şehir hiyerarşisini (`name_translations` dahil)
  /// ve popüler önerileri döndürür.
  Future<GeographyTreeResponse> fetchGeographyTree({
    String lang = 'tr',
    String? query,
    String scope = 'all',
  }) async {
    final trimmedLang = lang.trim();
    final trimmedQuery = query?.trim();
    final trimmedScope = scope.trim();

    final queryParameters = <String, dynamic>{
      if (trimmedLang.isNotEmpty) 'lang': trimmedLang,
      if (trimmedQuery != null && trimmedQuery.isNotEmpty) 'q': trimmedQuery,
      if (trimmedScope.isNotEmpty) 'scope': trimmedScope,
    };

    final payload = await apiClient.get(
      '/geography/tree',
      queryParameters: queryParameters,
    );
    return GeographyTreeResponse.fromJson(
      _requireMap(payload, '/geography/tree'),
    );
  }

  /// `GET /geography/search`
  ///
  /// Çoklu dil destekli coğrafya araması yapar (kıta, bölge, ülke, şehir).
  Future<List<GeographySearchResultItem>> searchGeography({
    required String query,
    String lang = 'tr',
    int limit = 30,
  }) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) {
      return const <GeographySearchResultItem>[];
    }

    final trimmedLang = lang.trim();
    final queryParameters = <String, dynamic>{
      'q': trimmedQuery,
      if (trimmedLang.isNotEmpty) 'lang': trimmedLang,
      'limit': limit.clamp(1, 100),
    };

    final payload = await apiClient.get(
      '/geography/search',
      queryParameters: queryParameters,
    );

    final List<dynamic> rawResults;
    if (payload is List) {
      rawResults = payload;
    } else {
      final map = _requireMap(payload, '/geography/search');
      final results = map['results'];
      rawResults = results is List ? results : const <dynamic>[];
    }

    return rawResults
        .whereType<Map>()
        .map(
          (item) => GeographySearchResultItem.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList(growable: false);
  }

  /// `GET /geography/exchange-rates`
  ///
  /// DB'deki güncel USD bazlı döviz kurlarını döndürür.
  Future<List<GeographyExchangeRate>> fetchExchangeRates() async {
    final payload = await apiClient.get('/geography/exchange-rates');

    final List<dynamic> rawRates;
    if (payload is List) {
      rawRates = payload;
    } else {
      final map = _requireMap(payload, '/geography/exchange-rates');
      final rates = map['rates'];
      rawRates = rates is List ? rates : const <dynamic>[];
    }

    return rawRates
        .whereType<Map>()
        .map(
          (item) => GeographyExchangeRate.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .where((rate) => rate.code.isNotEmpty)
        .toList(growable: false);
  }

  /// `GET /geography/continents`
  ///
  /// Tüm aktif kıtaları bölge ve ülke sayılarıyla yerelleştirilmiş olarak döndürür.
  Future<GeographyContinentsResponse> fetchContinents({
    String lang = 'tr',
  }) async {
    final trimmedLang = lang.trim();
    final queryParameters = <String, dynamic>{
      if (trimmedLang.isNotEmpty) 'lang': trimmedLang,
    };

    final payload = await apiClient.get(
      '/geography/continents',
      queryParameters: queryParameters,
    );
    return GeographyContinentsResponse.fromJson(
      _requireMap(payload, '/geography/continents'),
    );
  }

  /// `GET /geography/regions`
  ///
  /// Çoklu kıta filtresi veya arama sorgusuna göre alt bölgeleri kıta bazında
  /// gruplu döndürür.
  Future<GeographyRegionsResponse> fetchRegions({
    List<String>? continents,
    String lang = 'tr',
    String? query,
  }) async {
    final cleanedContinents = _joinCsv(continents, uppercase: true);
    final trimmedLang = lang.trim();
    final trimmedQuery = query?.trim();

    final queryParameters = <String, dynamic>{
      'continents': ?cleanedContinents,
      if (trimmedLang.isNotEmpty) 'lang': trimmedLang,
      if (trimmedQuery != null && trimmedQuery.isNotEmpty) 'q': trimmedQuery,
    };

    final payload = await apiClient.get(
      '/geography/regions',
      queryParameters: queryParameters,
    );
    return GeographyRegionsResponse.fromJson(
      _requireMap(payload, '/geography/regions'),
    );
  }

  /// `GET /geography/countries`
  ///
  /// Çoklu kıta, çoklu bölge, arama sorgusu ve opsiyonel şehir dahil etme
  /// seçeneğiyle ülke listesini (düz ve bölge bazında gruplu) döndürür.
  Future<GeographyCountriesResponse> fetchCountries({
    List<String>? continents,
    List<String>? regions,
    String? query,
    bool includeCities = true,
    String lang = 'tr',
  }) async {
    final cleanedContinents = _joinCsv(continents, uppercase: true);
    final cleanedRegions = _joinCsv(regions);
    final trimmedQuery = query?.trim();
    final trimmedLang = lang.trim();

    final queryParameters = <String, dynamic>{
      'continents': ?cleanedContinents,
      'regions': ?cleanedRegions,
      'include_cities': includeCities ? 'true' : 'false',
      if (trimmedQuery != null && trimmedQuery.isNotEmpty) 'q': trimmedQuery,
      if (trimmedLang.isNotEmpty) 'lang': trimmedLang,
    };

    final payload = await apiClient.get(
      '/geography/countries',
      queryParameters: queryParameters,
    );
    return GeographyCountriesResponse.fromJson(
      _requireMap(payload, '/geography/countries'),
    );
  }

  /// `GET /geography/cities`
  ///
  /// Çoklu ülke kodu, çoklu bölge, çoklu kıta veya arama sorgusuna göre
  /// şehir listesini döndürür.
  Future<GeographyCitiesResponse> fetchCities({
    List<String>? countryCodes,
    List<String>? regions,
    List<String>? continents,
    String? query,
    String lang = 'tr',
  }) async {
    final cleanedCountryCodes = _joinCsv(countryCodes, uppercase: true);
    final cleanedRegions = _joinCsv(regions);
    final cleanedContinents = _joinCsv(continents, uppercase: true);
    final trimmedQuery = query?.trim();
    final trimmedLang = lang.trim();

    final queryParameters = <String, dynamic>{
      'country_codes': ?cleanedCountryCodes,
      'regions': ?cleanedRegions,
      'continents': ?cleanedContinents,
      if (trimmedQuery != null && trimmedQuery.isNotEmpty) 'q': trimmedQuery,
      if (trimmedLang.isNotEmpty) 'lang': trimmedLang,
    };

    final payload = await apiClient.get(
      '/geography/cities',
      queryParameters: queryParameters,
    );
    return GeographyCitiesResponse.fromJson(
      _requireMap(payload, '/geography/cities'),
    );
  }

  String? _joinCsv(List<String>? values, {bool uppercase = false}) {
    if (values == null || values.isEmpty) return null;
    final cleaned = values
        .map((item) => uppercase ? item.trim().toUpperCase() : item.trim())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (cleaned.isEmpty) return null;
    return cleaned.join(',');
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
