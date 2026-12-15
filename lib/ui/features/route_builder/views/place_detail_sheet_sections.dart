import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../domain/models/place_detail_info.dart';
import '../../../core/theme/been_here_theme.dart';

export '../../../core/widgets/osm_attribution_note.dart';

/// Mekan detay bottom sheet'inin (Stitch tasarımı) yeniden kullanılabilir
/// bölümleri. Her bölüm yalnızca verisi varsa çizilir; boş bölümleri gizlemek
/// çağıranın sorumluluğundadır (`PlaceDetailInfo` alanlarına bakarak).

const double _cardRadius = 18;

BoxDecoration _cardDecoration() => BoxDecoration(
  color: BeenHereColors.surfaceElevated.withValues(alpha: 0.55),
  borderRadius: BorderRadius.circular(_cardRadius),
  border: Border.all(color: BeenHereColors.borderSubtle),
);

/// Hap biçimli küçük etiket (kategori, vibe vb.).
class PlaceDetailPill extends StatelessWidget {
  const PlaceDetailPill({
    super.key,
    required this.label,
    this.leading,
    this.foreground,
    this.background,
    this.borderColor,
  });

  final String label;
  final Widget? leading;
  final Color? foreground;
  final Color? background;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background ?? BeenHereColors.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 5)],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: foreground ?? BeenHereColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Başlık: isim, konum satırı, kategori / açık-kapalı / puan rozetleri.
class PlaceDetailHeader extends StatelessWidget {
  const PlaceDetailHeader({
    super.key,
    required this.name,
    required this.locationLine,
    required this.onClose,
    this.categoryLabel,
    this.isOpenNow,
    this.rating,
    this.ratingCount,
  });

  final String name;
  final String locationLine;
  final VoidCallback onClose;
  final String? categoryLabel;
  final bool? isOpenNow;
  final double? rating;
  final int? ratingCount;

