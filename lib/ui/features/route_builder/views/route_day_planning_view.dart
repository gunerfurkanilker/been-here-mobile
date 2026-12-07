import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/been_here_theme.dart';
import '../view_models/route_builder_view_model.dart';
import 'route_budget_selector_step.dart';
import 'route_date_selector_step.dart';
import 'route_parameters_selectors.dart';

/// Wireframe 3: Günlük / Esnek Rota Planlama Ekranı (Day Planning Stage).
///
/// Swipe & Pick mekan seçiminden sonra sağ alttaki `→` butonu ile açılır:
/// - Üstte 2'li `Günlük Planlama` / `Esnek Planlama` mod seçicisi
/// - 2. adım tarih seçimine duyarlı başlangıç/gün/bitiş özeti veya esnek `X Gün` dropdown'ı
/// - `Seçtiğin Konumlar` havuzu (çoklu seçim ve tek dokunuşla güne toplu aktarım)
/// - Sol dikey `Gün X` şeridine basılarak sıralaması değiştirilebilen gün kartları
/// - Tam genişlikli `Gün Ekle` butonu ve sabit alt navigasyon çubuğu (`←` & `Sonraki Adım`)
class RouteDayPlanningView extends StatefulWidget {
  const RouteDayPlanningView({
    super.key,
    required this.viewModel,
  });

  final RouteBuilderViewModel viewModel;

  @override
  State<RouteDayPlanningView> createState() => _RouteDayPlanningViewState();
}

class _RouteDayPlanningViewState extends State<RouteDayPlanningView> {
  RouteBuilderViewModel get _vm => widget.viewModel;

