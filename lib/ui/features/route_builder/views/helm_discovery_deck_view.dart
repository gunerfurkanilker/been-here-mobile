part of 'route_swipe_deck_screen.dart';

// =============================================================================
// AŞAMA 1 (YENİ TASARIM): DÜMENLİ KEŞİF DESTESİ (Gemi Dümeni & Kategori Hapları)
// -----------------------------------------------------------------------------
// - Alttaki gemi dümeni sağa/sola çevrilerek (veya karta yatay sürüklenerek)
//   deste hayali bir çarkın üzerinde döner: sağa = sonraki, sola = önceki mekan.
// - Kart yukarı kaydırılınca rotaya eklenir (üstteki mini kart yuvasına gider),
//   aşağı kaydırılınca pas geçilir.
// - Üstteki kategori hapları backend `ui_category` filtresine bağlıdır.
// Eski (klasik) deste görünümü `RouteSwipeDeckStyle.classic` ile duruyor.
// =============================================================================

/// Dümen çevrilirken kartların hayali çark üzerindeki anlık konumu.
@immutable
class _HelmArcSnapshot {
  const _HelmArcSnapshot({
    this.cardAngle = 0.0,
    this.cardOpacity = 1.0,
    this.incomingAngle = 0.0,
    this.incomingOpacity = 0.0,
    this.direction = 0,
    this.wheelAngle = 0.0,
    this.isTurning = false,
  });

  /// Aktif kartın derece cinsinden dönüşü.
  final double cardAngle;
  final double cardOpacity;

  /// Yandan gelen komşu kartın dönüşü ve görünürlüğü.
  final double incomingAngle;
  final double incomingOpacity;

  /// `+1`: sonraki mekan (saat yönü), `-1`: önceki mekan.
  final int direction;

  /// Dümenin mutlak dönüş açısı (derece).
  final double wheelAngle;

  /// Çevirme sürerken kart üstü kontroller gizlenir.
  final bool isTurning;

  _HelmArcSnapshot copyWith({
    double? cardAngle,
    double? cardOpacity,
    double? incomingAngle,
    double? incomingOpacity,
    int? direction,
    double? wheelAngle,
    bool? isTurning,
  }) {
    return _HelmArcSnapshot(
      cardAngle: cardAngle ?? this.cardAngle,
      cardOpacity: cardOpacity ?? this.cardOpacity,
      incomingAngle: incomingAngle ?? this.incomingAngle,
      incomingOpacity: incomingOpacity ?? this.incomingOpacity,
      direction: direction ?? this.direction,
      wheelAngle: wheelAngle ?? this.wheelAngle,
      isTurning: isTurning ?? this.isTurning,
    );
  }

  static _HelmArcSnapshot lerp(_HelmArcSnapshot a, _HelmArcSnapshot b, double t) {
    double mix(double x, double y) => x + (y - x) * t;
    return _HelmArcSnapshot(
      cardAngle: mix(a.cardAngle, b.cardAngle),
      cardOpacity: mix(a.cardOpacity, b.cardOpacity).clamp(0.0, 1.0),
      incomingAngle: mix(a.incomingAngle, b.incomingAngle),
      incomingOpacity: mix(a.incomingOpacity, b.incomingOpacity).clamp(0.0, 1.0),
      direction: b.direction != 0 ? b.direction : a.direction,
      wheelAngle: mix(a.wheelAngle, b.wheelAngle),
      isTurning: t >= 1.0 ? b.isTurning : (a.isTurning || b.isTurning),
    );
  }
}

class _HelmRouteSwipeDeckStageView extends StatefulWidget {
  const _HelmRouteSwipeDeckStageView({
    super.key,
    required this.viewModel,
  });

  final RouteBuilderViewModel viewModel;

  @override
  State<_HelmRouteSwipeDeckStageView> createState() =>
      _HelmRouteSwipeDeckStageViewState();
}