  @override
  Widget build(BuildContext context) {
    const openColor = Color(0xFF6FCF7F);
    const closedColor = Color(0xFFE57373);
    final badges = <Widget>[
      if (categoryLabel != null)
        PlaceDetailPill(
          key: const ValueKey<String>('place-detail-category'),
          label: categoryLabel!,
        ),
      if (isOpenNow != null)
        PlaceDetailPill(
          key: const ValueKey<String>('place-detail-open-status'),
          label: isOpenNow! ? 'Şu An Açık' : 'Şu An Kapalı',
          foreground: isOpenNow! ? openColor : closedColor,
          background: (isOpenNow! ? openColor : closedColor).withValues(
            alpha: 0.14,
          ),
          borderColor: (isOpenNow! ? openColor : closedColor).withValues(
            alpha: 0.5,
          ),
          leading: Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: isOpenNow! ? openColor : closedColor,
              shape: BoxShape.circle,
            ),
          ),
        ),
      if (rating != null && rating! > 0)
        Row(
          key: const ValueKey<String>('place-detail-rating'),
          mainAxisSize: MainAxisSize.min,
          children: [
            PlaceDetailPill(
              label: rating!.toStringAsFixed(1),
              leading: const Icon(
                Icons.star_rounded,
                size: 14,
                color: Color(0xFFF5C451),
              ),
            ),
            if (ratingCount != null && ratingCount! > 0) ...[
              const SizedBox(width: 6),
              Text(
                '(${PlaceDetailInfo.formatCount(ratingCount!)} yorum)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: BeenHereColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      height: 1.2,
                      color: BeenHereColors.textPrimary,
                    ),
                  ),
                  if (locationLine.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      locationLine,
                      key: const ValueKey<String>('place-detail-location'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: BeenHereColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Material(
              color: BeenHereColors.surfaceElevated,
              shape: const CircleBorder(),
              child: InkWell(
                key: const ValueKey<String>(
                  'swipe-card-place-summary-close-button',
                ),
                customBorder: const CircleBorder(),
                onTap: onClose,
                child: SizedBox(
                  width: 38,
                  height: 38,
                  child: Center(
                    child: PhosphorIcon(
                      PhosphorIcons.x(PhosphorIconsStyle.bold),
                      size: 16,
                      color: BeenHereColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (badges.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: badges,
          ),
        ],
      ],
    );
  }
}

class PlaceDetailStat {
  const PlaceDetailStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.keyName,
  });

  final PhosphorIconData icon;
  final String label;
  final String value;
  final String keyName;
}

/// "Ort. Süre / Kapanış" istatistik kartları.
class PlaceDetailStatsRow extends StatelessWidget {
  const PlaceDetailStatsRow({super.key, required this.stats});

  final List<PlaceDetailStat> stats;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (int i = 0; i < stats.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              key: ValueKey<String>('place-detail-stat-${stats[i].keyName}'),
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 12),
              decoration: _cardDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      PhosphorIcon(
                        stats[i].icon,
                        size: 14,
                        color: BeenHereColors.primaryCompass,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          stats[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: BeenHereColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    stats[i].value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: BeenHereColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// İkonlu başlığa sahip genel içerik kartı (Mekan Özeti, Atmosfer...).
class PlaceDetailSectionCard extends StatelessWidget {
  const PlaceDetailSectionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.child,
  });

  final PhosphorIconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PhosphorIcon(
                icon,
                size: 18,
                color: BeenHereColors.primaryCompass,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: BeenHereColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// Yatay fotoğraf şeridi; fotoğrafın sahibi varsa alt köşede gösterilir.
class PlaceDetailPhotoStrip extends StatelessWidget {
  const PlaceDetailPhotoStrip({
    super.key,
    required this.photos,
    required this.placeholderAsset,
  });

  final List<PlaceGalleryPhoto> photos;
  final String placeholderAsset;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey<String>('place-detail-photos'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Fotoğraflar',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: BeenHereColors.textPrimary,
                ),
              ),
            ),
            Text(
              '${photos.length} görsel',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: BeenHereColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 120,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: photos.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final photo = photos[index];
              return ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 170,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(
                        photo.url,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            Image.asset(placeholderAsset, fit: BoxFit.cover),
                      ),
                      if (photo.creditLabel != null)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(8, 14, 8, 6),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0x00000000), Color(0xB3000000)],
                              ),
                            ),
                            child: Text(
                              photo.creditLabel!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Adres kartı + "Haritada Gör" düğmesi.
class PlaceDetailAddressCard extends StatelessWidget {
  const PlaceDetailAddressCard({
    super.key,
    required this.address,
    required this.subtitle,
    this.onOpenMap,
  });

  final String address;
  final String subtitle;
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey<String>('place-detail-address'),
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          PhosphorIcon(
            PhosphorIcons.mapPin(PhosphorIconsStyle.regular),
            size: 20,
            color: BeenHereColors.primaryCompass,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  address,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: BeenHereColors.textPrimary,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: BeenHereColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onOpenMap != null) ...[
            const SizedBox(width: 8),
            Material(
              color: BeenHereColors.surfaceElevated,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                key: const ValueKey<String>('place-detail-open-map'),
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  HapticFeedback.selectionClick();
                  onOpenMap!();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Text(
                    'Haritada Gör',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: BeenHereColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Açılır/kapanır çalışma saatleri kartı.
class PlaceDetailOpeningHoursCard extends StatefulWidget {
  const PlaceDetailOpeningHoursCard({
    super.key,
    required this.summary,
    required this.lines,
    this.highlightIndex,
  });

  final String summary;
  final List<String> lines;
  final int? highlightIndex;

  @override
  State<PlaceDetailOpeningHoursCard> createState() =>
      _PlaceDetailOpeningHoursCardState();
}

class _PlaceDetailOpeningHoursCardState
    extends State<PlaceDetailOpeningHoursCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final canExpand = widget.lines.isNotEmpty;
    return Container(
      key: const ValueKey<String>('place-detail-opening-hours'),
      decoration: _cardDecoration(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey<String>('place-detail-opening-hours-toggle'),
          borderRadius: BorderRadius.circular(_cardRadius),
          onTap: canExpand
              ? () {
                  HapticFeedback.selectionClick();
                  setState(() => _expanded = !_expanded);
                }
              : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    PhosphorIcon(
                      PhosphorIcons.calendarBlank(PhosphorIconsStyle.regular),
                      size: 20,
                      color: BeenHereColors.primaryCompass,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Çalışma Saatleri',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: BeenHereColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.summary,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: BeenHereColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (canExpand)
                      AnimatedRotation(
                        turns: _expanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: PhosphorIcon(
                          PhosphorIcons.caretDown(PhosphorIconsStyle.bold),
                          size: 16,
                          color: BeenHereColors.textSecondary,
                        ),
                      ),
                  ],
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  alignment: Alignment.topCenter,
                  child: _expanded
                      ? Padding(
                          padding: const EdgeInsets.only(left: 32, top: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (int i = 0; i < widget.lines.length; i++)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text(
                                    widget.lines[i],
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.4,
                                      fontWeight: i == widget.highlightIndex
                                          ? FontWeight.w800
                                          : FontWeight.w500,
                                      color: i == widget.highlightIndex
                                          ? BeenHereColors.textPrimary
                                          : BeenHereColors.textSecondary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Alttaki "Pas Geç" / "Rotaya Ekle" eylem çubuğu.
class PlaceDetailBottomActions extends StatelessWidget {
  const PlaceDetailBottomActions({
    super.key,
    required this.onSkip,
    required this.onAdd,
    this.isAlreadyAdded = false,
  });

  final VoidCallback onSkip;
  final VoidCallback onAdd;
  final bool isAlreadyAdded;

  @override
  Widget build(BuildContext context) {
    final accent = BeenHereColors.primaryCompass;
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Material(
            color: BeenHereColors.surfaceElevated,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              key: const ValueKey<String>('place-detail-skip'),
              borderRadius: BorderRadius.circular(999),
              onTap: onSkip,
              child: SizedBox(
                height: 50,
                child: Center(
                  child: Text(
                    'Pas Geç',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: BeenHereColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 4,
          child: Material(
            color: accent,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              key: const ValueKey<String>('place-detail-add-to-route'),
              borderRadius: BorderRadius.circular(999),
              onTap: onAdd,
              child: SizedBox(
                height: 50,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    PhosphorIcon(
                      isAlreadyAdded
                          ? PhosphorIcons.checkCircle(PhosphorIconsStyle.bold)
                          : PhosphorIcons.mapPin(PhosphorIconsStyle.bold),
                      size: 18,
                      color: const Color(0xFF1B2416),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isAlreadyAdded ? 'Rotada' : 'Rotaya Ekle',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1B2416),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
