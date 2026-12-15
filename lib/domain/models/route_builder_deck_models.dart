import 'dart:typed_data';

import 'json_parsing_utils.dart';
import 'place_detail_info.dart';

export 'place_detail_info.dart';

/// Mekan kaydırma destesinin kaynak modları (Özgün Rota ve Gezgin Rotaları çoklu seçilebilir)
enum RouteDeckSourceMode {
  originalRoute(
    'ORIGINAL_ROUTE',
    'Özgün Rota',
    'Bağımsız olarak kendi rotanızı oluşturun',
  ),
  travelerRoutes(
    'TRAVELER_ROUTES',
    'Gezgin Rotaları',
    'Yerli ve global gezginlerin deneyimlerinden faydalanın',
  );

  const RouteDeckSourceMode(this.apiValue, this.titleTr, this.subtitleTr);
  final String apiValue;
  final String titleTr;
  final String subtitleTr;

  static RouteDeckSourceMode? fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final mode in RouteDeckSourceMode.values) {
      if (mode.apiValue == normalized) return mode;
    }
    return null;
  }
}

/// Keşif destesi kategori seçimi (Stitch "Discovery Deck" tasarımı).
/// Backend `GET /routes/discovery-deck?mode=PLACES` `deck_categories`
/// filtresiyle birebir eşleşir (mekanın Google türlerinden türetilir).
/// Çoklu seçilebilir; hiçbiri seçili değilse "Tümü" geçerlidir.
enum DeckPlaceCategory {
  museumArt('MUSEUM_ART', 'Müze & Sanat'),
  cafePastry('CAFE_PASTRY', 'Kafe & Pastane'),
  historic('HISTORIC', 'Tarihi Mekan'),
  scenic('SCENIC', 'Manzara'),
  parkNature('PARK_NATURE', 'Park & Doğa'),
  restaurant('RESTAURANT', 'Restoran'),
  market('MARKET', 'Çarşı & Pazar'),
  nightlife('NIGHTLIFE', 'Gece & Etkinlik');

  const DeckPlaceCategory(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static DeckPlaceCategory? fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final c in DeckPlaceCategory.values) {
      if (c.apiValue == normalized) return c;
    }
    return null;
  }
}

/// Mekan kaydırma destesi gezgin filtresi kapsamı (Varsayılan: Yerel Gezginler)
enum DeckTravelerScope {
  local('LOCAL'),
  global('GLOBAL');

  const DeckTravelerScope(this.apiValue);
  final String apiValue;
}

/// Mekan kaydırma destesindeki gezgin filtresi seçenek modeli
class DeckTravelerItem {
  const DeckTravelerItem({
    required this.id,
    required this.displayName,
    required this.homeCountryCode,
    required this.homeCountryName,
    required this.homeCityName,
    required this.flagEmoji,
    required this.rankTitle,
    required this.routesCount,
    required this.isGlobalExplorer,
    this.avatarUrl = '',
    this.username = '',
  });

  final String id;
  final String displayName;
  final String homeCountryCode;
  final String homeCountryName;
  final String homeCityName;
  final String flagEmoji;
  final String rankTitle;
  final int routesCount;
  final bool isGlobalExplorer;
  final String avatarUrl;
  final String username;