  void _showReorderDaySheet(BuildContext context, int sourceIndex) {
    if (_vm.planDaysCount <= 1) return;
    HapticFeedback.selectionClick();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeenHereColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final hasFixedDates = _vm.hasFixedDateRangeForPlanning;
        final isDark = BeenHereThemeController.instance.isDark;
        final accent = isDark
            ? BeenHereColors.primaryCompass
            : BeenHereColors.verifiedEmerald;

        return SafeArea(
          key: const ValueKey<String>('day-planning-reorder-sheet'),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.72,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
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
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Gün ${sourceIndex + 1} Sırasını Değiştir',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: BeenHereColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Gün ${sourceIndex + 1} içeriğini hangi güne taşımak istersin?',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: BeenHereColors.textSecondary,
                              ),
                            ),
                          ],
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
                  const SizedBox(height: 12),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _vm.planDaysCount,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, targetIndex) {
                        final isCurrent = targetIndex == sourceIndex;
                        final targetPlaces = _vm.placesForPlanDay(targetIndex);
                        final targetDuration =
                            _vm.durationMinutesForPlanDay(targetIndex);
                        final targetDate = hasFixedDates
                            ? _vm.dateForPlanDay(targetIndex)
                            : null;

                        return Material(
                          color: isCurrent
                              ? accent.withValues(alpha: 0.14)
                              : BeenHereColors.background,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            key: ValueKey<String>(
                              'day-planning-reorder-target-$targetIndex',
                            ),
                            onTap: isCurrent
                                ? null
                                : () {
                                    HapticFeedback.mediumImpact();
                                    _vm.reorderPlanDay(
                                      sourceIndex,
                                      targetIndex,
                                    );
                                    Navigator.of(sheetContext).pop();
                                  },
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isCurrent
                                      ? accent
                                      : BeenHereColors.borderSubtle,
                                  width: isCurrent ? 1.4 : 1.0,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: isCurrent
                                          ? accent.withValues(alpha: 0.22)
                                          : BeenHereColors.surface,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '${targetIndex + 1}',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: isCurrent
                                            ? accent
                                            : BeenHereColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          targetDate != null
                                              ? 'Gün ${targetIndex + 1} • ${RouteBuilderViewModel.formatDotDateWithWeekday(targetDate)}'
                                              : 'Gün ${targetIndex + 1}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: BeenHereColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          targetPlaces.isEmpty
                                              ? 'Henüz mekan eklenmedi'
                                              : '${targetPlaces.length} mekan • ${RouteBuilderViewModel.formatDurationTr(targetDuration)}',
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
                                  if (isCurrent)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'Mevcut',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: accent,
                                        ),
                                      ),
                                    )
                                  else
                                    PhosphorIcon(
                                      PhosphorIcons.arrowsDownUp(
                                        PhosphorIconsStyle.bold,
                                      ),
                                      size: 16,
                                      color: BeenHereColors.textSecondary,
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
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showDepartureLocationSheet(BuildContext context) async {
    HapticFeedback.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeenHereColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return _DepartureLocationSheetContent(
          viewModel: _vm,
          onClose: () => Navigator.of(sheetContext).pop(),
        );
      },
    );
  }

  Future<void> _showDateSelectorSheet(BuildContext context) async {
    HapticFeedback.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeenHereColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return _PlanningParameterSheetWrapper(
          sheetKey: const ValueKey<String>('day-planning-date-sheet'),
          title: 'Tarih Seçimi',
          viewModel: _vm,
          summaryBuilder: (vm) => vm.compactDateSummaryLabel,
          heightFactor: 0.90,
          bodyBuilder: (vm) => RouteDateSelectorStep(viewModel: vm),
          onClose: () => Navigator.of(sheetContext).pop(),
        );
      },
    );
    if (!mounted) return;
    _vm.syncDayPlanWithCurrentDates();
  }

  Future<void> _showBudgetSelectorSheet(BuildContext context) async {
    HapticFeedback.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeenHereColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return _PlanningParameterSheetWrapper(
          sheetKey: const ValueKey<String>('day-planning-budget-sheet'),
          title: 'Bütçe Planı',
          viewModel: _vm,
          summaryBuilder: (vm) => vm.compactBudgetSummaryLabel,
          heightFactor: 0.85,
          bodyBuilder: (vm) => RouteBudgetSelectorStep(viewModel: vm),
          onClose: () => Navigator.of(sheetContext).pop(),
        );
      },
    );
  }

  Future<void> _showTravelersSelectorSheet(BuildContext context) async {
    HapticFeedback.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeenHereColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return _PlanningParameterSheetWrapper(
          sheetKey: const ValueKey<String>('day-planning-travelers-sheet'),
          title: 'Ziyaretçi Sayısı',
          viewModel: _vm,
          summaryBuilder: (vm) => vm.compactTravelersSummaryLabel,
          heightFactor: 0.62,
          bodyBuilder: (vm) => RouteTravelersSelectorBody(viewModel: vm),
          onClose: () => Navigator.of(sheetContext).pop(),
        );
      },
    );
  }

  void _showAddPlacesToDaySheet(BuildContext context, int dayIndex) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeenHereColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return _AddPlacesToDaySheetContent(
          viewModel: _vm,
          dayIndex: dayIndex,
          onConfirm: (selectedPlaceIds) {
            HapticFeedback.mediumImpact();
            _vm.addPlacesToPlanDay(dayIndex, selectedPlaceIds);
            Navigator.of(sheetContext).pop();
          },
          onClose: () => Navigator.of(sheetContext).pop(),
        );
      },
    );
  }

  void _showDuplicatePlacesWarningSheet(BuildContext context) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeenHereColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return ListenableBuilder(
          listenable: _vm,
          builder: (ctx, _) {
            final isDark = BeenHereThemeController.instance.isDark;
            final warningColor =
                isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
            final warningBg = isDark
                ? const Color(0xFFF59E0B).withValues(alpha: 0.14)
                : const Color(0xFFFEF3C7);
            final warningBorder = isDark
                ? const Color(0xFFF59E0B).withValues(alpha: 0.55)
                : const Color(0xFFF59E0B);
            final duplicates = _vm.multiDayAssignedPlaces;

            return SafeArea(
              key: const ValueKey<String>(
                'day-planning-duplicate-warning-sheet',
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.78,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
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
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: warningBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: warningBorder),
                            ),
                            alignment: Alignment.center,
                            child: PhosphorIcon(
                              PhosphorIcons.warning(PhosphorIconsStyle.duotone),
                              size: 18,
                              color: warningColor,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Birden Fazla Güne Atanan Mekanlar',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15.5,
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
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: warningBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: warningBorder),
                        ),
                        child: Text(
                          duplicates.isEmpty
                              ? 'Artık birden fazla günde tekrarlanan mekan bulunmuyor.'
                              : 'Aşağıdaki mekanlar birden fazla güne eklenmiş. İstersen istemediğin günden tek dokunuşla çıkarabilirsin.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: BeenHereColors.textPrimary,
                            height: 1.35,
                          ),
                        ),
                      ),
                      if (duplicates.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Flexible(
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: duplicates.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final place = duplicates[idx];
                              final dayIndices =
                                  _vm.assignedDayIndicesForPlace(place.id);
                              final daysSummary = dayIndices
                                  .map((d) => 'Gün ${d + 1}')
                                  .join(', ');

                              return Container(
                                key: ValueKey<String>(
                                  'day-planning-duplicate-item-${place.id}',
                                ),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: BeenHereColors.background,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: BeenHereColors.borderSubtle,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(9),
                                          child: SizedBox(
                                            width: 40,
                                            height: 40,
                                            child: _PlaceThumbnailImage(
                                              photoUrls: place.photoUrls,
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
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: BeenHereColors
                                                      .textPrimary,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${place.name} → $daysSummary',
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: warningColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        for (final dayIdx in dayIndices)
                                          Material(
                                            color: BeenHereColors.surface,
                                            borderRadius:
                                                BorderRadius.circular(9),
                                            child: InkWell(
                                              key: ValueKey<String>(
                                                'day-planning-duplicate-remove-${place.id}-day-$dayIdx',
                                              ),
                                              onTap: () {
                                                HapticFeedback.lightImpact();
                                                _vm.removePlaceFromDay(
                                                  dayIdx,
                                                  place.id,
                                                );
                                              },
                                              borderRadius:
                                                  BorderRadius.circular(9),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 5,
                                                ),
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(9),
                                                  border: Border.all(
                                                    color: warningBorder,
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      'Gün ${dayIdx + 1}\'den çıkar',
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: BeenHereColors
                                                            .textPrimary,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Icon(
                                                      Icons.close_rounded,
                                                      size: 13,
                                                      color: warningColor,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SizedBox(
                        height: 44,
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: BeenHereColors.textPrimary,
                            side: BorderSide(
                              color: BeenHereColors.borderSubtle,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Kapat',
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
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final bottomPad = bottomSafe > 0 ? bottomSafe + 8.0 : 12.0;

    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final isDaily = _vm.planningMode == RoutePlanningMode.daily;

        final Widget topPlanningHeader = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _DayPlanningTripParamsCard(
              viewModel: _vm,
              onTapDeparture: () => _showDepartureLocationSheet(context),
              onTapDate: () => _showDateSelectorSheet(context),
              onTapBudget: () => _showBudgetSelectorSheet(context),
              onTapTravelers: () => _showTravelersSelectorSheet(context),
            ),
            const SizedBox(height: 8),
            _PlanningModeToggleBar(
              activeMode: _vm.planningMode,
              onSelectMode: (mode) {
                HapticFeedback.selectionClick();
                _vm.setPlanningMode(mode);
              },
            ),
            const SizedBox(height: 8),
          ],
        );

        return ColoredBox(
          color: BeenHereColors.background,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1 & 2. ANA KAYDIRILABİLİR İÇERİK ALANI (Üst Planlama Bilgileri + Mod Seçici + Günler)
              Expanded(
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: const <PointerDeviceKind>{
                      PointerDeviceKind.touch,
                      PointerDeviceKind.mouse,
                      PointerDeviceKind.trackpad,
                      PointerDeviceKind.stylus,
                    },
                  ),
                  child: isDaily
                      ? _DailyPlanningBody(
                          viewModel: _vm,
                          headerWidget: topPlanningHeader,
                          onOpenReorderDaySheet: (index) =>
                              _showReorderDaySheet(context, index),
                          onOpenAddPlacesSheet: (index) =>
                              _showAddPlacesToDaySheet(context, index),
                          onOpenDuplicateWarningSheet: () =>
                              _showDuplicatePlacesWarningSheet(context),
                        )
                      : _FlexiblePlanningBody(
                          viewModel: _vm,
                          headerWidget: topPlanningHeader,
                        ),
                ),
              ),

              // 3. SABİT ALT AKSİYON ÇUBUĞU: [ ← ] [ Sonraki Adım ]
              _DayPlanningBottomBar(
                bottomPadding: bottomPad,
                onTapBack: () {
                  HapticFeedback.lightImpact();
                  _vm.backFromDayPlanningToSwipeDeck();
                },
                onTapNextStep: () {
                  HapticFeedback.mediumImpact();
                  _vm.openRequirementsStage();
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

// =============================================================================
// 0. PLANLAMA BİLGİLERİ ÜST KARTI (Başlangıç | Tarih | Bütçe | Kişi)
// =============================================================================
class _DayPlanningTripParamsCard extends StatelessWidget {
  const _DayPlanningTripParamsCard({
    required this.viewModel,
    required this.onTapDeparture,
    required this.onTapDate,
    required this.onTapBudget,
    required this.onTapTravelers,
  });

  final RouteBuilderViewModel viewModel;
  final VoidCallback onTapDeparture;
  final VoidCallback onTapDate;
  final VoidCallback onTapBudget;
  final VoidCallback onTapTravelers;

  @override
  Widget build(BuildContext context) {
    final isDark = BeenHereThemeController.instance.isDark;
    final accent = isDark
        ? BeenHereColors.primaryCompass
        : BeenHereColors.verifiedEmerald;

    return Container(
      key: const ValueKey<String>('day-planning-trip-params-card'),
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: BeenHereColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: BeenHereColors.borderSubtle),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: _TripParamCompactTile(
                  tileKey: const ValueKey<String>(
                    'day-planning-param-departure',
                  ),
                  icon: PhosphorIcons.airplaneTakeoff(
                    PhosphorIconsStyle.duotone,
                  ),
                  label: 'Başlangıç',
                  value: viewModel.departureLocationLabel,
                  isPlaceholder: !viewModel.hasDepartureLocation,
                  accent: accent,
                  onTap: onTapDeparture,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _TripParamCompactTile(
                  tileKey: const ValueKey<String>('day-planning-param-date'),
                  icon: PhosphorIcons.calendarBlank(
                    PhosphorIconsStyle.duotone,
                  ),
                  label: 'Tarih',
                  value: viewModel.compactDateSummaryLabel,
                  accent: accent,
                  onTap: onTapDate,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: _TripParamCompactTile(
                  tileKey: const ValueKey<String>('day-planning-param-budget'),
                  icon: PhosphorIcons.coins(PhosphorIconsStyle.duotone),
                  label: 'Bütçe',
                  value: viewModel.compactBudgetSummaryLabel,
                  accent: accent,
                  onTap: onTapBudget,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _TripParamCompactTile(
                  tileKey: const ValueKey<String>(
                    'day-planning-param-travelers',
                  ),
                  icon: PhosphorIcons.usersThree(PhosphorIconsStyle.duotone),
                  label: 'Kişi',
                  value: viewModel.compactTravelersSummaryLabel,
                  accent: accent,
                  onTap: onTapTravelers,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TripParamCompactTile extends StatelessWidget {
  const _TripParamCompactTile({
    required this.tileKey,
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
    required this.onTap,
    this.isPlaceholder = false,
  });

  final Key tileKey;
  final PhosphorIconData icon;
  final String label;
  final String value;
  final Color accent;
  final VoidCallback onTap;
  final bool isPlaceholder;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: BeenHereColors.background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: tileKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: BeenHereColors.borderSubtle.withValues(alpha: 0.85),
            ),
          ),
          child: Row(
            children: [
              PhosphorIcon(icon, size: 15, color: accent),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: BeenHereColors.textSecondary,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight:
                            isPlaceholder ? FontWeight.w600 : FontWeight.w800,
                        color: isPlaceholder
                            ? BeenHereColors.textSecondary
                            : BeenHereColors.textPrimary,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 3),
              PhosphorIcon(
                PhosphorIcons.caretRight(PhosphorIconsStyle.bold),
                size: 11,
                color: BeenHereColors.textSecondary.withValues(alpha: 0.7),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarih / Bütçe / Kişi parametrelerini Planlama ekranı içinden düzenlemek için
/// ortak modal sarmalayıcısı.
class _PlanningParameterSheetWrapper extends StatelessWidget {
  const _PlanningParameterSheetWrapper({
    required this.sheetKey,
    required this.title,
    required this.viewModel,
    required this.summaryBuilder,
    required this.heightFactor,
    required this.bodyBuilder,
    required this.onClose,
  });

  final Key sheetKey;
  final String title;
  final RouteBuilderViewModel viewModel;
  final String Function(RouteBuilderViewModel vm) summaryBuilder;
  final double heightFactor;
  final Widget Function(RouteBuilderViewModel vm) bodyBuilder;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (ctx, _) {
        final isDark = BeenHereThemeController.instance.isDark;
        final accent = isDark
            ? BeenHereColors.primaryCompass
            : BeenHereColors.verifiedEmerald;
        final primaryFg =
            isDark ? BeenHereDarkColors.background : Colors.white;
        final viewInsetsBottom = MediaQuery.viewInsetsOf(ctx).bottom;
        final viewportHeight = MediaQuery.sizeOf(ctx).height;
        final targetHeight = (viewportHeight - viewInsetsBottom).clamp(
          260.0,
          viewportHeight * heightFactor,
        );

        return Padding(
          padding: EdgeInsets.only(bottom: viewInsetsBottom),
          child: SizedBox(
            height: targetHeight.toDouble(),
            child: SafeArea(
              key: sheetKey,
              top: false,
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
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: BeenHereColors.textPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: onClose,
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
                    child: ClipRect(child: bodyBuilder(viewModel)),
                  ),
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
                          child: Text(
                            summaryBuilder(viewModel),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: BeenHereColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          height: 42,
                          child: FilledButton(
                            key: const ValueKey<String>(
                              'day-planning-param-sheet-apply-button',
                            ),
                            onPressed: onClose,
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

/// Yolculuk Başlangıcı şehir arama & serbest şehir seçimi modalı.
class _DepartureLocationSheetContent extends StatefulWidget {
  const _DepartureLocationSheetContent({
    required this.viewModel,
    required this.onClose,
  });

  final RouteBuilderViewModel viewModel;
  final VoidCallback onClose;

  @override
  State<_DepartureLocationSheetContent> createState() =>
      _DepartureLocationSheetContentState();
}

class _DepartureLocationSheetContentState
    extends State<_DepartureLocationSheetContent> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
        final viewInsetsBottom = MediaQuery.viewInsetsOf(ctx).bottom;
        final viewportHeight = MediaQuery.sizeOf(ctx).height;
        final targetHeight = (viewportHeight - viewInsetsBottom).clamp(
          280.0,
          viewportHeight * 0.85,
        );

        final results = vm.searchDepartureCities(_query);
        final trimmedQuery = _query.trim();
        final hasExactCatalogMatch = trimmedQuery.isNotEmpty &&
            results.any(
              (c) => c.name.trim().toLowerCase() == trimmedQuery.toLowerCase(),
            );

        return Padding(
          padding: EdgeInsets.only(bottom: viewInsetsBottom),
          child: SizedBox(
            height: targetHeight.toDouble(),
            child: SafeArea(
              key: const ValueKey<String>('day-planning-departure-sheet'),
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Yolculuk Başlangıcı',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: BeenHereColors.textPrimary,
                            ),
                          ),
                        ),
                        if (vm.hasDepartureLocation)
                          TextButton(
                            key: const ValueKey<String>(
                              'departure-sheet-clear-button',
                            ),
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              vm.clearDepartureLocation();
                              widget.onClose();
                            },
                            child: Text(
                              'Temizle',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ),
                        IconButton(
                          onPressed: widget.onClose,
                          tooltip: 'Kapat',
                          icon: Icon(
                            Icons.close_rounded,
                            color: BeenHereColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      key: const ValueKey<String>(
                        'departure-city-search-field',
                      ),
                      controller: _searchController,
                      onChanged: (value) => setState(() => _query = value),
                      textInputAction: TextInputAction.search,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: BeenHereColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Başlangıç şehri veya ülke ara...',
                        hintStyle: TextStyle(
                          fontSize: 13,
                          color: BeenHereColors.textSecondary,
                        ),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: BeenHereColors.textSecondary,
                        ),
                        suffixIcon: trimmedQuery.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                                icon: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: BeenHereColors.textSecondary,
                                ),
                              )
                            : null,
                        filled: true,
                        fillColor: BeenHereColors.background,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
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
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: accent, width: 1.4),
                        ),
                      ),
                    ),
                    if (trimmedQuery.isNotEmpty && !hasExactCatalogMatch) ...[
                      const SizedBox(height: 10),
                      Material(
                        color: accent.withValues(alpha: isDark ? 0.14 : 0.10),
                        borderRadius: BorderRadius.circular(13),
                        child: InkWell(
                          key: const ValueKey<String>(
                            'departure-custom-city-option',
                          ),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            vm.setDepartureLocation(cityName: trimmedQuery);
                            widget.onClose();
                          },
                          borderRadius: BorderRadius.circular(13),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Row(
                              children: [
                                PhosphorIcon(
                                  PhosphorIcons.navigationArrow(
                                    PhosphorIconsStyle.duotone,
                                  ),
                                  size: 17,
                                  color: accent,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '"$trimmedQuery" olarak kullan',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: BeenHereColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Expanded(
                      child: results.isEmpty
                          ? Center(
                              child: Text(
                                'Katalogda eşleşen şehir bulunamadı. Yukarıdaki seçenekle serbest şehir adı ekleyebilirsin.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: BeenHereColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            )
                          : ListView.separated(
                              itemCount: results.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 6),
                              itemBuilder: (_, idx) {
                                final city = results[idx];
                                final flag = vm.countryFlagEmojiForCode(
                                  city.countryCode,
                                );
                                final isSelected =
                                    vm.departureCity?.toLowerCase() ==
                                        city.name.toLowerCase() &&
                                    (vm.departureCountryCode == null ||
                                        vm.departureCountryCode ==
                                            city.countryCode.toUpperCase());

                                return Material(
                                  color: isSelected
                                      ? accent.withValues(alpha: 0.14)
                                      : BeenHereColors.background,
                                  borderRadius: BorderRadius.circular(13),
                                  child: InkWell(
                                    key: ValueKey<String>(
                                      'departure-city-option-${city.countryCode}:${city.name}',
                                    ),
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      vm.setDepartureLocation(
                                        countryCode: city.countryCode,
                                        cityName: city.name,
                                      );
                                      widget.onClose();
                                    },
                                    borderRadius: BorderRadius.circular(13),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(13),
                                        border: Border.all(
                                          color: isSelected
                                              ? accent
                                              : BeenHereColors.borderSubtle,
                                          width: isSelected ? 1.35 : 0.9,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Text(
                                            flag.isNotEmpty ? flag : '🌍',
                                            style:
                                                const TextStyle(fontSize: 18),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  city.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: BeenHereColors
                                                        .textPrimary,
                                                  ),
                                                ),
                                                Text(
                                                  city.countryName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    color: BeenHereColors
                                                        .textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (isSelected)
                                            Icon(
                                              Icons.check_circle_rounded,
                                              size: 19,
                                              color: accent,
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
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// =============================================================================
// 1. ÜST 2'Lİ PLANLAMA MODU SEÇİCİ (Günlük Planlama | Esnek Planlama)
// =============================================================================
class _PlanningModeToggleBar extends StatelessWidget {
  const _PlanningModeToggleBar({
    required this.activeMode,
    required this.onSelectMode,
  });

  final RoutePlanningMode activeMode;
  final ValueChanged<RoutePlanningMode> onSelectMode;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _PlanningModeButton(
            buttonKey: const ValueKey<String>('day-planning-mode-daily'),
            label: RoutePlanningMode.daily.labelTr,
            icon: PhosphorIcons.calendarCheck(PhosphorIconsStyle.duotone),
            isActive: activeMode == RoutePlanningMode.daily,
            onTap: () => onSelectMode(RoutePlanningMode.daily),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _PlanningModeButton(
            buttonKey: const ValueKey<String>('day-planning-mode-flexible'),
            label: RoutePlanningMode.flexible.labelTr,
            icon: PhosphorIcons.shuffleAngular(PhosphorIconsStyle.duotone),
            isActive: activeMode == RoutePlanningMode.flexible,
            onTap: () => onSelectMode(RoutePlanningMode.flexible),
          ),
        ),
      ],
    );
  }
}

class _PlanningModeButton extends StatelessWidget {
  const _PlanningModeButton({
    required this.buttonKey,
    required this.label,
    required this.icon,
    required this.isActive,
    required this.onTap,
  });

  final Key buttonKey;
  final String label;
  final PhosphorIconData icon;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = BeenHereThemeController.instance.isDark;
    final activeBorder = isDark
        ? BeenHereColors.primaryCompass
        : BeenHereColors.verifiedEmerald;
    final activeBg = isDark
        ? BeenHereColors.primaryCompass.withValues(alpha: 0.18)
        : BeenHereLightColors.softSky.withValues(alpha: 0.65);
    final activeTextColor = isDark
        ? BeenHereColors.primaryCompass
        : BeenHereColors.textPrimary;

    return Material(
      color: isActive ? activeBg : BeenHereColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isActive ? activeBorder : BeenHereColors.borderSubtle,
              width: isActive ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              PhosphorIcon(
                icon,
                size: 16,
                color: isActive ? activeBorder : BeenHereColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                    color: isActive
                        ? activeTextColor
                        : BeenHereColors.textSecondary,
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

// =============================================================================
// 2A. GÜNLÜK PLANLAMA GÖVDESİ
// =============================================================================
class _DailyPlanningBody extends StatelessWidget {
  const _DailyPlanningBody({
    required this.viewModel,
    required this.headerWidget,
    required this.onOpenReorderDaySheet,
    required this.onOpenAddPlacesSheet,
    required this.onOpenDuplicateWarningSheet,
  });

  final RouteBuilderViewModel viewModel;
  final Widget headerWidget;
  final ValueChanged<int> onOpenReorderDaySheet;
  final ValueChanged<int> onOpenAddPlacesSheet;
  final VoidCallback onOpenDuplicateWarningSheet;

  Widget _buildDayCard(int dayIndex, bool hasFixedDates) {
    final transferableCount =
        viewModel.transferableSelectedCountForDay(dayIndex);
    final isMoveOnly = viewModel.isMoveOnlyTransferForDay(dayIndex);
    final isMixedTransfer = viewModel.isMixedTransferForDay(dayIndex);

    return _DayPlanCard(
      dayIndex: dayIndex,
      places: viewModel.placesForPlanDay(dayIndex),
      totalDurationMinutes: viewModel.durationMinutesForPlanDay(dayIndex),
      fixedDate: hasFixedDates ? viewModel.dateForPlanDay(dayIndex) : null,
      transferableSelectedCount: transferableCount,
      isMoveOnlyTransfer: isMoveOnly,
      isMixedTransfer: isMixedTransfer,
      isPlaceSelected: (placeId) =>
          viewModel.isDayPlaceSelected(dayIndex, placeId),
      placeSelectionOrder: (placeId) =>
          viewModel.dayPlaceSelectionOrder(dayIndex, placeId),
      isPlaceMultiDayDuplicate: viewModel.isPlaceAssignedToMultipleDays,
      canReorder: viewModel.planDaysCount > 1,
      onTapReorder: () => onOpenReorderDaySheet(dayIndex),
      onTapAddPlaces: () => onOpenAddPlacesSheet(dayIndex),
      onTapDuplicateWarning: onOpenDuplicateWarningSheet,
      onTapAssignSelected: transferableCount > 0
          ? () {
              HapticFeedback.mediumImpact();
              viewModel.assignSelectedPoolPlacesToDay(dayIndex);
            }
          : null,
      onTogglePlaceSelection: (placeId) {
        HapticFeedback.selectionClick();
        viewModel.toggleDayPlaceSelection(dayIndex, placeId);
      },
      onRemoveDay: () {
        HapticFeedback.lightImpact();
        viewModel.removePlanDay(dayIndex);
      },
      onRemovePlace: (placeId) {
        HapticFeedback.lightImpact();
        viewModel.removePlaceFromDay(dayIndex, placeId);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasFixedDates = viewModel.hasFixedDateRangeForPlanning;
    final canAddMoreDays =
        viewModel.planDaysCount < RouteBuilderViewModel.maxPlanDays;

    return ListView(
      key: const ValueKey<String>('day-planning-scroll-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      children: [
        // 0. Planlama Bilgileri Kartı + 2'li Mod Seçici
        headerWidget,

        // 1. Tarih & Gün Sayısı Üst Özeti
        _DateAndDaySummaryBar(viewModel: viewModel),

        const SizedBox(height: 12),

        // 2. Seçtiğin Konumlar Havuzu (Çoklu Seçim & Toplu Aktarım)
        _SelectedLocationsPoolSection(
          viewModel: viewModel,
          onTapMultiDayWarning: onOpenDuplicateWarningSheet,
        ),

        const SizedBox(height: 14),

        // 3. Gün Kartları (Gün 1, Gün 2, ...)
        for (int i = 0; i < viewModel.planDaysCount; i++) ...[
          _buildDayCard(i, hasFixedDates),
          if (i < viewModel.planDaysCount - 1) const SizedBox(height: 10),
        ],

        const SizedBox(height: 14),

        // 4. Tam Genişlikte "Gün Ekle" Butonu
        SizedBox(
          height: 48,
          child: OutlinedButton.icon(
            key: const ValueKey<String>('day-planning-add-day-button'),
            onPressed: canAddMoreDays
                ? () {
                    HapticFeedback.selectionClick();
                    viewModel.addPlanDay();
                  }
                : null,
            style: OutlinedButton.styleFrom(
              backgroundColor: BeenHereColors.surface,
              foregroundColor: BeenHereColors.textPrimary,
              side: BorderSide(
                color: BeenHereColors.borderSubtle,
                width: 1.15,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: PhosphorIcon(
              PhosphorIcons.plusCircle(PhosphorIconsStyle.duotone),
              size: 18,
              color: BeenHereThemeController.instance.isDark
                  ? BeenHereColors.primaryCompass
                  : BeenHereColors.verifiedEmerald,
            ),
            label: const Text(
              'Gün Ekle',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// TARİH & GÜN SAYISI ÜST ÖZETİ (Sabit 3 Sütunlu veya Esnek Tıklanabilir Dropdown)
// =============================================================================
class _DateAndDaySummaryBar extends StatelessWidget {
  const _DateAndDaySummaryBar({required this.viewModel});

  final RouteBuilderViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final isDark = BeenHereThemeController.instance.isDark;
    final accent = isDark
        ? BeenHereColors.primaryCompass
        : BeenHereColors.verifiedEmerald;

    if (viewModel.hasFixedDateRangeForPlanning &&
        viewModel.planStartDate != null &&
        viewModel.planEndDate != null) {
      return Container(
        key: const ValueKey<String>('day-planning-fixed-date-summary'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: BeenHereColors.surface.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: BeenHereColors.borderSubtle.withValues(alpha: 0.85),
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
                    'Başlangıç Tarihi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: BeenHereColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    RouteBuilderViewModel.formatDotDate(
                      viewModel.planStartDate!,
                    ),
                    key: const ValueKey<String>('day-planning-start-date-value'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: BeenHereColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              key: const ValueKey<String>('day-planning-fixed-days-count'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: accent.withValues(alpha: 0.55)),
              ),
              child: Text(
                '${viewModel.planDaysCount} Gün',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: isDark ? accent : BeenHereColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Bitiş Tarihi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: BeenHereColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    RouteBuilderViewModel.formatDotDate(viewModel.planEndDate!),
                    key: const ValueKey<String>('day-planning-end-date-value'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: BeenHereColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Esnek Tarih Modu: Üstte sadece tıklanabilir "X Gün" Dropdown
    return Center(
      child: Container(
        key: const ValueKey<String>('day-planning-flexible-date-summary'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        decoration: BoxDecoration(
          color: BeenHereColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: BeenHereColors.borderSubtle),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            key: const ValueKey<String>('day-planning-flexible-days-dropdown'),
            value: viewModel.planDaysCount.clamp(
              1,
              RouteBuilderViewModel.maxPlanDays,
            ),
            isDense: true,
            dropdownColor: BeenHereColors.surface,
            borderRadius: BorderRadius.circular(14),
            icon: Padding(
              padding: const EdgeInsets.only(left: 6),
              child: PhosphorIcon(
                PhosphorIcons.caretDown(PhosphorIconsStyle.bold),
                size: 14,
                color: accent,
              ),
            ),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: BeenHereColors.textPrimary,
              fontFamily: BeenHereTheme.fontFamily,
            ),
            items: List<DropdownMenuItem<int>>.generate(
              RouteBuilderViewModel.maxPlanDays,
              (index) {
                final dayCount = index + 1;
                return DropdownMenuItem<int>(
                  value: dayCount,
                  child: Text('$dayCount Gün'),
                );
              },
            ),
            onChanged: (nextCount) {
              if (nextCount == null) return;
              HapticFeedback.selectionClick();
              viewModel.setPlanDayCount(nextCount);
            },
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// SEÇTİĞİN KONUMLAR HAVUZU (Çoklu Seçim & Toplu Aktarım İpucu)
// =============================================================================
class _SelectedLocationsPoolSection extends StatelessWidget {
  const _SelectedLocationsPoolSection({
    required this.viewModel,
    required this.onTapMultiDayWarning,
  });

  final RouteBuilderViewModel viewModel;
  final VoidCallback onTapMultiDayWarning;

  @override
  Widget build(BuildContext context) {
    final totalSelected = viewModel.selectedDeckPlaces.length;
    final poolPlaces = viewModel.unassignedPoolPlaces;
    final selectedCount = viewModel.selectedPoolPlaceIds.length;
    final multiDayPlaces = viewModel.multiDayAssignedPlaces;
    final isDark = BeenHereThemeController.instance.isDark;
    final accent = isDark
        ? BeenHereColors.primaryCompass
        : BeenHereColors.verifiedEmerald;
    final warningColor =
        isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
    final warningBg = isDark
        ? const Color(0xFFF59E0B).withValues(alpha: 0.14)
        : const Color(0xFFFEF3C7);
    final warningBorder = isDark
        ? const Color(0xFFF59E0B).withValues(alpha: 0.55)
        : const Color(0xFFF59E0B);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Üst Başlık: Sol "Seçtiğin Konumlar" | Sağ "X / 20"
        Row(
          children: [
            Expanded(
              child: Text(
                'Seçtiğin Konumlar',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: BeenHereColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: BeenHereColors.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: BeenHereColors.borderSubtle),
              ),
              child: Text(
                '$totalSelected / ${RouteBuilderViewModel.maxSelectedPlacesQuota}',
                key: const ValueKey<String>('day-planning-pool-quota'),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: BeenHereColors.textPrimary,
                ),
              ),
            ),
          ],
        ),

        if (multiDayPlaces.isNotEmpty) ...[
          const SizedBox(height: 8),
          Material(
            color: warningBg,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: const ValueKey<String>(
                'day-planning-multi-day-warning-button',
              ),
              onTap: onTapMultiDayWarning,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: warningBorder),
                ),
                child: Row(
                  children: [
                    PhosphorIcon(
                      PhosphorIcons.warning(PhosphorIconsStyle.duotone),
                      size: 16,
                      color: warningColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${multiDayPlaces.length} mekan birden fazla günde yer alıyor',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: BeenHereColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    PhosphorIcon(
                      PhosphorIcons.caretRight(PhosphorIconsStyle.bold),
                      size: 14,
                      color: warningColor,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],

        const SizedBox(height: 8),

        if (totalSelected == 0)
          Container(
            key: const ValueKey<String>('day-planning-pool-no-places'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: BeenHereColors.surface.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: BeenHereColors.borderSubtle),
            ),
            child: Row(
              children: [
                PhosphorIcon(
                  PhosphorIcons.compass(PhosphorIconsStyle.duotone),
                  size: 18,
                  color: BeenHereColors.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Henüz mekan seçmedin. Sol alttan geri dönüp rotana mekan ekleyebilirsin.',
                    style: TextStyle(
                      fontSize: 12,
                      color: BeenHereColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          )
        else if (poolPlaces.isEmpty)
          Container(
            key: const ValueKey<String>('day-planning-pool-all-assigned'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                PhosphorIcon(
                  PhosphorIcons.checkCircle(PhosphorIconsStyle.duotone),
                  size: 18,
                  color: accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tüm seçili mekanlar günlere yerleştirildi',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: BeenHereColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          SizedBox(
            height: 98,
            child: ListView.separated(
              key: const ValueKey<String>('day-planning-pool-list'),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: poolPlaces.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final place = poolPlaces[index];
                final isSelected = viewModel.isPoolPlaceSelected(place.id);
                final orderNumber = viewModel.poolPlaceSelectionOrder(place.id);

                return _PoolPlaceSquareCard(
                  place: place,
                  isSelected: isSelected,
                  selectionOrder: orderNumber,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    viewModel.togglePoolPlaceSelection(place.id);
                  },
                );
              },
            ),
          ),

        // Çoklu seçim aktifken mikro ipucu + temizle aksiyonu
        // (Havuz boş olsa bile bir günden mekan seçildiğinde görünür kalır)
        if (selectedCount > 0) ...[
          const SizedBox(height: 8),
          Container(
            key: const ValueKey<String>('day-planning-selection-hint'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: accent.withValues(alpha: 0.60)),
            ),
            child: Row(
              children: [
                PhosphorIcon(
                  PhosphorIcons.handTap(PhosphorIconsStyle.duotone),
                  size: 16,
                  color: accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    viewModel.hasSelectedDayAssignedPlaces &&
                            !viewModel.hasSelectedUnassignedPoolPlaces
                        ? '$selectedCount mekan seçildi — taşımak istediğin güne dokun'
                        : '$selectedCount mekan seçildi — aktarmak istediğin güne dokun',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: BeenHereColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                TextButton(
                  key: const ValueKey<String>(
                    'day-planning-clear-pool-selection',
                  ),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    viewModel.clearPoolPlaceSelection();
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: accent,
                  ),
                  child: const Text(
                    'Temizle',
                    style: TextStyle(
                      fontSize: 11.5,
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

class _PoolPlaceSquareCard extends StatelessWidget {
  const _PoolPlaceSquareCard({
    required this.place,
    required this.isSelected,
    required this.selectionOrder,
    required this.onTap,
  });

  final SwipeDeckPlaceItem place;
  final bool isSelected;
  final int selectionOrder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = BeenHereThemeController.instance.isDark;
    final accent = isDark
        ? BeenHereColors.primaryCompass
        : BeenHereColors.verifiedEmerald;
    final badgeFg = isDark ? BeenHereDarkColors.background : Colors.white;

    return GestureDetector(
      key: ValueKey<String>('day-planning-pool-place-${place.id}'),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 92,
        height: 94,
        decoration: BoxDecoration(
          color: BeenHereColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? accent : BeenHereColors.borderSubtle,
            width: isSelected ? 2.2 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.28),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _PlaceThumbnailImage(photoUrls: place.photoUrls),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const <double>[0.35, 1.0],
                  colors: <Color>[
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.82),
                  ],
                ),
              ),
            ),
            if (isSelected)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  key: ValueKey<String>('day-planning-pool-badge-${place.id}'),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.2),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$selectionOrder',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: badgeFg,
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 6,
              right: 6,
              bottom: 6,
              child: Text(
                place.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// GÜN KARTI (Üst Başlık + Sol Dikey 'Gün X' Şeridi + Yatay Mekan Kartları)
// =============================================================================
class _DayPlanCard extends StatelessWidget {
  const _DayPlanCard({
    required this.dayIndex,
    required this.places,
    required this.totalDurationMinutes,
    required this.fixedDate,
    required this.transferableSelectedCount,
    required this.isMoveOnlyTransfer,
    required this.isMixedTransfer,
    required this.isPlaceSelected,
    required this.placeSelectionOrder,
    required this.isPlaceMultiDayDuplicate,
    required this.canReorder,
    required this.onTapReorder,
    required this.onTapAddPlaces,
    required this.onTapDuplicateWarning,
    required this.onTapAssignSelected,
    required this.onTogglePlaceSelection,
    required this.onRemoveDay,
    required this.onRemovePlace,
  });

  final int dayIndex;
  final List<SwipeDeckPlaceItem> places;
  final int totalDurationMinutes;
  final DateTime? fixedDate;
  final int transferableSelectedCount;
  final bool isMoveOnlyTransfer;
  final bool isMixedTransfer;
  final bool Function(String placeId) isPlaceSelected;
  final int Function(String placeId) placeSelectionOrder;
  final bool Function(String placeId) isPlaceMultiDayDuplicate;
  final bool canReorder;
  final VoidCallback onTapReorder;
  final VoidCallback onTapAddPlaces;
  final VoidCallback onTapDuplicateWarning;
  final VoidCallback? onTapAssignSelected;
  final ValueChanged<String> onTogglePlaceSelection;
  final VoidCallback onRemoveDay;
  final ValueChanged<String> onRemovePlace;

  @override
  Widget build(BuildContext context) {
    final isDark = BeenHereThemeController.instance.isDark;
    final accent = isDark
        ? BeenHereColors.primaryCompass
        : BeenHereColors.verifiedEmerald;
    final hasSelectionToTransfer =
        transferableSelectedCount > 0 && onTapAssignSelected != null;

    final String transferActionLabel;
    if (isMoveOnlyTransfer) {
      transferActionLabel = '+ $transferableSelectedCount Mekanı Taşı';
    } else if (isMixedTransfer) {
      transferActionLabel = '+ $transferableSelectedCount Mekanı Aktar';
    } else {
      transferActionLabel = '+ $transferableSelectedCount Mekanı Ekle';
    }

    final PhosphorIconData transferActionIcon = isMoveOnlyTransfer
        ? PhosphorIcons.arrowsLeftRight(PhosphorIconsStyle.bold)
        : PhosphorIcons.plusCircle(PhosphorIconsStyle.bold);

    final String durationText;
    if (places.isEmpty) {
      durationText = 'Henüz mekan eklenmedi';
    } else if (fixedDate != null) {
      durationText = RouteBuilderViewModel.formatDurationTr(
        totalDurationMinutes,
      );
    } else {
      durationText =
          'Ortalama ${RouteBuilderViewModel.formatDurationTr(totalDurationMinutes)}';
    }

    return AnimatedContainer(
      key: ValueKey<String>('day-planning-day-card-$dayIndex'),
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: BeenHereColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasSelectionToTransfer
              ? accent.withValues(alpha: 0.78)
              : BeenHereColors.borderSubtle,
          width: hasSelectionToTransfer ? 1.4 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. ÜST BAŞLIK ÇUBUĞU
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: hasSelectionToTransfer
                        ? onTapAssignSelected
                        : (canReorder ? onTapReorder : null),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (fixedDate != null) ...[
                          Row(
                            children: [
                              PhosphorIcon(
                                PhosphorIcons.calendarBlank(
                                  PhosphorIconsStyle.duotone,
                                ),
                                size: 15,
                                color: accent,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  RouteBuilderViewModel
                                      .formatDotDateWithWeekday(fixedDate!),
                                  key: ValueKey<String>(
                                    'day-planning-day-$dayIndex-date',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: BeenHereColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                        ],
                        Row(
                          children: [
                            PhosphorIcon(
                              PhosphorIcons.clock(PhosphorIconsStyle.duotone),
                              size: fixedDate != null ? 14 : 15,
                              color: places.isEmpty
                                  ? BeenHereColors.textSecondary
                                  : accent,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                durationText,
                                key: ValueKey<String>(
                                  'day-planning-day-$dayIndex-duration',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: fixedDate != null ? 11.5 : 12.5,
                                  fontWeight: places.isEmpty
                                      ? FontWeight.w500
                                      : FontWeight.w700,
                                  color: places.isEmpty
                                      ? BeenHereColors.textSecondary
                                      : BeenHereColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Güne Mekan Ekle',
                  child: Material(
                    color: accent.withValues(alpha: 0.14),
                    shape: const CircleBorder(),
                    child: InkWell(
                      key: ValueKey<String>(
                        'day-planning-day-$dayIndex-add-place-button',
                      ),
                      onTap: onTapAddPlaces,
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: accent.withValues(alpha: 0.55),
                            width: 1.1,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: PhosphorIcon(
                          PhosphorIcons.plus(PhosphorIconsStyle.bold),
                          size: 14,
                          color: accent,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Tooltip(
                  message: 'Günü Sil',
                  child: Material(
                    color: BeenHereColors.background.withValues(alpha: 0.7),
                    shape: const CircleBorder(),
                    child: InkWell(
                      key: ValueKey<String>(
                        'day-planning-day-$dayIndex-remove-button',
                      ),
                      onTap: onRemoveDay,
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: BeenHereColors.borderSubtle,
                            width: 1.1,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: PhosphorIcon(
                          PhosphorIcons.minus(PhosphorIconsStyle.bold),
                          size: 14,
                          color: BeenHereColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // İnce yatay ayırıcı çizgi
          Container(
            height: 1,
            color: BeenHereColors.borderSubtle.withValues(alpha: 0.85),
          ),

          // 2. ALT BÖLGE: SOL DİKEY 'Gün X' ŞERİDİ | SAĞ YATAY MEKAN KARTLARI
          SizedBox(
            height: hasSelectionToTransfer ? 132 : 104,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Sol Dikey Şerit (Basılınca Sıra Değiştir açılır)
                Tooltip(
                  message: 'Günü Taşı / Sıra Değiştir',
                  child: Material(
                    color: BeenHereColors.surfaceElevated
                        .withValues(alpha: isDark ? 0.55 : 0.7),
                    child: InkWell(
                      key: ValueKey<String>(
                        'day-planning-day-$dayIndex-reorder-strip',
                      ),
                      onTap: canReorder ? onTapReorder : null,
                      child: Container(
                        width: 42,
                        decoration: BoxDecoration(
                          border: Border(
                            right: BorderSide(
                              color: BeenHereColors.borderSubtle
                                  .withValues(alpha: 0.85),
                              width: 1.0,
                            ),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: RotatedBox(
                          quarterTurns: 3,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Gün ${dayIndex + 1}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: BeenHereColors.textPrimary,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              if (canReorder) ...[
                                const SizedBox(width: 4),
                                PhosphorIcon(
                                  PhosphorIcons.arrowsDownUp(
                                    PhosphorIconsStyle.bold,
                                  ),
                                  size: 11,
                                  color: BeenHereColors.textSecondary,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Sağ İçerik Alanı
                Expanded(
                  child: GestureDetector(
                    key: ValueKey<String>('day-planning-day-$dayIndex-body'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onTapAssignSelected,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (hasSelectionToTransfer)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 7, 10, 0),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Material(
                                color: accent.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(9),
                                child: InkWell(
                                  key: ValueKey<String>(
                                    'day-planning-day-$dayIndex-assign-chip',
                                  ),
                                  onTap: onTapAssignSelected,
                                  borderRadius: BorderRadius.circular(9),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(9),
                                      border: Border.all(
                                        color: accent.withValues(alpha: 0.65),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        PhosphorIcon(
                                          transferActionIcon,
                                          size: 13,
                                          color: accent,
                                        ),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            transferActionLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: isDark
                                                  ? accent
                                                  : BeenHereColors.textPrimary,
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
                        Expanded(
                          child: places.isEmpty
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Text(
                                      hasSelectionToTransfer
                                          ? (isMoveOnlyTransfer
                                              ? 'Dokun ve $transferableSelectedCount mekanı bu güne taşı'
                                              : 'Dokun ve $transferableSelectedCount mekanı bu güne aktar')
                                          : 'Mekan seçip bu güne dokunarak ekle',
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        color: hasSelectionToTransfer
                                            ? BeenHereColors.textPrimary
                                            : BeenHereColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  key: ValueKey<String>(
                                    'day-planning-day-$dayIndex-places-list',
                                  ),
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  itemCount: places.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (_, idx) {
                                    final place = places[idx];
                                    return _DayAssignedPlaceMiniCard(
                                      dayIndex: dayIndex,
                                      place: place,
                                      isSelected: isPlaceSelected(place.id),
                                      selectionOrder:
                                          placeSelectionOrder(place.id),
                                      isMultiDayDuplicate:
                                          isPlaceMultiDayDuplicate(place.id),
                                      onTap: () =>
                                          onTogglePlaceSelection(place.id),
                                      onTapDuplicateWarning:
                                          onTapDuplicateWarning,
                                      onRemove: () => onRemovePlace(place.id),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DayAssignedPlaceMiniCard extends StatelessWidget {
  const _DayAssignedPlaceMiniCard({
    required this.dayIndex,
    required this.place,
    required this.isSelected,
    required this.selectionOrder,
    required this.isMultiDayDuplicate,
    required this.onTap,
    required this.onTapDuplicateWarning,
    required this.onRemove,
  });

  final int dayIndex;
  final SwipeDeckPlaceItem place;
  final bool isSelected;
  final int selectionOrder;
  final bool isMultiDayDuplicate;
  final VoidCallback onTap;
  final VoidCallback onTapDuplicateWarning;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final isDark = BeenHereThemeController.instance.isDark;
    final accent = isDark
        ? BeenHereColors.primaryCompass
        : BeenHereColors.verifiedEmerald;
    final badgeFg = isDark ? BeenHereDarkColors.background : Colors.white;
    const warningAmber = Color(0xFFFBBF24);

    return GestureDetector(
      key: ValueKey<String>('day-planning-day-$dayIndex-place-${place.id}'),
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 84,
        decoration: BoxDecoration(
          color: BeenHereColors.background,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: isSelected
                ? accent
                : (isMultiDayDuplicate
                    ? warningAmber.withValues(alpha: 0.72)
                    : BeenHereColors.borderSubtle.withValues(alpha: 0.8)),
            width: isSelected ? 2.2 : (isMultiDayDuplicate ? 1.3 : 1.0),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.28),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _PlaceThumbnailImage(photoUrls: place.photoUrls),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const <double>[0.40, 1.0],
                  colors: <Color>[
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.84),
                  ],
                ),
              ),
            ),
            if (isSelected)
              Positioned(
                top: 4,
                left: 4,
                child: Container(
                  key: ValueKey<String>(
                    'day-planning-day-$dayIndex-place-badge-${place.id}',
                  ),
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.2),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$selectionOrder',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: badgeFg,
                    ),
                  ),
                ),
              ),
            if (isMultiDayDuplicate)
              Positioned(
                top: 4,
                left: isSelected ? 26 : 4,
                child: GestureDetector(
                  key: ValueKey<String>(
                    'day-planning-day-$dayIndex-duplicate-badge-${place.id}',
                  ),
                  onTap: onTapDuplicateWarning,
                  behavior: HitTestBehavior.opaque,
                  child: Tooltip(
                    message: 'Birden fazla günde yer alıyor',
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.74),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: warningAmber,
                          width: 1.0,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: PhosphorIcon(
                        PhosphorIcons.warning(PhosphorIconsStyle.fill),
                        size: 11,
                        color: warningAmber,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              top: 4,
              right: 4,
              child: GestureDetector(
                key: ValueKey<String>(
                  'day-planning-day-$dayIndex-remove-place-${place.id}',
                ),
                onTap: onRemove,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.68),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.55),
                      width: 0.8,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.close_rounded,
                    size: 12,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 5,
              right: 5,
              bottom: 5,
              child: Text(
                place.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 2B. ESNEK PLANLAMA GÖVDESİ (Günlere Zorlanmadan Serbest Sıralı Akış)
// =============================================================================
class _FlexiblePlanningBody extends StatelessWidget {
  const _FlexiblePlanningBody({
    required this.viewModel,
    required this.headerWidget,
  });

  final RouteBuilderViewModel viewModel;
  final Widget headerWidget;

  @override
  Widget build(BuildContext context) {
    final places = viewModel.flexibleOrderedPlaces;
    final totalDuration = viewModel.totalSelectedPlacesDurationMinutes;
    final isDark = BeenHereThemeController.instance.isDark;
    final accent = isDark
        ? BeenHereColors.primaryCompass
        : BeenHereColors.verifiedEmerald;

    return ListView(
      key: const ValueKey<String>('day-planning-flexible-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      children: [
        headerWidget,
        // Özet Kartı
        Container(
          key: const ValueKey<String>('day-planning-flexible-summary'),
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
                  PhosphorIcon(
                    PhosphorIcons.shuffleAngular(PhosphorIconsStyle.duotone),
                    size: 18,
                    color: accent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Esnek Sıralı Rota Akışı',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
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
                      color: BeenHereColors.background,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: BeenHereColors.borderSubtle),
                    ),
                    child: Text(
                      '${places.length} / ${RouteBuilderViewModel.maxSelectedPlacesQuota}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: BeenHereColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Günlere bağlı kalmadan mekanlarını dilediğin sıraya koy ve esnek şekilde keşfet.',
                style: TextStyle(
                  fontSize: 12,
                  color: BeenHereColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  PhosphorIcon(
                    PhosphorIcons.clock(PhosphorIconsStyle.duotone),
                    size: 15,
                    color: accent,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Toplam Tahmini Süre: ${RouteBuilderViewModel.formatDurationTr(totalDuration)}',
                      key: const ValueKey<String>(
                        'day-planning-flexible-total-duration',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: BeenHereColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        if (places.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: BeenHereColors.surface.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: BeenHereColors.borderSubtle),
            ),
            child: Text(
              'Henüz seçili mekan bulunmuyor. Sol alttan geri dönüp rotana mekan ekleyebilirsin.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: BeenHereColors.textSecondary,
              ),
            ),
          )
        else
          for (int i = 0; i < places.length; i++) ...[
            _FlexiblePlaceCard(
              index: i,
              totalCount: places.length,
              place: places[i],
              onMoveUp: i > 0
                  ? () {
                      HapticFeedback.selectionClick();
                      viewModel.moveFlexiblePlace(i, i - 1);
                    }
                  : null,
              onMoveDown: i < places.length - 1
                  ? () {
                      HapticFeedback.selectionClick();
                      viewModel.moveFlexiblePlace(i, i + 1);
                    }
                  : null,
              onRemove: () {
                HapticFeedback.lightImpact();
                viewModel.removeFlexiblePlace(places[i].id);
              },
            ),
            if (i < places.length - 1) const SizedBox(height: 8),
          ],
      ],
    );
  }
}

class _FlexiblePlaceCard extends StatelessWidget {
  const _FlexiblePlaceCard({
    required this.index,
    required this.totalCount,
    required this.place,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
  });

  final int index;
  final int totalCount;
  final SwipeDeckPlaceItem place;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final isDark = BeenHereThemeController.instance.isDark;
    final accent = isDark
        ? BeenHereColors.primaryCompass
        : BeenHereColors.verifiedEmerald;

    return Container(
      key: ValueKey<String>('flexible-place-card-${place.id}'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: BeenHereColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BeenHereColors.borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              '${index + 1}',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: isDark ? accent : BeenHereColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 48,
              height: 48,
              child: _PlaceThumbnailImage(photoUrls: place.photoUrls),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  place.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: BeenHereColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${place.formattedLocation} • ${RouteBuilderViewModel.formatDurationTr(place.estimatedDurationMinutes)}',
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
          const SizedBox(width: 4),
          _MiniSquareActionIcon(
            buttonKey: ValueKey<String>('flexible-place-move-up-${place.id}'),
            tooltip: 'Yukarı Taşı',
            icon: PhosphorIcons.caretUp(PhosphorIconsStyle.bold),
            onTap: onMoveUp,
          ),
          const SizedBox(width: 4),
          _MiniSquareActionIcon(
            buttonKey: ValueKey<String>('flexible-place-move-down-${place.id}'),
            tooltip: 'Aşağı Taşı',
            icon: PhosphorIcons.caretDown(PhosphorIconsStyle.bold),
            onTap: onMoveDown,
          ),
          const SizedBox(width: 4),
          _MiniSquareActionIcon(
            buttonKey: ValueKey<String>('flexible-place-remove-${place.id}'),
            tooltip: 'Listeden Çıkar',
            icon: PhosphorIcons.x(PhosphorIconsStyle.bold),
            onTap: onRemove,
          ),
        ],
      ),
    );
  }
}

class _MiniSquareActionIcon extends StatelessWidget {
  const _MiniSquareActionIcon({
    required this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final Key buttonKey;
  final String tooltip;
  final PhosphorIconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.35,
        child: Material(
          color: BeenHereColors.background,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            key: buttonKey,
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: BeenHereColors.borderSubtle),
              ),
              alignment: Alignment.center,
              child: PhosphorIcon(
                icon,
                size: 13,
                color: BeenHereColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 3. SABİT ALT AKSİYON ÇUBUĞU: [ ← ] [ Sonraki Adım ]
// =============================================================================
class _DayPlanningBottomBar extends StatelessWidget {
  const _DayPlanningBottomBar({
    required this.bottomPadding,
    required this.onTapBack,
    required this.onTapNextStep,
  });

  final double bottomPadding;
  final VoidCallback onTapBack;
  final VoidCallback onTapNextStep;

  @override
  Widget build(BuildContext context) {
    final isDark = BeenHereThemeController.instance.isDark;
    final primaryBg = isDark
        ? BeenHereColors.primaryCompass
        : BeenHereColors.verifiedEmerald;
    final primaryFg = isDark ? BeenHereDarkColors.background : Colors.white;

    return Container(
      padding: EdgeInsets.fromLTRB(16, 8, 16, bottomPadding),
      decoration: BoxDecoration(
        color: BeenHereColors.background,
        border: Border(
          top: BorderSide(
            color: BeenHereColors.borderSubtle.withValues(alpha: 0.55),
            width: 0.9,
          ),
        ),
      ),
      child: Row(
        children: [
          Tooltip(
            message: 'Mekan Seçimine Dön',
            child: Material(
              color: BeenHereColors.surface,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                key: const ValueKey<String>('day-planning-back-button'),
                onTap: onTapBack,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 54,
                  height: 46,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: BeenHereColors.borderSubtle),
                  ),
                  alignment: Alignment.center,
                  child: PhosphorIcon(
                    PhosphorIcons.arrowLeft(PhosphorIconsStyle.bold),
                    size: 20,
                    color: BeenHereColors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SizedBox(
              height: 46,
              child: FilledButton(
                key: const ValueKey<String>('day-planning-next-step-button'),
                onPressed: onTapNextStep,
                style: FilledButton.styleFrom(
                  backgroundColor: primaryBg,
                  foregroundColor: primaryFg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Sonraki Adım',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddPlacesToDaySheetContent extends StatefulWidget {
  const _AddPlacesToDaySheetContent({
    required this.viewModel,
    required this.dayIndex,
    required this.onConfirm,
    required this.onClose,
  });

  final RouteBuilderViewModel viewModel;
  final int dayIndex;
  final ValueChanged<List<String>> onConfirm;
  final VoidCallback onClose;

  @override
  State<_AddPlacesToDaySheetContent> createState() =>
      _AddPlacesToDaySheetContentState();
}

class _AddPlacesToDaySheetContentState
    extends State<_AddPlacesToDaySheetContent> {
  final List<String> _pendingPlaceIds = <String>[];

  String _formatOtherDaysBadge(List<int> otherDayIndices) {
    if (otherDayIndices.length == 1) {
      return 'Zaten Gün ${otherDayIndices.first + 1}\'de ekli';
    }
    final labels = otherDayIndices.map((d) => 'Gün ${d + 1}').join(', ');
    return '$labels\'de ekli';
  }

  void _togglePending(String placeId) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_pendingPlaceIds.contains(placeId)) {
        _pendingPlaceIds.remove(placeId);
      } else {
        _pendingPlaceIds.add(placeId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = BeenHereThemeController.instance.isDark;
    final accent = isDark
        ? BeenHereColors.primaryCompass
        : BeenHereColors.verifiedEmerald;
    final primaryFg = isDark ? BeenHereDarkColors.background : Colors.white;
    final warningColor =
        isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
    final warningBg = isDark
        ? const Color(0xFFF59E0B).withValues(alpha: 0.14)
        : const Color(0xFFFEF3C7);
    final warningBorder = isDark
        ? const Color(0xFFF59E0B).withValues(alpha: 0.58)
        : const Color(0xFFF59E0B);

    final allPlaces = widget.viewModel.selectedDeckPlaces;
    final Map<String, List<int>> otherDaysByPlaceId = <String, List<int>>{};
    bool hasAnyOtherDayPlace = false;

    for (final place in allPlaces) {
      final assigned = widget.viewModel.assignedDayIndicesForPlace(place.id);
      final others =
          assigned.where((d) => d != widget.dayIndex).toList(growable: false);
      otherDaysByPlaceId[place.id] = others;
      if (others.isNotEmpty) {
        hasAnyOtherDayPlace = true;
      }
    }

    final hasSelectedOtherDayPlace = _pendingPlaceIds.any(
      (id) => (otherDaysByPlaceId[id]?.isNotEmpty ?? false),
    );

    return SafeArea(
      key: const ValueKey<String>('day-planning-add-place-sheet'),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gün ${widget.dayIndex + 1} İçin Mekan Ekle',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: BeenHereColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Seçtiğin mekanları bu güne ekleyebilir veya başka günde bulunanları tekrar planlayabilirsin.',
                          style: TextStyle(
                            fontSize: 12,
                            color: BeenHereColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: widget.onClose,
                    icon: Icon(
                      Icons.close_rounded,
                      color: BeenHereColors.textSecondary,
                    ),
                  ),
                ],
              ),
              if (hasSelectedOtherDayPlace || hasAnyOtherDayPlace) ...[
                const SizedBox(height: 10),
                Container(
                  key: const ValueKey<String>(
                    'day-planning-add-sheet-duplicate-warning',
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: warningBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: warningBorder,
                      width: hasSelectedOtherDayPlace ? 1.4 : 1.0,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: PhosphorIcon(
                          PhosphorIcons.warning(PhosphorIconsStyle.duotone),
                          size: 16,
                          color: warningColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          hasSelectedOtherDayPlace
                              ? 'Uyarı: Seçtiğiniz mekan(lar) başka bir günde zaten yer alıyor. Eklerseniz aynı mekan birden fazla günde planlanmış olur.'
                              : 'Uyarı: Başka bir günde ekli olan mekanları seçerseniz aynı mekan birden fazla günde planlanmış olur.',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: BeenHereColors.textPrimary,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (allPlaces.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'Henüz seçili rota mekanın bulunmuyor.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: BeenHereColors.textSecondary,
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: allPlaces.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final place = allPlaces[idx];
                      final assignedDays =
                          widget.viewModel.assignedDayIndicesForPlace(place.id);
                      final isAlreadyInThisDay =
                          assignedDays.contains(widget.dayIndex);
                      final otherDays =
                          otherDaysByPlaceId[place.id] ?? const <int>[];
                      final isAssignedElsewhere = otherDays.isNotEmpty;
                      final isChecked = _pendingPlaceIds.contains(place.id);

                      return Material(
                        color: isAlreadyInThisDay
                            ? BeenHereColors.background.withValues(alpha: 0.55)
                            : (isChecked
                                ? accent.withValues(alpha: 0.14)
                                : BeenHereColors.background),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          key: ValueKey<String>(
                            'day-planning-add-sheet-place-${place.id}',
                          ),
                          onTap: isAlreadyInThisDay
                              ? null
                              : () => _togglePending(place.id),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isChecked
                                    ? accent
                                    : (isAssignedElsewhere &&
                                            !isAlreadyInThisDay
                                        ? warningBorder.withValues(alpha: 0.65)
                                        : BeenHereColors.borderSubtle),
                                width: isChecked ? 1.5 : 1.0,
                              ),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(9),
                                  child: SizedBox(
                                    width: 42,
                                    height: 42,
                                    child: _PlaceThumbnailImage(
                                      photoUrls: place.photoUrls,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        place.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: isAlreadyInThisDay
                                              ? BeenHereColors.textSecondary
                                              : BeenHereColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${place.formattedLocation} • ${RouteBuilderViewModel.formatDurationTr(place.estimatedDurationMinutes)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: BeenHereColors.textSecondary,
                                        ),
                                      ),
                                      if (isAssignedElsewhere &&
                                          !isAlreadyInThisDay) ...[
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: warningBg,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            border: Border.all(
                                              color: warningBorder,
                                              width: 0.8,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              PhosphorIcon(
                                                PhosphorIcons.warning(
                                                  PhosphorIconsStyle.fill,
                                                ),
                                                size: 11,
                                                color: warningColor,
                                              ),
                                              const SizedBox(width: 4),
                                              Flexible(
                                                child: Text(
                                                  _formatOtherDaysBadge(
                                                    otherDays,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: warningColor,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (isAlreadyInThisDay)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: BeenHereColors.surface,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: BeenHereColors.borderSubtle,
                                      ),
                                    ),
                                    child: Text(
                                      'Bu günde ekli',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: BeenHereColors.textSecondary,
                                      ),
                                    ),
                                  )
                                else
                                  Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      color: isChecked
                                          ? accent
                                          : BeenHereColors.surface,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isChecked
                                            ? accent
                                            : BeenHereColors.borderSubtle,
                                        width: 1.4,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: isChecked
                                        ? Icon(
                                            Icons.check_rounded,
                                            size: 14,
                                            color: primaryFg,
                                          )
                                        : null,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 14),
              SizedBox(
                height: 46,
                child: FilledButton(
                  key: const ValueKey<String>(
                    'day-planning-add-sheet-confirm-button',
                  ),
                  onPressed: _pendingPlaceIds.isEmpty
                      ? null
                      : () => widget.onConfirm(
                            List<String>.unmodifiable(_pendingPlaceIds),
                          ),
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: primaryFg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    _pendingPlaceIds.isEmpty
                        ? 'Seçilenleri Gün ${widget.dayIndex + 1}\'e Ekle'
                        : 'Seçilenleri Gün ${widget.dayIndex + 1}\'e Ekle (${_pendingPlaceIds.length})',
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
  }
}

class _PlaceThumbnailImage extends StatelessWidget {
  const _PlaceThumbnailImage({required this.photoUrls});

  final List<String> photoUrls;

  @override
  Widget build(BuildContext context) {
    if (photoUrls.isEmpty) {
      return Image.asset(
        RouteBuilderViewModel.cityPlaceholderAsset,
        fit: BoxFit.cover,
      );
    }
    return Image.network(
      photoUrls.first,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => Image.asset(
        RouteBuilderViewModel.cityPlaceholderAsset,
        fit: BoxFit.cover,
      ),
    );
  }
}
