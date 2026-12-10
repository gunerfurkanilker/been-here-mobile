/// Mekan detay bottom sheet'i (Stitch tasarımı) için backend `Place`
/// JSON'undan (deste öğesi veya `GET /places/:id`) türetilen ek bilgiler.
///
/// Tüm alanlar opsiyoneldir: veri yoksa ilgili bölüm arayüzde gizlenir.
/// Sahte/varsayılan veri ÜRETİLMEZ.
class PlaceDetailInfo {
  const PlaceDetailInfo({
    this.googlePlaceId,
    this.district = '',
    this.categoryLabel,
    this.rating,
    this.ratingCount,
    this.address,
    this.latitude,
    this.longitude,
    this.utcOffsetMinutes,
    this.weekdayDescriptions = const <String>[],
    this.openingPeriods = const <PlaceOpeningPeriod>[],
    this.gallery = const <PlaceGalleryPhoto>[],
    this.vibes = const <String>[],
    this.warnings = const <PlaceCommunityWarning>[],
  });

  static const PlaceDetailInfo empty = PlaceDetailInfo();

  final String? googlePlaceId;
  final String district;
  final String? categoryLabel;

  /// 0'dan büyükse gösterilir (Google puanı ile senkronize `average_rating`).
  final double? rating;

  /// Google `userRatingCount` (ham payload) — yorum sayısı.
  final int? ratingCount;
  final String? address;
  final double? latitude;
  final double? longitude;

  /// Google `utcOffsetMinutes`. Bilinmiyorsa "Şu An Açık" rozeti gösterilmez,
  /// çünkü kullanıcının saat dilimi mekanınkiyle aynı olmayabilir.
  final int? utcOffsetMinutes;

  /// Google `weekdayDescriptions` (Pazartesi'den başlar).
  final List<String> weekdayDescriptions;
  final List<PlaceOpeningPeriod> openingPeriods;
  final List<PlaceGalleryPhoto> gallery;

  /// Topluluk vibe etiketleri (oy sayısına göre azalan).
  final List<String> vibes;

  /// Topluluk saha uyarıları (oy sayısına göre azalan).
  final List<PlaceCommunityWarning> warnings;

  bool get hasCoordinates => latitude != null && longitude != null;
  bool get hasRating => rating != null && rating! > 0;
  bool get hasOpeningHours =>
      weekdayDescriptions.isNotEmpty || openingPeriods.isNotEmpty;