  factory DeckTravelerItem.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? '').toString().trim();
    final username = (json['username'] ?? '').toString().trim();
    final rawDisplay = (json['display_name'] ?? '').toString().trim();
    final displayName = rawDisplay.isNotEmpty
        ? rawDisplay
        : (username.isNotEmpty ? username : 'Gezgin');
    final homeCountryCode =
        (json['home_country_code'] ?? '').toString().trim().toUpperCase();
    final rawCountryName = (json['home_country_name'] ?? '').toString().trim();
    final homeCountryName =
        rawCountryName.isNotEmpty ? rawCountryName : homeCountryCode;
    final homeCityName =
        (json['home_city'] ?? json['home_city_name'] ?? '').toString().trim();
    final flagEmoji = (json['flag_emoji'] ?? '').toString().trim();
    final rawRank =
        (json['rank_label'] ?? json['global_rank'] ?? '').toString().trim();
    final rankTitle = rawRank.isNotEmpty ? rawRank : 'Gezgin';
    final routesCount = _parsePositiveOrZeroInt(json['routes_count']);
    final isGlobalExplorer = json['is_global_explorer'] == true;
    final avatarUrl = (json['avatar_url'] ?? '').toString().trim();

    return DeckTravelerItem(
      id: id,
      displayName: displayName,
      homeCountryCode: homeCountryCode,
      homeCountryName: homeCountryName,
      homeCityName: homeCityName,
      flagEmoji: flagEmoji,
      rankTitle: rankTitle,
      routesCount: routesCount,
      isGlobalExplorer: isGlobalExplorer,
      avatarUrl: avatarUrl,
      username: username,
    );
  }

  /// Avatar görseli boş veya yüklenemezse gösterilecek baş harfler
  String get initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList(growable: false);
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }

  String get locationAndRankLabel {
    final locationParts = <String>[
      if (homeCityName.trim().isNotEmpty) homeCityName.trim(),
      if (homeCountryName.trim().isNotEmpty) homeCountryName.trim(),
    ];
    final locationText = locationParts.join(', ');
    final prefix = <String>[
      if (flagEmoji.trim().isNotEmpty) flagEmoji.trim(),
      if (locationText.isNotEmpty) locationText,
    ].join(' ');
    if (prefix.isEmpty) return rankTitle;
    if (rankTitle.trim().isEmpty) return prefix;
    return '$prefix • $rankTitle';
  }
}

/// Swipe & Pick destesindeki her bir mekan kartı modeli
class SwipeDeckPlaceItem {
  static const int compactSummaryMaxChars = 90;

  const SwipeDeckPlaceItem({
    required this.id,
    required this.name,
    required this.countryCode,
    required this.countryName,
    required this.cityName,
    required this.photoUrls,
    this.photoCaptions = const <String>[],
    required this.supportedModes,
    this.travelerAuthor,
    this.travelerAuthorId,
    this.estimatedDurationMinutes = 90,
    this.shortSummary,
    this.aiOverviewSummary,
    this.detail = PlaceDetailInfo.empty,
    this.deckCategories = const <DeckPlaceCategory>{},
  });

  final String id;
  final String name;
  final String countryCode;
  final String countryName;
  final String cityName;
  final List<String> photoUrls;
  final List<String> photoCaptions;
  final Set<RouteDeckSourceMode> supportedModes;
  final String? travelerAuthor;
  final String? travelerAuthorId;
  final int estimatedDurationMinutes;
  final String? shortSummary;
  final String? aiOverviewSummary;

  /// Mekan detay sheet'i için ek bilgiler (kategori, puan, adres, saatler...).
  final PlaceDetailInfo detail;

  /// Mekanın girdiği deste kategorileri (backend `deck_categories`,
  /// Google türlerinden türetilir). Arama listesindeki tür hapları kullanır.
  final Set<DeckPlaceCategory> deckCategories;

