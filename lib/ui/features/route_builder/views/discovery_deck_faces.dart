import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../domain/models/place_discovery_models.dart';
import '../../../core/theme/been_here_theme.dart';
import '../../../core/widgets/map_app_picker_sheet.dart';
import '../view_models/route_builder_view_model.dart';
import 'place_detail_sheet_sections.dart';

// =============================================================================
// KEŞİF DESTESİ (Flip-to-Detail) PARÇALARI
// Stitch "Discovery Deck — Flip-to-Detail" tasarımı:
// - Kartın üstünde: seçilen mekanların mini kartları (sol) + sonraki adım hapı (sağ)
// - Ön yüz: tam kart fotoğraf, konum filtresi, arama, kategori hapları,
//   geri al, çevirme ipucu + mekan adı, pas geç / rotaya ekle
// - Arka yüz: mekan detayı (kategori, puan, süre/kapanış, özet, fotoğraflar,
//   adres & bugünkü saatler, Pas Geç / Rotaya Ekle)
// - Mini kart seçkisi (Seçimleriniz): kartın arka yüzünde Seçilenler /
//   Seçilmeyenler 2 sütunlu ızgara (v9)
// - Kategori katmanı: ızgara butonuyla açılan 2 sütunlu "Kategoriler" paneli
//   (çoklu seçim, Temizle / Uygula)
// - Ön yüzün sağ üstündeki bayrak / büyüteç butonları kartı çevirip arka
//   yüzde "Flaglenen Mekanlar" / "Manuel Mekan Arama" görünümünü açar
//   (discovery_deck_back_lists.dart).
// Backend'de karşılığı olmayan tasarım öğeleri ("Ortam: İç Mekan" metriği)
// bilinçli olarak eklenmedi.
// =============================================================================

/// Fotoğraf üstündeki koyu cam butonların zemini (tasarım: surface-dim/80).
const Color _glassFill = Color(0xCC161B26);
const Color _scrim = Color(0xFF090B12);

/// Vurgu (primary) zemin üstündeki koyu metin/ikon rengi.
const Color _onAccent = Color(0xFF1B2416);

/// Tasarımdaki kategori ikonları (Material Symbols karşılığı Phosphor).
PhosphorIconData discoveryDeckCategoryIcon(
  DeckPlaceCategory category, {
  PhosphorIconsStyle style = PhosphorIconsStyle.regular,
}) {
  switch (category) {
    case DeckPlaceCategory.museumArt:
      return PhosphorIcons.bank(style);
    case DeckPlaceCategory.cafePastry:
      return PhosphorIcons.coffee(style);
    case DeckPlaceCategory.historic:
      return PhosphorIcons.castleTurret(style);
    case DeckPlaceCategory.scenic:
      return PhosphorIcons.mountains(style);
    case DeckPlaceCategory.parkNature:
      return PhosphorIcons.tree(style);
    case DeckPlaceCategory.restaurant:
      return PhosphorIcons.forkKnife(style);
    case DeckPlaceCategory.market:
      return PhosphorIcons.storefront(style);
    case DeckPlaceCategory.nightlife:
      return PhosphorIcons.martini(style);
  }
}

/// Ön yüzün alt satırı için "İlçe, Şehir" (yoksa "Ülke, Şehir").
String discoveryDeckLocationLine(SwipeDeckPlaceItem place) {
  final district = place.detail.district.trim();
  final city = place.cityName.trim();
  if (district.isNotEmpty) {
    return [district, if (city.isNotEmpty) city].join(', ');
  }
  return place.formattedLocation;
}

Widget _placePhoto(String? url, {BoxFit fit = BoxFit.cover}) {
  if (url != null && url.isNotEmpty) {
    return Image.network(
      url,
      fit: fit,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) =>
          Image.asset(RouteBuilderViewModel.cityPlaceholderAsset, fit: fit),
    );
  }
  return Image.asset(RouteBuilderViewModel.cityPlaceholderAsset, fit: fit);
}

String? _firstPhoto(SwipeDeckPlaceItem place) =>
    place.photoUrls.isEmpty ? null : place.photoUrls.first;

// -----------------------------------------------------------------------------
// ÜST SATIR: Mini kart yığını + Sonraki adım hapı
// -----------------------------------------------------------------------------

class DiscoveryDeckTopBar extends StatefulWidget {
  const DiscoveryDeckTopBar({
    super.key,
    required this.selectedPlaces,
    required this.isBatchOpen,
    required this.onToggleBatch,
    required this.onNextStep,
    this.modeTitle,
    this.modeIcon,
    this.showNextStep = true,
  });

  final List<SwipeDeckPlaceItem> selectedPlaces;
  final bool isBatchOpen;
  final VoidCallback onToggleBatch;
  final VoidCallback onNextStep;

  /// Kart arka yüzünde Arama / Kaydedilenler / Seçimleriniz açıkken mini
  /// kart yığını yerine gösterilen başlık (tasarım v9).
  final String? modeTitle;
  final PhosphorIconData? modeIcon;

  /// Arama ve Kaydedilenler açıkken sonraki adım hapı gizlenir.
  final bool showNextStep;

  @override
  State<DiscoveryDeckTopBar> createState() => _DiscoveryDeckTopBarState();
}

class _DiscoveryDeckTopBarState extends State<DiscoveryDeckTopBar> {
  final ScrollController _stackScroll = ScrollController();