  factory PlaceDetailInfo.fromJson(Map<String, dynamic> json) {
    final raw = json['raw_google_payload'] is Map
        ? Map<String, dynamic>.from(json['raw_google_payload'] as Map)
        : const <String, dynamic>{};

    String? nonEmpty(dynamic value) {
      final text = value?.toString().trim();
      return (text != null && text.isNotEmpty) ? text : null;
    }

    final primaryTypeDisplay = raw['primaryTypeDisplayName'];
    final categoryLabel =
        nonEmpty(json['category_label']) ??
        (primaryTypeDisplay is Map
            ? nonEmpty(primaryTypeDisplay['text'])
            : null);

    final rating =
        _parseDouble(json['average_rating']) ?? _parseDouble(raw['rating']);
    final ratingCount =
        _parseInt(raw['userRatingCount']) ??
        _parseInt(json['user_rating_count']);

    final address =
        nonEmpty(json['formatted_address']) ??
        nonEmpty(raw['formattedAddress']) ??
        nonEmpty(raw['shortFormattedAddress']);

    double? lat;
    double? lng;
    final location = json['location'];
    if (location is Map && location['coordinates'] is List) {
      final coords = location['coordinates'] as List;
      if (coords.length >= 2) {
        lng = _parseDouble(coords[0]);
        lat = _parseDouble(coords[1]);
      }
    }
    final rawLocation = raw['location'];
    if ((lat == null || lng == null) && rawLocation is Map) {
      lat = _parseDouble(rawLocation['latitude']);
      lng = _parseDouble(rawLocation['longitude']);
    }
    lat ??= _parseDouble(json['latitude']);
    lng ??= _parseDouble(json['longitude']);

    final regularHours = raw['regularOpeningHours'];
    final openingHours = json['opening_hours'];
    var weekdayDescriptions = openingHours is Map
        ? _parseStringList(openingHours['weekday_descriptions'])
        : const <String>[];
    if (weekdayDescriptions.isEmpty && regularHours is Map) {
      weekdayDescriptions = _parseStringList(
        regularHours['weekdayDescriptions'],
      );
    }
    final periods = <PlaceOpeningPeriod>[];
    if (regularHours is Map && regularHours['periods'] is List) {
      for (final entry in regularHours['periods'] as List) {
        final period = PlaceOpeningPeriod.tryParse(entry);
        if (period != null) periods.add(period);
      }
    }

    final gallery = <PlaceGalleryPhoto>[];
    final seenUrls = <String>{};
    final rawGallery = json['media_gallery'];
    if (rawGallery is List) {
      for (final entry in rawGallery) {
        if (entry is! Map) continue;
        final url = nonEmpty(entry['url']);
        if (url == null || !seenUrls.add(url)) continue;
        gallery.add(
          PlaceGalleryPhoto(
            url: url,
            author:
                nonEmpty(entry['author_display_name']) ??
                (nonEmpty(entry['author_username']) != null
                    ? '@${nonEmpty(entry['author_username'])}'
                    : null),
          ),
        );
      }
    }
    for (final url in _parseStringList(json['photo_urls'])) {
      if (seenUrls.add(url)) gallery.add(PlaceGalleryPhoto(url: url));
    }

    return PlaceDetailInfo(
      googlePlaceId: nonEmpty(json['google_place_id']),
      district: nonEmpty(json['district']) ?? '',
      categoryLabel: categoryLabel,
      rating: rating,
      ratingCount: ratingCount,
      address: address,
      latitude: lat,
      longitude: lng,
      utcOffsetMinutes: _parseInt(raw['utcOffsetMinutes']),
      weekdayDescriptions: List<String>.unmodifiable(weekdayDescriptions),
      openingPeriods: List<PlaceOpeningPeriod>.unmodifiable(periods),
      gallery: List<PlaceGalleryPhoto>.unmodifiable(gallery),
      vibes: List<String>.unmodifiable(
        _sortedVoteKeys(json['community_vibes']),
      ),
      warnings: List<PlaceCommunityWarning>.unmodifiable(
        _sortedVotes(json['community_warnings'])
            .map((e) => PlaceCommunityWarning(label: e.key, votes: e.value)),
      ),
    );
  }

  /// Mekanın yerel saatini döndürür; ofset bilinmiyorsa `null`.
  DateTime? placeLocalTime(DateTime nowUtc) {
    final offset = utcOffsetMinutes;
    if (offset == null) return null;
    return nowUtc.toUtc().add(Duration(minutes: offset));
  }

  /// Mekan şu an açık mı? Saat dilimi veya periyotlar bilinmiyorsa `null`.
  bool? isOpenAt(DateTime nowUtc) {
    final local = placeLocalTime(nowUtc);
    if (local == null || openingPeriods.isEmpty) return null;
    final nowMinute = _minuteOfWeek(local);
    for (final period in openingPeriods) {
      if (period.contains(nowMinute)) return true;
    }
    return false;
  }