  factory SwipeDeckPlaceItem.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? '').toString().trim();
    final rawName = (json['name'] ?? '').toString().trim();
    final defaultName = (json['default_name'] ?? '').toString().trim();
    final name = PlaceDataLabels.placeName(
      rawName.isNotEmpty ? rawName : defaultName,
    );

    final countryCode =
        (json['country_code'] ?? '').toString().trim().toUpperCase();
    final rawCountryName = (json['country_name'] ?? '').toString().trim();
    final countryName =
        rawCountryName.isNotEmpty ? rawCountryName : countryCode;
    final cityName = (json['city'] ?? json['city_name'] ?? '').toString().trim();

    final photoUrls = _extractPhotoUrls(json);

    final rawModes = json['supported_modes'];
    final parsedModes = <RouteDeckSourceMode>{};
    if (rawModes is Iterable) {
      for (final item in rawModes) {
        if (item == null) continue;
        final mode = RouteDeckSourceMode.fromApiValue(item.toString());
        if (mode != null) parsedModes.add(mode);
      }
    }
    if (parsedModes.isEmpty) {
      parsedModes.add(RouteDeckSourceMode.originalRoute);
    }

    final rawAuthor = json['traveler_author']?.toString().trim();
    final travelerAuthor =
        (rawAuthor != null && rawAuthor.isNotEmpty) ? rawAuthor : null;

    final rawAuthorId = json['traveler_author_id']?.toString().trim();
    final travelerAuthorId =
        (rawAuthorId != null && rawAuthorId.isNotEmpty) ? rawAuthorId : null;

    final parsedDuration =
        _parsePositiveOrZeroInt(json['estimated_duration_minutes']);
    final estimatedDurationMinutes = parsedDuration > 0 ? parsedDuration : 90;

    final rawShortSummary = json['short_summary']?.toString().trim();
    final shortSummary = (rawShortSummary != null && rawShortSummary.isNotEmpty)
        ? rawShortSummary
        : null;

    final aiOverviewSummary =
        _extractAiOverviewSummary(json['ai_overview_translations']) ??
            _nonEmptyTrimmed(json['ai_overview_summary']);

    return SwipeDeckPlaceItem(
      id: id,
      name: name,
      countryCode: countryCode,
      countryName: countryName,
      cityName: cityName,
      photoUrls: List<String>.unmodifiable(photoUrls),
      photoCaptions: const <String>[],
      supportedModes: Set<RouteDeckSourceMode>.unmodifiable(parsedModes),
      travelerAuthor: travelerAuthor,
      travelerAuthorId: travelerAuthorId,
      estimatedDurationMinutes: estimatedDurationMinutes,
      shortSummary: shortSummary,
      aiOverviewSummary: aiOverviewSummary,
      detail: PlaceDetailInfo.fromJson(json),
      deckCategories: Set<DeckPlaceCategory>.unmodifiable(<DeckPlaceCategory>{
        if (json['deck_categories'] is List)
          for (final raw in json['deck_categories'] as List)
            if (raw != null) ?DeckPlaceCategory.fromApiValue(raw.toString()),
      }),
    );
  }

  static String? _nonEmptyTrimmed(dynamic raw) {
    final trimmed = raw?.toString().trim();
    return (trimmed != null && trimmed.isNotEmpty) ? trimmed : null;
  }

  static String? _extractAiOverviewSummary(dynamic rawTranslations) {
    if (rawTranslations is! Map) return null;
    for (final key in const <String>['tr', 'TR']) {
      final summary = _readSummaryFromTranslationEntry(rawTranslations[key]);
      if (summary != null) return summary;
    }
    for (final entry in rawTranslations.values) {
      final summary = _readSummaryFromTranslationEntry(entry);
      if (summary != null) return summary;
    }
    return null;
  }

  static String? _readSummaryFromTranslationEntry(dynamic entry) {
    if (entry is! Map) return null;
    return _nonEmptyTrimmed(entry['summary']);
  }

  /// Fazla boşluk/satır sonlarını tek boşluğa indirger.
  static String normalizeSummaryText(String? text) {
    final trimmed = text?.trim() ?? '';
    if (trimmed.isEmpty) return '';
    return trimmed.replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Verilen metin `maxChars` sınırını aşıyor mu?
  static bool isSummaryTruncated(
    String? text, {
    int maxChars = compactSummaryMaxChars,
  }) {
    return normalizeSummaryText(text).length > maxChars;
  }

  /// Metni kelime sınırına dikkat ederek en fazla `maxChars` (varsayılan 90)
  /// karakterle kısaltır; uzunsa sonuna `'...'` ekler.
  static String truncateSummary(
    String? text, {
    int maxChars = compactSummaryMaxChars,
  }) {
    final normalized = normalizeSummaryText(text);
    if (normalized.isEmpty) return '';
    if (normalized.length <= maxChars) {
      return normalized;
    }

    final candidate = normalized.substring(0, maxChars);
    final bool cutsOnBoundary = normalized[maxChars] == ' ';
    String prefix;
    if (cutsOnBoundary) {
      prefix = candidate.trimRight();
    } else {
      final lastSpace = candidate.lastIndexOf(' ');
      prefix = lastSpace > 0
          ? candidate.substring(0, lastSpace).trimRight()
          : candidate.trimRight();
    }
    prefix = prefix.replaceFirst(RegExp(r'[,;:\s]+$'), '');
    if (prefix.isEmpty) {
      prefix = candidate.trimRight();
    }
    return '$prefix...';
  }

  bool get hasShortSummary => normalizeSummaryText(shortSummary).isNotEmpty;

  bool get hasAiOverviewSummary =>
      normalizeSummaryText(aiOverviewSummary).isNotEmpty;

  bool get isShortSummaryTruncated => isSummaryTruncated(shortSummary);

  /// Kart üzerinde fotoğrafı boğmadan gösterilecek kısa özet (en fazla 90 karakter + '...').
  String get compactShortSummary => truncateSummary(shortSummary);

  /// Kart önizlemesinde gösterilecek birincil metin:
  /// 1. Bellek önbelleğindeki AI Bakışı özeti (`cachedAiSummary`)
  /// 2. DB'de önbelleklenmiş AI özeti (`aiOverviewSummary`)
  /// 3. Fallback: `shortSummary`
  String? resolvePreviewSummary({String? cachedAiSummary}) {
    final cached = normalizeSummaryText(cachedAiSummary);
    if (cached.isNotEmpty) return cached;
    final dbAi = normalizeSummaryText(aiOverviewSummary);
    if (dbAi.isNotEmpty) return dbAi;
    final fallback = normalizeSummaryText(shortSummary);
    if (fallback.isNotEmpty) return fallback;
    return null;
  }

  String get formattedLocation {
    final parts = <String>[
      if (countryName.trim().isNotEmpty) countryName.trim(),
      if (cityName.trim().isNotEmpty) cityName.trim(),
    ];
    return parts.join(', ');
  }

  static List<String> _extractPhotoUrls(Map<String, dynamic> json) {
    final urls = <String>[];
    final rawPhotos = json['photo_urls'];
    if (rawPhotos is Iterable) {
      for (final item in rawPhotos) {
        if (item == null) continue;
        final trimmed = item.toString().trim();
        if (trimmed.isNotEmpty && !urls.contains(trimmed)) {
          urls.add(trimmed);
        }
      }
    }
    if (urls.isNotEmpty) return urls;

    final rawGallery = json['media_gallery'];
    if (rawGallery is Iterable) {
      for (final entry in rawGallery) {
        if (entry is Map) {
          final rawUrl = entry['url']?.toString().trim() ?? '';
          if (rawUrl.isNotEmpty && !urls.contains(rawUrl)) {
            urls.add(rawUrl);
          }
        } else if (entry is String) {
          final trimmed = entry.trim();
          if (trimmed.isNotEmpty && !urls.contains(trimmed)) {
            urls.add(trimmed);
          }
        }
      }
    }
    return urls;
  }
}

