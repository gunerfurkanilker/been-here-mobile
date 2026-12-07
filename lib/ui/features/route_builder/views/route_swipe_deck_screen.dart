import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../domain/models/place_discovery_models.dart';
import '../../../core/theme/been_here_theme.dart';
import '../view_models/route_builder_view_model.dart';
import 'genie_effect_painter.dart';
import 'place_detail_sheet_sections.dart';
import 'route_day_planning_view.dart';
import 'route_parameters_selectors.dart';
import 'route_requirements_view.dart';

export 'genie_effect_painter.dart';

/// 3 Aşamalı Rota Oluşturma Akışı (`Mekanlar` → `Planlama` → `Gereksinimler`):
/// 1) Wireframe 1: 3'lü Rota Kurgulama Modu Seçim Ekranı (Özgün Rota, Gezgin Rotaları, Özel Turlar)
/// 2) Aşama 1 (`Mekanlar`): İnteraktif Swipe & Pick (Mekan Kaydırma) Ekranı
/// 3) Aşama 2 (`Planlama`): Günlük / Esnek Rota Planlama & Seyahat Parametreleri Ekranı
/// 4) Aşama 3 (`Gereksinimler`): Konaklama, Ulaşım & Kişiye Özel Evraklar Ekranı
/// 5) İstisna Kuralı: Özel Turlar (Tur Şirketleri) Özel Yönlendirme Ekranı
class RouteSwipeDeckScreen extends StatelessWidget {
  const RouteSwipeDeckScreen({
    super.key,
    required this.viewModel,
    this.onBackToParameters,
    this.onPickDocumentFile,
  });

  final RouteBuilderViewModel viewModel;
  final VoidCallback? onBackToParameters;
  final Future<PickedRouteDocumentFile?> Function()? onPickDocumentFile;

  void _handleBackToParameters(BuildContext context) {
    HapticFeedback.lightImpact();
    if (onBackToParameters != null) {
      onBackToParameters!();
      return;
    }
    if (viewModel.isRouteCreationFlowActive) {
      viewModel.exitRouteCreationFlow();
      return;
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        return ColoredBox(
          color: BeenHereColors.background,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: switch (viewModel.creationStage) {
              RouteCreationStage.modeSelection => _RouteModeSelectionStageView(
                  key: const ValueKey<String>('route-mode-selection-view'),
                  viewModel: viewModel,
                  onBackToParameters: () => _handleBackToParameters(context),
                ),
              RouteCreationStage.swipeDeck => _RouteSwipeDeckStageView(
                  key: const ValueKey<String>('swipe-deck-stage-view'),
                  viewModel: viewModel,
                ),
              RouteCreationStage.dayPlanning => RouteDayPlanningView(
                  key: const ValueKey<String>('route-day-planning-view'),
                  viewModel: viewModel,
                ),
              RouteCreationStage.requirements => RouteRequirementsView(
                  key: const ValueKey<String>('route-requirements-stage'),
                  viewModel: viewModel,
                  onPickDocumentFile: onPickDocumentFile,
                ),
              RouteCreationStage.privateToursRedirect =>
                _PrivateToursRedirectStageView(
                  key: const ValueKey<String>('private-tours-redirect-view'),
                  viewModel: viewModel,
                ),
            },
          ),
        );
      },
    );
  }
}

// =============================================================================
// AŞAMA 1 (WIREFRAME 1): 3'LÜ ROTA KURGULAMA MODU SEÇİM EKRANI
// =============================================================================
class _RouteModeSelectionStageView extends StatelessWidget {
  const _RouteModeSelectionStageView({
    super.key,
    required this.viewModel,
    required this.onBackToParameters,
  });

  final RouteBuilderViewModel viewModel;
  final VoidCallback onBackToParameters;

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final bottomPad = bottomSafe > 0 ? bottomSafe + 8.0 : 14.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, bottomPad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Üst Bilgi ve Parametrelere Dönüş Çubuğu
          Row(
            children: [
              Material(
                color: BeenHereColors.surface,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  key: const ValueKey<String>(
                    'swipe-deck-back-to-params-button',
                  ),
                  onTap: onBackToParameters,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: BeenHereColors.borderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PhosphorIcon(
                          PhosphorIcons.arrowLeft(PhosphorIconsStyle.bold),
                          size: 15,
                          color: BeenHereColors.textPrimary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Parametreler',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: BeenHereColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: BeenHereColors.surface.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: BeenHereColors.borderSubtle.withValues(alpha: 0.8),
                    ),
                  ),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${viewModel.totalSelectedCountryCount} Ülke, ${viewModel.totalSelectedCityCount} Şehir • ${viewModel.totalTravelersCount} Kişi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: BeenHereColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Wireframe 1: Alt alta 3 büyük yuvarlatılmış seçim kartı
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final cards = <Widget>[
                  _ModeSelectionBannerCard(
                    cardKey: const ValueKey<String>('route-mode-card-original'),
                    title: 'Özgün Rota',
                    subtitle: 'Bağımsız olarak kendi rotanızı oluşturun',
                    icon: PhosphorIcons.compass(PhosphorIconsStyle.duotone),
                    accentColor: BeenHereColors.verifiedEmerald,
                    gradientColors: const <Color>[
                      Color(0xFF0A2E24),
                      Color(0xFF091722),
                    ],
                    onTap: () {
                      HapticFeedback.selectionClick();
                      viewModel.openOriginalRouteSwipeDeck();
                    },
                  ),
                  _ModeSelectionBannerCard(
                    cardKey: const ValueKey<String>('route-mode-card-traveler'),
                    title: 'Gezgin Rotaları',
                    subtitle:
                        'Yerli ve global gezginlerin deneyimlerinden faydalanın',
                    icon: PhosphorIcons.footprints(PhosphorIconsStyle.duotone),
                    accentColor: BeenHereColors.primaryCompass,
                    gradientColors: const <Color>[
                      Color(0xFF2B161E),
                      Color(0xFF101826),
                    ],
                    onTap: () {
                      HapticFeedback.selectionClick();
                      viewModel.openTravelerRoutesSwipeDeck();
                    },
                  ),
                  _ModeSelectionBannerCard(
                    cardKey: const ValueKey<String>(
                      'route-mode-card-private-tours',
                    ),
                    title: 'Özel Turlar',
                    subtitle:
                        'Tur şirketlerinin düzenlediği seyahat rotalarını keşfedin',
                    icon: PhosphorIcons.suitcaseRolling(
                      PhosphorIconsStyle.duotone,
                    ),
                    accentColor: BeenHereColors.goldLeague,
                    gradientColors: const <Color>[
                      Color(0xFF282110),
                      Color(0xFF0E1622),
                    ],
                    onTap: () {
                      HapticFeedback.selectionClick();
                      viewModel.openPrivateToursRedirect();
                    },
                  ),
                ];

                if (constraints.maxHeight < 380) {
                  return ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: cards.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, index) => SizedBox(
                      height: 125,
                      child: cards[index],
                    ),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: cards[0]),
                    const SizedBox(height: 14),
                    Expanded(child: cards[1]),
                    const SizedBox(height: 14),
                    Expanded(child: cards[2]),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeSelectionBannerCard extends StatelessWidget {
  const _ModeSelectionBannerCard({
    required this.cardKey,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.gradientColors,
    required this.onTap,
  });

  final Key cardKey;
  final String title;
  final String subtitle;
  final PhosphorIconData icon;
  final Color accentColor;
  final List<Color> gradientColors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        key: cardKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: gradientColors,
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.24),
              width: 1.15,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.26),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Sağ üst dekoratif pusula/mod ikonu
              Positioned(
                top: 16,
                right: 18,
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: accentColor.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Center(
                    child: PhosphorIcon(
                      icon,
                      size: 22,
                      color: accentColor,
                    ),
                  ),
                ),
              ),

              // Wireframe 1 ile birebir: Sol alt hizalı Başlık + Alt Başlık
              Positioned(
                left: 20,
                right: 20,
                bottom: 18,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.84),
                        height: 1.3,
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

// =============================================================================
// İSTİSNA EKRANI: ÖZEL TURLAR (TUR ŞİRKETLERİ) ÖZEL YÖNLENDİRME GÖRÜNÜMÜ
// =============================================================================
class _PrivateToursRedirectStageView extends StatelessWidget {
  const _PrivateToursRedirectStageView({
    super.key,
    required this.viewModel,
  });