  @override
  void didUpdateWidget(covariant DiscoveryDeckTopBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Yeni mekan eklendiğinde en sola (başa) dön ki yeni kart görünsün.
    if (widget.selectedPlaces.length > oldWidget.selectedPlaces.length &&
        _stackScroll.hasClients &&
        _stackScroll.offset > 0) {
      _stackScroll.animateTo(
        0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _stackScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedPlaces = widget.selectedPlaces;
    final accent = BeenHereColors.primaryCompass;
    const double thumb = 32;
    const double overlap = 8;
    const double step = thumb - overlap;
    // En yeni mekan en solda; her yeni ekleme öncekinin soluna gelir.
    final recent = selectedPlaces.reversed.toList(growable: false);
    final int slots = recent.isEmpty ? 3 : recent.length;

    return Row(
      key: const ValueKey<String>('swipe-deck-top-bar'),
      children: [
        if (widget.modeTitle != null)
          Expanded(
            child: SizedBox(
             height: 36,
             child: Row(
              key: const ValueKey<String>('swipe-deck-top-mode-header'),
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.2),
                    border: Border.all(color: accent.withValues(alpha: 0.4)),
                  ),
                  alignment: Alignment.center,
                  child: PhosphorIcon(
                    widget.modeIcon ??
                        PhosphorIcons.magnifyingGlass(PhosphorIconsStyle.bold),
                    size: 17,
                    color: BeenHereColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    widget.modeTitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 20,
                      height: 1.0,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: BeenHereColors.onSurface,
                    ),
                  ),
                ),
              ],
             ),
            ),
          )
        else
        // Mini yığın, sağdaki hapın bıraktığı genişlikte yatay kaydırılabilir:
        // tüm seçili mekanlar dizilir, sığmayanlara parmakla kaydırılarak
        // ulaşılır.
          Expanded(
          child: SingleChildScrollView(
            key: const ValueKey<String>('swipe-deck-mini-deck-scroll'),
            controller: _stackScroll,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            clipBehavior: Clip.hardEdge,
            child: Semantics(
              button: true,
              label: 'Seçili mekan destesini aç',
              child: GestureDetector(
                key: const ValueKey<String>('swipe-deck-mini-deck-button'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onToggleBatch,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 160),
                  scale: widget.isBatchOpen ? 1.05 : 1.0,
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: thumb + (slots - 1) * step + 4,
                    height: thumb + 4,
                    child: Stack(
                      children: [
                        for (int i = slots - 1; i >= 0; i--)
                          Positioned(
                            left: i * step,
                            top: 0,
                            child: Container(
                              width: thumb + 4,
                              height: thumb + 4,
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: BeenHereColors.background,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Container(
                                key: recent.isEmpty
                                    ? ValueKey<String>(
                                        'swipe-deck-mini-empty-$i',
                                      )
                                    : ValueKey<String>(
                                        'swipe-deck-mini-thumb-${recent[i].id}',
                                      ),
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                  color: BeenHereColors.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: i == 0 && recent.isNotEmpty
                                        ? accent.withValues(alpha: 0.7)
                                        : BeenHereColors.borderSubtle,
                                  ),
                                ),
                                child: recent.isEmpty
                                    ? null
                                    : _placePhoto(_firstPhoto(recent[i])),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (widget.showNextStep) ...[
        const SizedBox(width: 12),
        Semantics(
          button: true,
          label:
              'Sonraki adıma geç (${selectedPlaces.length} / ${RouteBuilderViewModel.maxSelectedPlacesQuota} mekan seçili)',
          child: Material(
            color: accent,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              key: const ValueKey<String>('swipe-deck-preview-button'),
              borderRadius: BorderRadius.circular(999),
              onTap: widget.onNextStep,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PhosphorIcon(
                      PhosphorIcons.backpack(PhosphorIconsStyle.bold),
                      size: 17,
                      color: _onAccent,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${selectedPlaces.length}/${RouteBuilderViewModel.maxSelectedPlacesQuota}',
                      key: const ValueKey<String>('swipe-deck-selected-count'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _onAccent,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 6),
                    PhosphorIcon(
                      PhosphorIcons.arrowRight(PhosphorIconsStyle.bold),
                      size: 15,
                      color: _onAccent,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// ORTAK KÜÇÜK PARÇALAR
// -----------------------------------------------------------------------------

/// Fotoğraf üstünde duran yuvarlak cam buton.
class DiscoveryDeckGlassCircleButton extends StatelessWidget {
  const DiscoveryDeckGlassCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 40,
    this.iconColor = Colors.white,
    this.fill = _glassFill,
    this.enabled = true,
  });

  final PhosphorIconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;
  final Color iconColor;
  final Color fill;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.45,
        child: Material(
          color: fill,
          shape: CircleBorder(
            side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: enabled ? onTap : null,
            child: SizedBox(
              width: size,
              height: size,
              child: Center(
                child: PhosphorIcon(icon, size: 20, color: iconColor),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sağa-sola süzülen "kartı çevir" parmak ipucu.
class _SwipeFingerHint extends StatefulWidget {
  const _SwipeFingerHint();

  @override
  State<_SwipeFingerHint> createState() => _SwipeFingerHintState();
}

class _SwipeFingerHintState extends State<_SwipeFingerHint>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  bool _hasPlayed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion || !TickerMode.valuesOf(context).enabled) {
      _controller.stop();
    } else if (!_controller.isAnimating && !_hasPlayed) {
      // İpucu deste açıldığında birkaç tur oynar ve durur (sonsuz animasyon yok).
      _hasPlayed = true;
      _controller.repeat(count: 3);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Tasarımdaki `finger-swipe-glide` anahtar kareleri.
  static ({double dx, double opacity}) _frame(double t) {
    double lerp(double a, double b, double f) => a + (b - a) * f;
    if (t < 0.18) {
      final f = t / 0.18;
      return (dx: lerp(-14, -10, f), opacity: lerp(0, 1, f));
    }
    if (t < 0.72) {
      final f = Curves.easeInOut.transform((t - 0.18) / 0.54);
      return (dx: lerp(-10, 14, f), opacity: lerp(1, 0.35, f));
    }
    if (t < 0.88) {
      final f = (t - 0.72) / 0.16;
      return (dx: lerp(14, 18, f), opacity: lerp(0.35, 0, f));
    }
    return (dx: 18, opacity: 0);
  }

  @override
  Widget build(BuildContext context) {
    final icon = PhosphorIcon(
      PhosphorIcons.handPointing(PhosphorIconsStyle.regular),
      size: 26,
      color: Colors.white,
      shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
    );
    return SizedBox(
      key: const ValueKey<String>('swipe-card-flip-hint'),
      height: 30,
      child: AnimatedBuilder(
        animation: _controller,
        child: icon,
        builder: (context, child) {
          if (!_controller.isAnimating) return child!;
          final f = _frame(_controller.value);
          return Opacity(
            opacity: f.opacity.clamp(0.0, 1.0),
            child: Transform.translate(offset: Offset(f.dx, 0), child: child),
          );
        },
      ),
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    super.key,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isActive ? BeenHereColors.primaryCompass : _glassFill,
      shape: StadiumBorder(
        side: BorderSide(
          color: isActive
              ? Colors.transparent
              : Colors.white.withValues(alpha: 0.15),
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: isActive ? _onAccent : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// ÖN YÜZ
// -----------------------------------------------------------------------------

class DiscoveryDeckFrontFace extends StatelessWidget {
  const DiscoveryDeckFrontFace({
    super.key,
    required this.viewModel,
    required this.place,
    required this.emptyState,
    required this.onOpenFilters,
    required this.onOpenSearch,
    required this.onOpenFlagged,
    required this.onToggleCategories,
    this.isCategoryOverlayOpen = false,
    required this.onUndo,
    required this.onFlip,
    required this.onSkip,
    required this.onAdd,
  });

  final RouteBuilderViewModel viewModel;
  final SwipeDeckPlaceItem? place;

  /// Mekan yokken (yükleniyor / hata / konum seç / boş) kart gövdesi.
  final Widget emptyState;
  final VoidCallback onOpenFilters;
  final VoidCallback onOpenSearch;

  /// Bayrak butonu: kartı çevirip "Flaglenen Mekanlar" görünümünü açar.
  final VoidCallback onOpenFlagged;

  /// Pill satırının solundaki ızgara butonu: "Kategoriler" katmanını açar/kapatır.
  final VoidCallback onToggleCategories;
  final bool isCategoryOverlayOpen;
  final VoidCallback onUndo;
  final VoidCallback onFlip;
  final VoidCallback onSkip;
  final VoidCallback onAdd;

  Widget _buildLocationButton() {
    final vm = viewModel;
    final countries = vm.swipeDeckHeaderCountriesLabel;
    final cities = vm.swipeDeckHeaderSelectedCitiesLabel;
    final title = countries ?? vm.swipeDeckHeaderTitleLabel;
    final subtitle = countries == null ? null : (cities ?? 'Tüm şehirler');
    const shadow = [
      Shadow(color: Color(0xB3000000), offset: Offset(0, 1), blurRadius: 4),
    ];

    return Semantics(
      button: true,
      label: 'Konum filtresi: $title${subtitle != null ? ' — $subtitle' : ''}',
      child: GestureDetector(
        key: const ValueKey<String>('swipe-deck-unified-header-tap'),
        behavior: HitTestBehavior.opaque,
        onTap: onOpenFilters,
        child: Row(
          children: [
            Container(
              key: const ValueKey<String>('swipe-deck-filter-button'),
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _glassFill,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
              ),
              alignment: Alignment.center,
              child: PhosphorIcon(
                PhosphorIcons.mapPin(PhosphorIconsStyle.fill),
                size: 20,
                color: BeenHereColors.primaryCompass,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          key: const ValueKey<String>(
                            'swipe-deck-header-cities',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            shadows: shadow,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      PhosphorIcon(
                        PhosphorIcons.caretDown(PhosphorIconsStyle.bold),
                        size: 13,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ],
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      key: const ValueKey<String>('swipe-deck-header-meta'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.85),
                        shadows: shadow,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryPills() {
    final vm = viewModel;
    final hasSelection = vm.deckPlaceCategories.isNotEmpty;

    return SizedBox(
      height: 34,
      child: Row(
        children: [
          Semantics(
            button: true,
            expanded: isCategoryOverlayOpen,
            label: 'Tüm kategorileri gör',
            child: Tooltip(
              message: 'Tüm Kategoriler',
              child: Material(
                color: isCategoryOverlayOpen
                    ? BeenHereColors.primaryCompass
                    : _glassFill,
                shape: CircleBorder(
                  side: BorderSide(
                    color: isCategoryOverlayOpen
                        ? Colors.transparent
                        : Colors.white.withValues(alpha: 0.15),
                  ),
                ),
                child: InkWell(
                  key: const ValueKey<String>('swipe-deck-category-grid-button'),
                  customBorder: const CircleBorder(),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onToggleCategories();
                  },
                  child: SizedBox(
                    width: 32,
                    height: 32,
                    child: Center(
                      child: PhosphorIcon(
                        PhosphorIcons.squaresFour(PhosphorIconsStyle.bold),
                        size: 17,
                        color: isCategoryOverlayOpen ? _onAccent : Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ListView(
              key: const ValueKey<String>('swipe-deck-category-pills'),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              children: [
                // Tasarım: "Tümü" hapı yalnızca hiçbir kategori seçili değilken görünür.
                if (!hasSelection) ...[
                  _CategoryPill(
                    key: const ValueKey<String>('swipe-deck-category-all'),
                    label: 'Tümü',
                    isActive: true,
                    onTap: () => HapticFeedback.selectionClick(),
                  ),
                  const SizedBox(width: 8),
                ],
                for (final c in DeckPlaceCategory.values) ...[
                  _CategoryPill(
                    key: ValueKey<String>('swipe-deck-category-${c.name}'),
                    label: c.label,
                    isActive: vm.isDeckPlaceCategorySelected(c),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      vm.toggleDeckPlaceCategory(c);
                    },
                  ),
                  if (c != DeckPlaceCategory.values.last)
                    const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = place;
    const titleShadow = [
      Shadow(color: Colors.black87, offset: Offset(0, 2), blurRadius: 6),
    ];

    return Stack(
      key: const ValueKey<String>('swipe-deck-card-surface'),
      fit: StackFit.expand,
      children: [
        // 1. Tam kart fotoğraf + üst/alt karartma
        if (current != null) ...[
          _placePhoto(_firstPhoto(current)),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.42, 1.0],
                colors: [
                  _scrim.withValues(alpha: 0.65),
                  _scrim.withValues(alpha: 0.0),
                  _scrim.withValues(alpha: 0.9),
                ],
              ),
            ),
          ),
        ] else
          ColoredBox(
            color: const Color(0xFF0E1520),
            child: Padding(
              padding: const EdgeInsets.only(top: 96),
              child: emptyState,
            ),
          ),

        // 2. Üst: konum filtresi + arama, altında kategori hapları
        Positioned(
          top: 20,
          left: 20,
          right: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: _buildLocationButton()),
                  const SizedBox(width: 12),
                  DiscoveryDeckGlassCircleButton(
                    key: const ValueKey<String>(
                      'swipe-deck-flagged-places-button',
                    ),
                    icon: PhosphorIcons.flag(PhosphorIconsStyle.bold),
                    tooltip: 'Flaglenen mekanlar',
                    onTap: onOpenFlagged,
                  ),
                  const SizedBox(width: 8),
                  DiscoveryDeckGlassCircleButton(
                    key: const ValueKey<String>(
                      'swipe-deck-manual-search-button',
                    ),
                    icon: PhosphorIcons.magnifyingGlass(
                      PhosphorIconsStyle.bold,
                    ),
                    tooltip: 'Mekan ara',
                    onTap: onOpenSearch,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildCategoryPills(),
            ],
          ),
        ),

        // 3. Alt: geri al | çevirme ipucu + ad + konum | pas geç / ekle
        Positioned(
          left: 20,
          right: 20,
          bottom: 24,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              DiscoveryDeckGlassCircleButton(
                key: const ValueKey<String>('swipe-deck-undo-button'),
                icon: PhosphorIcons.arrowCounterClockwise(
                  PhosphorIconsStyle.bold,
                ),
                tooltip: 'Önceki işlemi geri al',
                size: 44,
                enabled: viewModel.canUndoSwipe,
                onTap: onUndo,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: current == null
                    ? const SizedBox.shrink()
                    : Semantics(
                        button: true,
                        label: 'Kartı çevir ve mekan detayını gör',
                        child: GestureDetector(
                          key: const ValueKey<String>('swipe-card-flip-button'),
                          behavior: HitTestBehavior.opaque,
                          onTap: onFlip,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const _SwipeFingerHint(),
                              const SizedBox(height: 4),
                              Text(
                                current.name,
                                key: const ValueKey<String>(
                                  'swipe-card-place-title',
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 24,
                                  height: 1.15,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  letterSpacing: -0.4,
                                  shadows: titleShadow,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                discoveryDeckLocationLine(current),
                                key: const ValueKey<String>(
                                  'swipe-card-place-location',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white.withValues(alpha: 0.9),
                                  shadows: const [
                                    Shadow(
                                      color: Colors.black87,
                                      offset: Offset(0, 1),
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 8),
              if (current != null)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DiscoveryDeckGlassCircleButton(
                      key: const ValueKey<String>('swipe-card-skip-button'),
                      icon: PhosphorIcons.x(PhosphorIconsStyle.bold),
                      tooltip: 'Pas Geç',
                      size: 44,
                      onTap: onSkip,
                    ),
                    const SizedBox(height: 10),
                    DiscoveryDeckGlassCircleButton(
                      key: const ValueKey<String>('swipe-card-add-button'),
                      icon: PhosphorIcons.mapPin(PhosphorIconsStyle.bold),
                      tooltip: 'Rotaya Ekle',
                      size: 44,
                      fill: BeenHereColors.primaryCompass,
                      iconColor: _onAccent,
                      onTap: onAdd,
                    ),
                  ],
                )
              else
                const SizedBox(width: 44),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// MİNİ KART SEÇKİ KATMANI (Seçilenler / Seçilmeyenler)
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// KATEGORİ KATMANI: Tüm kategoriler 2 sütunlu ızgara (çoklu seçim)
// -----------------------------------------------------------------------------

class DiscoveryDeckCategoryOverlay extends StatefulWidget {
  const DiscoveryDeckCategoryOverlay({
    super.key,
    required this.initialSelection,
    required this.onApply,
    required this.onClose,
  });

  /// Katman açıldığındaki seçim (boş = Tümü).
  final Iterable<DeckPlaceCategory> initialSelection;

  /// "Uygula": taslak seçimi desteye uygular (boş küme = Tümü).
  final ValueChanged<Set<DeckPlaceCategory>> onApply;

  /// Kapat (X): taslak seçim uygulanmadan katman kapanır.
  final VoidCallback onClose;

  @override
  State<DiscoveryDeckCategoryOverlay> createState() =>
      _DiscoveryDeckCategoryOverlayState();
}

class _DiscoveryDeckCategoryOverlayState
    extends State<DiscoveryDeckCategoryOverlay> {
  late final Set<DeckPlaceCategory> _draft = Set<DeckPlaceCategory>.of(
    widget.initialSelection,
  );

  void _toggle(DeckPlaceCategory category) {
    HapticFeedback.selectionClick();
    setState(() {
      if (!_draft.remove(category)) _draft.add(category);
    });
  }

  void _selectAll() {
    HapticFeedback.selectionClick();
    setState(_draft.clear);
  }

  Widget _card({
    required Key key,
    required String label,
    required PhosphorIconData icon,
    required PhosphorIconData activeIcon,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final primary = BeenHereColors.primary;
    return Semantics(
      button: true,
      selected: isActive,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: isActive
            ? BeenHereColors.primaryContainer.withValues(alpha: 0.15)
            : BeenHereColors.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isActive
                ? primary.withValues(alpha: 0.6)
                : BeenHereColors.outlineVariant,
          ),
        ),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isActive
                        ? BeenHereColors.primaryContainer
                        : BeenHereColors.surfaceContainer,
                    shape: BoxShape.circle,
                    border: isActive
                        ? null
                        : Border.all(color: BeenHereColors.outlineVariant),
                  ),
                  alignment: Alignment.center,
                  child: PhosphorIcon(
                    isActive ? activeIcon : icon,
                    size: 18,
                    color: isActive
                        ? BeenHereColors.onPrimaryContainer
                        : primary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: BeenHereColors.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = _draft.length;
    final isAll = count == 0;

    final cards = <Widget>[
      _card(
        key: const ValueKey<String>('swipe-deck-category-card-all'),
        label: 'Tümü',
        icon: PhosphorIcons.checks(PhosphorIconsStyle.bold),
        activeIcon: PhosphorIcons.checks(PhosphorIconsStyle.bold),
        isActive: isAll,
        onTap: _selectAll,
      ),
      for (final c in DeckPlaceCategory.values)
        _card(
          key: ValueKey<String>('swipe-deck-category-card-${c.name}'),
          label: c.label,
          icon: discoveryDeckCategoryIcon(c),
          activeIcon: discoveryDeckCategoryIcon(
            c,
            style: PhosphorIconsStyle.fill,
          ),
          isActive: _draft.contains(c),
          onTap: () => _toggle(c),
        ),
    ];

    return ClipRRect(
      key: const ValueKey<String>('swipe-deck-category-overlay'),
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          color: BeenHereColors.surface.withValues(alpha: 0.95),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kategoriler',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: BeenHereColors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isAll ? 'Tümü seçili' : '$count kategori seçili',
                          key: const ValueKey<String>(
                            'swipe-deck-category-selected-count',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: BeenHereColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Kategoriler panelini kapat',
                    child: Material(
                      color: BeenHereColors.surfaceContainer,
                      shape: CircleBorder(
                        side: BorderSide(color: BeenHereColors.outlineVariant),
                      ),
                      child: InkWell(
                        key: const ValueKey<String>(
                          'swipe-deck-category-close',
                        ),
                        customBorder: const CircleBorder(),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          widget.onClose();
                        },
                        child: SizedBox(
                          width: 32,
                          height: 32,
                          child: Center(
                            child: PhosphorIcon(
                              PhosphorIcons.x(PhosphorIconsStyle.bold),
                              size: 15,
                              color: BeenHereColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: GridView.count(
                  key: const ValueKey<String>('swipe-deck-category-grid'),
                  crossAxisCount: 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.55,
                  padding: EdgeInsets.zero,
                  physics: const BouncingScrollPhysics(),
                  children: cards,
                ),
              ),
              Container(
                padding: const EdgeInsets.only(top: 8),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: BeenHereColors.outlineVariant),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: OutlinedButton(
                        key: const ValueKey<String>(
                          'swipe-deck-category-clear',
                        ),
                        onPressed: _selectAll,
                        style: OutlinedButton.styleFrom(
                          backgroundColor: BeenHereColors.surfaceContainerHigh,
                          foregroundColor: BeenHereColors.onSurface,
                          side: BorderSide(
                            color: BeenHereColors.outlineVariant,
                          ),
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text(
                          'Temizle',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: FilledButton(
                        key: const ValueKey<String>(
                          'swipe-deck-category-apply',
                        ),
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          widget.onApply(Set<DeckPlaceCategory>.of(_draft));
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: BeenHereColors.primaryContainer,
                          foregroundColor: BeenHereColors.onPrimaryContainer,
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: Text(
                          isAll ? 'Uygula (Tümü)' : 'Uygula ($count)',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DiscoveryDeckBatchOverlay extends StatelessWidget {
  const DiscoveryDeckBatchOverlay({
    super.key,
    required this.viewModel,
    required this.showSelected,
    required this.onTabChanged,
    required this.onClose,
  });

  final RouteBuilderViewModel viewModel;
  final bool showSelected;
  final ValueChanged<bool> onTabChanged;
  final VoidCallback onClose;

  Widget _tab(String label, bool isActive, VoidCallback onTap, String key) {
    return GestureDetector(
      key: ValueKey<String>(key),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isActive ? BeenHereColors.primaryCompass : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: isActive ? _onAccent : BeenHereColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _miniCard(SwipeDeckPlaceItem place, {required bool isSelected}) {
    final accent = BeenHereColors.primaryCompass;
    return Container(
      key: ValueKey<String>(
        '${isSelected ? 'batch-selected' : 'batch-unadded'}-${place.id}',
      ),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: BeenHereColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected
              ? accent.withValues(alpha: 0.4)
              : BeenHereColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                _placePhoto(_firstPhoto(place)),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      stops: const [0.0, 0.5],
                      colors: [
                        _scrim.withValues(alpha: 0.8),
                        _scrim.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Semantics(
                    button: true,
                    label: isSelected
                        ? '${place.name} seçimden kaldır'
                        : '${place.name} rotaya ekle',
                    child: GestureDetector(
                      key: ValueKey<String>(
                        isSelected
                            ? 'selected-remove-${place.id}'
                            : 'dismissed-to-selected-${place.id}',
                      ),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (isSelected) {
                          viewModel.moveSelectedPlaceToDismissed(place);
                        } else {
                          viewModel.moveDismissedPlaceToSelected(place);
                        }
                      },
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? _scrim.withValues(alpha: 0.75)
                              : accent,
                          shape: BoxShape.circle,
                          border: isSelected
                              ? Border.all(
                                  color: Colors.white.withValues(alpha: 0.25),
                                )
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: PhosphorIcon(
                          isSelected
                              ? PhosphorIcons.x(PhosphorIconsStyle.bold)
                              : PhosphorIcons.mapPin(PhosphorIconsStyle.bold),
                          size: 13,
                          color: isSelected ? Colors.white : _onAccent,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  place.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: BeenHereColors.textPrimary,
                  ),
                ),
                Text(
                  place.cityName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: BeenHereColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = viewModel.selectedDeckPlaces;
    final dismissed = viewModel.dismissedDeckPlaces;
    final places = showSelected ? selected : dismissed;

    // v9: seçki artık katman değil, kartın arka yüzünde açılır.
    return Container(
      key: const ValueKey<String>('swipe-deck-batch-overlay'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: BeenHereColors.background,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: BeenHereColors.borderSubtle),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                   child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: BeenHereColors.surface.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: BeenHereColors.borderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _tab(
                          'Seçilenler (${selected.length})',
                          showSelected,
                          () => onTabChanged(true),
                          'swipe-deck-batch-tab-selected',
                        ),
                        _tab(
                          'Seçilmeyenler (${dismissed.length})',
                          !showSelected,
                          () => onTabChanged(false),
                          'swipe-deck-batch-tab-unadded',
                        ),
                      ],
                    ),
                    ),
                    ),
                   ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    label: 'Kartın ön yüzüne dön',
                    child: Material(
                      color: BeenHereColors.surfaceContainerHigh,
                      shape: CircleBorder(
                        side: BorderSide(color: BeenHereColors.outlineVariant),
                      ),
                      child: InkWell(
                        key: const ValueKey<String>('swipe-deck-batch-close'),
                        customBorder: const CircleBorder(),
                        onTap: onClose,
                        child: SizedBox(
                          width: 36,
                          height: 36,
                          child: Center(
                            child: PhosphorIcon(
                              PhosphorIcons.arrowsClockwise(
                                PhosphorIconsStyle.bold,
                              ),
                              size: 17,
                              color: BeenHereColors.onSurface,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: places.isEmpty
                    ? Center(
                        child: Text(
                          showSelected
                              ? 'Henüz rotaya eklenen mekan yok.'
                              : 'Henüz pas geçilen mekan yok.',
                          key: const ValueKey<String>('swipe-deck-batch-empty'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: BeenHereColors.textSecondary,
                          ),
                        ),
                      )
                    : GridView.builder(
                        physics: const BouncingScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                              childAspectRatio: 1.0,
                            ),
                        itemCount: places.length,
                        itemBuilder: (_, i) =>
                            _miniCard(places[i], isSelected: showSelected),
                      ),
              ),
            ],
          ),
    );
  }
}

// -----------------------------------------------------------------------------
// ARKA YÜZ: MEKAN DETAYI
// -----------------------------------------------------------------------------

/// Gezgin Notları için statik örnek veri (backend bağlantısı henüz yok).
const List<({String author, String ago, String text})> _staticTravelerNotes = [
  (
    author: 'Selin K.',
    ago: '2 gün önce',
    text:
        'Akşam 18:00 sonrası kalabalık azalıyor; en iyi fotoğraflar için o saatleri tercih edin.',
  ),
  (
    author: 'Mert A.',
    ago: '1 hafta önce',
    text:
        'Biletleri kapıda beklememek için önceden almakta fayda var. Girişteki alan fotoğraf için en güzel nokta.',
  ),
  (
    author: 'Ece T.',
    ago: '2 hafta önce',
    text:
        'Çantaları girişteki ücretsiz dolaplara bırakabiliyorsunuz; tüm alan yaklaşık 2 saatte rahatça geziliyor.',
  ),
];

class DiscoveryDeckBackFace extends StatefulWidget {
  const DiscoveryDeckBackFace({
    super.key,
    required this.viewModel,
    required this.place,
    required this.onFlipToFront,
    required this.onSkip,
    required this.onAdd,
  });

  final RouteBuilderViewModel viewModel;
  final SwipeDeckPlaceItem place;
  final VoidCallback onFlipToFront;
  final VoidCallback onSkip;
  final VoidCallback onAdd;

  @override
  State<DiscoveryDeckBackFace> createState() => _DiscoveryDeckBackFaceState();
}

class _DiscoveryDeckBackFaceState extends State<DiscoveryDeckBackFace> {
  bool _summaryExpanded = true;
  bool _hoursExpanded = false;
  PageController _heroController = PageController();
  int _photoIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadOverview();
  }

  @override
  void dispose() {
    _heroController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant DiscoveryDeckBackFace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.place.id != widget.place.id) {
      _summaryExpanded = true;
      _hoursExpanded = false;
      _photoIndex = 0;
      _heroController.dispose();
      _heroController = PageController();
      _loadOverview();
    }
  }

  void _loadOverview() {
    if (!widget.viewModel.isPlaceAiOverviewRemoteEnabled) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(widget.viewModel.loadPlaceAiOverview(widget.place.id));
      // Kapak galerisi: mekanın 3'ten az fotoğrafı varsa backend'deki
      // kayıtlı fotoğraflar (Commons / gezgin) yüklenir.
      if (widget.place.detail.gallery.length < 3) {
        unawaited(widget.viewModel.loadPlaceGallery(widget.place.id));
      }
    });
  }

  /// Öncelik sırasıyla özet gövdesi üretir:
  /// 1) Özet yükleniyorsa -> yalnızca yükleniyor satırı
  /// 2) Uzak özet başarılıysa (`overview.hasContent`) -> yalnızca o
  /// 3) Aksi halde -> `short_summary` (+ hata varsa 'Tekrar Dene' çubuğu)
  Widget _buildSummaryBody() {
    final vm = widget.viewModel;
    final place = widget.place;
    final isRemote = vm.isPlaceAiOverviewRemoteEnabled;
    final isLoading = vm.isLoadingAiOverviewForPlace(place.id);
    final PlaceAiOverview? overview = vm.aiOverviewForPlace(place.id);
    final String? error = vm.aiOverviewErrorForPlace(place.id);
    final bool isPendingInitialLoad =
        isRemote && overview == null && error == null;
    final bodyStyle = TextStyle(
      fontSize: 13.5,
      height: 1.55,
      color: BeenHereColors.textSecondary,
    );

    if (isRemote && (isLoading || isPendingInitialLoad)) {
      return Row(
        key: const ValueKey<String>('swipe-card-place-ai-overview-loading'),
        children: [
          SizedBox(
            width: 15,
            height: 15,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: BeenHereColors.primaryCompass,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Mekan özeti hazırlanıyor...', style: bodyStyle),
          ),
        ],
      );
    }

    if (isRemote && overview != null && overview.hasContent) {
      return Column(
        key: const ValueKey<String>('swipe-card-place-ai-overview-section'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (overview.summary.isNotEmpty)
            Text(
              overview.summary,
              key: const ValueKey<String>(
                'swipe-card-place-ai-overview-summary',
              ),
              style: bodyStyle,
            ),
          if (overview.sectionTitle.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              overview.sectionTitle,
              key: const ValueKey<String>(
                'swipe-card-place-ai-overview-section-title',
              ),
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: BeenHereColors.textPrimary,
              ),
            ),
          ],
          if (overview.bullets.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (int i = 0; i < overview.bullets.length; i++)
              Padding(
                padding: EdgeInsets.only(
                  bottom: i < overview.bullets.length - 1 ? 8 : 0,
                ),
                child: _buildBulletRow(overview.bullets[i], i),
              ),
          ],
          if (overview.sources.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final source in overview.sources) _buildSourceChip(source),
              ],
            ),
          ],
        ],
      );
    }

    final Widget? retryBar = (isRemote && error != null)
        ? Container(
            key: const ValueKey<String>(
              'swipe-card-place-ai-overview-retry-bar',
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: BeenHereColors.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: BeenHereColors.borderSubtle),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Mekan özeti yüklenemedi',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: BeenHereColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  key: const ValueKey<String>(
                    'swipe-card-place-ai-overview-retry',
                  ),
                  borderRadius: BorderRadius.circular(999),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    unawaited(
                      vm.loadPlaceAiOverview(place.id, forceRefresh: true),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: BeenHereColors.primaryCompass.withValues(
                          alpha: 0.45,
                        ),
                      ),
                    ),
                    child: Text(
                      'Tekrar Dene',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: BeenHereColors.primaryCompass,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          )
        : null;

    if (place.hasShortSummary) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            place.shortSummary!.trim(),
            key: const ValueKey<String>('swipe-card-place-summary-full-text'),
            style: bodyStyle,
          ),
          if (retryBar != null) ...[const SizedBox(height: 12), retryBar],
        ],
      );
    }
    if (retryBar != null) return retryBar;
    if (place.hasAiOverviewSummary) {
      return Text(
        place.aiOverviewSummary!.trim(),
        key: const ValueKey<String>('swipe-card-place-ai-overview-summary'),
        style: bodyStyle,
      );
    }
    return Text(
      'Bu mekan için henüz özet bilgisi bulunmuyor.',
      key: const ValueKey<String>('swipe-card-place-summary-empty'),
      style: bodyStyle,
    );
  }

  Widget _buildBulletRow(PlaceAiOverviewBullet bullet, int index) {
    return Text.rich(
      TextSpan(
        style: TextStyle(
          fontSize: 13.5,
          height: 1.48,
          color: BeenHereColors.textPrimary,
        ),
        children: [
          TextSpan(
            text: '• ',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: BeenHereColors.primaryCompass,
            ),
          ),
          if (bullet.title.isNotEmpty)
            TextSpan(
              text: bullet.text.isNotEmpty ? '${bullet.title}: ' : bullet.title,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          if (bullet.text.isNotEmpty) TextSpan(text: bullet.text),
        ],
      ),
      key: ValueKey<String>('swipe-card-place-ai-overview-bullet-$index'),
    );
  }

  Widget _buildSourceChip(PlaceAiOverviewSource source) {
    final label = source.title.isNotEmpty ? source.title : source.url;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 240),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
        decoration: BoxDecoration(
          color: BeenHereColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: BeenHereColors.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PhosphorIcon(
              PhosphorIcons.linkSimple(PhosphorIconsStyle.bold),
              size: 11.5,
              color: BeenHereColors.textSecondary,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: BeenHereColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Yalnızca koordinatla harita uygulaması seçtirir (Google, Apple, Yandex).
  Future<void> _openInMaps(PlaceDetailInfo detail) async {
    if (!detail.hasCoordinates) return;
    await showMapAppPickerSheet(
      context,
      latitude: detail.latitude!,
      longitude: detail.longitude!,
    );
  }

  Widget _headerChip({required Widget child, Key? key}) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: BeenHereColors.surface.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: BeenHereColors.borderSubtle),
      ),
      child: child,
    );
  }

  /// Tasarımdaki büyük kapak alanı: kaydırılabilir fotoğraf galerisi,
  /// sağ üstte çevirme butonu, altta kategori/puan, nokta göstergesi,
  /// mekan adı ve konum satırı.
  /// Görünen kapak fotoğrafı Commons'tansa atıf bilgisi (yazar · lisans).
  PlaceGalleryPhoto? _currentPhotoCredit(List<PlaceGalleryPhoto> photos) {
    if (photos.isEmpty) return null;
    final photo = photos[_photoIndex.clamp(0, photos.length - 1)];
    return photo.isCommons && photo.creditLabel != null ? photo : null;
  }

  Widget _buildHeader(PlaceDetailInfo detail, List<PlaceGalleryPhoto> photos) {
    final place = widget.place;
    final bg = BeenHereColors.background;
    final isDark = BeenHereThemeController.instance.isDark;
    final area = [
      detail.district,
      place.cityName,
    ].where((p) => p.trim().isNotEmpty).toSet().join(', ');
    final joinedLocation = [
      area,
      place.countryName,
    ].where((p) => p.trim().isNotEmpty).join(' · ');
    final location = joinedLocation.isEmpty
        ? PlaceDataLabels.undefinedLocation
        : joinedLocation;
    final textColor = BeenHereColors.onSurface;

    return SizedBox(
      key: const ValueKey<String>('place-detail-hero'),
      height: 224,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (photos.length > 1)
            PageView.builder(
              key: const ValueKey<String>('place-detail-hero-pager'),
              controller: _heroController,
              itemCount: photos.length,
              onPageChanged: (index) => setState(() => _photoIndex = index),
              itemBuilder: (_, index) => _placePhoto(photos[index].url),
            )
          else
            _placePhoto(photos.isNotEmpty ? photos.first.url : null),
          if (_currentPhotoCredit(photos) case final credit?)
            Positioned(
              top: 18,
              left: 20,
              right: 64,
              child: Align(
                alignment: Alignment.centerLeft,
                child: GestureDetector(
                  onTap: credit.sourceUrl == null
                      ? null
                      : () => openAttributionLink(credit.sourceUrl!),
                  child: _headerChip(
                    key: const ValueKey<String>('place-detail-photo-credit'),
                    child: Text(
                      credit.creditLabel!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: BeenHereColors.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (photos.isEmpty)
            Positioned(
              top: 18,
              left: 20,
              child: _headerChip(
                key: const ValueKey<String>('place-detail-no-photo'),
                child: Text(
                  PlaceDataLabels.noPhoto,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: BeenHereColors.onSurface,
                  ),
                ),
              ),
            ),
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.45, 1],
                  // Açık temada fotoğraf zemin rengiyle yıkanır ki koyu metin
                  // okunsun; koyu temada tasarımdaki karartma kullanılır.
                  colors: isDark
                      ? [
                          _scrim.withValues(alpha: 0.65),
                          _scrim.withValues(alpha: 0.2),
                          bg,
                        ]
                      : [
                          bg.withValues(alpha: 0.25),
                          bg.withValues(alpha: 0.35),
                          bg,
                        ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 14,
            right: 16,
            child: Semantics(
              button: true,
              label: 'Kartın ön yüzüne dön',
              child: Material(
                color: isDark ? _glassFill : bg.withValues(alpha: 0.9),
                shape: CircleBorder(
                  side: BorderSide(color: textColor.withValues(alpha: 0.15)),
                ),
                child: InkWell(
                  key: const ValueKey<String>('swipe-card-flip-to-front'),
                  customBorder: const CircleBorder(),
                  onTap: widget.onFlipToFront,
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Center(
                      child: PhosphorIcon(
                        PhosphorIcons.arrowsClockwise(PhosphorIconsStyle.bold),
                        size: 17,
                        color: textColor,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (detail.categoryLabel != null)
                            _headerChip(
                              key: const ValueKey<String>(
                                'place-detail-category',
                              ),
                              child: Text(
                                detail.categoryLabel!,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                            ),
                          _headerChip(
                              key: const ValueKey<String>(
                                'place-detail-rating',
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  PhosphorIcon(
                                    PhosphorIcons.star(PhosphorIconsStyle.fill),
                                    size: 12,
                                    color: const Color(0xFFFBBF24),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    detail.hasRating
                                        ? detail.rating!.toStringAsFixed(1)
                                        : 'Puan: ${PlaceDataLabels.noData}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: textColor,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (photos.length > 1) ...[
                      const SizedBox(width: 8),
                      Row(
                        key: const ValueKey<String>('place-detail-photo-dots'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int i = 0; i < photos.length && i < 8; i++)
                            GestureDetector(
                              onTap: () => _heroController.animateToPage(
                                i,
                                duration: const Duration(milliseconds: 260),
                                curve: Curves.easeOut,
                              ),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                margin: const EdgeInsets.only(left: 6),
                                width: i == _photoIndex ? 16 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(999),
                                  color: i == _photoIndex
                                      ? BeenHereColors.primary
                                      : textColor.withValues(alpha: 0.4),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  place.name,
                  key: const ValueKey<String>('swipe-card-back-title'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 24,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                if (location.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    location,
                    key: const ValueKey<String>('place-detail-hero-location'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: textColor.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Tasarımdaki "Ziyaret özeti" şeridi: Ort. Süre | Kapanış | Durum.
  /// Kapanış ve Durum yalnızca saat verisi varsa gösterilir.
  Widget _buildMetricsStrip(PlaceDetailInfo detail, DateTime nowUtc) {
    final closing = detail.todayClosingLabel(nowUtc);
    final isOpen = detail.isOpenAt(nowUtc);
    final cells = <Widget>[
      _metricCell(
        key: 'duration',
        label: 'Ort. Süre',
        leading: PhosphorIcon(
          PhosphorIcons.clock(PhosphorIconsStyle.regular),
          size: 14,
          color: BeenHereColors.primary,
        ),
        value: RouteBuilderViewModel.formatDurationTr(
          widget.place.estimatedDurationMinutes,
        ),
      ),
      _metricCell(
          key: 'closing',
          label: closing == 'Kapalı' ? 'Bugün' : 'Kapanış',
          leading: PhosphorIcon(
            PhosphorIcons.doorOpen(PhosphorIconsStyle.regular),
            size: 14,
            color: BeenHereColors.primary,
          ),
          value: closing ?? PlaceDataLabels.noData,
        ),
      _metricCell(
          key: 'status',
          label: 'Durum',
          leading: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isOpen == null
                  ? BeenHereColors.outlineVariant
                  : (isOpen ? BeenHereColors.primary : BeenHereColors.error),
            ),
          ),
          value: isOpen == null
              ? PlaceDataLabels.noData
              : (isOpen ? 'Şu An Açık' : 'Şu An Kapalı'),
          valueKey: const ValueKey<String>('place-detail-open-status'),
          valueColor: isOpen == null
              ? BeenHereColors.onSurfaceVariant
              : (isOpen ? BeenHereColors.primary : BeenHereColors.error),
        ),
    ];
    return Container(
      key: const ValueKey<String>('place-detail-metrics'),
      decoration: BoxDecoration(
        color: BeenHereColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BeenHereColors.outlineVariant),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (int i = 0; i < cells.length; i++) ...[
              if (i > 0)
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: BeenHereColors.outlineVariant,
                ),
              Expanded(child: cells[i]),
            ],
          ],
        ),
      ),
    );
  }

  Widget _metricCell({
    required String key,
    required String label,
    required Widget leading,
    required String value,
    Key? valueKey,
    Color? valueColor,
  }) {
    return Padding(
      key: ValueKey<String>('place-detail-stat-$key'),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              leading,
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: BeenHereColors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              key: valueKey,
              maxLines: 1,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: valueColor ?? BeenHereColors.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Açılır/kapanır kart başlığı (Mekan Özeti, Çalışma Saatleri).
  Widget _chevron(bool expanded) {
    return AnimatedRotation(
      turns: expanded ? 0.5 : 0,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      child: PhosphorIcon(
        PhosphorIcons.caretDown(PhosphorIconsStyle.bold),
        size: 16,
        color: BeenHereColors.onSurfaceVariant,
      ),
    );
  }

  Widget _collapsible(bool expanded, Widget child) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: expanded ? child : const SizedBox(width: double.infinity),
    );
  }

  /// "Mekan Özeti" kartı: başlığa dokununca özet + öne çıkanlar açılır.
  Widget _buildOverviewCard(PlaceDetailInfo detail) {
    return Container(
      key: const ValueKey<String>('place-detail-overview-card'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: BeenHereColors.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BeenHereColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: const ValueKey<String>('place-detail-overview-toggle'),
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _summaryExpanded = !_summaryExpanded);
              },
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    PhosphorIcon(
                      PhosphorIcons.sparkle(PhosphorIconsStyle.fill),
                      size: 16,
                      color: BeenHereColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Mekan Özeti',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: BeenHereColors.onSurface,
                        ),
                      ),
                    ),
                    _chevron(_summaryExpanded),
                  ],
                ),
              ),
            ),
          ),
          _collapsible(
            _summaryExpanded,
            Container(
              key: const ValueKey<String>('place-detail-overview-panel'),
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: BeenHereColors.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSummaryBody(),
                  if (detail.vibes.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      key: const ValueKey<String>('place-detail-vibes'),
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final vibe in detail.vibes.take(4))
                          PlaceDetailPill(
                            label: vibe,
                            foreground: BeenHereColors.onSurface,
                            background: BeenHereColors.surfaceContainerLow,
                            borderColor: BeenHereColors.outlineVariant,
                            leading: PhosphorIcon(
                              PhosphorIcons.sparkle(PhosphorIconsStyle.regular),
                              size: 12,
                              color: BeenHereColors.primary,
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "Gezgin Notları": şimdilik tasarımdaki gibi statik örnek notlar.
  /// TODO(backend): mekan notları uç noktası gelince gerçek veriye bağlanacak.
  Widget _buildTravelerNotes() {
    const notes = _staticTravelerNotes;
    return Column(
      key: const ValueKey<String>('place-detail-traveler-notes'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            PhosphorIcon(
              PhosphorIcons.notePencil(PhosphorIconsStyle.regular),
              size: 17,
              color: BeenHereColors.primary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Gezgin Notları',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: BeenHereColors.onSurface,
                ),
              ),
            ),
            Text(
              '${notes.length} not',
              style: TextStyle(
                fontSize: 12,
                color: BeenHereColors.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (int i = 0; i < notes.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: BeenHereColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BeenHereColors.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: BeenHereColors.primaryContainer,
                      ),
                      child: Text(
                        notes[i].author.characters.first,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: BeenHereColors.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        notes[i].author,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: BeenHereColors.onSurface,
                        ),
                      ),
                    ),
                    Text(
                      notes[i].ago,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: BeenHereColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  notes[i].text,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: BeenHereColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAddressAndHours(PlaceDetailInfo detail, DateTime nowUtc) {
    final hoursSummary = detail.openingHoursSummary(nowUtc);
    final hourGroups = detail.groupedOpeningHours();
    final place = widget.place;
    final joinedSubline = [
      detail.district,
      place.cityName,
    ].where((part) => part.trim().isNotEmpty).toSet().join(' · ');
    final subline = joinedSubline.isEmpty
        ? PlaceDataLabels.undefinedLocation
        : joinedSubline;
    final iconColor = BeenHereColors.primary;
    final rows = <Widget>[
      Padding(
          key: const ValueKey<String>('place-detail-address'),
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              PhosphorIcon(
                PhosphorIcons.mapPin(PhosphorIconsStyle.fill),
                size: 18,
                color: iconColor,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      detail.address ?? 'Adres: ${PlaceDataLabels.noData}',
                      key: const ValueKey<String>('place-detail-address-text'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: BeenHereColors.onSurface,
                      ),
                    ),
                    if (subline.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        subline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: BeenHereColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (!detail.hasCoordinates)
                Text(
                  'Konum yok',
                  key: const ValueKey<String>('place-detail-no-location'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: BeenHereColors.onSurfaceVariant,
                  ),
                )
              else
              Material(
                color: BeenHereColors.surfaceContainerHigh,
                shape: StadiumBorder(
                  side: BorderSide(color: BeenHereColors.outlineVariant),
                ),
                child: InkWell(
                  key: const ValueKey<String>('place-detail-open-map'),
                  customBorder: const StadiumBorder(),
                  onTap: () => _openInMaps(detail),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Text(
                      'Haritada Gör',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: BeenHereColors.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      Column(
          key: const ValueKey<String>('place-detail-opening-hours'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: const ValueKey<String>('place-detail-hours-toggle'),
                onTap: hourGroups.isEmpty
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        setState(() => _hoursExpanded = !_hoursExpanded);
                      },
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      PhosphorIcon(
                        PhosphorIcons.calendarBlank(PhosphorIconsStyle.regular),
                        size: 18,
                        color: iconColor,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Çalışma Saatleri',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: BeenHereColors.onSurface,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              hoursSummary ?? PlaceDataLabels.noData,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: BeenHereColors.onSurfaceVariant,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (hourGroups.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        _chevron(_hoursExpanded),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (hourGroups.isNotEmpty)
              _collapsible(
                _hoursExpanded,
                Container(
                  key: const ValueKey<String>('place-detail-hours-panel'),
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: BeenHereColors.outlineVariant.withValues(
                          alpha: 0.6,
                        ),
                      ),
                    ),
                  ),
                  child: Column(
                    children: [
                      for (int i = 0; i < hourGroups.length; i++)
                        Padding(
                          padding: EdgeInsets.only(top: i > 0 ? 6 : 0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  hourGroups[i].days,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: BeenHereColors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                hourGroups[i].hours,
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: BeenHereColors.onSurface,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: BeenHereColors.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BeenHereColors.outlineVariant),
      ),
      child: Column(
        children: [
          for (int i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                color: BeenHereColors.outlineVariant,
              ),
            rows[i],
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final detail = place.detail;
    final nowUtc = DateTime.now().toUtc();
    final List<PlaceGalleryPhoto> basePhotos = detail.gallery.isNotEmpty
        ? detail.gallery
        : place.photoUrls
              .map((url) => PlaceGalleryPhoto(url: url))
              .toList(growable: false);
    const gap = SizedBox(height: 20);

    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final isAlreadyAdded = widget.viewModel.selectedDeckPlaces.any(
          (selected) => selected.id == place.id,
        );
        final remoteGallery = widget.viewModel.galleryForPlace(place.id);
        final photos =
            remoteGallery != null && remoteGallery.length > basePhotos.length
            ? remoteGallery
            : basePhotos;
        return Container(
          key: const ValueKey<String>('swipe-card-back-face'),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: BeenHereColors.background,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: BeenHereColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  key: const ValueKey<String>('swipe-card-back-scroll'),
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Kapak alanı tasarımdaki gibi içerikle birlikte kayar.
                      _buildHeader(detail, photos),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildMetricsStrip(detail, nowUtc),
                            gap,
                            _buildOverviewCard(detail),
                            gap,
                            _buildAddressAndHours(detail, nowUtc),
                            gap,
                            _buildTravelerNotes(),
                            if (detail.isOsmSource) ...[
                              const SizedBox(height: 12),
                              const OsmAttributionNote(),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: BeenHereColors.borderSubtle),
                  ),
                ),
                child: PlaceDetailBottomActions(
                  onSkip: widget.onSkip,
                  onAdd: widget.onAdd,
                  isAlreadyAdded: isAlreadyAdded,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