class _HelmRouteSwipeDeckStageViewState
    extends State<_HelmRouteSwipeDeckStageView>
    with
        TickerProviderStateMixin,
        _RouteDeckSheetsMixin<_HelmRouteSwipeDeckStageView> {
  /// Bırakıldığında geçişi tamamlatan minimum dümen açısı (derece).
  static const double commitThresholdDeg = 28.0;

  /// Hayali çarkta iki komşu kart arasındaki açı (28° kart + 18° boşluk).
  static const double arcSlotDeg = 46.0;

  /// Canlı çevirmede aktif kartın en fazla döneceği açı.
  static const double maxLiveCardShiftDeg = 36.0;

  /// Her geçişte dümenin döndüğü açı (8 kol -> 45°).
  static const double helmStepDeg = 45.0;

  /// Karta yatay sürüklemede piksel başına dümen açısı.
  static const double cardDragDegPerPx = 0.35;

  /// Yatay fırlatma ile geçiş hız eşiği (px/sn).
  static const double cardFlickVelocity = 420.0;

  /// Dikey kaydırma (rotaya ekle / pas geç) eşikleri.
  static const double verticalTriggerPx = 58.0;
  static const double verticalFlickVelocity = 380.0;

  static const double helmSize = 96.0;

  /// Kartın dönüş merkezi: kartın %145 aşağısı (çarkın göbeği ekranın altında).
  static const Alignment wheelPivot = Alignment(0.0, 1.9);

  static const Curve helmCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Duration turnDuration = Duration(milliseconds: 360);
  static const Duration springBackDuration = Duration(milliseconds: 320);
  static const Duration verticalOutDuration = Duration(milliseconds: 190);
  static const Duration verticalSnapBackDuration = Duration(milliseconds: 200);
  static const Duration loopNoticeDisplayDuration = Duration(milliseconds: 2000);

  @override
  RouteBuilderViewModel get deckViewModel => widget.viewModel;

  late final ValueNotifier<_HelmArcSnapshot> _arcNotifier;
  late final ValueNotifier<double> _verticalDyNotifier;
  late final ValueNotifier<bool> _showLoopNoticeNotifier;
  late final AnimationController _arcController;
  late final AnimationController _verticalController;

  _HelmArcSnapshot _arcFrom = const _HelmArcSnapshot();
  _HelmArcSnapshot _arcTo = const _HelmArcSnapshot();
  VoidCallback? _arcOnDone;

  double _verticalFrom = 0.0;
  double _verticalTo = 0.0;
  VoidCallback? _verticalOnDone;

  double _wheelRestAngle = 0.0;

  // Dümen sürükleme durumu
  bool _isWheelDragging = false;
  double _wheelLastPointerAngle = 0.0;
  double _wheelDragDelta = 0.0;

  // Kart yatay sürükleme durumu
  double _cardDragDx = 0.0;
  bool _isCardDraggingHorizontally = false;

  bool _isDraggingVertically = false;
  Timer? _loopNoticeTimer;

  bool get _isTurnBusy =>
      _arcController.isAnimating ||
      _isWheelDragging ||
      _isCardDraggingHorizontally ||
      _arcNotifier.value.isTurning;

  bool get _isVerticalBusy =>
      _verticalController.isAnimating ||
      _isDraggingVertically ||
      _verticalDyNotifier.value.abs() > 1.0;

  @override
  void initState() {
    super.initState();
    _arcNotifier = ValueNotifier<_HelmArcSnapshot>(const _HelmArcSnapshot());
    _verticalDyNotifier = ValueNotifier<double>(0.0);
    _showLoopNoticeNotifier = ValueNotifier<bool>(false);

    _arcController = AnimationController(vsync: this, duration: turnDuration)
      ..addListener(() {
        _arcNotifier.value = _HelmArcSnapshot.lerp(
          _arcFrom,
          _arcTo,
          helmCurve.transform(_arcController.value),
        );
      })
      ..addStatusListener((AnimationStatus status) {
        if (status != AnimationStatus.completed || !mounted) return;
        final VoidCallback? done = _arcOnDone;
        _arcOnDone = null;
        done?.call();
      });

    _verticalController = AnimationController(
      vsync: this,
      duration: verticalOutDuration,
    )
      ..addListener(() {
        final double t = _verticalTo.abs() > _verticalFrom.abs()
            ? Curves.easeInCubic.transform(_verticalController.value)
            : Curves.easeOutCubic.transform(_verticalController.value);
        _verticalDyNotifier.value =
            _verticalFrom + (_verticalTo - _verticalFrom) * t;
      })
      ..addStatusListener((AnimationStatus status) {
        if (status != AnimationStatus.completed || !mounted) return;
        final VoidCallback? done = _verticalOnDone;
        _verticalOnDone = null;
        done?.call();
      });
  }

  @override
  void dispose() {
    _loopNoticeTimer?.cancel();
    _arcController.dispose();
    _verticalController.dispose();
    _arcNotifier.dispose();
    _verticalDyNotifier.dispose();
    _showLoopNoticeNotifier.dispose();
    super.dispose();
  }

  void _triggerLoopNotice() {
    _loopNoticeTimer?.cancel();
    _showLoopNoticeNotifier.value = true;
    _loopNoticeTimer = Timer(loopNoticeDisplayDuration, () {
      if (mounted) _showLoopNoticeNotifier.value = false;
    });
  }

  // ---------------------------------------------------------------------------
  // DÜMEN / ÇARK DÖNÜŞÜ
  // ---------------------------------------------------------------------------

  void _animateArc(
    _HelmArcSnapshot target,
    Duration duration, {
    VoidCallback? onDone,
  }) {
    _arcFrom = _arcNotifier.value;
    _arcTo = target;
    _arcOnDone = onDone;
    _arcController.duration = duration;
    _arcController.forward(from: 0.0);
  }

  /// Canlı çevirme: dümen açısına göre aktif kartı ve komşu kartı yerleştirir.
  void _applyLiveHelmDelta(double delta) {
    final double wheel = _wheelRestAngle + delta;
    if (delta.abs() < 0.5) {
      _arcNotifier.value = _HelmArcSnapshot(wheelAngle: wheel, isTurning: true);
      return;
    }
    final int dir = delta >= 0 ? 1 : -1;
    final bool canTurn = widget.viewModel.hasMultipleRemainingDeckPlaces;
    final double shift =
        (delta * 0.65).clamp(-maxLiveCardShiftDeg, maxLiveCardShiftDeg) *
            (canTurn ? 1.0 : 0.25);
    _arcNotifier.value = _HelmArcSnapshot(
      cardAngle: shift,
      incomingAngle: -dir * arcSlotDeg + shift,
      incomingOpacity:
          canTurn ? math.min(1.0, 0.35 + delta.abs() / 24.0) : 0.0,
      direction: dir,
      wheelAngle: wheel,
      isTurning: true,
    );
  }

  /// Dümeni bir kol (45°) çevirir ve desteyi sonraki/önceki mekana taşır.
  void _commitTurn(int direction) {
    if (_arcController.isAnimating || _isVerticalBusy) return;
    final vm = widget.viewModel;
    if (vm.currentDeckPlace == null || !vm.hasMultipleRemainingDeckPlaces) {
      _springBack();
      return;
    }
    HapticFeedback.selectionClick();

    _HelmArcSnapshot from = _arcNotifier.value;
    if (from.direction != direction || from.incomingOpacity <= 0.01) {
      from = from.copyWith(
        direction: direction,
        incomingAngle: -direction * arcSlotDeg + from.cardAngle,
        incomingOpacity: 0.85,
        isTurning: true,
      );
      _arcNotifier.value = from;
    }

    _animateArc(
      _HelmArcSnapshot(
        cardAngle: direction * arcSlotDeg,
        cardOpacity: 0.0,
        incomingAngle: 0.0,
        incomingOpacity: 1.0,
        direction: direction,
        wheelAngle: _wheelRestAngle + direction * helmStepDeg,
        isTurning: true,
      ),
      turnDuration,
      onDone: () {
        _wheelRestAngle += direction * helmStepDeg;
        final bool wrapped = direction > 0
            ? vm.moveToNextDeckPlace()
            : vm.moveToPreviousDeckPlace();
        _arcNotifier.value = _HelmArcSnapshot(wheelAngle: _wheelRestAngle);
        if (wrapped && direction > 0) {
          _triggerLoopNotice();
        }
      },
    );
  }

  void _springBack() {
    final _HelmArcSnapshot current = _arcNotifier.value;
    final int dir = current.direction == 0 ? 1 : current.direction;
    _animateArc(
      _HelmArcSnapshot(
        incomingAngle: -dir * arcSlotDeg,
        direction: dir,
        wheelAngle: _wheelRestAngle,
      ),
      springBackDuration,
      onDone: () {
        _arcNotifier.value = _HelmArcSnapshot(wheelAngle: _wheelRestAngle);
      },
    );
  }

  double _pointerAngleDeg(Offset localPosition) {
    const Offset center = Offset(helmSize / 2, helmSize / 2);
    final Offset v = localPosition - center;
    return math.atan2(v.dy, v.dx) * 180.0 / math.pi;
  }

  void _handleWheelPanStart(DragStartDetails details) {
    if (_arcController.isAnimating || _isVerticalBusy) return;
    _isWheelDragging = true;
    _wheelDragDelta = 0.0;
    _wheelLastPointerAngle = _pointerAngleDeg(details.localPosition);
  }

  void _handleWheelPanUpdate(DragUpdateDetails details) {
    if (!_isWheelDragging) return;
    final double angle = _pointerAngleDeg(details.localPosition);
    double step = angle - _wheelLastPointerAngle;
    if (step > 180) step -= 360;
    if (step < -180) step += 360;
    _wheelLastPointerAngle = angle;
    _wheelDragDelta += step;
    _applyLiveHelmDelta(_wheelDragDelta);
  }

  void _handleWheelPanEnd(DragEndDetails details) {
    if (!_isWheelDragging) return;
    _isWheelDragging = false;
    final double delta = _wheelDragDelta;
    _wheelDragDelta = 0.0;
    if (delta.abs() >= commitThresholdDeg) {
      _commitTurn(delta >= 0 ? 1 : -1);
    } else {
      _springBack();
    }
  }

  void _handleWheelPanCancel() {
    if (!_isWheelDragging) return;
    _isWheelDragging = false;
    _wheelDragDelta = 0.0;
    _springBack();
  }

  /// Dümene dokunma: sol yarı önceki, sağ yarı sonraki mekan.
  void _handleWheelTapUp(TapUpDetails details) {
    if (_isTurnBusy || _isVerticalBusy) return;
    _commitTurn(details.localPosition.dx < helmSize / 2 ? -1 : 1);
  }

  // ---------------------------------------------------------------------------
  // KART SÜRÜKLEME (yatay = dümen, dikey = ekle / pas geç)
  // ---------------------------------------------------------------------------

  void _handleCardHorizontalDragStart(DragStartDetails details) {
    if (_arcController.isAnimating ||
        _isVerticalBusy ||
        _isWheelDragging ||
        widget.viewModel.currentDeckPlace == null) {
      return;
    }
    _isCardDraggingHorizontally = true;
    _cardDragDx = 0.0;
  }

  void _handleCardHorizontalDragUpdate(DragUpdateDetails details) {
    if (!_isCardDraggingHorizontally) return;
    _cardDragDx += details.delta.dx;
    _applyLiveHelmDelta(_cardDragDx * cardDragDegPerPx);
  }

  void _handleCardHorizontalDragEnd(DragEndDetails details) {
    if (!_isCardDraggingHorizontally) return;
    _isCardDraggingHorizontally = false;
    final double delta = _cardDragDx * cardDragDegPerPx;
    _cardDragDx = 0.0;
    final double velocity = details.primaryVelocity ?? 0.0;
    if (velocity.abs() > cardFlickVelocity) {
      _commitTurn(velocity > 0 ? 1 : -1);
    } else if (delta.abs() >= commitThresholdDeg) {
      _commitTurn(delta > 0 ? 1 : -1);
    } else {
      _springBack();
    }
  }

  void _handleCardHorizontalDragCancel() {
    if (!_isCardDraggingHorizontally) return;
    _isCardDraggingHorizontally = false;
    _cardDragDx = 0.0;
    _springBack();
  }

  void _handleCardVerticalDragStart(DragStartDetails details) {
    if (_isTurnBusy ||
        _verticalController.isAnimating ||
        widget.viewModel.currentDeckPlace == null) {
      return;
    }
    _isDraggingVertically = true;
  }

  void _handleCardVerticalDragUpdate(DragUpdateDetails details) {
    if (!_isDraggingVertically) return;
    _verticalDyNotifier.value =
        (_verticalDyNotifier.value + details.delta.dy).clamp(-420.0, 420.0);
  }

  void _handleCardVerticalDragEnd(DragEndDetails details) {
    if (!_isDraggingVertically) return;
    _isDraggingVertically = false;
    final double dy = _verticalDyNotifier.value;
    final double velocity = details.primaryVelocity ?? 0.0;
    if (dy <= -verticalTriggerPx || velocity < -verticalFlickVelocity) {
      _throwCurrentCard(addToRoute: true);
    } else if (dy >= verticalTriggerPx || velocity > verticalFlickVelocity) {
      _throwCurrentCard(addToRoute: false);
    } else {
      _snapVerticalBack();
    }
  }

  void _handleCardVerticalDragCancel() {
    if (!_isDraggingVertically) return;
    _isDraggingVertically = false;
    _snapVerticalBack();
  }

  void _snapVerticalBack() {
    _verticalFrom = _verticalDyNotifier.value;
    _verticalTo = 0.0;
    _verticalOnDone = null;
    _verticalController.duration = verticalSnapBackDuration;
    _verticalController.forward(from: 0.0);
  }

  /// Kartı yukarı (rotaya ekle) veya aşağı (pas geç) fırlatır.
  void _throwCurrentCard({required bool addToRoute}) {
    final vm = widget.viewModel;
    if (vm.currentDeckPlace == null ||
        _verticalController.isAnimating ||
        _isTurnBusy) {
      return;
    }
    if (addToRoute) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
    _verticalFrom = _verticalDyNotifier.value;
    _verticalTo = addToRoute ? -560.0 : 560.0;
    _verticalController.duration = verticalOutDuration;
    _verticalOnDone = () {
      if (addToRoute) {
        vm.swipeCurrentPlaceRight();
      } else {
        vm.swipeCurrentPlaceLeft();
      }
      _verticalDyNotifier.value = 0.0;
      if (vm.didJustLoopUncategorized) {
        _triggerLoopNotice();
      }
    };
    _verticalController.forward(from: 0.0);
  }

  void _handleCardTap() {
    if (_isTurnBusy ||
        _isVerticalBusy ||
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
    if (_isTurnBusy || _isVerticalBusy) return;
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
          onSkip: () => _completeSheetAction(sheetContext, place, add: false),
          onAdd: () => _completeSheetAction(sheetContext, place, add: true),
        );
      },
    );
  }

  void _completeSheetAction(
    BuildContext sheetContext,
    SwipeDeckPlaceItem place, {
    required bool add,
  }) {
    Navigator.of(sheetContext).pop();
    if (!mounted) return;
    final current = widget.viewModel.currentDeckPlace;
    if (current == null || current.id != place.id) {
      if (add) {
        HapticFeedback.mediumImpact();
        widget.viewModel.addPlaceToSelectedManually(place);
      }
      return;
    }
    _throwCurrentCard(addToRoute: add);
  }

  // ---------------------------------------------------------------------------
  // GÖRÜNÜM
  // ---------------------------------------------------------------------------

  Color _glowColorFor(DeckPlaceCategory? category) {
    switch (category) {
      case DeckPlaceCategory.food:
        return const Color(0xFFFBBF24);
      case DeckPlaceCategory.activity:
        return const Color(0xFF7DD3FC);
      case DeckPlaceCategory.destination:
      case null:
        return const Color(0xFF74D680);
    }
  }

  Widget _buildStateBody(BuildContext context) {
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

  Widget _buildPrimaryCard(BuildContext context) {
    final vm = widget.viewModel;
    final SwipeDeckPlaceItem? place = vm.currentDeckPlace;

    return _HelmDeckCardFrame(
      key: const ValueKey<String>('helm-deck-card'),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (place != null)
            _HelmDeckPhoto(place: place, photoIndex: vm.currentPhotoIndex)
          else
            _buildStateBody(context),

          // Üst kontroller: konum filtresi (sol) & elle mekan arama (sağ)
          Positioned(
            top: 14,
            left: 14,
            right: 14,
            child: _HelmChrome(
              arcNotifier: _arcNotifier,
              child: Row(
                children: [
                  _HelmRoundIconButton(
                    buttonKey: const ValueKey<String>(
                      'helm-deck-location-button',
                    ),
                    tooltip: 'Konum: ${vm.swipeDeckHeaderTitleLabel}',
                    icon: PhosphorIcons.mapPin(PhosphorIconsStyle.fill),
                    iconColor: const Color(0xFF90F399),
                    onTap: () => _showRouteSettingsSheet(context),
                  ),
                  const Spacer(),
                  _HelmRoundIconButton(
                    buttonKey: const ValueKey<String>(
                      'helm-deck-search-button',
                    ),
                    tooltip: 'Mekan ara',
                    icon: PhosphorIcons.magnifyingGlass(
                      PhosphorIconsStyle.bold,
                    ),
                    onTap: () => _showManualPlaceSearchSheet(context),
                  ),
                ],
              ),
            ),
          ),

          // Sağ kenar: dikey kaydırma ipucu (yukarı = ekle, aşağı = pas geç)
          if (place != null)
            Positioned(
              right: 12,
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: _HelmChrome(
                  arcNotifier: _arcNotifier,
                  child: Center(
                    child: Opacity(
                      key: const ValueKey<String>(
                        'helm-deck-vertical-affordance',
                      ),
                      opacity: 0.75,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PhosphorIcon(
                            PhosphorIcons.arrowUp(PhosphorIconsStyle.bold),
                            size: 16,
                            color: const Color(0xFF90F399),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            width: 4,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.30),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 4),
                          PhosphorIcon(
                            PhosphorIcons.arrowDown(PhosphorIconsStyle.bold),
                            size: 16,
                            color: const Color(0xFF9CA6BE),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Alt orta: detay açma oku + mekan adı + ülke, şehir
          if (place != null)
            Positioned(
              left: 68,
              right: 68,
              bottom: 112,
              child: GestureDetector(
                key: const ValueKey<String>('helm-deck-place-info'),
                behavior: HitTestBehavior.opaque,
                onTap: () => _showPlaceSummarySheet(context, place),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _HelmChrome(
                      arcNotifier: _arcNotifier,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF24293D).withValues(
                            alpha: 0.80,
                          ),
                          border: Border.all(color: const Color(0xFF333A52)),
                        ),
                        child: Center(
                          child: PhosphorIcon(
                            PhosphorIcons.caretUp(PhosphorIconsStyle.bold),
                            size: 16,
                            color: const Color(0xFF90F399),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _HelmPlaceTitle(place: place),
                  ],
                ),
              ),
            ),

          // Sol alt: Pas geç (X)
          if (place != null)
            Positioned(
              left: 16,
              bottom: 20,
              child: _HelmChrome(
                arcNotifier: _arcNotifier,
                child: _HelmRoundIconButton(
                  buttonKey: const ValueKey<String>('helm-deck-skip-button'),
                  tooltip: 'Pas geç',
                  size: 44,
                  icon: PhosphorIcons.x(PhosphorIconsStyle.bold),
                  onTap: () => _throwCurrentCard(addToRoute: false),
                ),
              ),
            ),

          // Sağ alt: Rota çantası (seçilen sayısı) -> sonraki adım
          Positioned(
            right: 16,
            bottom: 20,
            child: _HelmChrome(
              arcNotifier: _arcNotifier,
              child: _HelmBackpackButton(
                count: vm.selectedDeckPlaces.length,
                onTap: () {
                  HapticFeedback.mediumImpact();
                  vm.openDayPlanningStage();
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncomingCard(SwipeDeckPlaceItem place) {
    return _HelmDeckCardFrame(
      key: const ValueKey<String>('helm-deck-incoming-card'),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _HelmDeckPhoto(place: place, photoIndex: 0),
          Positioned(
            left: 68,
            right: 68,
            bottom: 112,
            child: _HelmPlaceTitle(place: place),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryPills() {
    final vm = widget.viewModel;
    final DeckPlaceCategory? active = vm.deckPlaceCategory;
    Widget pill(String label, DeckPlaceCategory? value, String keyName) {
      final bool isActive = active == value;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: _HelmCategoryPill(
          key: ValueKey<String>('helm-deck-category-$keyName'),
          label: label,
          isActive: isActive,
          onTap: () {
            if (isActive) return;
            HapticFeedback.selectionClick();
            vm.setDeckPlaceCategory(value);
          },
        ),
      );
    }

    return SizedBox(
      height: 32,
      child: ListView(
        key: const ValueKey<String>('helm-deck-category-pills'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          pill('Tümü', null, 'all'),
          for (final DeckPlaceCategory c in DeckPlaceCategory.values)
            pill(c.label, c, c.apiValue.toLowerCase()),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    // Kabukta alt boşluk = güvenli alan + aşağıda görünen menü şeridi
    // (`kRouteBuilderNavPeekHeight`); dümen bu şeridin hemen üstünde durur.
    final double bottomReserve = MediaQuery.paddingOf(context).bottom + 10;
    final Color glowColor = _glowColorFor(vm.deckPlaceCategory);
    final bool showCategoryPills = vm.isSwipeDeckRemoteEnabled;

    return ColoredBox(
      color: BeenHereColors.background,
      child: Padding(
        padding: EdgeInsets.only(top: 12, bottom: bottomReserve),
        child: Column(
          children: [
            if (showCategoryPills) ...[
              _HelmChrome(
                arcNotifier: _arcNotifier,
                child: _buildCategoryPills(),
              ),
              const SizedBox(height: 12),
            ],
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    return _buildStage(context, constraints.biggest, glowColor);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStage(BuildContext context, Size stageSize, Color glowColor) {
    final vm = widget.viewModel;
    // Dümen kartın alt girintisine oturur; altından hafifçe taşar.
    const double helmOverflow = 14.0;
    final Size cardSize = Size(stageSize.width, stageSize.height - helmOverflow);

    final Widget primaryCard = RepaintBoundary(child: _buildPrimaryCard(context));

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Kategori renginde ortam parıltısı
        Positioned(
          left: 0,
          top: 0,
          width: cardSize.width,
          height: cardSize.height,
          child: ValueListenableBuilder<_HelmArcSnapshot>(
            valueListenable: _arcNotifier,
            builder: (context, arc, _) {
              return AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: arc.isTurning ? 0.0 : 1.0,
                child: IgnorePointer(
                  child: CustomPaint(
                    key: const ValueKey<String>('helm-deck-ambient-glow'),
                    painter: _HelmCardGlowPainter(color: glowColor),
                  ),
                ),
              );
            },
          ),
        ),

        // Hayali çark üzerinde dönen kartlar
        Positioned(
          left: 0,
          top: 0,
          width: cardSize.width,
          height: cardSize.height,
          child: ValueListenableBuilder<_HelmArcSnapshot>(
            valueListenable: _arcNotifier,
            builder: (context, arc, _) {
              final SwipeDeckPlaceItem? incomingPlace = arc.direction == 0
                  ? null
                  : vm.adjacentDeckPlace(arc.direction);
              final Widget stack = Stack(
                fit: StackFit.expand,
                children: [
                  if (incomingPlace != null && arc.incomingOpacity > 0.001)
                    IgnorePointer(
                      child: Opacity(
                        opacity: arc.incomingOpacity,
                        child: Transform.rotate(
                          alignment: wheelPivot,
                          angle: arc.incomingAngle * math.pi / 180.0,
                          child: _buildIncomingCard(incomingPlace),
                        ),
                      ),
                    ),
                  Opacity(
                    opacity: arc.cardOpacity,
                    child: Transform.rotate(
                      key: const ValueKey<String>('helm-deck-card-rotation'),
                      alignment: wheelPivot,
                      angle: arc.cardAngle * math.pi / 180.0,
                      child: _buildVerticalThrowLayer(primaryCard),
                    ),
                  ),
                ],
              );
              return arc.isTurning
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: stack,
                    )
                  : stack;
            },
          ),
        ),

        // Üst girinti: rotaya eklenen mekanların mini kartları
        Positioned(
          top: 6,
          left: 0,
          right: 0,
          child: _HelmChrome(
            arcNotifier: _arcNotifier,
            child: Center(
              child: _HelmSelectedMiniCards(
                places: vm.selectedDeckPlaces,
                onTap: () => _showSelectedPlacesSheet(context),
              ),
            ),
          ),
        ),

        // Alt girinti: bağımsız gemi dümeni
        Positioned(
          left: (stageSize.width - helmSize) / 2,
          bottom: 0,
          width: helmSize,
          height: helmSize,
          child: Semantics(
            button: true,
            label: 'Dümeni sağa veya sola çevirerek mekan destesini kaydır',
            child: GestureDetector(
              key: const ValueKey<String>('helm-deck-wheel'),
              behavior: HitTestBehavior.opaque,
              onTapUp: _handleWheelTapUp,
              onPanStart: _handleWheelPanStart,
              onPanUpdate: _handleWheelPanUpdate,
              onPanEnd: _handleWheelPanEnd,
              onPanCancel: _handleWheelPanCancel,
              child: ValueListenableBuilder<_HelmArcSnapshot>(
                valueListenable: _arcNotifier,
                builder: (context, arc, child) {
                  return Transform.rotate(
                    angle: arc.wheelAngle * math.pi / 180.0,
                    child: child,
                  );
                },
                child: const CustomPaint(
                  size: Size.square(helmSize),
                  painter: _ShipWheelPainter(),
                ),
              ),
            ),
          ),
        ),

        // Liste başa sarıldığında kısa bildirim
        Positioned(
          top: 64,
          left: 24,
          right: 24,
          child: IgnorePointer(
            child: ValueListenableBuilder<bool>(
              valueListenable: _showLoopNoticeNotifier,
              builder: (context, visible, _) {
                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: !visible
                      ? const SizedBox.shrink()
                      : Center(
                          key: const ValueKey<String>('helm-deck-loop-notice'),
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
                              ),
                            ),
                            child: const Text(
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
                        ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  /// Aktif kartın dikey (ekle / pas geç) hareket katmanı ve jestleri.
  Widget _buildVerticalThrowLayer(Widget card) {
    return GestureDetector(
      key: const ValueKey<String>('helm-deck-stage-card'),
      behavior: HitTestBehavior.opaque,
      onTap: _handleCardTap,
      onHorizontalDragStart: _handleCardHorizontalDragStart,
      onHorizontalDragUpdate: _handleCardHorizontalDragUpdate,
      onHorizontalDragEnd: _handleCardHorizontalDragEnd,
      onHorizontalDragCancel: _handleCardHorizontalDragCancel,
      onVerticalDragStart: _handleCardVerticalDragStart,
      onVerticalDragUpdate: _handleCardVerticalDragUpdate,
      onVerticalDragEnd: _handleCardVerticalDragEnd,
      onVerticalDragCancel: _handleCardVerticalDragCancel,
      child: ValueListenableBuilder<double>(
        valueListenable: _verticalDyNotifier,
        child: card,
        builder: (context, dy, child) {
          if (dy.abs() <= 0.1) return child!;
          final double progress = (dy.abs() / 360.0).clamp(0.0, 1.0);
          return Opacity(
            opacity: (1.0 - progress * 0.7).clamp(0.15, 1.0),
            child: Transform.translate(
              key: const ValueKey<String>('helm-deck-vertical-translate'),
              offset: Offset(0, dy),
              child: Transform.scale(
                scale: 1.0 - progress * (dy < 0 ? 0.35 : 0.06),
                alignment: dy < 0 ? Alignment.topCenter : Alignment.center,
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Dümen çevrilirken (veya kart dönerken) gizlenen kart üstü kontroller.
class _HelmChrome extends StatelessWidget {
  const _HelmChrome({required this.arcNotifier, required this.child});

  final ValueListenable<_HelmArcSnapshot> arcNotifier;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<_HelmArcSnapshot>(
      valueListenable: arcNotifier,
      child: child,
      builder: (context, arc, child) {
        return IgnorePointer(
          ignoring: arc.isTurning,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 180),
            opacity: arc.isTurning ? 0.0 : 1.0,
            child: child,
          ),
        );
      },
    );
  }
}

/// Üstte mini kart yuvası, altta dümen girintisi olan kart şekli.
class _HelmDeckCardClipper extends CustomClipper<Path> {
  const _HelmDeckCardClipper();

  static const double cornerRadius = 22.0;
  static const double topBayDepth = 50.0;
  static const double bottomNotchDepth = 44.0;

  static Path buildPath(Size size) {
    final double w = size.width;
    final double h = size.height;
    const double r = cornerRadius;
    final double t = math.min(topBayDepth, h * 0.12);
    final double b = math.min(bottomNotchDepth, h * 0.1);
    return Path()
      ..moveTo(r, 0)
      ..lineTo(0.19 * w, 0)
      ..cubicTo(0.255 * w, 0, 0.275 * w, t, 0.34 * w, t)
      ..lineTo(0.66 * w, t)
      ..cubicTo(0.725 * w, t, 0.745 * w, 0, 0.81 * w, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(0.67 * w, h)
      ..cubicTo(0.615 * w, h, 0.595 * w, h - b, 0.5 * w, h - b)
      ..cubicTo(0.405 * w, h - b, 0.385 * w, h, 0.33 * w, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();
  }

  @override
  Path getClip(Size size) => buildPath(size);

  @override
  bool shouldReclip(covariant _HelmDeckCardClipper oldClipper) => false;
}

class _HelmCardGlowPainter extends CustomPainter {
  const _HelmCardGlowPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = _HelmDeckCardClipper.buildPath(size);
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.34)
        ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 26),
    );
    canvas.drawPath(
      path.shift(const Offset(0, 12)),
      Paint()
        ..color = color.withValues(alpha: 0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 30),
    );
  }

  @override
  bool shouldRepaint(covariant _HelmCardGlowPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _HelmDeckCardFrame extends StatelessWidget {
  const _HelmDeckCardFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: const _HelmDeckCardClipper(),
      child: ColoredBox(color: const Color(0xFF24293D), child: child),
    );
  }
}

/// Tam taşan mekan fotoğrafı ve dikey okunabilirlik perdesi.
class _HelmDeckPhoto extends StatelessWidget {
  const _HelmDeckPhoto({required this.place, required this.photoIndex});

  final SwipeDeckPlaceItem place;
  final int photoIndex;

  @override
  Widget build(BuildContext context) {
    final int safeIdx = place.photoUrls.isEmpty
        ? 0
        : photoIndex.clamp(0, place.photoUrls.length - 1);
    final String url = place.photoUrls.isEmpty ? '' : place.photoUrls[safeIdx];
    final Widget placeholder = Image.asset(
      RouteBuilderViewModel.cityPlaceholderAsset,
      fit: BoxFit.cover,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        if (url.isNotEmpty)
          Image.network(
            url,
            key: ValueKey<String>('helm-place-photo-${place.id}-$safeIdx'),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => placeholder,
          )
        else
          placeholder,
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: <double>[0.0, 0.5, 1.0],
              colors: <Color>[
                Color(0xA6090B12),
                Color(0x00090B12),
                Color(0xE6090B12),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HelmPlaceTitle extends StatelessWidget {
  const _HelmPlaceTitle({required this.place});

  final SwipeDeckPlaceItem place;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          place.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            height: 1.25,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            color: Color(0xFFF8FAFC),
            shadows: [
              Shadow(color: Colors.black54, offset: Offset(0, 1), blurRadius: 6),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          place.formattedLocation,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 1.45,
            fontWeight: FontWeight.w500,
            color: const Color(0xFFF8FAFC).withValues(alpha: 0.90),
          ),
        ),
      ],
    );
  }
}

class _HelmRoundIconButton extends StatelessWidget {
  const _HelmRoundIconButton({
    required this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.iconColor = const Color(0xFFF8FAFC),
    this.size = 40,
  });

  final Key buttonKey;
  final String tooltip;
  final PhosphorIconData icon;
  final VoidCallback onTap;
  final Color iconColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: const Color(0xFF131622).withValues(alpha: 0.80),
        shape: CircleBorder(
          side: BorderSide(
            color: const Color(0xFFF8FAFC).withValues(alpha: 0.15),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: buttonKey,
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: PhosphorIcon(icon, size: 20, color: iconColor),
            ),
          ),
        ),
      ),
    );
  }
}

class _HelmBackpackButton extends StatelessWidget {
  const _HelmBackpackButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Rotaya eklenenler: sonraki adıma geç',
      child: SizedBox(
        width: 48,
        height: 48,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Material(
              color: const Color(0xFF74D680),
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey<String>('helm-deck-backpack-button'),
                onTap: onTap,
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: PhosphorIcon(
                      PhosphorIcons.backpack(PhosphorIconsStyle.bold),
                      size: 20,
                      color: const Color(0xFF003912),
                    ),
                  ),
                ),
              ),
            ),
            if (count > 0)
              Positioned(
                top: -2,
                right: -2,
                child: IgnorePointer(
                  child: Container(
                    key: const ValueKey<String>('helm-deck-backpack-badge'),
                    constraints: const BoxConstraints(minWidth: 20),
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B1F2E),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF90F399)),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$count',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF90F399),
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HelmCategoryPill extends StatelessWidget {
  const _HelmCategoryPill({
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
    final bool isDark = BeenHereThemeController.instance.isDark;
    final Color activeBg = isDark
        ? const Color(0xFF74D680)
        : BeenHereLightColors.verifiedEmerald;
    final Color activeFg = isDark ? const Color(0xFF003912) : Colors.white;
    return Material(
      color: isActive ? activeBg : BeenHereColors.surface,
      shape: StadiumBorder(
        side: isActive
            ? BorderSide.none
            : BorderSide(color: BeenHereColors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isActive ? activeFg : BeenHereColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Üst girintideki "rotaya eklenenler" mini kart dizisi.
class _HelmSelectedMiniCards extends StatelessWidget {
  const _HelmSelectedMiniCards({required this.places, required this.onTap});

  static const int maxVisible = 4;
  static const double cardWidth = 32;
  static const double cardHeight = 40;
  static const double overlap = 8;

  final List<SwipeDeckPlaceItem> places;
  final VoidCallback onTap;

  Widget _miniFrame({required Widget child, Color? borderColor}) {
    return Container(
      width: cardWidth,
      height: cardHeight,
      decoration: BoxDecoration(
        color: const Color(0xFF24293D),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor ?? const Color(0xFF333A52)),
        boxShadow: const [
          BoxShadow(color: Color(0x40000000), blurRadius: 3, offset: Offset(0, 1)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final int count = places.length;
    final List<SwipeDeckPlaceItem> visible = count > maxVisible
        ? places.sublist(count - maxVisible)
        : places;
    final int hidden = count - visible.length;

    final List<Widget> cards = <Widget>[
      if (count == 0)
        _miniFrame(
          borderColor: const Color(0xFF6E7891),
          child: Center(
            child: PhosphorIcon(
              PhosphorIcons.plus(PhosphorIconsStyle.bold),
              size: 14,
              color: const Color(0xFF9CA6BE),
            ),
          ),
        ),
      for (final SwipeDeckPlaceItem p in visible)
        _miniFrame(
          child: p.photoUrls.isNotEmpty && p.photoUrls.first.isNotEmpty
              ? Image.network(
                  p.photoUrls.first,
                  key: ValueKey<String>('helm-mini-card-${p.id}'),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Image.asset(
                    RouteBuilderViewModel.cityPlaceholderAsset,
                    fit: BoxFit.cover,
                  ),
                )
              : Image.asset(
                  RouteBuilderViewModel.cityPlaceholderAsset,
                  key: ValueKey<String>('helm-mini-card-${p.id}'),
                  fit: BoxFit.cover,
                ),
        ),
      if (hidden > 0)
        _miniFrame(
          child: Center(
            child: Text(
              '+$hidden',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF9CA6BE),
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
    ];

    final double width = cards.length * cardWidth - (cards.length - 1) * overlap;
    return Tooltip(
      message: count == 0
          ? 'Kartı yukarı kaydırarak rotaya ekle'
          : 'Rotaya eklenen mekanlar ($count)',
      child: GestureDetector(
        key: const ValueKey<String>('helm-deck-selected-mini-cards'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: width,
          height: cardHeight,
          child: Stack(
            children: [
              for (int i = 0; i < cards.length; i++)
                Positioned(left: i * (cardWidth - overlap), top: 0, child: cards[i]),
            ],
          ),
        ),
      ),
    );
  }
}

/// `assets/images/ship_wheel/ship_wheel_silhouette.svg` yolunu ahşap tonlu
/// radyal gradyan ve gölgeyle çizer.
class _ShipWheelPainter extends CustomPainter {
  const _ShipWheelPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.width / ShipWheelPath.viewBoxSize;
    final Path path = ShipWheelPath.path;
    canvas.save();
    canvas.scale(scale);

    canvas.drawPath(
      path.shift(Offset(0, 8 / scale)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.55)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 9 / scale),
    );

    const Rect bounds = Rect.fromLTWH(
      0,
      0,
      ShipWheelPath.viewBoxSize,
      ShipWheelPath.viewBoxSize,
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.16, -0.24),
          radius: 0.65,
          colors: <Color>[
            Color(0xFFE2A860),
            Color(0xFFB97333),
            Color(0xFF874B1B),
            Color(0xFF5E300E),
          ],
          stops: <double>[0.0, 0.45, 0.82, 1.0],
        ).createShader(bounds),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFF0C285).withValues(alpha: 0.35),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ShipWheelPainter oldDelegate) => false;
}