int _parsePositiveOrZeroInt(dynamic value) {
  if (value is int) return value < 0 ? 0 : value;
  if (value is num) {
    final rounded = value.round();
    return rounded < 0 ? 0 : rounded;
  }
  if (value is String) {
    final parsed = int.tryParse(value.trim());
    if (parsed != null) return parsed < 0 ? 0 : parsed;
  }
  return 0;
}

/// Gereksinimler aşamasındaki çoklu seçilebilir konaklama türleri.
/// API değerleri backend `RouteAccommodationType` enum'u ile birebir eşleşir.
enum RouteAccommodationType {
  hotel('HOTEL', 'Otel'),
  boutiqueHotel('BOUTIQUE_HOTEL', 'Butik Otel'),
  hostel('HOSTEL', 'Hostel'),
  bungalow('BUNGALOW', 'Bungalov'),
  apartmentVilla('APARTMENT_VILLA', 'Apart / Villa'),
  campingCaravan('CAMPING_CARAVAN', 'Kamp / Karavan'),
  friendFamily('FRIEND_FAMILY', 'Arkadaş / Aile Yanı');

  const RouteAccommodationType(this.apiValue, this.labelTr);
  final String apiValue;
  final String labelTr;

  static RouteAccommodationType? fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final value in RouteAccommodationType.values) {
      if (value.apiValue == normalized) return value;
    }
    return null;
  }
}

/// Gereksinimler aşamasındaki çoklu seçilebilir ulaşım türleri.
/// API değerleri backend `RouteTransportType` enum'u ile birebir eşleşir.
enum RouteTransportType {
  rentalCar('RENTAL_CAR', 'Kiralık Araç'),
  publicTransit('PUBLIC_TRANSIT', 'Toplu Taşıma'),
  personalVehicle('PERSONAL_VEHICLE', 'Şahsi Araç'),
  flight('FLIGHT', 'Uçak'),
  trainBus('TRAIN_BUS', 'Tren / Otobüs'),
  taxiTransfer('TAXI_TRANSFER', 'Taksi / Transfer'),
  walkingBike('WALKING_BIKE', 'Yürüyüş / Bisiklet');

