import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/been_here_theme.dart';
import '../view_models/route_builder_view_model.dart';
import 'discovery_deck_faces.dart';
import 'door_swing_card.dart';
import 'route_day_planning_view.dart';
import 'route_parameters_selectors.dart';
import 'route_requirements_view.dart';

export 'discovery_deck_faces.dart';
export 'door_swing_card.dart';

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
  late final ValueNotifier<SwipeDragSnapshot> _genieDragNotifier;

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
  late final AnimationController _flipController;

  /// Üstteki mini kartlarla açılan "Seçilenler / Seçilmeyenler" katmanı.
  bool _isBatchOverlayOpen = false;
  bool _batchShowsSelected = true;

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
    _genieDragNotifier = ValueNotifier<SwipeDragSnapshot>(
      SwipeDragSnapshot.idle,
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

    _flipController = AnimationController(
      vsync: this,
      duration: flipDuration,
      value: 1.0,
    )..addStatusListener((AnimationStatus status) {
        if (status == AnimationStatus.completed && mounted) {
          // Dikey kaydırma yalnızca ön yüzde etkin; durum değişimini yansıt.
          setState(() {});
        }
      });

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
    _flipController.dispose();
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
      if (_flipToAngle != 0.0 || _flipController.isAnimating) {
        _resetFlip();
        if (mounted) setState(() {});
      }
      if (_genieDragNotifier.value.isAnimatingSnapBack) {
        _snapBackController.stop();
        _dragOffsetDx = 0.0;
        _animDirection = 0;
        _genieDragNotifier.value = SwipeDragSnapshot.idle;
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
    _genieDragNotifier.value = SwipeDragSnapshot(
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
    _genieDragNotifier.value = SwipeDragSnapshot.idle;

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
    _genieDragNotifier.value = SwipeDragSnapshot(
      progress: nextProgress,
      direction: _animDirection,
      isAnimatingSnapBack: true,
    );
  }

  void _onSnapBackStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    _animDirection = 0;
    _dragOffsetDx = 0.0;
    _genieDragNotifier.value = SwipeDragSnapshot.idle;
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
    final SwipeDragSnapshot current = _genieDragNotifier.value;
    if (current.isAnimatingSnapBack) {
      _snapBackController.stop();
    }
    final int targetDirection = isRight ? 1 : -1;
    _animStartProgress =
        current.direction == targetDirection ? current.progress : 0.0;
    _animDirection = targetDirection;
    _genieDragNotifier.value = SwipeDragSnapshot(
      progress: _animStartProgress,
      direction: targetDirection,
      isAnimatingSwipeOut: true,
    );
    _swipeOutController.forward(from: 0.0);
  }

  void _startSnapBackAnimation() {
    final SwipeDragSnapshot current = _genieDragNotifier.value;
    if (current.progress <= 0.001) {
      _dragOffsetDx = 0.0;
      _animDirection = 0;
      _genieDragNotifier.value = SwipeDragSnapshot.idle;
      return;
    }
    _animStartProgress = current.progress;
    _animDirection = current.direction;
    _genieDragNotifier.value = SwipeDragSnapshot(
      progress: current.progress,
      direction: current.direction,
      isAnimatingSnapBack: true,
    );
    _snapBackController.forward(from: 0.0);
  }

  void _handleHorizontalDragUpdate(DragUpdateDetails details) {
    final SwipeDragSnapshot current = _genieDragNotifier.value;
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
      _genieDragNotifier.value = SwipeDragSnapshot(
        progress: progress,
        direction: direction,
      );
    } else {
      _genieDragNotifier.value = SwipeDragSnapshot.idle;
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

  double _flipDragDx = 0.0;

  void _handleFlipDragStart(DragStartDetails details) {
    _flipDragDx = 0.0;
  }

  void _handleFlipDragUpdate(DragUpdateDetails details) {
    _flipDragDx += details.delta.dx;
  }

  void _handleFlipDragEnd(DragEndDetails details) {
    final double dx = _flipDragDx;
    final double velocity = details.primaryVelocity ?? 0.0;
    _flipDragDx = 0.0;
    if (_isVerticalInteractionActive ||
        _genieDragNotifier.value.isAnimatingSwipeOut) {
      return;
    }
    final bool triggered = dx.abs() > flipSwipeThreshold ||
        velocity.abs() > swipeVelocityThreshold;
    if (!triggered) return;
    final double sign = dx.abs() > flipSwipeThreshold ? dx : velocity;
    _flipBy(sign > 0 ? 1 : -1);
  }

  void _handleFlipDragCancel() {
    _flipDragDx = 0.0;
  }
  Future<void> _showRouteSettingsSheet(BuildContext context) async {
    HapticFeedback.selectionClick();
    final vm = widget.viewModel;
    final initialCountryCodes = Set<String>.from(
      vm.effectiveSelectedCountryCodes,
    );
    final initialCityKeys = Set<String>.from(vm.selectedCityKeys);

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
            onApply: () => Navigator.of(sheetContext).pop(),
            onClose: () => Navigator.of(sheetContext).pop(),
          );
        },
      );
    } finally {
      vm.clearManualLocationSearch();
    }

    if (!mounted) return;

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
                            child: _buildManualSearchBody(
                              vm: vm,
                              searchQuery: searchQuery,
                              results: results,
                              selectedIds: selectedIds,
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

  /// Elle Mekan Arama çekmecesinin gövdesi: DB sonuçları, DB'de sonuç yoksa
  /// "arama motorlarında aramak ister misiniz?" sorusu ve onaylı Google araması.
  Widget _buildManualSearchBody({
    required RouteBuilderViewModel vm,
    required String searchQuery,
    required List<SwipeDeckPlaceItem> results,
    required Set<String> selectedIds,
  }) {
    final remote = vm.isSwipeDeckRemoteEnabled;
    if (remote && vm.isSearchingRemoteDeckPlaces && results.isEmpty) {
      return const Padding(
        key: ValueKey<String>('manual-search-loading-indicator'),
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2.6)),
      );
    }
    if (remote &&
        vm.remoteManualSearchErrorMessage != null &&
        results.isEmpty) {
      return _buildManualSearchMessage(
        message: vm.remoteManualSearchErrorMessage!,
        actionLabel: 'Tekrar Dene',
        onAction: () => unawaited(vm.searchDeckPlacesRemote(searchQuery)),
      );
    }
    if (results.isNotEmpty) {
      return _buildManualSearchResultsList(
        vm: vm,
        places: results,
        selectedIds: selectedIds,
      );
    }

    final trimmedQuery = searchQuery.trim();
    final googleStatus = vm.manualGoogleSearchStatus;
    final isGoogleStateForQuery = vm.manualGoogleSearchQuery == trimmedQuery;

    if (remote && isGoogleStateForQuery) {
      switch (googleStatus) {
        case ManualGoogleSearchStatus.searching:
          return Padding(
            key: const ValueKey<String>('manual-google-search-loading'),
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(strokeWidth: 2.6),
                ),
                const SizedBox(height: 14),
                _buildSearchedLocationsLine(vm),
              ],
            ),
          );
        case ManualGoogleSearchStatus.error:
          return _buildManualSearchMessage(
            message: vm.manualGoogleSearchErrorMessage ??
                'Arama motorunda arama yapılırken bir hata oluştu.',
            actionLabel: 'Tekrar Dene',
            onAction: () =>
                unawaited(vm.searchDeckPlacesOnGoogle(trimmedQuery)),
          );
        case ManualGoogleSearchStatus.done:
          final googleResults = vm.manualGoogleSearchResults;
          if (googleResults.isEmpty) {
            return Column(
              key: const ValueKey<String>('manual-google-search-empty'),
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildManualSearchMessage(
                  message: 'Seçili konumlarda bu mekanı bulamadık.',
                ),
                _buildSearchedLocationsLine(vm),
              ],
            );
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _buildSearchedLocationsLine(
                  vm,
                  textAlign: TextAlign.start,
                ),
              ),
              Flexible(
                child: _buildManualSearchResultsList(
                  vm: vm,
                  places: googleResults,
                  selectedIds: selectedIds,
                ),
              ),
            ],
          );
        case ManualGoogleSearchStatus.idle:
          break;
      }
    }

    if (vm.shouldOfferManualGoogleSearch(searchQuery)) {
      return Container(
        key: const ValueKey<String>('manual-google-search-prompt'),
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: BeenHereColors.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: BeenHereColors.borderSubtle),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PhosphorIcon(
              PhosphorIcons.magnifyingGlass(PhosphorIconsStyle.duotone),
              size: 28,
              color: BeenHereColors.textSecondary,
            ),
            const SizedBox(height: 10),
            Text(
              'Arattığınız mekanı bulamadık, bu mekanı arama motorlarında aramak ister misiniz?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                height: 1.35,
                color: BeenHereColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              key: const ValueKey<String>('manual-google-search-button'),
              onPressed: () {
                HapticFeedback.selectionClick();
                unawaited(vm.searchDeckPlacesOnGoogle(trimmedQuery));
              },
              style: FilledButton.styleFrom(
                backgroundColor: BeenHereColors.primaryCompass,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Ara',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      );
    }

    return _buildManualSearchMessage(message: 'Eşleşen mekan bulunamadı.');
  }

  /// "Aranan konumlar: Almanya, Paris" satırı.
  Widget _buildSearchedLocationsLine(
    RouteBuilderViewModel vm, {
    TextAlign textAlign = TextAlign.center,
  }) {
    final label = vm.manualGoogleSearchLocationsLabel;
    if (label.isEmpty) return const SizedBox.shrink();
    return Text.rich(
      key: const ValueKey<String>('manual-google-search-locations'),
      TextSpan(
        children: [
          TextSpan(
            text: 'Aranan konumlar: ',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: BeenHereColors.textPrimary,
            ),
          ),
          TextSpan(text: label),
        ],
      ),
      textAlign: textAlign,
      style: TextStyle(fontSize: 12.5, color: BeenHereColors.textSecondary),
    );
  }

  Widget _buildManualSearchMessage({
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: BeenHereColors.textSecondary,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 10),
            FilledButton.tonal(onPressed: onAction, child: Text(actionLabel)),
          ],
        ],
      ),
    );
  }

  Widget _buildManualSearchResultsList({
    required RouteBuilderViewModel vm,
    required List<SwipeDeckPlaceItem> places,
    required Set<String> selectedIds,
  }) {
    return ListView.separated(
      shrinkWrap: true,
      itemCount: places.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final place = places[idx];
        final isAdded = selectedIds.contains(place.id);

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: BeenHereColors.background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isAdded
                  ? BeenHereColors.verifiedEmerald
                  : BeenHereColors.borderSubtle,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                    const SizedBox(height: 2),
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
              FilledButton.tonal(
                key: ValueKey<String>('manual-search-add-${place.id}'),
                onPressed: isAdded
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        vm.addPlaceToSelectedManually(place);
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: isAdded
                      ? BeenHereColors.verifiedEmerald.withValues(alpha: 0.16)
                      : BeenHereColors.primaryCompass,
                  foregroundColor: isAdded
                      ? BeenHereColors.verifiedEmerald
                      : Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
                child: Text(
                  isAdded ? 'Seçildi ✓' : '+ Ekle',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // KART ÇEVİRME (Flip-to-Detail)
  // ---------------------------------------------------------------------------

  /// Tasarımdaki `rotateY` geçişi: 560ms, cubic-bezier(0.22, 1, 0.36, 1).
  static const Duration flipDuration = Duration(milliseconds: 560);
  static const Curve flipCurve = Cubic(0.22, 1, 0.36, 1);

  /// `true`: yatay kaydırma kartı çevirir (tasarımdaki davranış); ekleme ve
  /// pas geçme butonlarla yapılır. `false`: sağa kaydırma ekler, sola pas geçer.
  static const bool horizontalSwipeFlipsCard = true;

  /// Çevirme için gereken minimum yatay kaydırma mesafesi (px).
  static const double flipSwipeThreshold = 48.0;

  double _flipFromAngle = 0.0;
  double _flipToAngle = 0.0;

  double get _currentFlipAngle {
    final double t = flipCurve.transform(_flipController.value);
    return _flipFromAngle + (_flipToAngle - _flipFromAngle) * t;
  }

  /// Kartın (animasyon bittiğinde) arka yüzde olup olmadığı.
  bool get _isShowingBack => (_flipToAngle / math.pi).round().isOdd;

  void _flipBy(int direction) {
    if (_flipController.isAnimating ||
        widget.viewModel.currentDeckPlace == null) {
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _isBatchOverlayOpen = false;
      _flipFromAngle = _flipToAngle;
      _flipToAngle = _flipToAngle + (direction >= 0 ? math.pi : -math.pi);
    });
    _flipController.forward(from: 0.0);
  }

  void _resetFlip() {
    _flipController.stop();
    _flipFromAngle = 0.0;
    _flipToAngle = 0.0;
    _flipController.value = 1.0;
  }

  // ---------------------------------------------------------------------------
  // BUTON EYLEMLERİ
  // ---------------------------------------------------------------------------

  bool get _isBusy {
    final SwipeDragSnapshot current = _genieDragNotifier.value;
    return current.isAnimatingSwipeOut ||
        _flipController.isAnimating ||
        _isVerticalInteractionActive;
  }

  /// Pas Geç / Rotaya Ekle: kart, elle kaydırmadaki kapı animasyonuyla atılır.
  void _commitCurrentPlace({required bool isRight}) {
    if (_isBusy || widget.viewModel.currentDeckPlace == null) return;
    if (isRight) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
    _startSwipeOutAnimation(isRight: isRight);
  }

  void _setBatchOverlayOpen(bool open) {
    HapticFeedback.selectionClick();
    setState(() {
      _isBatchOverlayOpen = open;
      if (open) _batchShowsSelected = true;
    });
  }

  Widget _buildEmptyStateBody(BuildContext context) {
    final vm = widget.viewModel;
    if (vm.isLoadingSwipeDeck && vm.remainingDeckPlaces.isEmpty) {
      return const _LoadingDeckStateBody();
    }
    if (vm.swipeDeckErrorMessage != null && vm.remainingDeckPlaces.isEmpty) {
      return _ErrorDeckStateBody(
        message: vm.swipeDeckErrorMessage!,
        onRetry: () {
          HapticFeedback.selectionClick();
          unawaited(vm.retryLoadSwipeDeck());
        },
      );
    }
    if (vm.isSwipeDeckRemoteEnabled &&
        !vm.hasSelectedCityForDeck &&
        vm.remainingDeckPlaces.isEmpty) {
      return _SelectCityDeckPromptBody(
        onSelectCity: () => _showRouteSettingsSheet(context),
      );
    }
    return _EmptyDeckStateBody(
      viewModel: vm,
      onOpenFilters: () => _showRouteSettingsSheet(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final currentPlace = vm.currentDeckPlace;

    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final double bottomMenuBaseHeight = bottomSafe > 0 ? bottomSafe : 68.0;
    final double bottomContentOffset = bottomMenuBaseHeight + 22.0;

    final Widget frontFace = DiscoveryDeckFrontFace(
      viewModel: vm,
      place: currentPlace,
      emptyState: _buildEmptyStateBody(context),
      onOpenFilters: () => _showRouteSettingsSheet(context),
      onOpenSearch: () => _showManualPlaceSearchSheet(context),
      onUndo: () {
        HapticFeedback.lightImpact();
        vm.undoLastSwipe();
      },
      onFlip: () => _flipBy(1),
      onSkip: () => _commitCurrentPlace(isRight: false),
      onAdd: () => _commitCurrentPlace(isRight: true),
    );

    final Color glowColor = discoveryDeckGlowColor(vm.deckPlaceCategory);

    // Kart: ön yüz / arka yüz, Y ekseninde perspektifli çevrilir.
    final Widget flippingCard = AnimatedBuilder(
      animation: _flipController,
      builder: (BuildContext context, _) {
        final double angle = _currentFlipAngle;
        final bool showBack = math.cos(angle) < 0;
        final Widget face;
        if (showBack && currentPlace != null) {
          face = Transform(
            alignment: Alignment.center,
            transform: Matrix4.rotationY(math.pi),
            child: DiscoveryDeckBackFace(
              key: ValueKey<String>('swipe-card-back-${currentPlace.id}'),
              viewModel: vm,
              place: currentPlace,
              onFlipToFront: () => _flipBy(-1),
              onSkip: () => _commitCurrentPlace(isRight: false),
              onAdd: () => _commitCurrentPlace(isRight: true),
            ),
          );
        } else {
          face = ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: frontFace,
          );
        }
        return Transform(
          key: const ValueKey<String>('swipe-deck-flip-transform'),
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0007)
            ..rotateY(angle),
          // Kategoriye göre renklenen ortam ışığı kartla birlikte döner.
          child: DecoratedBox(
            key: const ValueKey<String>('swipe-deck-ambient-glow'),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: glowColor.withValues(alpha: 0.28),
                  blurRadius: 28,
                ),
              ],
            ),
            child: face,
          ),
        );
      },
    );

    final bool flipMode = horizontalSwipeFlipsCard;
    final bool verticalEnabled = !_isShowingBack;

    final Widget cardStage = FadeTransition(
      key: const ValueKey<String>('swipe-deck-card-fade'),
      opacity: _incomingCardOpacity,
      child: Listener(
        onPointerSignal: _handlePointerSignal,
        child: GestureDetector(
          key: const ValueKey<String>('swipe-deck-stage-card'),
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: flipMode ? _handleFlipDragStart : null,
          onHorizontalDragUpdate:
              flipMode ? _handleFlipDragUpdate : _handleHorizontalDragUpdate,
          onHorizontalDragEnd:
              flipMode ? _handleFlipDragEnd : _handleHorizontalDragEnd,
          onHorizontalDragCancel:
              flipMode ? _handleFlipDragCancel : _handleHorizontalDragCancel,
          onVerticalDragStart:
              verticalEnabled ? _handleVerticalDragStart : null,
          onVerticalDragUpdate:
              verticalEnabled ? _handleVerticalDragUpdate : null,
          onVerticalDragEnd: verticalEnabled ? _handleVerticalDragEnd : null,
          onVerticalDragCancel:
              verticalEnabled ? _handleVerticalDragCancel : null,
          child: ValueListenableBuilder<double>(
            valueListenable: _verticalDragOffsetNotifier,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final Size stageSize = constraints.biggest;
                return ValueListenableBuilder<SwipeDragSnapshot>(
                  valueListenable: _genieDragNotifier,
                  child: RepaintBoundary(child: flippingCard),
                  builder: (
                    BuildContext context,
                    SwipeDragSnapshot drag,
                    Widget? child,
                  ) {
                    final double p = drag.progress;
                    final double exitOpacity = p > 0.86
                        ? (1.0 - ((p - 0.86) / 0.14)).clamp(0.0, 1.0)
                        : 1.0;
                    return Opacity(
                      opacity: exitOpacity,
                      child: DoorSwingCard(
                        key: const ValueKey<String>('swipe-deck-door-swing'),
                        size: stageSize,
                        progress: p,
                        direction: drag.direction,
                        child: child!,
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
              final double scale =
                  dy.abs() <= 0.1 ? 1.0 : (1.0 - verticalProgress * 0.04);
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
    );

    return SizedBox.expand(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, bottomContentOffset - 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DiscoveryDeckTopBar(
              selectedPlaces: vm.selectedDeckPlaces,
              isBatchOpen: _isBatchOverlayOpen,
              onToggleBatch: () => _setBatchOverlayOpen(!_isBatchOverlayOpen),
              onNextStep: () {
                HapticFeedback.mediumImpact();
                vm.openDayPlanningStage();
              },
            ),
            const SizedBox(height: 14),
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  cardStage,

                  // Mini kart seçki katmanı (üstteki mini kartlarla açılır)
                  if (_isBatchOverlayOpen)
                    Positioned.fill(
                      child: ListenableBuilder(
                        listenable: vm,
                        builder: (context, _) => DiscoveryDeckBatchOverlay(
                          viewModel: vm,
                          showSelected: _batchShowsSelected,
                          onTabChanged: (bool selected) {
                            HapticFeedback.selectionClick();
                            setState(() => _batchShowsSelected = selected);
                          },
                          onClose: () => _setBatchOverlayOpen(false),
                        ),
                      ),
                    ),

                  // Liste sonundan kategorize edilmemiş mekanlara dönüldüğünde
                  // ~2 saniye görünüp kaybolan mikro bildirim hapı
                  Positioned(
                    top: 112,
                    left: 24,
                    right: 24,
                    child: IgnorePointer(
                      child: ValueListenableBuilder<bool>(
                        valueListenable: _showLoopNoticeNotifier,
                        builder: (BuildContext context, bool visible, _) {
                          return AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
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
                                        color: Colors.black.withValues(
                                          alpha: 0.72,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.20,
                                          ),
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
                                            color:
                                                BeenHereColors.verifiedEmerald,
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
            ),
          ],
        ),
      ),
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

class _RouteSettingsSheetContent extends StatefulWidget {
  const _RouteSettingsSheetContent({
    required this.viewModel,
    required this.onApply,
    required this.onClose,
  });

  final RouteBuilderViewModel viewModel;
  final VoidCallback onApply;
  final VoidCallback onClose;

  @override
  State<_RouteSettingsSheetContent> createState() =>
      _RouteSettingsSheetContentState();
}

class _RouteSettingsSheetContentState
    extends State<_RouteSettingsSheetContent> {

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
            'Şu ana kadar sağa (${vm.selectedDeckPlaces.length}) ve sola (${vm.dismissedDeckPlaces.length}) kaydırdığınız mekan seçimleri ve günlük planınız sıfırlanacak. Konum ayarlarınız korunacaktır.',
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
                        if (vm.selectedDeckPlaces.isNotEmpty ||
                            vm.dismissedDeckPlaces.isNotEmpty)
                          TextButton.icon(
                            key: const ValueKey<String>(
                              'route-settings-reset-deck-button',
                            ),
                            onPressed: () =>
                                _confirmResetSwipeDeckProgress(context),
                            icon: PhosphorIcon(
                              PhosphorIcons.arrowCounterClockwise(
                                PhosphorIconsStyle.bold,
                              ),
                              size: 14,
                              color: BeenHereColors.textSecondary,
                            ),
                            label: Text(
                              'Seçimleri Sıfırla',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: BeenHereColors.textSecondary,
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

                  Divider(height: 1, color: BeenHereColors.borderSubtle),

                  Expanded(
                    child: ClipRect(
                      child: RouteLocationsSelectorBody(
                        key: const ValueKey<String>(
                          'route-settings-body-locations',
                        ),
                        viewModel: vm,
                      ),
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