  /// Bugünün (mekan saatine göre; bilinmiyorsa cihaz saatine göre) kapanış
  /// saati, "19:00" biçiminde. Bugün kapalıysa "Kapalı", bilinmiyorsa `null`.
  String? todayClosingLabel(DateTime nowUtc) {
    final local = placeLocalTime(nowUtc) ?? nowUtc.toLocal();
    final googleDay = local.weekday % 7; // Google: 0 = Pazar
    if (openingPeriods.isNotEmpty) {
      final nowMinute = _minuteOfWeek(local);
      final current = openingPeriods.where((p) => p.contains(nowMinute));
      if (current.isNotEmpty) {
        return current.first.closeLabel;
      }
      final today = openingPeriods
          .where((p) => p.openDay == googleDay)
          .toList();
      if (today.isEmpty) return 'Kapalı';
      today.sort((a, b) => a.openMinuteOfWeek.compareTo(b.openMinuteOfWeek));
      return today.last.closeLabel;
    }
    final line = todayDescription(nowUtc);
    if (line == null) return null;
    final hoursPart = _hoursPart(line).toLowerCase();
    if (hoursPart.contains('kapalı') || hoursPart.contains('closed')) {
      return 'Kapalı';
    }
    if (hoursPart.contains('24')) return '24 saat';
    final times = RegExp(r'(\d{1,2})[:.](\d{2})')
        .allMatches(hoursPart)
        .toList();
    if (times.isEmpty) return null;
    final last = times.last;
    return '${last.group(1)!.padLeft(2, '0')}:${last.group(2)}';
  }

  /// Bugünün `weekdayDescriptions` satırı (Pazartesi = 0. indeks).
  String? todayDescription(DateTime nowUtc) {
    if (weekdayDescriptions.length != 7) return null;
    return weekdayDescriptions[todayDescriptionIndex(nowUtc)];
  }

  int todayDescriptionIndex(DateTime nowUtc) {
    final local = placeLocalTime(nowUtc) ?? nowUtc.toLocal();
    return local.weekday - 1;
  }

  /// Çalışma saatleri kartının alt başlığı: hepsi aynıysa "Her gün 10:00–19:00",
  /// değilse bugünün satırı.
  String? openingHoursSummary(DateTime nowUtc) {
    if (weekdayDescriptions.isEmpty) return null;
    final parts = weekdayDescriptions.map(_hoursPart).toSet();
    if (weekdayDescriptions.length == 7 && parts.length == 1) {
      return 'Her gün ${parts.first}';
    }
    final today = todayDescription(nowUtc);
    if (today != null) return 'Bugün: ${_hoursPart(today)}';
    return weekdayDescriptions.first;
  }

  /// Açılır saat listesi: art arda aynı saatlere sahip günler birleştirilir
  /// ("Pazartesi – Cuma" / "10:00–20:00"). Gün adı okunamayan satırlar
  /// olduğu gibi tek satır olarak döner.
  List<({String days, String hours})> groupedOpeningHours() {
    final groups = <({String first, String last, String hours})>[];
    final result = <({String days, String hours})>[];
    void flush() {
      for (final g in groups) {
        result.add((
          days: g.first == g.last ? g.first : '${g.first} – ${g.last}',
          hours: g.hours,
        ));
      }
      groups.clear();
    }

    for (final line in weekdayDescriptions) {
      final hours = _hoursPart(line);
      final trimmed = line.trim();
      if (hours == trimmed) {
        flush();
        result.add((days: trimmed, hours: ''));
        continue;
      }
      final day = trimmed.substring(0, trimmed.indexOf(':')).trim();
      if (groups.isNotEmpty && groups.last.hours == hours) {
        final prev = groups.removeLast();
        groups.add((first: prev.first, last: day, hours: hours));
      } else {
        groups.add((first: day, last: day, hours: hours));
      }
    }
    flush();
    return result;
  }

  static String _hoursPart(String line) {
    final idx = line.indexOf(':');
    if (idx <= 0 || idx > 14) return line.trim();
    // "Pazartesi: 10:00–19:00" -> "10:00–19:00" (saat içindeki ':' etkilenmez)
    final prefix = line.substring(0, idx);
    if (RegExp(r'\d').hasMatch(prefix)) return line.trim();
    return line.substring(idx + 1).trim();
  }

  static int _minuteOfWeek(DateTime local) =>
      (local.weekday % 7) * 1440 + local.hour * 60 + local.minute;