  const RouteTransportType(this.apiValue, this.labelTr);
  final String apiValue;
  final String labelTr;

  static RouteTransportType? fromApiValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final value in RouteTransportType.values) {
      if (value.apiValue == normalized) return value;
    }
    return null;
  }
}

/// Cihazdan seçilen kişiye özel evrak dosyasının taşınabilir modeli.
class PickedRouteDocumentFile {
  const PickedRouteDocumentFile({
    required this.fileName,
    required this.mimeType,
    this.bytes,
    this.sizeBytes,
  });

  final String fileName;
  final String mimeType;
  final Uint8List? bytes;
  final int? sizeBytes;
}

/// Yalnızca rota sahibine özel (private) seyahat evrakı modeli (uçak bileti,
/// otel rezervasyonu, vize vb.). Rota paylaşılsa dahi diğer gezginlere açılmaz.
class RoutePrivateDocumentItem {
  const RoutePrivateDocumentItem({
    required this.localId,
    this.remoteId,
    required this.title,
    required this.fileName,
    required this.mimeType,
    this.fileSizeBytes,
    this.localBytes,
    this.storageKey,
    this.downloadUrl,
    this.isPrivate = true,
    this.createdAt,
  });

  final String localId;
  final String? remoteId;
  final String title;
  final String fileName;
  final String mimeType;
  final int? fileSizeBytes;
  final Uint8List? localBytes;
  final String? storageKey;
  final String? downloadUrl;
  final bool isPrivate;
  final DateTime? createdAt;

  bool get isPdf => mimeType.trim().toLowerCase() == 'application/pdf';
  bool get isImage => mimeType.trim().toLowerCase().startsWith('image/');
  bool get isSynced => remoteId != null && remoteId!.isNotEmpty;