  final RouteBuilderViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final bottomPad = bottomSafe > 0 ? bottomSafe + 8.0 : 14.0;
    final packages = RouteBuilderViewModel.corporateTourPackagesCatalog;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, bottomPad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Üst Bar
          Row(
            children: [
              Material(
                color: BeenHereColors.surface,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  key: const ValueKey<String>(
                    'private-tours-back-to-modes-button',
                  ),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    viewModel.switchFromPrivateToursToSwipeDeck();
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: BeenHereColors.borderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PhosphorIcon(
                          PhosphorIcons.arrowLeft(PhosphorIconsStyle.bold),
                          size: 15,
                          color: BeenHereColors.textPrimary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Mekan Seçimine Dön',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: BeenHereColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Özel Turlar & Tur Şirketleri',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: BeenHereColors.goldLeague,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Bilgilendirme Banner'ı (Wireframe 2 İstisna Kuralı)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: BeenHereColors.goldLeague.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: BeenHereColors.goldLeague.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PhosphorIcon(
                  PhosphorIcons.suitcaseRolling(PhosphorIconsStyle.duotone),
                  size: 22,
                  color: BeenHereColors.goldLeague,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kurumsal Tur Şirketleri Özel Yönlendirmesi',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: BeenHereColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tur şirketlerinin hazır paket rotaları bağımsız mekan kaydırma destesinden ayrı olarak kurumsal tur kataloğunda sunulur.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: BeenHereColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Örnek Kurumsal Tur Paketleri Listesi
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.zero,
              itemCount: packages.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final pkg = packages[index];
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: BeenHereColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: BeenHereColors.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              pkg.title,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: BeenHereColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: BeenHereColors.goldLeague
                                  .withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              pkg.priceLabel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: BeenHereColors.goldLeague,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${pkg.operatorName} • ${pkg.durationLabel} • ${pkg.locationSummary}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: BeenHereColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final item in pkg.highlights)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Row(
                            children: [
                              Icon(
                                Icons.check_circle_outline_rounded,
                                size: 13,
                                color: BeenHereColors.verifiedEmerald,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  item,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: BeenHereColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 10),

          // Özgün Rota / Gezgin Rotaları Swipe Destesine Geçiş Butonu
          SizedBox(
            height: 46,
            child: FilledButton.icon(
              key: const ValueKey<String>(
                'private-tours-switch-to-swipe-button',
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                viewModel.switchFromPrivateToursToSwipeDeck();
              },
              style: FilledButton.styleFrom(
                backgroundColor: BeenHereColors.primaryCompass,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: PhosphorIcon(
                PhosphorIcons.cards(PhosphorIconsStyle.bold),
                size: 17,
              ),
              label: const Text(
                'Özgün Rota & Gezgin Rotalarına Geç',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// AŞAMA 2 (WIREFRAME 2): İNTERAKTİF SWIPE & PICK (MEKAN KAYDIRMA) EKRANI
// =============================================================================
class _RouteSwipeDeckStageView extends StatefulWidget {
  const _RouteSwipeDeckStageView({
    super.key,
    required this.viewModel,
  });

  final RouteBuilderViewModel viewModel;

  @override
  State<_RouteSwipeDeckStageView> createState() =>
      _RouteSwipeDeckStageViewState();
}

class _RouteSwipeDeckStageViewState extends State<_RouteSwipeDeckStageView>
    with TickerProviderStateMixin {
  /// Canlı sürükleme sırasında yarı-damlacık tavanına ulaşılan yatay mesafe (px).
  static const double maxInteractiveGenieDistance = 110.0;

  /// Parmağı bırakmadan önce canlı sürüklemede ulaşılabilecek maksimum zarif
  /// yarı-damlacık ilerlemesi. (Threshold tamamlanınca `0.26 -> 1.0` tam
  /// animasyon hızlıca akar.)
  static const double maxInteractiveGenieProgress = 0.26;

  /// Kaydırma kararının tetiklenmesi için gereken minimum yatay eşik (px).
  static const double swipeTriggerThreshold = 60.0;

  /// Hızlı fırlatma (flick) ile kaydırma kararının tetikleneceği hız eşiği (px/sn).
  static const double swipeVelocityThreshold = 420.0;

  /// Eşik tamamlandığında kartın sağ/sol ortadaki mini desteye seri emilme süresi.
  static const Duration genieSwipeOutDuration = Duration(milliseconds: 185);

  /// Eşik geçilmeden bırakıldığında kartın yumuşakça tam ekrana geri açılma süresi.
  static const Duration genieSnapBackDuration = Duration(milliseconds: 200);

  /// Dikey kaydırma (sonraya bırak / önceki mekana dön) mesafe eşiği (px).
  static const double verticalSwipeTriggerThreshold = 58.0;

  /// Dikey hızlı fırlatma hız eşiği (px/sn).
  static const double verticalSwipeVelocityThreshold = 380.0;

  /// Dikey geçiş çıkış animasyon süresi.
  static const Duration verticalSlideOutDuration = Duration(milliseconds: 165);

  /// Dikey eşik altı geri dönüş animasyon süresi.
  static const Duration verticalSnapBackDuration = Duration(milliseconds: 180);

  /// Masaüstü / trackpad tekerlek scroll debounce süresi.
  static const Duration pointerScrollDebounce = Duration(milliseconds: 340);

  /// Liste sonuna gelinip kategorize edilmemiş mekanlara dönüldüğünde gösterilen
  /// üst mikro bildirim hapının görünürlük süresi.
  static const Duration loopNoticeDisplayDuration = Duration(milliseconds: 2000);

  double _dragOffsetDx = 0.0;
  double _animStartProgress = 0.0;
  int _animDirection = 0;
  String? _lastRenderedPlaceId;

  bool _isDraggingVertically = false;
  bool _isAnimatingVerticalOut = false;
  bool _isAnimatingVerticalSnapBack = false;
  int _verticalSlideDirection = 0; // -1: yukarı (sonraki), +1: aşağı (önceki)
  double _verticalAnimStartDy = 0.0;
  double _verticalAnimTargetDy = 0.0;
  bool _isPointerScrollDebounced = false;
  Timer? _pointerScrollDebounceTimer;
  Timer? _loopNoticeTimer;

  /// Sürükleme ve Genie animasyonlarında `setState()` tetiklemeden 60fps
  /// GPU güncellemeleri yayınlayan hafif durum bildirici.
  late final ValueNotifier<GenieDragSnapshot> _genieDragNotifier;

  /// Dikey scroll / kaydırma (sonraya bırakma) ofsetini `setState()` olmadan
  /// 60fps yayınlayan hafif bildirici.
  late final ValueNotifier<double> _verticalDragOffsetNotifier;

  /// Liste sonundan başa sarıldığında üst ortadaki mikro bildirim görünürlüğü.
  late final ValueNotifier<bool> _showLoopNoticeNotifier;

  late final AnimationController _swipeOutController;
  late final AnimationController _snapBackController;
  late final AnimationController _verticalSlideOutController;
  late final AnimationController _verticalSnapBackController;
  late final AnimationController _incomingCardOpacityController;
  late final Animation<double> _incomingCardOpacity;

  bool get _isHorizontalInteractionActive =>
      _genieDragNotifier.value.isSwiping || _dragOffsetDx.abs() > 2.0;

  bool get _isVerticalInteractionActive =>
      _isDraggingVertically ||
      _isAnimatingVerticalOut ||
      _isAnimatingVerticalSnapBack ||
      _verticalDragOffsetNotifier.value.abs() > 1.0;

  @override
  void initState() {
    super.initState();
    _lastRenderedPlaceId = widget.viewModel.currentDeckPlace?.id;
    _genieDragNotifier = ValueNotifier<GenieDragSnapshot>(
      GenieDragSnapshot.idle,
    );
    _verticalDragOffsetNotifier = ValueNotifier<double>(0.0);
    _showLoopNoticeNotifier = ValueNotifier<bool>(false);

    _swipeOutController = AnimationController(
      vsync: this,
      duration: genieSwipeOutDuration,
    )..addListener(_onSwipeOutTick)
     ..addStatusListener(_onSwipeOutStatusChanged);

    _snapBackController = AnimationController(
      vsync: this,
      duration: genieSnapBackDuration,
    )..addListener(_onSnapBackTick)
     ..addStatusListener(_onSnapBackStatusChanged);

    _verticalSlideOutController = AnimationController(
      vsync: this,
      duration: verticalSlideOutDuration,
    )..addListener(_onVerticalSlideOutTick)
     ..addStatusListener(_onVerticalSlideOutStatusChanged);

    _verticalSnapBackController = AnimationController(
      vsync: this,
      duration: verticalSnapBackDuration,
    )..addListener(_onVerticalSnapBackTick)
     ..addStatusListener(_onVerticalSnapBackStatusChanged);

    // İlk açılışta kart doğrudan 1.0 opasitede görünür;
    // sonraki mekana geçişlerde 0.0 -> 1.0 animasyonu çalışır.
    _incomingCardOpacityController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      value: 1.0,
    );
    _incomingCardOpacity = CurvedAnimation(
      parent: _incomingCardOpacityController,
      curve: Curves.easeOutCubic,
    );

    widget.viewModel.addListener(_onViewModelChanged);
  }

  @override
  void didUpdateWidget(covariant _RouteSwipeDeckStageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel.removeListener(_onViewModelChanged);
      widget.viewModel.addListener(_onViewModelChanged);
      _onViewModelChanged();
    }
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onViewModelChanged);
    _pointerScrollDebounceTimer?.cancel();
    _loopNoticeTimer?.cancel();
    _genieDragNotifier.dispose();
    _verticalDragOffsetNotifier.dispose();
    _showLoopNoticeNotifier.dispose();
    _swipeOutController.dispose();
    _snapBackController.dispose();
    _verticalSlideOutController.dispose();
    _verticalSnapBackController.dispose();
    _incomingCardOpacityController.dispose();
    super.dispose();
  }

  void _triggerLoopNotice() {
    _loopNoticeTimer?.cancel();
    _showLoopNoticeNotifier.value = true;
    _loopNoticeTimer = Timer(loopNoticeDisplayDuration, () {
      if (mounted) {
        _showLoopNoticeNotifier.value = false;
      }
    });
  }

  void _onViewModelChanged() {
    final String? nextId = widget.viewModel.currentDeckPlace?.id;
    if (nextId != _lastRenderedPlaceId) {
      _lastRenderedPlaceId = nextId;
      if (_genieDragNotifier.value.isAnimatingSnapBack) {
        _snapBackController.stop();
        _dragOffsetDx = 0.0;
        _animDirection = 0;
        _genieDragNotifier.value = GenieDragSnapshot.idle;
      }
      if (_isAnimatingVerticalSnapBack) {
        _verticalSnapBackController.stop();
        _isAnimatingVerticalSnapBack = false;
        _verticalDragOffsetNotifier.value = 0.0;
      }
      if (nextId != null) {
        _incomingCardOpacityController.forward(from: 0.0);
      } else {
        _incomingCardOpacityController.value = 1.0;
      }
    }
  }

  void _onSwipeOutTick() {
    if (!mounted || !_genieDragNotifier.value.isAnimatingSwipeOut) return;
    final double t = Curves.easeInCubic.transform(_swipeOutController.value);
    final double nextProgress =
        (_animStartProgress + (1.0 - _animStartProgress) * t).clamp(0.0, 1.0);
    _genieDragNotifier.value = GenieDragSnapshot(
      progress: nextProgress,
      direction: _animDirection,
      isAnimatingSwipeOut: true,
    );
  }

  void _onSwipeOutStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    final int direction = _animDirection;
    _animDirection = 0;
    _dragOffsetDx = 0.0;
    _genieDragNotifier.value = GenieDragSnapshot.idle;

    if (direction > 0) {
      widget.viewModel.swipeCurrentPlaceRight();
    } else if (direction < 0) {
      widget.viewModel.swipeCurrentPlaceLeft();
    }
    if (widget.viewModel.didJustLoopUncategorized) {
      _triggerLoopNotice();
    }
  }

  void _onSnapBackTick() {
    if (!mounted || !_genieDragNotifier.value.isAnimatingSnapBack) return;
    final double t = Curves.easeOutCubic.transform(_snapBackController.value);
    final double nextProgress =
        (_animStartProgress * (1.0 - t)).clamp(0.0, 1.0);
    _dragOffsetDx = _animDirection *
        (nextProgress / maxInteractiveGenieProgress) *
        maxInteractiveGenieDistance;
    _genieDragNotifier.value = GenieDragSnapshot(
      progress: nextProgress,
      direction: _animDirection,
      isAnimatingSnapBack: true,
    );
  }

  void _onSnapBackStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    _animDirection = 0;
    _dragOffsetDx = 0.0;
    _genieDragNotifier.value = GenieDragSnapshot.idle;
  }

  void _onVerticalSlideOutTick() {
    if (!mounted || !_isAnimatingVerticalOut) return;
    final double t = Curves.easeInCubic.transform(
      _verticalSlideOutController.value,
    );
    _verticalDragOffsetNotifier.value =
        _verticalAnimStartDy + (_verticalAnimTargetDy - _verticalAnimStartDy) * t;
  }

  void _onVerticalSlideOutStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    final int dir = _verticalSlideDirection;
    _isAnimatingVerticalOut = false;
    _verticalSlideDirection = 0;
    _verticalDragOffsetNotifier.value = 0.0;

    if (dir < 0) {
      final bool wrapped = widget.viewModel.moveToNextDeckPlace();
      if (wrapped) {
        _triggerLoopNotice();
      }
    } else if (dir > 0) {
      widget.viewModel.moveToPreviousDeckPlace();
    }
  }

  void _onVerticalSnapBackTick() {
    if (!mounted || !_isAnimatingVerticalSnapBack) return;
    final double t = Curves.easeOutCubic.transform(
      _verticalSnapBackController.value,
    );
    _verticalDragOffsetNotifier.value = _verticalAnimStartDy * (1.0 - t);
  }

  void _onVerticalSnapBackStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    _isAnimatingVerticalSnapBack = false;
    _verticalDragOffsetNotifier.value = 0.0;
  }

  void _startVerticalSlideOut({required bool moveToNext}) {
    if (_isAnimatingVerticalSnapBack) {
      _verticalSnapBackController.stop();
      _isAnimatingVerticalSnapBack = false;
    }
    _isDraggingVertically = false;
    _isAnimatingVerticalOut = true;
    _verticalSlideDirection = moveToNext ? -1 : 1;
    _verticalAnimStartDy = _verticalDragOffsetNotifier.value;
    _verticalAnimTargetDy = moveToNext ? -460.0 : 460.0;
    _verticalSlideOutController.forward(from: 0.0);
  }

  void _startVerticalSnapBack() {
    final double currentDy = _verticalDragOffsetNotifier.value;
    if (currentDy.abs() <= 0.5) {
      _verticalDragOffsetNotifier.value = 0.0;
      _isAnimatingVerticalSnapBack = false;
      return;
    }
    _isAnimatingVerticalSnapBack = true;
    _verticalAnimStartDy = currentDy;
    _verticalSnapBackController.forward(from: 0.0);
  }

  void _startSwipeOutAnimation({required bool isRight}) {
    final GenieDragSnapshot current = _genieDragNotifier.value;
    if (current.isAnimatingSnapBack) {
      _snapBackController.stop();
    }
    final int targetDirection = isRight ? 1 : -1;
    _animStartProgress =
        current.direction == targetDirection ? current.progress : 0.0;
    _animDirection = targetDirection;
    _genieDragNotifier.value = GenieDragSnapshot(
      progress: _animStartProgress,
      direction: targetDirection,
      isAnimatingSwipeOut: true,
    );
    _swipeOutController.forward(from: 0.0);
  }

  void _startSnapBackAnimation() {
    final GenieDragSnapshot current = _genieDragNotifier.value;
    if (current.progress <= 0.001) {
      _dragOffsetDx = 0.0;
      _animDirection = 0;
      _genieDragNotifier.value = GenieDragSnapshot.idle;
      return;
    }
    _animStartProgress = current.progress;
    _animDirection = current.direction;
    _genieDragNotifier.value = GenieDragSnapshot(
      progress: current.progress,
      direction: current.direction,
      isAnimatingSnapBack: true,
    );
    _snapBackController.forward(from: 0.0);
  }

  void _handleHorizontalDragUpdate(DragUpdateDetails details) {
    final GenieDragSnapshot current = _genieDragNotifier.value;
    if (_isVerticalInteractionActive ||
        current.isAnimatingSwipeOut ||
        widget.viewModel.currentDeckPlace == null) {
      return;
    }
    if (current.isAnimatingSnapBack) {
      _snapBackController.stop();
    }

    final double nextDx = _dragOffsetDx + details.delta.dx;
    _dragOffsetDx = nextDx;

    if (nextDx.abs() > 2.0) {
      final int direction = nextDx > 0 ? 1 : -1;
      final double progress =
          (nextDx.abs() / maxInteractiveGenieDistance).clamp(0.0, 1.0) *
              maxInteractiveGenieProgress;
      _genieDragNotifier.value = GenieDragSnapshot(
        progress: progress,
        direction: direction,
      );
    } else {
      _genieDragNotifier.value = GenieDragSnapshot.idle;
    }
  }

  void _handleHorizontalDragEnd(DragEndDetails details) {
    if (_isVerticalInteractionActive ||
        _genieDragNotifier.value.isAnimatingSwipeOut) {
      return;
    }
    if (widget.viewModel.currentDeckPlace == null) {
      _startSnapBackAnimation();
      return;
    }

    final double velocity = details.primaryVelocity ?? 0.0;
    if (_dragOffsetDx >= swipeTriggerThreshold ||
        velocity > swipeVelocityThreshold) {
      HapticFeedback.mediumImpact();
      _startSwipeOutAnimation(isRight: true);
    } else if (_dragOffsetDx <= -swipeTriggerThreshold ||
        velocity < -swipeVelocityThreshold) {
      HapticFeedback.lightImpact();
      _startSwipeOutAnimation(isRight: false);
    } else {
      _startSnapBackAnimation();
    }
  }

  void _handleHorizontalDragCancel() {
    if (_isVerticalInteractionActive ||
        _genieDragNotifier.value.isAnimatingSwipeOut) {
      return;
    }
    _startSnapBackAnimation();
  }

  void _handleVerticalDragStart(DragStartDetails details) {
    if (_isHorizontalInteractionActive ||
        _isAnimatingVerticalOut ||
        widget.viewModel.currentDeckPlace == null) {
      return;
    }
    if (_isAnimatingVerticalSnapBack) {
      _verticalSnapBackController.stop();
      _isAnimatingVerticalSnapBack = false;
    }
    _isDraggingVertically = true;
  }

  void _handleVerticalDragUpdate(DragUpdateDetails details) {
    if (_isHorizontalInteractionActive ||
        _isAnimatingVerticalOut ||
        widget.viewModel.currentDeckPlace == null) {
      return;
    }
    if (_isAnimatingVerticalSnapBack) {
      _verticalSnapBackController.stop();
      _isAnimatingVerticalSnapBack = false;
    }
    _isDraggingVertically = true;

    final double deltaDy = widget.viewModel.hasMultipleRemainingDeckPlaces
        ? details.delta.dy
        : details.delta.dy * 0.22;
    _verticalDragOffsetNotifier.value =
        (_verticalDragOffsetNotifier.value + deltaDy).clamp(-420.0, 420.0);
  }

  void _handleVerticalDragEnd(DragEndDetails details) {
    _isDraggingVertically = false;
    if (_isHorizontalInteractionActive || _isAnimatingVerticalOut) return;
    if (widget.viewModel.currentDeckPlace == null ||
        !widget.viewModel.hasMultipleRemainingDeckPlaces) {
      _startVerticalSnapBack();
      return;
    }

    final double dy = _verticalDragOffsetNotifier.value;
    final double velocity = details.primaryVelocity ?? 0.0;
    final bool triggeredUp = dy <= -verticalSwipeTriggerThreshold ||
        velocity < -verticalSwipeVelocityThreshold;
    final bool triggeredDown = dy >= verticalSwipeTriggerThreshold ||
        velocity > verticalSwipeVelocityThreshold;

    if (triggeredUp) {
      HapticFeedback.selectionClick();
      _startVerticalSlideOut(moveToNext: true);
    } else if (triggeredDown) {
      HapticFeedback.selectionClick();
      _startVerticalSlideOut(moveToNext: false);
    } else {
      _startVerticalSnapBack();
    }
  }

  void _handleVerticalDragCancel() {
    _isDraggingVertically = false;
    if (_isAnimatingVerticalOut) return;
    _startVerticalSnapBack();
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (_isHorizontalInteractionActive ||
        _isVerticalInteractionActive ||
        _isPointerScrollDebounced ||
        !widget.viewModel.hasMultipleRemainingDeckPlaces) {
      return;
    }
    final double scrollDy = event.scrollDelta.dy;
    if (scrollDy.abs() <= 24.0) return;

    _isPointerScrollDebounced = true;
    _pointerScrollDebounceTimer?.cancel();
    _pointerScrollDebounceTimer = Timer(pointerScrollDebounce, () {
      _isPointerScrollDebounced = false;
    });

    HapticFeedback.selectionClick();
    _startVerticalSlideOut(moveToNext: scrollDy > 0);
  }

  void _handleCardTap() {
    final GenieDragSnapshot current = _genieDragNotifier.value;
    if (current.isAnimatingSwipeOut ||
        current.isAnimatingSnapBack ||
        _isVerticalInteractionActive ||
        widget.viewModel.currentDeckPlace == null) {
      return;
    }
    HapticFeedback.selectionClick();
    widget.viewModel.cycleCurrentPlacePhoto();
  }

  Future<void> _showPlaceSummarySheet(
    BuildContext context,
    SwipeDeckPlaceItem place,
  ) async {
    final GenieDragSnapshot current = _genieDragNotifier.value;
    if (current.isAnimatingSwipeOut ||
        current.isAnimatingSnapBack ||
        _isVerticalInteractionActive ||
        (!place.hasShortSummary &&
            !place.hasAiOverviewSummary &&
            !widget.viewModel.isPlaceAiOverviewRemoteEnabled)) {
      return;
    }
    HapticFeedback.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: BeenHereColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return _SwipePlaceSummarySheetContent(
          viewModel: widget.viewModel,
          place: place,
          onClose: () => Navigator.of(sheetContext).pop(),
          onSkip: () => _completeSheetSwipe(sheetContext, place, isRight: false),
          onAdd: () => _completeSheetSwipe(sheetContext, place, isRight: true),
        );
      },
    );
  }

  /// Detay sheet'indeki "Pas Geç" / "Rotaya Ekle" -> sheet kapanır ve kart,
  /// elle kaydırmadaki aynı animasyonla sola/sağa atılır.
  void _completeSheetSwipe(
    BuildContext sheetContext,
    SwipeDeckPlaceItem place, {
    required bool isRight,
  }) {
    HapticFeedback.mediumImpact();
    Navigator.of(sheetContext).pop();
    if (!mounted) return;
    final current = widget.viewModel.currentDeckPlace;
    if (current == null || current.id != place.id) {
      // Sheet açıkken deste değiştiyse yalnızca seçimi güncelle.
      if (isRight) {
        widget.viewModel.addPlaceToSelectedManually(place);
      }
      return;
    }
    _startSwipeOutAnimation(isRight: isRight);
  }

  Future<void> _showRouteSettingsSheet(
    BuildContext context, {
    int initialTabIndex = 0,
  }) async {
    HapticFeedback.selectionClick();
    final vm = widget.viewModel;
    final initialCountryCodes = Set<String>.from(
      vm.effectiveSelectedCountryCodes,
    );
    final initialCityKeys = Set<String>.from(vm.selectedCityKeys);
    bool switchedToPrivateTours = false;

    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: false,
        useRootNavigator: true,
        backgroundColor: BeenHereColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
        ),
        builder: (sheetContext) {
          return _RouteSettingsSheetContent(
            viewModel: vm,
            initialTabIndex: initialTabIndex,
            onApply: () => Navigator.of(sheetContext).pop(),
            onClose: () => Navigator.of(sheetContext).pop(),
            onOpenPrivateTours: () {
              switchedToPrivateTours = true;
              Navigator.of(sheetContext).pop();
              vm.openPrivateToursRedirect();
            },
          );
        },
      );
    } finally {
      vm.clearManualLocationSearch();
    }

    if (!mounted || switchedToPrivateTours) return;

    final currentCountryCodes = vm.effectiveSelectedCountryCodes;
    final currentCityKeys = vm.selectedCityKeys;
    final locationsChanged =
        !setEquals(initialCountryCodes, currentCountryCodes) ||
            !setEquals(initialCityKeys, currentCityKeys);

    if (!locationsChanged) {
      return;
    }

    final affectedCount = vm.countAffectedSwipedPlacesForRemovedLocations(
      previousCountryCodes: initialCountryCodes,
      previousCityKeys: initialCityKeys,
    );

    if (affectedCount == 0) {
      if (vm.isSwipeDeckRemoteEnabled) {
        unawaited(vm.loadSwipeDeckPlaces());
      }
      return;
    }

    if (!context.mounted) return;
    HapticFeedback.mediumImpact();
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final isDark = BeenHereThemeController.instance.isDark;
        final warningAccent =
            isDark ? const Color(0xFFFFCA28) : const Color(0xFFD97706);
        final dangerBg =
            isDark ? const Color(0xFFE57373) : const Color(0xFFC62828);

        return AlertDialog(
          key: const ValueKey<String>(
            'route-settings-location-change-warning',
          ),
          backgroundColor: BeenHereColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: BeenHereColors.borderSubtle),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
          contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          title: Row(
            children: [
              PhosphorIcon(
                PhosphorIcons.warning(PhosphorIconsStyle.duotone),
                size: 22,
                color: warningAccent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Konum Değişikliği',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: BeenHereColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'Kaldırdığınız konuma ait $affectedCount mekan seçiminiz (sağa/sola kaydırılan) listeden çıkarılacak. Diğer konumlardaki seçimleriniz korunacaktır. Devam etmek istiyor musunuz?',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: BeenHereColors.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              key: const ValueKey<String>(
                'route-settings-location-warning-cancel',
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                vm.restoreLocationSelectionSnapshot(
                  countryCodes: initialCountryCodes,
                  cityKeys: initialCityKeys,
                );
              },
              child: Text(
                'Vazgeç',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: BeenHereColors.textSecondary,
                ),
              ),
            ),
            FilledButton(
              key: const ValueKey<String>(
                'route-settings-location-warning-confirm',
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                vm.pruneSwipedPlacesForCurrentLocations(
                  previousCountryCodes: initialCountryCodes,
                  previousCityKeys: initialCityKeys,
                );
              },
              style: FilledButton.styleFrom(
                backgroundColor: dangerBg,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Devam Et',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showTravelerFilterSheet(BuildContext context) {
    HapticFeedback.selectionClick();
    if (widget.viewModel.isSwipeDeckRemoteEnabled) {
      unawaited(widget.viewModel.ensureDeckTravelersLoaded());
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeenHereColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return ListenableBuilder(
          listenable: widget.viewModel,
          builder: (ctx, _) {
            final vm = widget.viewModel;
            final isLocal = vm.deckTravelerScope == DeckTravelerScope.local;
            final displayed = vm.displayedDeckTravelers;
            final scopeSubtitle = isLocal
                ? (vm.selectedLocalCountriesLabel.isNotEmpty
                    ? '${vm.selectedLocalCountriesLabel} yerel gezginleri'
                    : 'Tüm yerel gezginler')
                : 'Dünya genelinden tüm doğrulanmış gezginler';

            return SafeArea(
              key: const ValueKey<String>('swipe-deck-traveler-sheet'),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.82,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Üst Başlık & Temizle
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Gezgin Seçimi',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: BeenHereColors.textPrimary,
                              ),
                            ),
                          ),
                          TextButton(
                            key: const ValueKey<String>(
                              'traveler-sheet-clear-button',
                            ),
                            onPressed: vm.activeDeckTravelers.isNotEmpty
                                ? () {
                                    HapticFeedback.lightImpact();
                                    vm.clearDeckTravelerFilters();
                                  }
                                : null,
                            child: const Text('Temizle'),
                          ),
                        ],
                      ),

                      const SizedBox(height: 6),

                      // 2'li Kapsam Seçici (Varsayılan: Yerel Gezginler)
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: BeenHereColors.background,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: BeenHereColors.borderSubtle,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _TravelerScopeSegmentButton(
                                buttonKey: const ValueKey<String>(
                                  'traveler-scope-local',
                                ),
                                label: 'Yerel Gezginler',
                                icon: PhosphorIcons.mapPin(
                                  PhosphorIconsStyle.duotone,
                                ),
                                isSelected: isLocal,
                                accentColor: BeenHereColors.verifiedEmerald,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  vm.setDeckTravelerScope(
                                    DeckTravelerScope.local,
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _TravelerScopeSegmentButton(
                                buttonKey: const ValueKey<String>(
                                  'traveler-scope-global',
                                ),
                                label: 'Global Gezginler',
                                icon: PhosphorIcons.globeHemisphereWest(
                                  PhosphorIconsStyle.duotone,
                                ),
                                isSelected: !isLocal,
                                accentColor: BeenHereColors.primaryCompass,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  vm.setDeckTravelerScope(
                                    DeckTravelerScope.global,
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 10),

                      // Kapsam Alt Bilgisi
                      Row(
                        children: [
                          PhosphorIcon(
                            isLocal
                                ? PhosphorIcons.compass(
                                    PhosphorIconsStyle.duotone,
                                  )
                                : PhosphorIcons.globeHemisphereWest(
                                    PhosphorIconsStyle.duotone,
                                  ),
                            size: 15,
                            color: isLocal
                                ? BeenHereColors.verifiedEmerald
                                : BeenHereColors.primaryCompass,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              scopeSubtitle,
                              key: const ValueKey<String>(
                                'traveler-scope-subtitle',
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: BeenHereColors.textSecondary,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Gezgin Listesi, Yükleniyor, Hata veya Boş Durum Kartı
                      Flexible(
                        child: vm.isLoadingDeckTravelers && displayed.isEmpty
                            ? const Padding(
                                key: ValueKey<String>(
                                  'swipe-deck-travelers-loading',
                                ),
                                padding: EdgeInsets.symmetric(vertical: 28),
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: 28,
                                        height: 28,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.6,
                                        ),
                                      ),
                                      SizedBox(height: 10),
                                      Text(
                                        'Gezginler yükleniyor...',
                                        style: TextStyle(fontSize: 12.5),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : vm.deckTravelersErrorMessage != null &&
                                    displayed.isEmpty
                                ? SingleChildScrollView(
                                    child: Container(
                                      padding: const EdgeInsets.all(18),
                                      decoration: BoxDecoration(
                                        color: BeenHereColors.background,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: BeenHereColors.borderSubtle,
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          PhosphorIcon(
                                            PhosphorIcons.warningCircle(
                                              PhosphorIconsStyle.duotone,
                                            ),
                                            size: 32,
                                            color:
                                                BeenHereColors.primaryCompass,
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            vm.deckTravelersErrorMessage!,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: BeenHereColors.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          FilledButton.tonal(
                                            key: const ValueKey<String>(
                                              'swipe-deck-travelers-retry-button',
                                            ),
                                            onPressed: () {
                                              HapticFeedback.selectionClick();
                                              unawaited(vm.loadDeckTravelers());
                                            },
                                            child: const Text('Tekrar Dene'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : displayed.isEmpty
                                    ? SingleChildScrollView(
                                        child: Container(
                                          padding: const EdgeInsets.all(18),
                                          decoration: BoxDecoration(
                                            color: BeenHereColors.background,
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            border: Border.all(
                                              color:
                                                  BeenHereColors.borderSubtle,
                                            ),
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              PhosphorIcon(
                                                PhosphorIcons
                                                    .globeHemisphereWest(
                                                  PhosphorIconsStyle.duotone,
                                                ),
                                                size: 34,
                                                color: BeenHereColors
                                                    .primaryCompass,
                                              ),
                                              const SizedBox(height: 10),
                                              Text(
                                                isLocal
                                                    ? 'Seçili ülkeler için yerel gezgin bulunamadı'
                                                    : 'Henüz doğrulanmış gezgin bulunamadı',
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: BeenHereColors
                                                      .textPrimary,
                                                ),
                                              ),
                                              if (isLocal) ...[
                                                const SizedBox(height: 6),
                                                Text(
                                                  'Dünya genelinden tüm doğrulanmış gezginlerin mekanlarını keşfetmek için global gezginlere geçebilirsiniz.',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: BeenHereColors
                                                        .textSecondary,
                                                    height: 1.35,
                                                  ),
                                                ),
                                                const SizedBox(height: 12),
                                                FilledButton.tonal(
                                                  key: const ValueKey<String>(
                                                    'traveler-empty-switch-global-button',
                                                  ),
                                                  onPressed: () {
                                                    HapticFeedback
                                                        .selectionClick();
                                                    vm.setDeckTravelerScope(
                                                      DeckTravelerScope.global,
                                                    );
                                                  },
                                                  style: FilledButton.styleFrom(
                                                    backgroundColor:
                                                        BeenHereColors
                                                            .primaryCompass
                                                            .withValues(
                                                      alpha: 0.16,
                                                    ),
                                                    foregroundColor:
                                                        BeenHereColors
                                                            .primaryCompass,
                                                    shape:
                                                        RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        12,
                                                      ),
                                                    ),
                                                  ),
                                                  child: const Text(
                                                    'Global Gezginleri Göster',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      )
                                    : ListView.separated(
                                shrinkWrap: true,
                                padding: const EdgeInsets.only(bottom: 8),
                                itemCount: displayed.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, idx) {
                                  final traveler = displayed[idx];
                                  final isSelected = vm.activeDeckTravelers
                                      .contains(traveler.displayName);
                                  return _DeckTravelerOptionCard(
                                    cardKey: ValueKey<String>(
                                      'traveler-option-${traveler.id}',
                                    ),
                                    traveler: traveler,
                                    isSelected: isSelected,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      vm.toggleDeckTravelerFilter(
                                        traveler.displayName,
                                      );
                                    },
                                  );
                                },
                              ),
                      ),

                      const SizedBox(height: 10),

                      // Alt Onay Butonu
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: FilledButton(
                          key: const ValueKey<String>(
                            'traveler-sheet-apply-button',
                          ),
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          style: FilledButton.styleFrom(
                            backgroundColor: BeenHereColors.verifiedEmerald,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            'Gezginleri Uygula (${vm.remainingDeckPlaces.length} Mekan)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showManualPlaceSearchSheet(BuildContext context) {
    HapticFeedback.selectionClick();
    String searchQuery = '';
    if (widget.viewModel.isSwipeDeckRemoteEnabled) {
      unawaited(widget.viewModel.searchDeckPlacesRemote(''));
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeenHereColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return ListenableBuilder(
              listenable: widget.viewModel,
              builder: (_, _) {
                final vm = widget.viewModel;
                final results = vm.searchCatalogPlaces(searchQuery);
                final selectedIds =
                    vm.selectedDeckPlaces.map((p) => p.id).toSet();

                return SafeArea(
                  key: const ValueKey<String>('swipe-deck-manual-search-sheet'),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(ctx).height * 0.80,
                    ),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        18,
                        16,
                        18,
                        MediaQuery.viewInsetsOf(ctx).bottom + 16,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Elle Mekan Arama',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: BeenHereColors.textPrimary,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () =>
                                    Navigator.of(sheetContext).pop(),
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: BeenHereColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            key: const ValueKey<String>(
                              'manual-place-search-input',
                            ),
                            onChanged: (val) {
                              setModalState(() => searchQuery = val);
                              if (vm.isSwipeDeckRemoteEnabled) {
                                unawaited(vm.searchDeckPlacesRemote(val));
                              }
                            },
                            style: TextStyle(
                              fontSize: 13.5,
                              color: BeenHereColors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Mekan, şehir veya ülke ara...',
                              hintStyle: TextStyle(
                                fontSize: 13,
                                color: BeenHereColors.textSecondary,
                              ),
                              prefixIcon: Icon(
                                Icons.search_rounded,
                                color: BeenHereColors.textSecondary,
                              ),
                              filled: true,
                              fillColor: BeenHereColors.background,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: BeenHereColors.borderSubtle,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: BeenHereColors.borderSubtle,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Flexible(
                            child: vm.isSwipeDeckRemoteEnabled &&
                                    vm.isSearchingRemoteDeckPlaces &&
                                    results.isEmpty
                                ? const Padding(
                                    key: ValueKey<String>(
                                      'manual-search-loading-indicator',
                                    ),
                                    padding: EdgeInsets.symmetric(vertical: 28),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.6,
                                      ),
                                    ),
                                  )
                                : vm.isSwipeDeckRemoteEnabled &&
                                        vm.remoteManualSearchErrorMessage !=
                                            null &&
                                        results.isEmpty
                                    ? Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 20,
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              vm.remoteManualSearchErrorMessage!,
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                color: BeenHereColors
                                                    .textSecondary,
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                            FilledButton.tonal(
                                              onPressed: () {
                                                unawaited(
                                                  vm.searchDeckPlacesRemote(
                                                    searchQuery,
                                                  ),
                                                );
                                              },
                                              child: const Text('Tekrar Dene'),
                                            ),
                                          ],
                                        ),
                                      )
                                    : results.isEmpty
                                        ? Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 24,
                                            ),
                                            child: Text(
                                              'Eşleşen mekan bulunamadı.',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: BeenHereColors
                                                    .textSecondary,
                                              ),
                                            ),
                                          )
                                        : ListView.separated(
                                            shrinkWrap: true,
                                            itemCount: results.length,
                                            separatorBuilder: (_, _) =>
                                                const SizedBox(height: 8),
                                            itemBuilder: (_, idx) {
                                              final place = results[idx];
                                              final isAdded =
                                                  selectedIds.contains(
                                                place.id,
                                              );

                                              return Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 10,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: BeenHereColors
                                                      .background,
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                  border: Border.all(
                                                    color: isAdded
                                                        ? BeenHereColors
                                                            .verifiedEmerald
                                                        : BeenHereColors
                                                            .borderSubtle,
                                                  ),
                                                ),
                                                child: Row(
                                                  children: [
                                                    Expanded(
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            place.name,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: TextStyle(
                                                              fontSize: 14,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                              color: BeenHereColors
                                                                  .textPrimary,
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            height: 2,
                                                          ),
                                                          Text(
                                                            '${place.formattedLocation} • Ortalama ${RouteBuilderViewModel.formatDurationTr(place.estimatedDurationMinutes)}',
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: TextStyle(
                                                              fontSize: 11.5,
                                                              color: BeenHereColors
                                                                  .textSecondary,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    FilledButton.tonal(
                                                      key: ValueKey<String>(
                                                        'manual-search-add-${place.id}',
                                                      ),
                                                      onPressed: isAdded
                                                          ? null
                                                          : () {
                                                              HapticFeedback
                                                                  .selectionClick();
                                                              vm.addPlaceToSelectedManually(
                                                                place,
                                                              );
                                                            },
                                                      style: FilledButton
                                                          .styleFrom(
                                                        backgroundColor: isAdded
                                                            ? BeenHereColors
                                                                .verifiedEmerald
                                                                .withValues(
                                                                alpha: 0.16,
                                                              )
                                                            : BeenHereColors
                                                                .primaryCompass,
                                                        foregroundColor: isAdded
                                                            ? BeenHereColors
                                                                .verifiedEmerald
                                                            : Colors.white,
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 10,
                                                          vertical: 6,
                                                        ),
                                                      ),
                                                      child: Text(
                                                        isAdded
                                                            ? 'Seçildi ✓'
                                                            : '+ Ekle',
                                                        style: const TextStyle(
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              );
                                            },
                                          ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  void _showDismissedPlacesSheet(BuildContext context) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: BeenHereColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return ListenableBuilder(
          listenable: widget.viewModel,
          builder: (ctx, _) {
            final vm = widget.viewModel;
            final dismissed = vm.dismissedDeckPlaces;

            return SafeArea(
              key: const ValueKey<String>('swipe-deck-dismissed-sheet'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Seçilmemiş Mekanlar (Sola Kaydırılmış) (${dismissed.length})',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: BeenHereColors.textPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          icon: Icon(
                            Icons.close_rounded,
                            color: BeenHereColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (dismissed.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          'Henüz sola kaydırılmış mekan bulunmuyor.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: BeenHereColors.textSecondary,
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: dismissed.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, idx) {
                            final place = dismissed[idx];
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: BeenHereColors.background,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: BeenHereColors.borderSubtle,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          place.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: BeenHereColors.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          '${place.formattedLocation} • Ortalama ${RouteBuilderViewModel.formatDurationTr(place.estimatedDurationMinutes)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: BeenHereColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  TextButton(
                                    key: ValueKey<String>(
                                      'dismissed-to-selected-${place.id}',
                                    ),
                                    onPressed: () {
                                      HapticFeedback.selectionClick();
                                      vm.moveDismissedPlaceToSelected(place);
                                    },
                                    child: const Text('Seçili Listeye Al'),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showSelectedPlacesSheet(BuildContext context) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: BeenHereColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return ListenableBuilder(
          listenable: widget.viewModel,
          builder: (ctx, _) {
            final vm = widget.viewModel;
            final selected = vm.selectedDeckPlaces;

            return SafeArea(
              key: const ValueKey<String>('swipe-deck-selected-sheet'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Seçili Mekanlar (Sağa Kaydırılanlar) (${selected.length})',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: BeenHereColors.textPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          icon: Icon(
                            Icons.close_rounded,
                            color: BeenHereColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (selected.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          'Henüz sağa kaydırılan veya seçilen mekan bulunmuyor.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: BeenHereColors.textSecondary,
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: selected.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, idx) {
                            final place = selected[idx];
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: BeenHereColors.background,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: BeenHereColors.verifiedEmerald
                                      .withValues(alpha: 0.55),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: BeenHereColors.verifiedEmerald
                                          .withValues(alpha: 0.18),
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '${idx + 1}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: BeenHereColors.verifiedEmerald,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          place.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: BeenHereColors.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          '${place.formattedLocation} • Ortalama ${RouteBuilderViewModel.formatDurationTr(place.estimatedDurationMinutes)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: BeenHereColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    key: ValueKey<String>(
                                      'selected-remove-${place.id}',
                                    ),
                                    onPressed: () {
                                      HapticFeedback.lightImpact();
                                      vm.removeSelectedDeckPlace(place);
                                    },
                                    icon: Icon(
                                      Icons.delete_outline_rounded,
                                      size: 19,
                                      color: BeenHereColors.primaryCompass,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final currentPlace = vm.currentDeckPlace;
    final PlaceAiOverview? cachedAiOverview =
        currentPlace != null ? vm.aiOverviewForPlace(currentPlace.id) : null;
    final String? cardPreviewSummary = currentPlace?.resolvePreviewSummary(
      cachedAiSummary:
          (cachedAiOverview != null && cachedAiOverview.available)
              ? cachedAiOverview.summary
              : null,
    );
    final bool hasCardPreviewSummary =
        cardPreviewSummary != null && cardPreviewSummary.isNotEmpty;
    final String compactCardPreviewSummary = hasCardPreviewSummary
        ? SwipeDeckPlaceItem.truncateSummary(cardPreviewSummary)
        : '';
    final bool isCardPreviewTruncated = hasCardPreviewSummary &&
        SwipeDeckPlaceItem.isSummaryTruncated(cardPreviewSummary);

    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final double bottomMenuBaseHeight = bottomSafe > 0 ? bottomSafe : 68.0;
    final double bottomContentOffset = bottomMenuBaseHeight + 22.0;

    // Aktif kart gövdesi RepaintBoundary içinde GPU dokusu olarak önbelleklenir;
    // sürükleme boyunca yeniden build veya yeniden rasterize edilmez.
    final Widget primaryCardSurface = RepaintBoundary(
      child: Container(
        key: const ValueKey<String>('swipe-deck-card-surface'),
        decoration: const BoxDecoration(
          color: Color(0xFF0E1520),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. ARKA PLAN: MEKAN FOTOĞRAF GALERİSİ & GEÇİŞLİ BUZLANMA
            if (currentPlace != null)
              _PlaceGalleryBackdrop(
                place: currentPlace,
                photoIndex: vm.currentPhotoIndex,
                isPrimaryCard: true,
              )
            else if (vm.isLoadingSwipeDeck && vm.remainingDeckPlaces.isEmpty)
              const _LoadingDeckStateBody()
            else if (vm.swipeDeckErrorMessage != null &&
                vm.remainingDeckPlaces.isEmpty)
              _ErrorDeckStateBody(
                message: vm.swipeDeckErrorMessage!,
                onRetry: () {
                  HapticFeedback.selectionClick();
                  unawaited(vm.retryLoadSwipeDeck());
                },
              )
            else if (vm.isSwipeDeckRemoteEnabled &&
                !vm.hasSelectedCityForDeck &&
                vm.remainingDeckPlaces.isEmpty)
              _SelectCityDeckPromptBody(
                onSelectCity: () => _showRouteSettingsSheet(context),
              )
            else
              _EmptyDeckStateBody(
                viewModel: vm,
                onOpenFilters: () => _showRouteSettingsSheet(context),
              ),

            // Ortadaki dokunma alanı (Fotoğraf geçişi için)
            if (currentPlace != null)
              const Positioned.fill(
                key: ValueKey<String>('swipe-card-photo-tap-area'),
                child: ColoredBox(color: Colors.transparent),
              ),

            // 2. ÜST FOTOĞRAF SEGMENT GÖSTERGESİ
            if (currentPlace != null)
              Positioned(
                top: 8,
                left: 16,
                right: 16,
                child: Row(
                  children: [
                    for (int i = 0; i < currentPlace.photoUrls.length; i++) ...[
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 3.5,
                          decoration: BoxDecoration(
                            color: i == vm.currentPhotoIndex
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.30),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      if (i < currentPlace.photoUrls.length - 1)
                        const SizedBox(width: 5),
                    ],
                  ],
                ),
              ),

            // 3. ALT ORTA: Ortalanmış 2 Satırlı Mekan Kimliği (Mekan Adı + Ülke, Şehir)
            // (Buzlu alt menü şeridinin hemen üstünde konumlanır)
            if (currentPlace != null)
              Positioned(
                left: 72,
                right: 72,
                bottom: bottomContentOffset,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 1. Satır: Mekan Adı (Örn: Big Ben)
                    Text(
                      currentPlace.name,
                      key: const ValueKey<String>('swipe-card-place-title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.4,
                        shadows: [
                          Shadow(
                            color: Colors.black87,
                            offset: Offset(0, 2),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 3),
                    // 2. Satır: Ülke, Şehir (Örn: İngiltere, Londra)
                    Text(
                      currentPlace.formattedLocation,
                      key: const ValueKey<String>('swipe-card-place-location'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                            color: Colors.black87,
                            offset: Offset(0, 1),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                    ),
                    // 3. Satır (Opsiyonel): AI Bakışı / short_summary Önizlemesi veya AI Bakışı Tetikleyici
                    if (hasCardPreviewSummary) ...[
                      const SizedBox(height: 6),
                      GestureDetector(
                        key: const ValueKey<String>(
                          'swipe-card-place-short-summary-tap',
                        ),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _showPlaceSummarySheet(
                          context,
                          currentPlace,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                compactCardPreviewSummary,
                                key: const ValueKey<String>(
                                  'swipe-card-place-short-summary',
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  height: 1.32,
                                  color: Colors.white.withValues(alpha: 0.92),
                                  shadows: const [
                                    Shadow(
                                      color: Color(0xCC000000),
                                      offset: Offset(0, 1),
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                              ),
                              if (isCardPreviewTruncated) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Devamını gör',
                                  key: const ValueKey<String>(
                                    'swipe-card-place-short-summary-more',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.1,
                                    color: Colors.white.withValues(alpha: 0.78),
                                    shadows: const [
                                      Shadow(
                                        color: Color(0xCC000000),
                                        offset: Offset(0, 1),
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ] else if (vm.isPlaceAiOverviewRemoteEnabled) ...[
                      const SizedBox(height: 6),
                      GestureDetector(
                        key: const ValueKey<String>(
                          'swipe-card-place-ai-trigger-pill',
                        ),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _showPlaceSummarySheet(
                          context,
                          currentPlace,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.36),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.24),
                              width: 0.9,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              PhosphorIcon(
                                PhosphorIcons.sparkle(PhosphorIconsStyle.fill),
                                size: 12,
                                color: BeenHereColors.secondaryAmber,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  'AI Bakışı',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white.withValues(alpha: 0.94),
                                    shadows: const [
                                      Shadow(
                                        color: Color(0xCC000000),
                                        offset: Offset(0, 1),
                                        blurRadius: 3,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );

    final Widget topFilterControlsChild = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          key: const ValueKey<String>('route-swipe-deck-unified-header'),
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _GlassSquareControlButton(
              buttonKey: const ValueKey<String>('swipe-deck-filter-button'),
              tooltip: 'Mekan Filtresi',
              icon: PhosphorIcons.slidersHorizontal(PhosphorIconsStyle.bold),
              onTap: () => _showRouteSettingsSheet(context),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GestureDetector(
                key: const ValueKey<String>('swipe-deck-unified-header-tap'),
                onTap: () => _showRouteSettingsSheet(context),
                behavior: HitTestBehavior.opaque,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            vm.swipeDeckHeaderTitleLabel,
                            key: const ValueKey<String>(
                              'swipe-deck-header-cities',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              shadows: [
                                Shadow(
                                  color: Color(0xB3000000),
                                  offset: Offset(0, 1),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        PhosphorIcon(
                          PhosphorIcons.caretDown(PhosphorIconsStyle.bold),
                          size: 12,
                          color: Colors.white,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      vm.compactDeckSourceSummaryLabel,
                      key: const ValueKey<String>('swipe-deck-header-meta'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.88),
                        shadows: const [
                          Shadow(
                            color: Color(0xB3000000),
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
          ],
        ),
        const SizedBox(height: 10),
        _DeckTravelerFilterControl(
          viewModel: vm,
          onTap: () => _showTravelerFilterSheet(context),
        ),
      ],
    );

    final Widget manualSearchButtonChild = _GlassSquareControlButton(
      buttonKey: const ValueKey<String>('swipe-deck-manual-search-button'),
      tooltip: 'Elle Mekan Arama Butonu',
      icon: PhosphorIcons.magnifyingGlassPlus(PhosphorIconsStyle.bold),
      onTap: () => _showManualPlaceSearchSheet(context),
    );

    final Widget undoButtonChild = _CircularCornerButton(
      buttonKey: const ValueKey<String>('swipe-deck-undo-button'),
      tooltip: 'Önceki işlemi geri al',
      icon: PhosphorIcons.arrowCounterClockwise(PhosphorIconsStyle.bold),
      isEnabled: vm.canUndoSwipe,
      accentColor: Colors.white,
      onTap: () {
        HapticFeedback.lightImpact();
        vm.undoLastSwipe();
      },
    );

    final Widget previewButtonChild = _CircularCornerButton(
      buttonKey: const ValueKey<String>('swipe-deck-preview-button'),
      tooltip: 'Günlük Planlama (Sonraki Adım)',
      icon: PhosphorIcons.arrowRight(PhosphorIconsStyle.bold),
      isEnabled: true,
      accentColor: BeenHereColors.verifiedEmerald,
      onTap: () {
        HapticFeedback.mediumImpact();
        vm.openDayPlanningStage();
      },
    );

    // Kart alanı yanlardan, üstten ve alttan sıfır boşlukla tam ekran genişler.
    // Damlacık akışı sırasında arkasında temiz BeenHereColors.background görünür;
    // sıradaki mekan yalnızca akış tamamlandığında 0 -> 1 opasite geçişiyle gelir.
    return SizedBox.expand(
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          // ===================================================================
          // KATMAN 1 (ORTA): SAF GPU 60FPS YATAY DAMLACIK (TEARDROP) & DİKEY
          // SONRAYA BIRAKMA (SCROLL) AKTİF MEKAN KARTI
          // Sıfır SnapshotWidget, sıfır blur, sıfır parlama, sıfır setState.
          // ===================================================================
          FadeTransition(
            key: const ValueKey<String>('swipe-deck-card-fade'),
            opacity: _incomingCardOpacity,
            child: Listener(
              onPointerSignal: _handlePointerSignal,
              child: GestureDetector(
                key: const ValueKey<String>('swipe-deck-stage-card'),
                behavior: HitTestBehavior.opaque,
                onTap: _handleCardTap,
                onHorizontalDragUpdate: _handleHorizontalDragUpdate,
                onHorizontalDragEnd: _handleHorizontalDragEnd,
                onHorizontalDragCancel: _handleHorizontalDragCancel,
                onVerticalDragStart: _handleVerticalDragStart,
                onVerticalDragUpdate: _handleVerticalDragUpdate,
                onVerticalDragEnd: _handleVerticalDragEnd,
                onVerticalDragCancel: _handleVerticalDragCancel,
                child: ValueListenableBuilder<double>(
                  valueListenable: _verticalDragOffsetNotifier,
                  child: LayoutBuilder(
                    builder: (
                      BuildContext context,
                      BoxConstraints constraints,
                    ) {
                      final Size stageSize = constraints.biggest;
                      return ValueListenableBuilder<GenieDragSnapshot>(
                        valueListenable: _genieDragNotifier,
                        child: primaryCardSurface,
                        builder: (
                          BuildContext context,
                          GenieDragSnapshot drag,
                          Widget? child,
                        ) {
                          final double p = drag.progress;
                          final int dir = drag.direction;
                          final double exitOpacity = p > 0.86
                              ? (1.0 - ((p - 0.86) / 0.14)).clamp(0.0, 1.0)
                              : 1.0;

                          return Opacity(
                            opacity: exitOpacity,
                            child: Transform(
                              key: const ValueKey<String>(
                                'swipe-deck-genie-transform',
                              ),
                              alignment: Alignment.topLeft,
                              transform: GenieEffectGeometry.buildTransformMatrix(
                                size: stageSize,
                                progress: p,
                                direction: dir,
                              ),
                              child: ClipPath(
                                key: const ValueKey<String>(
                                  'swipe-deck-genie-clip',
                                ),
                                clipBehavior:
                                    drag.isSwiping ? Clip.antiAlias : Clip.none,
                                clipper: GenieFunnelClipper(
                                  progress: p,
                                  direction: dir,
                                ),
                                child: child,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                  builder: (BuildContext context, double dy, Widget? child) {
                    final double verticalProgress =
                        (dy.abs() / 360.0).clamp(0.0, 1.0);
                    final double opacity = dy.abs() <= 0.1
                        ? 1.0
                        : (1.0 - verticalProgress * 0.65).clamp(0.2, 1.0);
                    final double scale = dy.abs() <= 0.1
                        ? 1.0
                        : (1.0 - verticalProgress * 0.04);

                    return Opacity(
                      opacity: opacity,
                      child: Transform.scale(
                        scale: scale,
                        child: Transform.translate(
                          key: const ValueKey<String>(
                            'swipe-deck-vertical-translate',
                          ),
                          offset: Offset(0.0, dy),
                          child: child,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),

          // ===================================================================
          // KATMAN 2 (ÜST): ÇEVRE KONTROL BUTONLARI & YAN MİNİ DESTELER
          // - Kategoriler, Gezgin filtresi, Elle Arama, Geri Al ve Önizleme
          //   kaydırmada gizlenir.
          // - Seçilenler ve Seçilmeyenler mini kart desteleri GİZLENMEZ;
          //   kaydırılan yöndeki deste 1.24x'e kadar büyüyerek kartı karşılar.
          // ===================================================================

          // 3. SOL ÜST & SAĞ ÜST BUTONLAR
          Positioned(
            top: 20,
            left: 14,
            right: 14,
            child: ValueListenableBuilder<GenieDragSnapshot>(
              valueListenable: _genieDragNotifier,
              builder: (BuildContext context, GenieDragSnapshot drag, _) {
                final bool isSwiping = drag.isSwiping;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Sol Üst Kolon:
                    // 1) Kategoriler & Tur Şirketleri
                    // 2) Hemen altında ayrı Gezgin filtresi butonu
                    Expanded(
                      child: IgnorePointer(
                        ignoring: isSwiping,
                        child: AnimatedOpacity(
                          key: const ValueKey<String>(
                            'swipe-deck-filter-controls-opacity',
                          ),
                          duration: const Duration(milliseconds: 140),
                          opacity: isSwiping ? 0.0 : 1.0,
                          child: topFilterControlsChild,
                        ),
                      ),
                    ),

                    const SizedBox(width: 10),

                    // Sağ Üst: Elle Mekan Arama Butonu
                    IgnorePointer(
                      ignoring: isSwiping,
                      child: AnimatedOpacity(
                        key: const ValueKey<String>(
                          'swipe-deck-search-button-opacity',
                        ),
                        duration: const Duration(milliseconds: 140),
                        opacity: isSwiping ? 0.0 : 1.0,
                        child: manualSearchButtonChild,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // 4. SOL ORTA KENAR: Seçilmemiş Mekanlar — kaydırmada gizlenmez, sola çekimde büyür
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 14),
              child: ValueListenableBuilder<GenieDragSnapshot>(
                valueListenable: _genieDragNotifier,
                child: _SideEdgeCounterButton(
                  buttonKey: const ValueKey<String>(
                    'swipe-deck-dismissed-button',
                  ),
                  sideKey: 'dismissed',
                  tooltip: 'Seçilmemiş Mekanlar (Sola Kaydırılmış)',
                  places: vm.dismissedDeckPlaces,
                  onTap: () => _showDismissedPlacesSheet(context),
                ),
                builder: (
                  BuildContext context,
                  GenieDragSnapshot drag,
                  Widget? child,
                ) {
                  final double leftProgress = drag.direction < 0
                      ? (drag.progress / maxInteractiveGenieProgress)
                          .clamp(0.0, 1.0)
                      : 0.0;
                  final double scale = 1.0 + 0.24 * leftProgress;
                  return IgnorePointer(
                    ignoring: drag.isSwiping,
                    child: Transform.scale(
                      key: const ValueKey<String>(
                        'swipe-deck-dismissed-button-scale',
                      ),
                      alignment: Alignment.centerLeft,
                      scale: scale,
                      child: child,
                    ),
                  );
                },
              ),
            ),
          ),

          // 5. SAĞ ORTA KENAR: Seçili Mekanlar — kaydırmada gizlenmez, sağa çekimde büyür
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 14),
              child: ValueListenableBuilder<GenieDragSnapshot>(
                valueListenable: _genieDragNotifier,
                child: _SideEdgeCounterButton(
                  buttonKey: const ValueKey<String>(
                    'swipe-deck-selected-button',
                  ),
                  sideKey: 'selected',
                  tooltip: 'Seçili Mekanlar (Sağa Kaydırılanlar)',
                  places: vm.selectedDeckPlaces,
                  onTap: () => _showSelectedPlacesSheet(context),
                ),
                builder: (
                  BuildContext context,
                  GenieDragSnapshot drag,
                  Widget? child,
                ) {
                  final double rightProgress = drag.direction > 0
                      ? (drag.progress / maxInteractiveGenieProgress)
                          .clamp(0.0, 1.0)
                      : 0.0;
                  final double scale = 1.0 + 0.24 * rightProgress;
                  return IgnorePointer(
                    ignoring: drag.isSwiping,
                    child: Transform.scale(
                      key: const ValueKey<String>(
                        'swipe-deck-selected-button-scale',
                      ),
                      alignment: Alignment.centerRight,
                      scale: scale,
                      child: child,
                    ),
                  );
                },
              ),
            ),
          ),

          // 6. SOL ALT: Önceki İşlemi Geri Al (Buzlu alt menünün hemen üstünde, çekimde gizlenir)
          Positioned(
            left: 14,
            bottom: bottomContentOffset,
            child: ValueListenableBuilder<GenieDragSnapshot>(
              valueListenable: _genieDragNotifier,
              child: undoButtonChild,
              builder: (
                BuildContext context,
                GenieDragSnapshot drag,
                Widget? child,
              ) {
                return IgnorePointer(
                  ignoring: drag.isSwiping,
                  child: AnimatedOpacity(
                    key: const ValueKey<String>(
                      'swipe-deck-undo-button-opacity',
                    ),
                    duration: const Duration(milliseconds: 140),
                    opacity: drag.isSwiping ? 0.0 : 1.0,
                    child: child,
                  ),
                );
              },
            ),
          ),

          // 7. SAĞ ALT: Rota Önizlemesi / İleri (Buzlu alt menünün hemen üstünde, çekimde gizlenir)
          Positioned(
            right: 14,
            bottom: bottomContentOffset,
            child: ValueListenableBuilder<GenieDragSnapshot>(
              valueListenable: _genieDragNotifier,
              child: previewButtonChild,
              builder: (
                BuildContext context,
                GenieDragSnapshot drag,
                Widget? child,
              ) {
                return IgnorePointer(
                  ignoring: drag.isSwiping,
                  child: AnimatedOpacity(
                    key: const ValueKey<String>(
                      'swipe-deck-preview-button-opacity',
                    ),
                    duration: const Duration(milliseconds: 140),
                    opacity: drag.isSwiping ? 0.0 : 1.0,
                    child: child,
                  ),
                );
              },
            ),
          ),

          // 8. ÜST ORTA: Liste sonundan kategorize edilmemiş mekanlara dönüldüğünde
          //    ~2 saniye görünüp kaybolan sade mikro bildirim hapı
          Positioned(
            top: 74,
            left: 24,
            right: 24,
            child: IgnorePointer(
              child: ValueListenableBuilder<bool>(
                valueListenable: _showLoopNoticeNotifier,
                builder: (BuildContext context, bool visible, _) {
                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: !visible
                        ? const SizedBox.shrink()
                        : Center(
                            key: const ValueKey<String>(
                              'swipe-deck-loop-notice',
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.20),
                                  width: 1.0,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  PhosphorIcon(
                                    PhosphorIcons.arrowsClockwise(
                                      PhosphorIconsStyle.bold,
                                    ),
                                    size: 14,
                                    color: BeenHereColors.verifiedEmerald,
                                  ),
                                  const SizedBox(width: 7),
                                  const Flexible(
                                    child: Text(
                                      'Kategorize edilmeyen mekanlar tekrar gösteriliyor',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaceGalleryBackdrop extends StatelessWidget {
  const _PlaceGalleryBackdrop({
    required this.place,
    required this.photoIndex,
    this.isPrimaryCard = false,
  });

  final SwipeDeckPlaceItem place;
  final int photoIndex;
  final bool isPrimaryCard;

  Widget _buildPhotoImage(
    String url,
    int safeIdx, {
    required bool includeKey,
  }) {
    if (url.isNotEmpty) {
      return Image.network(
        url,
        key: includeKey
            ? ValueKey<String>('place-photo-${place.id}-$safeIdx')
            : null,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => Image.asset(
          RouteBuilderViewModel.cityPlaceholderAsset,
          fit: BoxFit.cover,
        ),
      );
    }
    return Image.asset(
      RouteBuilderViewModel.cityPlaceholderAsset,
      fit: BoxFit.cover,
    );
  }

  @override
  Widget build(BuildContext context) {
    final safeIdx = place.photoUrls.isEmpty
        ? 0
        : photoIndex.clamp(0, place.photoUrls.length - 1);
    final url = place.photoUrls.isEmpty ? '' : place.photoUrls[safeIdx];

    final List<List<Color>> tintPalettes = <List<Color>>[
      const <Color>[
        Color(0x3806101E),
        Color(0x0506101E),
        Color(0x2E050A12),
        Color(0x48050A12),
      ],
      const <Color>[
        Color(0x381A1026),
        Color(0x051A1026),
        Color(0x2E070B14),
        Color(0x48070B14),
      ],
      const <Color>[
        Color(0x3808241E),
        Color(0x0508241E),
        Color(0x2E060C14),
        Color(0x48060C14),
      ],
    ];
    final palette = tintPalettes[safeIdx % tintPalettes.length];

    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. Net ana fotoğraf
        _buildPhotoImage(url, safeIdx, includeKey: true),

        // 2. Keskin sınır/çizgi olmadan yukarıdan aşağıya piksel bazında
        //    ShaderMask (BlendMode.dstIn) ile kademeli artan buzlu fotoğraf katmanı
        Positioned.fill(
          key: isPrimaryCard
              ? const ValueKey<String>('swipe-deck-bottom-menu-frost')
              : null,
          child: IgnorePointer(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (Rect bounds) {
                return const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: <double>[0.0, 0.66, 0.76, 0.86, 0.94, 1.0],
                  colors: <Color>[
                    Color(0x00FFFFFF), // %0..%66 tamamen net (%0 blur)
                    Color(0x00FFFFFF), // %66'da hala %0 (sıfır sınır çizgisi)
                    Color(0x33FFFFFF), // %76'da %20 buzlu
                    Color(0x8CFFFFFF), // %86'da %55 buzlu
                    Color(0xD9FFFFFF), // %94'te %85 buzlu
                    Color(0xFFFFFFFF), // %100'de %100 buzlu
                  ],
                ).createShader(bounds);
              },
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: 20,
                  sigmaY: 20,
                  tileMode: TileMode.clamp,
                ),
                child: _buildPhotoImage(url, safeIdx, includeKey: false),
              ),
            ),
          ),
        ),

        // 3. Yumuşak atmosferik renk gradyanı
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const <double>[0.0, 0.40, 0.75, 1.0],
              colors: palette,
            ),
          ),
        ),
      ],
    );
  }
}

class _LoadingDeckStateBody extends StatelessWidget {
  const _LoadingDeckStateBody();

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const ValueKey<String>('swipe-deck-loading-indicator'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 68),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 34,
              height: 34,
              child: CircularProgressIndicator(
                strokeWidth: 3.0,
                color: BeenHereColors.verifiedEmerald,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Mekanlar Yükleniyor...',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Seçtiğiniz konumlardaki en iyi duraklar hazırlanıyor.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.72),
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorDeckStateBody extends StatelessWidget {
  const _ErrorDeckStateBody({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const ValueKey<String>('swipe-deck-error-state'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 68),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PhosphorIcon(
              PhosphorIcons.warningCircle(PhosphorIconsStyle.duotone),
              size: 38,
              color: BeenHereColors.primaryCompass,
            ),
            const SizedBox(height: 10),
            const Text(
              'Mekan Destesi Yüklenemedi',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.78),
                height: 1.35,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              key: const ValueKey<String>('swipe-deck-retry-button'),
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: BeenHereColors.primaryCompass,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: PhosphorIcon(
                PhosphorIcons.arrowClockwise(PhosphorIconsStyle.bold),
                size: 16,
              ),
              label: const Text(
                'Tekrar Dene',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectCityDeckPromptBody extends StatelessWidget {
  const _SelectCityDeckPromptBody({
    required this.onSelectCity,
  });

  final VoidCallback onSelectCity;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const ValueKey<String>('swipe-deck-select-city-prompt'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 68),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: BeenHereColors.verifiedEmerald.withValues(alpha: 0.16),
                shape: BoxShape.circle,
                border: Border.all(
                  color: BeenHereColors.verifiedEmerald.withValues(alpha: 0.42),
                ),
              ),
              child: Center(
                child: PhosphorIcon(
                  PhosphorIcons.mapPinArea(PhosphorIconsStyle.duotone),
                  size: 30,
                  color: BeenHereColors.verifiedEmerald,
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Keşfetmek İstediğin Şehri Seç',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Mekanları listelemek ve rotanı oluşturmaya başlamak için en az bir şehir seç.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.78),
                height: 1.35,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              key: const ValueKey<String>('swipe-deck-select-city-cta'),
              onPressed: onSelectCity,
              style: FilledButton.styleFrom(
                backgroundColor: BeenHereColors.verifiedEmerald,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: PhosphorIcon(
                PhosphorIcons.mapPinArea(PhosphorIconsStyle.bold),
                size: 16,
                color: Colors.white,
              ),
              label: const Text(
                'Şehir Seç',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyDeckStateBody extends StatelessWidget {
  const _EmptyDeckStateBody({
    required this.viewModel,
    required this.onOpenFilters,
  });

  final RouteBuilderViewModel viewModel;
  final VoidCallback onOpenFilters;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 68),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PhosphorIcon(
              PhosphorIcons.sparkle(PhosphorIconsStyle.duotone),
              size: 38,
              color: BeenHereColors.verifiedEmerald,
            ),
            const SizedBox(height: 10),
            const Text(
              'Destedeki Tüm Mekanları İncelediniz',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Sol alttan son işlemi geri alabilir, filtreleri genişletebilir veya sağ alttan Rota Önizlemesine geçebilirsiniz.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.75),
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onOpenFilters,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
              ),
              child: const Text('Filtreleri Düzenle'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wireframe 2 Sol Üst & Sağ Üst Yuvarlatılmış Kare Kontrol Butonu
class _GlassSquareControlButton extends StatelessWidget {
  const _GlassSquareControlButton({
    required this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final Key buttonKey;
  final String tooltip;
  final PhosphorIconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.52),
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          key: buttonKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.35),
                width: 1.1,
              ),
            ),
            child: Center(
              child: PhosphorIcon(
                icon,
                size: 20,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Boş mini deste yuvasının iki eşmerkezli kenarı arasında (`outerRadius = 13.0`,
/// `bezelThickness = 3.2`, `innerRadius = 9.8`) ortası tamamen boş parlak metalik
/// gümüş dolgu halkasını çizen `CustomPainter`.
///
/// `PathFillType.evenOdd` ile yalnızca `3.2px` kalınlığındaki halka boyanır;
/// böylece altındaki `BackdropFilter` gerçek arka plan fotoğrafını bulanıklaştırarak
/// şeffaf **Liquid Glass** orta pencere oluşturur.
class ConcentricSilverBezelPainter extends CustomPainter {
  const ConcentricSilverBezelPainter({
    this.outerRadius = 13.0,
    this.bezelThickness = 3.2,
    this.silverGradient = defaultSilverGradient,
  });

  final double outerRadius;
  final double bezelThickness;
  final LinearGradient silverGradient;

  double get innerRadius => outerRadius - bezelThickness;

  static const LinearGradient defaultSilverGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    stops: <double>[0.0, 0.28, 0.52, 0.78, 1.0],
    colors: <Color>[
      Color(0xFFFFFFFF), // Parlak gümüş ışıltısı
      Color(0xFFDCE3EC), // Açık gümüş
      Color(0xFFA7B2C0), // Metalik gölge tonu
      Color(0xFFF4F7FB), // Yansıma şeridi
      Color(0xFFC1CAD6), // Gümüş bitiş
    ],
  );

  @override
  void paint(Canvas canvas, Size size) {
    final Rect outerRect = Offset.zero & size;
    final RRect outerRRect = RRect.fromRectAndRadius(
      outerRect,
      Radius.circular(outerRadius),
    );
    final Rect innerRect = outerRect.deflate(bezelThickness);
    final RRect innerRRect = RRect.fromRectAndRadius(
      innerRect,
      Radius.circular(innerRadius),
    );

    final Path ringPath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRRect(outerRRect)
      ..addRRect(innerRRect);

    // 1. İki eşmerkezli kenar arası parlak metalik gümüş dolgu
    canvas.drawPath(
      ringPath,
      Paint()
        ..shader = silverGradient.createShader(outerRect)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // 2. Dış gümüş/beyaz parlak kontur
    canvas.drawRRect(
      outerRRect.deflate(0.4),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.90)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..isAntiAlias = true,
    );

    // 3. İç Liquid Glass pencere çevresi ince beyaz/gümüş parlak kontur
    canvas.drawRRect(
      innerRRect.inflate(0.375),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.78)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant ConcentricSilverBezelPainter oldDelegate) {
    return oldDelegate.outerRadius != outerRadius ||
        oldDelegate.bezelThickness != bezelThickness ||
        oldDelegate.silverGradient != silverGradient;
  }
}

/// Dış gümüş çerçevenin yalnızca dışına düşen (iç Liquid Glass pencereyi
/// karartmayan) yumuşak derinlik gölgesi çizer.
class _SilverBezelDropShadowPainter extends CustomPainter {
  const _SilverBezelDropShadowPainter({required this.outerRadius});

  final double outerRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect outerRect = Offset.zero & size;
    final RRect outerRRect = RRect.fromRectAndRadius(
      outerRect,
      Radius.circular(outerRadius),
    );
    final Path outsideClip = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(outerRect.inflate(20.0))
      ..addRRect(outerRRect);

    canvas.save();
    canvas.clipPath(outsideClip);
    canvas.drawRRect(
      outerRRect.shift(const Offset(0.0, 3.0)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6.0),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SilverBezelDropShadowPainter oldDelegate) {
    return oldDelegate.outerRadius != outerRadius;
  }
}

/// Wireframe 2 Sol Orta & Sağ Orta Kenar:
/// - Henüz mekan yokken: eşit `3.2px` boşluklu parlak gümüş dış halka ve
///   gerçek şeffaf Liquid Glass (`BackdropFilter`) orta pencere.
/// - Mekan varken: yukarıdan aşağıya birbirinin üstüne binecek şekilde
///   yalnızca maksimum 5 adet bordersız küçük mekan resim kartı.
class _SideEdgeCounterButton extends StatelessWidget {
  const _SideEdgeCounterButton({
    required this.buttonKey,
    required this.sideKey,
    required this.tooltip,
    required this.places,
    required this.onTap,
  });

  static const int maxVisibleMiniCards = 5;
  static const double miniCardSize = 42.0;
  static const double verticalOverlapStep = 22.0;
  static const double emptySlotOuterRadius = 13.0;
  static const double emptySlotBezelThickness = 3.2;
  static const double emptySlotInnerRadius =
      emptySlotOuterRadius - emptySlotBezelThickness;

  final Key buttonKey;
  final String sideKey;
  final String tooltip;
  final List<SwipeDeckPlaceItem> places;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final int count = places.length;
    if (count == 0) {
      return Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: buttonKey,
            onTap: onTap,
            borderRadius: BorderRadius.circular(emptySlotOuterRadius),
            child: SizedBox(
              key: ValueKey<String>('swipe-side-empty-slot-$sideKey'),
              width: miniCardSize,
              height: miniCardSize,
              child: CustomPaint(
                painter: const _SilverBezelDropShadowPainter(
                  outerRadius: emptySlotOuterRadius,
                ),
                foregroundPainter: const ConcentricSilverBezelPainter(
                  outerRadius: emptySlotOuterRadius,
                  bezelThickness: emptySlotBezelThickness,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(emptySlotBezelThickness),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(emptySlotInnerRadius),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            emptySlotInnerRadius,
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: <Color>[
                              Colors.white.withValues(alpha: 0.28),
                              Colors.white.withValues(alpha: 0.08),
                              Colors.white.withValues(alpha: 0.16),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final List<SwipeDeckPlaceItem> visiblePlaces = count > maxVisibleMiniCards
        ? places.sublist(count - maxVisibleMiniCards)
        : places;
    final double stackHeight =
        miniCardSize + (visiblePlaces.length - 1) * verticalOverlapStep;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: buttonKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: miniCardSize,
            height: stackHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (int i = 0; i < visiblePlaces.length; i++)
                  Positioned(
                    top: i * verticalOverlapStep,
                    left: 0,
                    right: 0,
                    child: Container(
                      key: ValueKey<String>(
                        'swipe-side-mini-card-$sideKey-${visiblePlaces[i].id}',
                      ),
                      width: miniCardSize,
                      height: miniCardSize,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0E1520),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.55),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: visiblePlaces[i].photoUrls.isNotEmpty
                          ? Image.network(
                              visiblePlaces[i].photoUrls.first,
                              fit: BoxFit.cover,
                              gaplessPlayback: true,
                              errorBuilder: (_, _, _) => Image.asset(
                                RouteBuilderViewModel.cityPlaceholderAsset,
                                fit: BoxFit.cover,
                              ),
                            )
                          : Image.asset(
                              RouteBuilderViewModel.cityPlaceholderAsset,
                              fit: BoxFit.cover,
                            ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Wireframe 2 Sol Alt & Sağ Alt Yuvarlak Köşe Butonu
class _CircularCornerButton extends StatelessWidget {
  const _CircularCornerButton({
    required this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.isEnabled,
    required this.accentColor,
    required this.onTap,
  });

  final Key buttonKey;
  final String tooltip;
  final PhosphorIconData icon;
  final bool isEnabled;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: isEnabled ? 1.0 : 0.45,
        child: Material(
          color: Colors.black.withValues(alpha: 0.58),
          shape: const CircleBorder(),
          child: InkWell(
            key: buttonKey,
            onTap: isEnabled ? onTap : null,
            customBorder: const CircleBorder(),
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isEnabled
                      ? accentColor.withValues(alpha: 0.85)
                      : Colors.white.withValues(alpha: 0.30),
                  width: 1.2,
                ),
              ),
              child: Center(
                child: PhosphorIcon(
                  icon,
                  size: 20,
                  color: isEnabled ? accentColor : Colors.white70,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterToggleChip extends StatelessWidget {
  const _FilterToggleChip({
    required this.chipKey,
    required this.label,
    required this.isSelected,
    required this.accentColor,
    required this.onTap,
  });

  final Key chipKey;
  final String label;
  final bool isSelected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected
          ? accentColor.withValues(alpha: 0.18)
          : BeenHereColors.background,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        key: chipKey,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(11),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: isSelected ? accentColor : BeenHereColors.borderSubtle,
              width: isSelected ? 1.2 : 0.9,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isSelected) ...[
                Icon(
                  Icons.check_rounded,
                  size: 14,
                  color: accentColor,
                ),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected ? accentColor : BeenHereColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sol üstteki kategori butonunun hemen altında yer alan ayrı Gezgin Filtresi butonu.
/// - Seçim yokken: yalnızca içi boş (outline) insan figürü ikonu (`44x44` cam buton).
/// - Seçim varken: dolu insan figürü + emerald vurgu çerçevesi ve yanında kompakt özet pill.
class _DeckTravelerFilterControl extends StatelessWidget {
  const _DeckTravelerFilterControl({
    required this.viewModel,
    required this.onTap,
  });

  final RouteBuilderViewModel viewModel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasSelection = viewModel.activeDeckTravelers.isNotEmpty;
    final accent = BeenHereColors.verifiedEmerald;

    final squareButton = Tooltip(
      message: hasSelection
          ? 'Gezgin Seçimi (${viewModel.activeDeckTravelerSummaryLabel})'
          : 'Gezgin Seçimi',
      child: Material(
        color: hasSelection
            ? Colors.black.withValues(alpha: 0.64)
            : Colors.black.withValues(alpha: 0.52),
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          key: const ValueKey<String>('swipe-deck-traveler-filter-button'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: hasSelection
                    ? accent
                    : Colors.white.withValues(alpha: 0.35),
                width: hasSelection ? 1.5 : 1.1,
              ),
            ),
            child: Center(
              child: PhosphorIcon(
                hasSelection
                    ? PhosphorIcons.user(PhosphorIconsStyle.fill)
                    : PhosphorIcons.user(PhosphorIconsStyle.regular),
                size: 20,
                color: hasSelection ? accent : Colors.white,
              ),
            ),
          ),
        ),
      ),
    );

    if (!hasSelection) {
      return squareButton;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        squareButton,
        const SizedBox(width: 8),
        Flexible(
          child: Material(
            color: Colors.black.withValues(alpha: 0.58),
            borderRadius: BorderRadius.circular(11),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(11),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.72),
                    width: 1.1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        viewModel.activeDeckTravelerSummaryLabel,
                        key: const ValueKey<String>(
                          'swipe-deck-active-traveler-label',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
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

/// Gezgin Seçimi alt çekmecesindeki 2'li Yerel / Global kapsam seçici butonu
class _TravelerScopeSegmentButton extends StatelessWidget {
  const _TravelerScopeSegmentButton({
    required this.buttonKey,
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.accentColor,
    required this.onTap,
  });

  final Key buttonKey;
  final String label;
  final PhosphorIconData icon;
  final bool isSelected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected
          ? accentColor.withValues(alpha: 0.16)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? accentColor : Colors.transparent,
              width: 1.1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              PhosphorIcon(
                icon,
                size: 16,
                color: isSelected ? accentColor : BeenHereColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color:
                        isSelected ? accentColor : BeenHereColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Gezgin Seçimi alt çekmecesindeki tekil gezgin seçim kartı
class _DeckTravelerOptionCard extends StatelessWidget {
  const _DeckTravelerOptionCard({
    required this.cardKey,
    required this.traveler,
    required this.isSelected,
    required this.onTap,
  });

  final Key cardKey;
  final DeckTravelerItem traveler;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = BeenHereColors.verifiedEmerald;

    return Material(
      color: isSelected
          ? accent.withValues(alpha: 0.10)
          : BeenHereColors.background,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: cardKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? accent : BeenHereColors.borderSubtle,
              width: isSelected ? 1.35 : 0.9,
            ),
          ),
          child: Row(
            children: [
              // Sol: Avatar (fotoğraf veya baş harf) + bayrak rozeti
              SizedBox(
                width: 44,
                height: 44,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected
                            ? accent.withValues(alpha: 0.22)
                            : BeenHereColors.surface,
                        border: Border.all(
                          color: isSelected
                              ? accent
                              : BeenHereColors.borderSubtle,
                          width: 1.1,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.center,
                      child: traveler.avatarUrl.isNotEmpty
                          ? Image.network(
                              traveler.avatarUrl,
                              fit: BoxFit.cover,
                              width: 42,
                              height: 42,
                              errorBuilder: (_, _, _) => Text(
                                traveler.initials,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: isSelected
                                      ? accent
                                      : BeenHereColors.textPrimary,
                                ),
                              ),
                            )
                          : Text(
                              traveler.initials,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: isSelected
                                    ? accent
                                    : BeenHereColors.textPrimary,
                              ),
                            ),
                    ),
                    Positioned(
                      right: -1,
                      bottom: -1,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: BeenHereColors.surface,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: BeenHereColors.borderSubtle,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          traveler.flagEmoji,
                          style: const TextStyle(fontSize: 11, height: 1.0),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 12),

              // Orta: Gezgin adı, konum + rütbe, rota sayısı
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      traveler.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: BeenHereColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      traveler.locationAndRankLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: BeenHereColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${traveler.routesCount} Rota',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isSelected ? accent : BeenHereColors.goldLeague,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 10),

              // Sağ: Çoklu seçim tik göstergesi
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? accent : Colors.transparent,
                  border: Border.all(
                    color: isSelected ? accent : BeenHereColors.borderSubtle,
                    width: 1.4,
                  ),
                ),
                child: isSelected
                    ? const Icon(
                        Icons.check_rounded,
                        size: 15,
                        color: Colors.white,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// SADELEŞTİRİLMİŞ 2 SEKMELİ "MEKAN FİLTRESİ" ÇEKMECESİ
// Sekmeler: Konum | Kaynak
// =============================================================================
class _RouteSettingsSheetContent extends StatefulWidget {
  const _RouteSettingsSheetContent({
    required this.viewModel,
    required this.initialTabIndex,
    required this.onApply,
    required this.onClose,
    required this.onOpenPrivateTours,
  });

  final RouteBuilderViewModel viewModel;
  final int initialTabIndex;
  final VoidCallback onApply;
  final VoidCallback onClose;
  final VoidCallback onOpenPrivateTours;

  @override
  State<_RouteSettingsSheetContent> createState() =>
      _RouteSettingsSheetContentState();
}

class _RouteSettingsSheetContentState
    extends State<_RouteSettingsSheetContent> {
  late int _activeTabIndex;

  @override
  void initState() {
    super.initState();
    _activeTabIndex = widget.initialTabIndex.clamp(0, 1);
  }

  Future<void> _confirmResetSwipeDeckProgress(BuildContext context) async {
    final vm = widget.viewModel;
    HapticFeedback.mediumImpact();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final isDark = BeenHereThemeController.instance.isDark;
        final warningAccent =
            isDark ? const Color(0xFFFFCA28) : const Color(0xFFD97706);
        final dangerBg =
            isDark ? const Color(0xFFE57373) : const Color(0xFFC62828);

        return AlertDialog(
          key: const ValueKey<String>('swipe-deck-reset-warning-dialog'),
          backgroundColor: BeenHereColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: BeenHereColors.borderSubtle),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
          contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          title: Row(
            children: [
              PhosphorIcon(
                PhosphorIcons.warning(PhosphorIconsStyle.duotone),
                size: 22,
                color: warningAccent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Mekan Seçimlerini Sıfırla',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: BeenHereColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'Şu ana kadar sağa (${vm.selectedDeckPlaces.length}) ve sola (${vm.dismissedDeckPlaces.length}) kaydırdığınız mekan seçimleri ve günlük planınız sıfırlanacak. Konum ve kaynak ayarlarınız korunacaktır.',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: BeenHereColors.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              key: const ValueKey<String>('swipe-deck-reset-warning-cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                'Vazgeç',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: BeenHereColors.textSecondary,
                ),
              ),
            ),
            FilledButton(
              key: const ValueKey<String>('swipe-deck-reset-warning-confirm'),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                vm.resetSwipeDeckProgress();
              },
              style: FilledButton.styleFrom(
                backgroundColor: dangerBg,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Sıfırla',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTabBody(BuildContext context, RouteBuilderViewModel vm) {
    switch (_activeTabIndex) {
      case 0:
        return RouteLocationsSelectorBody(
          key: const ValueKey<String>('route-settings-body-locations'),
          viewModel: vm,
        );
      case 1:
      default:
        return _RouteSettingsSourceTabBody(
          key: const ValueKey<String>('route-settings-body-source'),
          viewModel: vm,
          onOpenPrivateTours: widget.onOpenPrivateTours,
          onTapResetDeck: () => _confirmResetSwipeDeckProgress(context),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (ctx, _) {
        final vm = widget.viewModel;
        final isDark = BeenHereThemeController.instance.isDark;
        final accent = isDark
            ? BeenHereColors.primaryCompass
            : BeenHereColors.verifiedEmerald;
        final primaryFg =
            isDark ? BeenHereDarkColors.background : Colors.white;
        final viewInsetsBottom = MediaQuery.viewInsetsOf(ctx).bottom;
        final viewportHeight = MediaQuery.sizeOf(ctx).height;
        final maxAvailableHeight =
            (viewportHeight - viewInsetsBottom).clamp(260.0, viewportHeight);
        final targetHeight = maxAvailableHeight.toDouble();

        final tabs = <({
          int index,
          Key key,
          String label,
          PhosphorIconData icon,
        })>[
          (
            index: 0,
            key: const ValueKey<String>('route-settings-tab-locations'),
            label: 'Konum',
            icon: PhosphorIcons.mapPin(PhosphorIconsStyle.duotone),
          ),
          (
            index: 1,
            key: const ValueKey<String>('route-settings-tab-source'),
            label: 'Kaynak',
            icon: PhosphorIcons.slidersHorizontal(PhosphorIconsStyle.duotone),
          ),
        ];

        return Padding(
          padding: EdgeInsets.only(bottom: viewInsetsBottom),
          child: SizedBox(
            height: targetHeight,
            child: SafeArea(
              key: const ValueKey<String>('swipe-deck-route-settings-sheet'),
              top: true,
              bottom: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: BeenHereColors.borderSubtle,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 10, 8, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Mekan Filtresi',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: BeenHereColors.textPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          key: const ValueKey<String>(
                            'route-settings-close-button',
                          ),
                          onPressed: widget.onClose,
                          tooltip: 'Kapat',
                          icon: Icon(
                            Icons.close_rounded,
                            color: BeenHereColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 2 Kompakt Sekme Çubuğu (Konum | Kaynak)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        for (int idx = 0; idx < tabs.length; idx++) ...[
                          if (idx > 0) const SizedBox(width: 8),
                          Expanded(
                            child: Builder(
                              builder: (_) {
                                final tab = tabs[idx];
                                final isSelected = _activeTabIndex == tab.index;
                                return Material(
                                  color: isSelected
                                      ? accent
                                      : BeenHereColors.background,
                                  borderRadius: BorderRadius.circular(12),
                                  child: InkWell(
                                    key: tab.key,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      FocusManager.instance.primaryFocus
                                          ?.unfocus();
                                      setState(
                                        () => _activeTabIndex = tab.index,
                                      );
                                    },
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      height: 44,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: isSelected
                                              ? accent
                                              : BeenHereColors.borderSubtle,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          PhosphorIcon(
                                            tab.icon,
                                            size: 16,
                                            color: isSelected
                                                ? primaryFg
                                                : BeenHereColors.textSecondary,
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              tab.label,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w800,
                                                color: isSelected
                                                    ? primaryFg
                                                    : BeenHereColors
                                                        .textPrimary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Divider(height: 1, color: BeenHereColors.borderSubtle),

                  // Aktif Sekme Gövdesi
                  Expanded(
                    child: ClipRect(
                      child: _buildTabBody(ctx, vm),
                    ),
                  ),

                  // Alt Sabit Aksiyon Çubuğu
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    decoration: BoxDecoration(
                      color: BeenHereColors.surface,
                      border: Border(
                        top: BorderSide(color: BeenHereColors.borderSubtle),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                vm.swipeDeckHeaderTitleLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: BeenHereColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                vm.compactDeckSourceSummaryLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: BeenHereColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          height: 42,
                          child: FilledButton(
                            key: const ValueKey<String>(
                              'route-settings-apply-button',
                            ),
                            onPressed: widget.onApply,
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: primaryFg,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Uygula',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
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
      },
    );
  }
}

class _RouteSettingsSourceTabBody extends StatelessWidget {
  const _RouteSettingsSourceTabBody({
    super.key,
    required this.viewModel,
    required this.onOpenPrivateTours,
    required this.onTapResetDeck,
  });

  final RouteBuilderViewModel viewModel;
  final VoidCallback onOpenPrivateTours;
  final VoidCallback onTapResetDeck;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final isDark = BeenHereThemeController.instance.isDark;
    final dangerColor =
        isDark ? const Color(0xFFFF8A80) : const Color(0xFFC62828);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: BeenHereColors.background,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: BeenHereColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Rota Kaynakları & Tur Şirketleri',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: BeenHereColors.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const ValueKey<String>('filter-sheet-reset-button'),
                    onPressed: vm.resetDeckFilters,
                    child: const Text('Varsayılan'),
                  ),
                ],
              ),
              Text(
                'Filtreler çoklu şekilde seçilebilir. Tur şirketleri seçilirse özel turlar sayfasına geçilir.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.38,
                  color: BeenHereColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _FilterToggleChip(
                    chipKey: const ValueKey<String>('filter-source-original'),
                    label: 'Özgün Rota',
                    isSelected: vm.activeDeckSourceModes.contains(
                      RouteDeckSourceMode.originalRoute,
                    ),
                    accentColor: BeenHereColors.verifiedEmerald,
                    onTap: () => vm.toggleDeckSourceMode(
                      RouteDeckSourceMode.originalRoute,
                    ),
                  ),
                  _FilterToggleChip(
                    chipKey: const ValueKey<String>('filter-source-traveler'),
                    label: 'Gezgin Rotaları',
                    isSelected: vm.activeDeckSourceModes.contains(
                      RouteDeckSourceMode.travelerRoutes,
                    ),
                    accentColor: BeenHereColors.primaryCompass,
                    onTap: () => vm.toggleDeckSourceMode(
                      RouteDeckSourceMode.travelerRoutes,
                    ),
                  ),
                  _FilterToggleChip(
                    chipKey: const ValueKey<String>(
                      'filter-source-private-tours',
                    ),
                    label: 'Özel Turlar (Tur Şirketleri) ↗',
                    isSelected: false,
                    accentColor: BeenHereColors.goldLeague,
                    onTap: onOpenPrivateTours,
                  ),
                ],
              ),
            ],
          ),
        ),
        if (vm.hasSwipedDeckProgress) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: dangerColor.withValues(alpha: isDark ? 0.12 : 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: dangerColor.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Seçili (${vm.selectedDeckPlaces.length}) ve geçilen (${vm.dismissedDeckPlaces.length}) mekanları sıfırlayıp sıfırdan başlayabilirsiniz.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.38,
                    color: BeenHereColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const ValueKey<String>(
                    'route-settings-reset-deck-button',
                  ),
                  onPressed: onTapResetDeck,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: dangerColor,
                    side: BorderSide(
                      color: dangerColor.withValues(alpha: 0.6),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: PhosphorIcon(
                    PhosphorIcons.arrowCounterClockwise(
                      PhosphorIconsStyle.bold,
                    ),
                    size: 16,
                    color: dangerColor,
                  ),
                  label: const Text(
                    'Mekan Seçimlerini Sıfırla',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// =============================================================================
// MEKAN ÖZETİ & ✨ AI BAKIŞI BOTTOM SHEET İÇERİĞİ
// =============================================================================
class _SwipePlaceSummarySheetContent extends StatefulWidget {
  const _SwipePlaceSummarySheetContent({
    required this.viewModel,
    required this.place,
    required this.onClose,
    required this.onSkip,
    required this.onAdd,
  });

  final RouteBuilderViewModel viewModel;
  final SwipeDeckPlaceItem place;
  final VoidCallback onClose;
  final VoidCallback onSkip;
  final VoidCallback onAdd;

  @override
  State<_SwipePlaceSummarySheetContent> createState() =>
      _SwipePlaceSummarySheetContentState();
}

class _SwipePlaceSummarySheetContentState
    extends State<_SwipePlaceSummarySheetContent> {
  @override
  void initState() {
    super.initState();
    if (widget.viewModel.isPlaceAiOverviewRemoteEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(widget.viewModel.loadPlaceAiOverview(widget.place.id));
      });
    }
  }

  /// Öncelik sırasıyla detay gövdesi üretir:
  /// 1) AI Bakışı yükleniyorsa -> yalnızca yükleniyor kartı
  /// 2) AI Bakışı başarılıysa (`overview.hasContent`) -> YALNIZCA ✨ AI Bakışı
  /// 3) Aksi halde (devre dışı / `available == false` / ağ hatası) -> fallback `short_summary`
  ///    (+ ağ hatası varsa altında kompakt 'Tekrar Dene' çubuğu)
  Widget _buildPrimaryOrFallbackBody(BuildContext context) {
    final vm = widget.viewModel;
    final place = widget.place;
    final isRemote = vm.isPlaceAiOverviewRemoteEnabled;
    final isLoading = vm.isLoadingAiOverviewForPlace(place.id);
    final PlaceAiOverview? overview = vm.aiOverviewForPlace(place.id);
    final String? error = vm.aiOverviewErrorForPlace(place.id);
    final bool isPendingInitialAiLoad =
        isRemote && overview == null && error == null;

    // Öncelik 1: AI Bakışı yükleniyor (short_summary tekrar etmez)
    if (isRemote && (isLoading || isPendingInitialAiLoad)) {
      return Container(
        key: const ValueKey<String>('swipe-card-place-ai-overview-section'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              key: const ValueKey<String>(
                'swipe-card-place-ai-overview-loading',
              ),
              children: [
                SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: BeenHereColors.secondaryAmber,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Mekan özeti hazırlanıyor...',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: BeenHereColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    // Öncelik 2: AI Bakışı başarılı -> YALNIZCA ✨ AI Bakışı (short_summary gösterilmez)
    if (isRemote && overview != null && overview.hasContent) {
      return Container(
        key: const ValueKey<String>('swipe-card-place-ai-overview-section'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (overview.summary.isNotEmpty) ...[
              Text(
                overview.summary,
                key: const ValueKey<String>(
                  'swipe-card-place-ai-overview-summary',
                ),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                  height: 1.55,
                  color: BeenHereColors.textSecondary,
                ),
              ),
            ],
            if (overview.sectionTitle.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                overview.sectionTitle,
                key: const ValueKey<String>(
                  'swipe-card-place-ai-overview-section-title',
                ),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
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
                  child: _buildAiBulletRow(overview.bullets[i], i),
                ),
            ],
            if (overview.sources.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final source in overview.sources)
                    _buildAiSourceChip(source),
                ],
              ),
            ],
          ],
        ),
      );
    }

    // Fallback Durumu: AI Bakışı devre dışı / başarısız -> short_summary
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
                PhosphorIcon(
                  PhosphorIcons.sparkle(PhosphorIconsStyle.fill),
                  size: 14,
                  color: BeenHereColors.secondaryAmber,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Mekan özeti yüklenemedi',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: BeenHereColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: BeenHereColors.primaryCompass.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    key: const ValueKey<String>(
                      'swipe-card-place-ai-overview-retry',
                    ),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      unawaited(
                        vm.loadPlaceAiOverview(place.id, forceRefresh: true),
                      );
                    },
                    borderRadius: BorderRadius.circular(999),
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
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PhosphorIcon(
                            PhosphorIcons.arrowClockwise(
                              PhosphorIconsStyle.bold,
                            ),
                            size: 12,
                            color: BeenHereColors.primaryCompass,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Tekrar Dene',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: BeenHereColors.primaryCompass,
                            ),
                          ),
                        ],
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
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 1.55,
              color: BeenHereColors.textPrimary,
            ),
          ),
          if (retryBar != null) ...[
            const SizedBox(height: 14),
            retryBar,
          ],
        ],
      );
    }

    if (retryBar != null) {
      return retryBar;
    }

    if (place.hasAiOverviewSummary) {
      return Text(
        place.aiOverviewSummary!.trim(),
        key: const ValueKey<String>('swipe-card-place-ai-overview-summary'),
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          height: 1.55,
          color: BeenHereColors.textPrimary,
        ),
      );
    }

    return Text(
      'Bu mekan için henüz özet bilgisi bulunmuyor.',
      key: const ValueKey<String>('swipe-card-place-summary-empty'),
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        height: 1.5,
        color: BeenHereColors.textSecondary,
      ),
    );
  }

  Widget _buildAiBulletRow(PlaceAiOverviewBullet bullet, int index) {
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
              color: BeenHereColors.secondaryAmber,
            ),
          ),
          if (bullet.title.isNotEmpty)
            TextSpan(
              text: bullet.text.isNotEmpty ? '${bullet.title}: ' : bullet.title,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          if (bullet.text.isNotEmpty)
            TextSpan(
              text: bullet.text,
              style: const TextStyle(fontWeight: FontWeight.w400),
            ),
        ],
      ),
      key: ValueKey<String>('swipe-card-place-ai-overview-bullet-$index'),
    );
  }

  Widget _buildAiSourceChip(PlaceAiOverviewSource source) {
    final label = source.title.isNotEmpty ? source.title : source.url;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 260),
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

  Future<void> _openInMaps(PlaceDetailInfo detail) async {
    final params = <String, String>{
      'api': '1',
      'query': detail.hasCoordinates
          ? '${detail.latitude},${detail.longitude}'
          : (detail.address ?? widget.place.name),
      if (detail.googlePlaceId != null)
        'query_place_id': detail.googlePlaceId!,
    };
    final uri = Uri.https('www.google.com', '/maps/search/', params);
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Harita açılamadı.')),
      );
    }
  }

  List<PlaceDetailStat> _buildStats(PlaceDetailInfo detail, DateTime nowUtc) {
    final closing = detail.todayClosingLabel(nowUtc);
    return <PlaceDetailStat>[
      PlaceDetailStat(
        icon: PhosphorIcons.clock(PhosphorIconsStyle.regular),
        label: 'Ort. Süre',
        value: RouteBuilderViewModel.formatDurationTr(
          widget.place.estimatedDurationMinutes,
        ),
        keyName: 'duration',
      ),
      if (closing != null)
        PlaceDetailStat(
          icon: PhosphorIcons.storefront(PhosphorIconsStyle.regular),
          label: closing == 'Kapalı' ? 'Bugün' : 'Kapanış',
          value: closing,
          keyName: 'closing',
        ),
      if (detail.foundedYear != null)
        PlaceDetailStat(
          icon: PhosphorIcons.bank(PhosphorIconsStyle.regular),
          label: 'Kuruluş',
          value: '${detail.foundedYear}',
          keyName: 'founded',
        ),
    ];
  }

  Widget _buildAtmosphereCard(PlaceDetailInfo detail) {
    return PlaceDetailSectionCard(
      key: const ValueKey<String>('place-detail-traveler-tips'),
      icon: PhosphorIcons.lightbulb(PhosphorIconsStyle.regular),
      title: 'Atmosfer & Gezgin İpucu',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final warning in detail.warnings.take(4))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: BeenHereColors.textSecondary,
                  ),
                  children: [
                    TextSpan(
                      text: '• ${warning.label}',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: BeenHereColors.textPrimary,
                      ),
                    ),
                    if (warning.votes > 0)
                      TextSpan(text: '  ·  ${warning.votes} gezgin bildirdi'),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final detail = place.detail;
    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.92;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final nowUtc = DateTime.now().toUtc();

    final locationParts = <String>[
      [
        if (detail.district.isNotEmpty) detail.district,
        if (place.cityName.trim().isNotEmpty) place.cityName.trim(),
      ].join(', '),
      if (place.countryName.trim().isNotEmpty) place.countryName.trim(),
    ].where((part) => part.isNotEmpty).toList();
    final locationLine = locationParts.join(' · ');
    final addressSubtitle = <String>[
      if (detail.district.isNotEmpty) detail.district,
      if (place.cityName.trim().isNotEmpty) place.cityName.trim(),
    ].join(' · ');

    final hoursSummary = detail.openingHoursSummary(nowUtc);
    final photos = detail.gallery.isNotEmpty
        ? detail.gallery
        : place.photoUrls
            .map((url) => PlaceGalleryPhoto(url: url))
            .toList(growable: false);

    const gap = SizedBox(height: 14);

    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final isAlreadyAdded = widget.viewModel.selectedDeckPlaces
            .any((selected) => selected.id == place.id);
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxSheetHeight),
          child: SafeArea(
            top: false,
            child: Padding(
              key: const ValueKey<String>('swipe-card-place-summary-sheet'),
              padding: EdgeInsets.fromLTRB(
                18,
                10,
                18,
                bottomInset > 0 ? 12 : 18,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: BeenHereColors.borderSubtle,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  PlaceDetailHeader(
                    name: place.name,
                    locationLine: locationLine,
                    onClose: widget.onClose,
                    categoryLabel: detail.categoryLabel,
                    isOpenNow: detail.isOpenAt(nowUtc),
                    rating: detail.hasRating ? detail.rating : null,
                    ratingCount: detail.ratingCount,
                  ),
                  const SizedBox(height: 14),
                  Flexible(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          PlaceDetailStatsRow(
                            stats: _buildStats(detail, nowUtc),
                          ),
                          gap,
                          PlaceDetailSectionCard(
                            key: const ValueKey<String>(
                              'place-detail-overview-card',
                            ),
                            icon: PhosphorIcons.sparkle(
                              PhosphorIconsStyle.regular,
                            ),
                            title: 'Mekan Özeti',
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildPrimaryOrFallbackBody(context),
                                if (detail.vibes.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  Wrap(
                                    key: const ValueKey<String>(
                                      'place-detail-vibes',
                                    ),
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      for (final vibe in detail.vibes.take(4))
                                        PlaceDetailPill(
                                          label: vibe,
                                          background: BeenHereColors.surface,
                                          borderColor:
                                              BeenHereColors.borderSubtle,
                                        ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (photos.isNotEmpty) ...[
                            gap,
                            PlaceDetailPhotoStrip(
                              photos: photos,
                              placeholderAsset:
                                  RouteBuilderViewModel.cityPlaceholderAsset,
                            ),
                          ],
                          if (detail.warnings.isNotEmpty) ...[
                            gap,
                            _buildAtmosphereCard(detail),
                          ],
                          if (detail.address != null) ...[
                            gap,
                            PlaceDetailAddressCard(
                              address: detail.address!,
                              subtitle: addressSubtitle,
                              onOpenMap: () => _openInMaps(detail),
                            ),
                          ],
                          if (hoursSummary != null) ...[
                            gap,
                            PlaceDetailOpeningHoursCard(
                              summary: hoursSummary,
                              lines: detail.weekdayDescriptions,
                              highlightIndex:
                                  detail.weekdayDescriptions.length == 7
                                      ? detail.todayDescriptionIndex(nowUtc)
                                      : null,
                            ),
                          ],
                          gap,
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  PlaceDetailBottomActions(
                    onSkip: widget.onSkip,
                    onAdd: widget.onAdd,
                    isAlreadyAdded: isAlreadyAdded,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