  static List<MapEntry<String, int>> _sortedVotes(dynamic raw) {
    if (raw is! Map) return const [];
    final entries = <MapEntry<String, int>>[];
    raw.forEach((key, value) {
      final label = key?.toString().trim() ?? '';
      if (label.isEmpty) return;
      entries.add(MapEntry(label, _parseInt(value) ?? 0));
    });
    entries.sort((a, b) => b.value.compareTo(a.value));
    return entries;
  }

  static List<String> _sortedVoteKeys(dynamic raw) =>
      _sortedVotes(raw).map((e) => e.key).toList(growable: false);

  static List<String> _parseStringList(dynamic raw) {
    if (raw is! List) return const <String>[];
    return raw
        .map((e) => e?.toString().trim() ?? '')
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
  }

  static double? _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  static int? _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  /// 23100 -> "23,1B", 1250000 -> "1,3Mn", 845 -> "845"
  static String formatCount(int count) {
    String compact(double v) {
      final fixed = v.toStringAsFixed(v >= 100 ? 0 : 1);
      final trimmed = fixed.endsWith('.0')
          ? fixed.substring(0, fixed.length - 2)
          : fixed;
      return trimmed.replaceAll('.', ',');
    }

    if (count >= 1000000) return '${compact(count / 1000000)}Mn';
    if (count >= 1000) return '${compact(count / 1000)}B';
    return '$count';
  }
}

/// Google `regularOpeningHours.periods` öğesi.
class PlaceOpeningPeriod {
  const PlaceOpeningPeriod({
    required this.openDay,
    required this.openHour,
    required this.openMinute,
    this.closeDay,
    this.closeHour,
    this.closeMinute,
  });

  final int openDay; // 0 = Pazar
  final int openHour;
  final int openMinute;
  final int? closeDay;
  final int? closeHour;
  final int? closeMinute;

  static const int _minutesPerWeek = 7 * 1440;

  static PlaceOpeningPeriod? tryParse(dynamic raw) {
    if (raw is! Map) return null;
    final open = raw['open'];
    if (open is! Map) return null;
    int? readInt(dynamic v) => v is num ? v.toInt() : int.tryParse('$v');
    final day = readInt(open['day']);
    if (day == null || day < 0 || day > 6) return null;
    final close = raw['close'];
    return PlaceOpeningPeriod(
      openDay: day,
      openHour: readInt(open['hour']) ?? 0,
      openMinute: readInt(open['minute']) ?? 0,
      closeDay: close is Map ? readInt(close['day']) : null,
      closeHour: close is Map ? readInt(close['hour']) : null,
      closeMinute: close is Map ? readInt(close['minute']) : null,
    );
  }

  /// Kapanışı olmayan periyot Google'da 7/24 açık anlamına gelir.
  bool get isAlwaysOpen => closeDay == null;

  int get openMinuteOfWeek => openDay * 1440 + openHour * 60 + openMinute;

  int get closeMinuteOfWeek =>
      (closeDay ?? openDay) * 1440 + (closeHour ?? 0) * 60 + (closeMinute ?? 0);

  bool contains(int minuteOfWeek) {
    if (isAlwaysOpen) return true;
    final start = openMinuteOfWeek;
    var end = closeMinuteOfWeek;
    if (end <= start) end += _minutesPerWeek;
    var probe = minuteOfWeek;
    if (probe < start) probe += _minutesPerWeek;
    return probe >= start && probe < end;
  }

  String get closeLabel {
    if (isAlwaysOpen) return '24 saat';
    final h = (closeHour ?? 0).toString().padLeft(2, '0');
    final m = (closeMinute ?? 0).toString().padLeft(2, '0');
    return '$h:$m';
  }
}

class PlaceGalleryPhoto {
  const PlaceGalleryPhoto({required this.url, this.author});

  final String url;
  final String? author;
}

class PlaceCommunityWarning {
  const PlaceCommunityWarning({required this.label, required this.votes});

  final String label;
  final int votes;
}