  /// Dosya boyutunun okunabilir etiketi (ör. `'245 KB'`, `'1.8 MB'`).
  String get formattedFileSize {
    final bytes = fileSizeBytes ?? localBytes?.length;
    if (bytes == null || bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).round()} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  RoutePrivateDocumentItem copyWith({
    String? localId,
    String? remoteId,
    String? title,
    String? fileName,
    String? mimeType,
    int? fileSizeBytes,
    Uint8List? localBytes,
    String? storageKey,
    String? downloadUrl,
    bool? isPrivate,
    DateTime? createdAt,
  }) {
    return RoutePrivateDocumentItem(
      localId: localId ?? this.localId,
      remoteId: remoteId ?? this.remoteId,
      title: title ?? this.title,
      fileName: fileName ?? this.fileName,
      mimeType: mimeType ?? this.mimeType,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      localBytes: localBytes ?? this.localBytes,
      storageKey: storageKey ?? this.storageKey,
      downloadUrl: downloadUrl ?? this.downloadUrl,
      isPrivate: isPrivate ?? this.isPrivate,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory RoutePrivateDocumentItem.fromJson(Map<String, dynamic> json) {
    final rawId = (json['id'] ?? '').toString().trim();
    final remoteId = rawId.isNotEmpty ? rawId : null;
    final title = (json['title'] ?? '').toString().trim();
    final fileName = (json['file_name'] ?? '').toString().trim();
    final mimeType = (json['mime_type'] ?? '').toString().trim().toLowerCase();
    final rawSize = json['file_size_bytes'];
    final parsedSize = rawSize != null ? parseJsonInt(rawSize) : null;
    final fileSizeBytes =
        (parsedSize != null && parsedSize > 0) ? parsedSize : null;
    final rawStorageKey = (json['storage_key'] ?? '').toString().trim();
    final storageKey = rawStorageKey.isNotEmpty ? rawStorageKey : null;
    final rawDownloadUrl = (json['download_url'] ?? '').toString().trim();
    final downloadUrl = rawDownloadUrl.isNotEmpty ? rawDownloadUrl : null;
    final isPrivate = parseJsonBool(json['is_private'], fallback: true);
    final createdAt = parseJsonDateTime(json['created_at']);

    return RoutePrivateDocumentItem(
      localId: remoteId ?? 'remote-${storageKey ?? fileName}',
      remoteId: remoteId,
      title: title,
      fileName: fileName,
      mimeType: mimeType,
      fileSizeBytes: fileSizeBytes,
      storageKey: storageKey,
      downloadUrl: downloadUrl,
      isPrivate: isPrivate,
      createdAt: createdAt,
    );
  }
}

/// "Elle Mekan Arama" Google aramasında aranan tek bir ülke.
/// `GET /routes/discovery-deck` sayfası (Elle Mekan Arama "Daha fazla sonuç gör").
class DeckPlacesPage {
  const DeckPlacesPage({
    required this.places,
    required this.hasMore,
    this.nextOffset,
  });

  final List<SwipeDeckPlaceItem> places;
  final bool hasMore;
  final int? nextOffset;
}

/// Elle Mekan Arama'da Google araması yapılacak, destede seçili şehir.
class DeckSearchCity {
  const DeckSearchCity({required this.countryCode, required this.name});

  final String countryCode;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is DeckSearchCity &&
      other.countryCode == countryCode &&
      other.name == name;

  @override
  int get hashCode => Object.hash(countryCode, name);
}

class DeckSearchCountry {
  const DeckSearchCountry({required this.countryCode, required this.label});

  final String countryCode;

  /// Kullanıcıya gösterilen ülke adı ("Almanya").
  final String label;

  @override
  bool operator ==(Object other) =>
      other is DeckSearchCountry &&
      other.countryCode == countryCode &&
      other.label == label;

  @override
  int get hashCode => Object.hash(countryCode, label);
}

/// `POST /routes/discovery-deck/google-search` yanıtı.
class DeckGoogleSearchResult {
  const DeckGoogleSearchResult({
    required this.places,
    required this.searchedCountryLabels,
  });

  final List<SwipeDeckPlaceItem> places;
  final List<String> searchedCountryLabels;
}

/// Kullanıcının kişisel mekan listesi (Keşif Listelerin hapları).
class DeckSavedList {
  const DeckSavedList({
    required this.id,
    required this.title,
    this.itemCount = 0,
  });

  factory DeckSavedList.fromJson(Map<String, dynamic> json) {
    return DeckSavedList(
      id: (json['id'] ?? '').toString().trim(),
      title: (json['title'] ?? '').toString().trim(),
      itemCount: json['item_count'] is num
          ? (json['item_count'] as num).toInt()
          : 0,
    );
  }

  final String id;
  final String title;

  /// Listede, destede seçili ülkelerdeki mekan sayısı.
  final int itemCount;
}

/// Keşif Destesi "Keşif Listelerin" öğesi
/// (`GET /routes/discovery-deck/flagged`): deste kart formatındaki mekan ve
/// mekanın bulunduğu kişisel listeler.
class DeckFlaggedPlace {
  const DeckFlaggedPlace({required this.place, required this.lists});

  factory DeckFlaggedPlace.fromJson(Map<String, dynamic> json) {
    final rawLists = json['flagged_in_lists'];
    final lists = <DeckSavedList>[
      if (rawLists is List)
        for (final raw in rawLists.whereType<Map>())
          DeckSavedList.fromJson(Map<String, dynamic>.from(raw)),
    ];
    // Eski yanıt biçimi: yalnızca liste kimlikleri.
    if (lists.isEmpty && json['flagged_in_list_ids'] is List) {
      for (final id in json['flagged_in_list_ids'] as List) {
        final trimmed = id?.toString().trim() ?? '';
        if (trimmed.isNotEmpty) {
          lists.add(DeckSavedList(id: trimmed, title: ''));
        }
      }
    }
    return DeckFlaggedPlace(
      place: SwipeDeckPlaceItem.fromJson(json),
      lists: List<DeckSavedList>.unmodifiable(
        lists.where((l) => l.id.isNotEmpty),
      ),
    );
  }

  final SwipeDeckPlaceItem place;
  final List<DeckSavedList> lists;

  bool isInList(String listId) => lists.any((l) => l.id == listId);
}

/// `GET /routes/discovery-deck/flagged` yanıtı.
class DeckFlaggedPlacesResult {
  const DeckFlaggedPlacesResult({required this.places, required this.lists});

  final List<DeckFlaggedPlace> places;
  final List<DeckSavedList> lists;
}
