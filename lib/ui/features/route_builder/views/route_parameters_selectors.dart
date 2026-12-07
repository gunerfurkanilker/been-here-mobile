import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/been_here_theme.dart';
import '../view_models/route_builder_view_model.dart';

/// Airbnb Click-Focus kademeli konum filtresindeki odaklanılabilen 3 kart bölümü.
enum _LocationFilterFocusSection {
  continents,
  regions,
  countriesAndCities,
}

// =============================================================================
// YENİDEN KULLANILABİLİR PARAMETRE GÖVDESİ 1: KONUM SEÇİMİ (AIRBNB CLICK-FOCUS)
// 1. En Üst: Sade Manuel Arama Çubuğu (yazılınca kıta/bölge kilidi devre dışı kalır)
// 2. Üst Seçim Özeti: "Seçimleriniz" Ülke Bazlı Akordiyon + Kaldırılabilir Şehir Çipleri
// 3. Kademeli 3 Airbnb Click-Focus Kartı: Kıtalar -> Bölgeler -> Ülkeler ve Şehirler
// 4. Tembel Yüklenen (SliverList.builder) Ülke Banner'ları + Yatay Şehir Kartları
// =============================================================================
class RouteLocationsSelectorBody extends StatefulWidget {
  const RouteLocationsSelectorBody({
    super.key,
    required this.viewModel,
  });

  final RouteBuilderViewModel viewModel;

  @override
  State<RouteLocationsSelectorBody> createState() =>
      _RouteLocationsSelectorBodyState();
}

class _RouteLocationsSelectorBodyState
    extends State<RouteLocationsSelectorBody> {
  static const double _countryBannerHeight = 90.0;
  static const double _cityCardWidth = 220.0;
  static const double _cityCardHeight = 156.0;

  /// BAŞLANGIÇ KURALI: İlk açılışta mutlaka `null` başlar; hiçbir dropdown ve çip
  /// görünmez, yalnızca 3 adet kapalı Airbnb özet kartı görünür.
  _LocationFilterFocusSection? _focusedSection;
  bool _isContinentsDropdownOpen = false;
  bool _isRegionsDropdownOpen = false;
  bool _isCountriesDropdownOpen = false;

  /// `Seçimleriniz` akordiyon kartlarının açık/kapalı durumu (varsayılan: kapalı).
  final Map<String, bool> _expandedSelectionCountries = <String, bool>{};

  late final TextEditingController _manualSearchController;
  late final FocusNode _manualSearchFocusNode;

  @override
  void initState() {
    super.initState();
    _manualSearchController = TextEditingController(
      text: widget.viewModel.manualLocationSearchQuery,
    );
    _manualSearchFocusNode = FocusNode()..addListener(_handleSearchFocusChange);
    widget.viewModel.addListener(_syncSearchControllerWithViewModel);
  }

  @override
  void didUpdateWidget(covariant RouteLocationsSelectorBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel.removeListener(_syncSearchControllerWithViewModel);
      widget.viewModel.addListener(_syncSearchControllerWithViewModel);
      _syncSearchControllerWithViewModel();
    }
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_syncSearchControllerWithViewModel);
    _manualSearchFocusNode
      ..removeListener(_handleSearchFocusChange)
      ..dispose();
    _manualSearchController.dispose();
    super.dispose();
  }

  void _handleSearchFocusChange() {
    if (mounted) {
      setState(() {});
    }
  }

  void _syncSearchControllerWithViewModel() {
    final vmQuery = widget.viewModel.manualLocationSearchQuery;
    if (_manualSearchController.text != vmQuery) {
      _manualSearchController.value = TextEditingValue(
        text: vmQuery,
        selection: TextSelection.collapsed(offset: vmQuery.length),
      );
    }
  }

  _LocationFilterFocusSection? _resolveEffectiveFocusedSection(
    RouteBuilderViewModel vm,
  ) {
    final focused = _focusedSection;
    if (focused == _LocationFilterFocusSection.regions &&
        !vm.canSelectFilterRegions) {
      return null;
    }
    if (focused == _LocationFilterFocusSection.countriesAndCities &&
        !vm.canSelectFilterCountries) {
      return null;
    }
    return focused;
  }

  void _handleFocusSectionTap(
    BuildContext context,
    RouteBuilderViewModel vm,
    _LocationFilterFocusSection target,
  ) {
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();

    if (target == _LocationFilterFocusSection.regions &&
        !vm.canSelectFilterRegions) {
      setState(() {
        _focusedSection = _LocationFilterFocusSection.continents;
        _isContinentsDropdownOpen = false;
        _isRegionsDropdownOpen = false;
        _isCountriesDropdownOpen = false;
      });
      _showFeedback(context, 'Bölge seçmek için önce en az bir kıta seçin.');
      return;
    }

    if (target == _LocationFilterFocusSection.countriesAndCities &&
        !vm.canSelectFilterCountries) {
      if (!vm.canSelectFilterRegions) {
        setState(() {
          _focusedSection = _LocationFilterFocusSection.continents;
          _isContinentsDropdownOpen = false;
          _isRegionsDropdownOpen = false;
          _isCountriesDropdownOpen = false;
        });
        _showFeedback(
          context,
          'Ülke seçmek için önce kıta, ardından bölge seçin.',
        );
      } else {
        setState(() {
          _focusedSection = _LocationFilterFocusSection.regions;
          _isContinentsDropdownOpen = false;
          _isRegionsDropdownOpen = false;
          _isCountriesDropdownOpen = false;
        });
        _showFeedback(
          context,
          'Ülke seçmek için önce en az bir bölge seçin.',
        );
      }
      return;
    }

    final currentEffective = _resolveEffectiveFocusedSection(vm);
    setState(() {
      if (currentEffective == target) {
        _focusedSection = null;
      } else {
        _focusedSection = target;
      }
      _isContinentsDropdownOpen = false;
      _isRegionsDropdownOpen = false;
      _isCountriesDropdownOpen = false;
    });
  }

  void _showFeedback(BuildContext context, String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1500),
        backgroundColor: BeenHereColors.surfaceElevated,
        content: Text(
          message,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: BeenHereColors.textPrimary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final isDark = BeenHereThemeController.instance.isDark;
        final accent = isDark
            ? BeenHereColors.primaryCompass
            : BeenHereColors.verifiedEmerald;
        final isManualSearch = vm.isManualLocationSearchActive;
        final effectiveFocused = _resolveEffectiveFocusedSection(vm);
        final selectedGroups = vm.selectedCitiesGroupedByCountry;
        final showCountryCitySliver = vm.shouldShowCountryCitiesResults;
        final displayedCountries = showCountryCitySliver
            ? vm.cascadingDisplayedCountries
            : const <BuilderCountryCatalogItem>[];

        return ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            dragDevices: const {
              PointerDeviceKind.touch,
              PointerDeviceKind.mouse,
              PointerDeviceKind.trackpad,
              PointerDeviceKind.stylus,
            },
          ),
          child: CustomScrollView(
            key: const ValueKey<String>('wizard-step-locations-scroll-view'),
            clipBehavior: Clip.hardEdge,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              // ---------------------------------------------------------------
              // 1. EN ÜST: SADE MANUEL ARAMA ÇUBUĞU (AIRBNB PILL)
              // ---------------------------------------------------------------
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                sliver: SliverToBoxAdapter(
                  child: _buildManualSearchBar(
                    vm: vm,
                    isDark: isDark,
                    accent: accent,
                  ),
                ),
              ),

              // ---------------------------------------------------------------
              // 2. ÜST SEÇİM ÖZETİ: "SEÇİMLERİNİZ" ÜLKE AKORDİYONLARI
              // ---------------------------------------------------------------
              if (selectedGroups.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  sliver: SliverToBoxAdapter(
                    child: _buildSelectionsSummarySection(
                      vm: vm,
                      groups: selectedGroups,
                      isDark: isDark,
                      accent: accent,
                    ),
                  ),
                ),

              // ---------------------------------------------------------------
              // 3A. MANUEL ARAMA AKTİFSE: KITA/BÖLGE KARTLARI DEVRE DIŞI + BİLGİ
              // ---------------------------------------------------------------
              if (isManualSearch)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  sliver: SliverToBoxAdapter(
                    child: _buildManualSearchInfoBanner(
                      vm: vm,
                      isDark: isDark,
                      accent: accent,
                    ),
                  ),
                )
              // ---------------------------------------------------------------
              // 3B. MANUEL ARAMA BOŞSA: 3 ADET AIRBNB CLICK-FOCUS KARTI
              // ---------------------------------------------------------------
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildContinentsFocusCard(
                          context: context,
                          vm: vm,
                          isExpanded: effectiveFocused ==
                              _LocationFilterFocusSection.continents,
                          isDark: isDark,
                          accent: accent,
                        ),
                        const SizedBox(height: 10),
                        _buildRegionsFocusCard(
                          context: context,
                          vm: vm,
                          isExpanded: effectiveFocused ==
                              _LocationFilterFocusSection.regions,
                          isDark: isDark,
                          accent: accent,
                        ),
                        const SizedBox(height: 10),
                        _buildCountriesFocusCard(
                          context: context,
                          vm: vm,
                          isExpanded: effectiveFocused ==
                              _LocationFilterFocusSection.countriesAndCities,
                          isDark: isDark,
                          accent: accent,
                        ),
                      ],
                    ),
                  ),
                ),

              // ---------------------------------------------------------------
              // 4. ÜST FİLTRELERDEN TAMAMEN BAĞIMSIZ ALT BÖLÜM: ÜLKELER VE ŞEHİRLER
              //    (Yalnızca Manuel Arama aktifken veya Kıtalar + Bölgeler + Ülkeler
              //     filtrelerinin tamamı seçiliyken — 3 kart kapalı olsa bile — görünür)
              // ---------------------------------------------------------------
              if (showCountryCitySliver) ...[
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    isManualSearch ? 0 : 4,
                    16,
                    10,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: _buildIndependentResultsSectionHeader(
                      countriesCount: displayedCountries.length,
                      isLoading: isManualSearch
                          ? vm.isLoadingManualLocationSearch
                          : vm.isLoadingFilterCountries,
                      showTopDivider: !isManualSearch,
                      isDark: isDark,
                      accent: accent,
                    ),
                  ),
                ),
                if (displayedCountries.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
                    sliver: SliverToBoxAdapter(
                      child: _buildEmptyCountriesCard(
                        isLoading: isManualSearch
                            ? vm.isLoadingManualLocationSearch
                            : vm.isLoadingFilterCountries,
                        isManualSearch: isManualSearch,
                        accent: accent,
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.only(bottom: 24),
                    sliver: SliverList.builder(
                      itemCount: displayedCountries.length,
                      addRepaintBoundaries: true,
                      itemBuilder: (context, i) {
                        final country = displayedCountries[i];
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom:
                                i < displayedCountries.length - 1 ? 18.0 : 0.0,
                          ),
                          child: _CountryAndCitiesSection(
                            country: country,
                            viewModel: vm,
                            countryBannerHeight: _countryBannerHeight,
                            cityCardWidth: _cityCardWidth,
                            cityCardHeight: _cityCardHeight,
                            onCountryTap: () {
                              HapticFeedback.selectionClick();
                              vm.toggleSelectAllCitiesOfCountry(country);
                            },
                            onCountryLongPress: () {
                              HapticFeedback.mediumImpact();
                              vm.toggleSelectAllCitiesOfCountry(country);
                              _showFeedback(
                                context,
                                '✨ ${country.name} şehirleri seçildi/temizlendi.',
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
              ] else
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
            ],
          ),
        );
      },
    );
  }

  // ===========================================================================
  // 1. SADE MANUEL ARAMA ÇUBUĞU
  // ===========================================================================
  Widget _buildManualSearchBar({
    required RouteBuilderViewModel vm,
    required bool isDark,
    required Color accent,
  }) {
    final isFocused = _manualSearchFocusNode.hasFocus;
    final hasText = _manualSearchController.text.isNotEmpty;
    final fillColor = isDark ? BeenHereDarkColors.background : Colors.white;
    final borderColor = isFocused || hasText
        ? accent.withValues(alpha: isDark ? 0.8 : 0.7)
        : BeenHereColors.borderSubtle;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: borderColor,
          width: isFocused ? 1.4 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.06),
            blurRadius: isFocused ? 16 : 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          PhosphorIcon(
            PhosphorIcons.magnifyingGlass(PhosphorIconsStyle.bold),
            size: 18,
            color: isFocused || hasText ? accent : BeenHereColors.textSecondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              key: const ValueKey<String>('route_builder_manual_search_field'),
              controller: _manualSearchController,
              focusNode: _manualSearchFocusNode,
              onChanged: vm.updateManualLocationSearchQuery,
              textInputAction: TextInputAction.search,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: BeenHereColors.textPrimary,
              ),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: 'Ülke veya şehir ismi ile ara...',
                hintStyle: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: BeenHereColors.textSecondary,
                ),
              ),
            ),
          ),
          if (hasText) ...[
            const SizedBox(width: 6),
            Material(
              color: BeenHereColors.surfaceElevated.withValues(alpha: 0.75),
              shape: const CircleBorder(),
              child: InkWell(
                key: const ValueKey<String>(
                  'route_builder_manual_search_clear',
                ),
                customBorder: const CircleBorder(),
                onTap: () {
                  HapticFeedback.selectionClick();
                  _manualSearchController.clear();
                  vm.clearManualLocationSearch();
                },
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Icon(
                    Icons.close_rounded,
                    size: 15,
                    color: BeenHereColors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // 2. ÜST SEÇİM ÖZETİ: "SEÇİMLERİNİZ" ÜLKE AKORDİYONLARI
  // ===========================================================================
  Widget _buildSelectionsSummarySection({
    required RouteBuilderViewModel vm,
    required List<
        ({
          String countryCode,
          String countryName,
          String flagEmoji,
          List<BuilderCityCatalogItem> cities,
        })> groups,
    required bool isDark,
    required Color accent,
  }) {
    final containerBg = isDark
        ? BeenHereDarkColors.background.withValues(alpha: 0.55)
        : BeenHereLightColors.surfaceElevated.withValues(alpha: 0.75);
    final accordionBg = isDark ? BeenHereDarkColors.surfaceElevated : Colors.white;

    return Container(
      key: const ValueKey<String>('route_builder_selections_summary'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: containerBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.35 : 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              PhosphorIcon(
                PhosphorIcons.mapPinArea(PhosphorIconsStyle.duotone),
                size: 16,
                color: accent,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Seçimleriniz',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: BeenHereColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.18 : 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${groups.length} ülke · ${vm.totalSelectedCityCount} şehir',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                key: const ValueKey<String>(
                  'route_builder_clear_selections_button',
                ),
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  HapticFeedback.selectionClick();
                  vm.clearAllDestinationSelections();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  child: Text(
                    'Temizle',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: BeenHereColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (int i = 0; i < groups.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            _buildSelectedCountryAccordionCard(
              vm: vm,
              group: groups[i],
              cardBg: accordionBg,
              isDark: isDark,
              accent: accent,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSelectedCountryAccordionCard({
    required RouteBuilderViewModel vm,
    required ({
      String countryCode,
      String countryName,
      String flagEmoji,
      List<BuilderCityCatalogItem> cities,
    }) group,
    required Color cardBg,
    required bool isDark,
    required Color accent,
  }) {
    final isExpanded = _expandedSelectionCountries[group.countryCode] ?? false;
    final citiesSummary = RouteBuilderViewModel.formatSelectedCitiesSummary(
      group.cities,
    );

    return Container(
      key: ValueKey<String>('selected-country-accordion-${group.countryCode}'),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BeenHereColors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: ValueKey<String>(
                'selected-country-accordion-header-${group.countryCode}',
              ),
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _expandedSelectionCountries[group.countryCode] = !isExpanded;
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    Text(
                      group.flagEmoji,
                      style: const TextStyle(fontSize: 15),
                    ),
                    const SizedBox(width: 7),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 132),
                      child: Text(
                        group.countryName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: BeenHereColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        citiesSummary,
                        key: ValueKey<String>(
                          'selected-country-accordion-summary-${group.countryCode}',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: BeenHereColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Icon(
                      isExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: BeenHereColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: isExpanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final city in group.cities)
                          _RemovableSelectionChip(
                            chipKey: ValueKey<String>(
                              'selected-city-chip-${group.countryCode}:${city.name}',
                            ),
                            label: city.name,
                            accent: accent,
                            isDark: isDark,
                            onRemove: () {
                              HapticFeedback.selectionClick();
                              vm.removeSelectedCity(
                                group.countryCode,
                                city.name,
                              );
                            },
                          ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 3A. MANUEL ARAMA BİLGİ ŞERİDİ
  // ===========================================================================
  Widget _buildManualSearchInfoBanner({
    required RouteBuilderViewModel vm,
    required bool isDark,
    required Color accent,
  }) {
    return Container(
      key: const ValueKey<String>('route_builder_manual_search_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.14 : 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.38 : 0.3),
        ),
      ),
      child: Row(
        children: [
          PhosphorIcon(
            PhosphorIcons.globeHemisphereWest(PhosphorIconsStyle.duotone),
            size: 16,
            color: accent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Arama sonuçları — kıta ve bölge filtreleri geçici olarak devre dışı',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: BeenHereColors.textPrimary,
                height: 1.25,
              ),
            ),
          ),
          if (vm.isLoadingManualLocationSearch) ...[
            const SizedBox(width: 8),
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: accent,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // 3B. AIRBNB CLICK-FOCUS KART 1: KITALAR
  // ===========================================================================
  Widget _buildContinentsFocusCard({
    required BuildContext context,
    required RouteBuilderViewModel vm,
    required bool isExpanded,
    required bool isDark,
    required Color accent,
  }) {
    final selectedIds = vm.selectedFilterContinentIds.toList(growable: false);
    final continents = vm.availableFilterContinents;

    return _AirbnbFocusCard(
      cardKey: const ValueKey<String>('location-focus-card-continents'),
      headerKey: const ValueKey<String>('location-focus-header-continents'),
      title: 'Kıtalar',
      summary: vm.filterContinentsSummary,
      hasSelection: selectedIds.isNotEmpty,
      isLocked: false,
      isExpanded: isExpanded,
      isDark: isDark,
      accent: accent,
      onHeaderTap: () => _handleFocusSectionTap(
        context,
        vm,
        _LocationFilterFocusSection.continents,
      ),
      expandedChild: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _DropdownTriggerBox(
            triggerKey: const ValueKey<String>('location-dropdown-continents'),
            icon: PhosphorIcons.globeHemisphereEast(PhosphorIconsStyle.duotone),
            label: selectedIds.isEmpty
                ? 'Kıtalar seçin...'
                : '${selectedIds.length} kıta seçildi',
            hasSelection: selectedIds.isNotEmpty,
            isOpen: _isContinentsDropdownOpen,
            isDark: isDark,
            accent: accent,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() {
                _isContinentsDropdownOpen = !_isContinentsDropdownOpen;
              });
            },
          ),
          if (_isContinentsDropdownOpen) ...[
            const SizedBox(height: 8),
            _InlineMultiSelectMenuContainer(
              isDark: isDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final continent in continents)
                    _MultiSelectCheckboxRow(
                      itemKey: ValueKey<String>(
                        'continent-option-${continent.id}',
                      ),
                      label: continent.name,
                      trailingMeta: '${continent.subRegions.length} bölge',
                      isChecked:
                          vm.selectedFilterContinentIds.contains(continent.id),
                      isDark: isDark,
                      accent: accent,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        vm.toggleFilterContinent(continent.id);
                      },
                    ),
                ],
              ),
            ),
          ],
          if (selectedIds.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final id in selectedIds)
                  _RemovableSelectionChip(
                    chipKey: ValueKey<String>('filter-continent-chip-$id'),
                    label: vm.getFilterContinentDisplayName(id),
                    accent: accent,
                    isDark: isDark,
                    onRemove: () {
                      HapticFeedback.selectionClick();
                      vm.removeFilterContinent(id);
                    },
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // 3B. AIRBNB CLICK-FOCUS KART 2: BÖLGELER
  // ===========================================================================
  Widget _buildRegionsFocusCard({
    required BuildContext context,
    required RouteBuilderViewModel vm,
    required bool isExpanded,
    required bool isDark,
    required Color accent,
  }) {
    final isLocked = !vm.canSelectFilterRegions;
    final selectedRegionIds =
        vm.selectedFilterRegionIds.toList(growable: false);
    final groupedRegions = vm.groupedAvailableFilterRegions;

    return _AirbnbFocusCard(
      cardKey: const ValueKey<String>('location-focus-card-regions'),
      headerKey: const ValueKey<String>('location-focus-header-regions'),
      title: 'Bölgeler',
      summary: vm.filterRegionsSummary,
      hasSelection: selectedRegionIds.isNotEmpty,
      isLocked: isLocked,
      isExpanded: isExpanded,
      isDark: isDark,
      accent: accent,
      onHeaderTap: () => _handleFocusSectionTap(
        context,
        vm,
        _LocationFilterFocusSection.regions,
      ),
      expandedChild: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _DropdownTriggerBox(
            triggerKey: const ValueKey<String>('location-dropdown-regions'),
            icon: PhosphorIcons.mapTrifold(PhosphorIconsStyle.duotone),
            label: selectedRegionIds.isEmpty
                ? 'Bölgeler seçin...'
                : '${selectedRegionIds.length} bölge seçildi',
            hasSelection: selectedRegionIds.isNotEmpty,
            isOpen: _isRegionsDropdownOpen,
            isLoading: vm.isLoadingFilterRegions,
            isDark: isDark,
            accent: accent,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() {
                _isRegionsDropdownOpen = !_isRegionsDropdownOpen;
              });
            },
          ),
          if (_isRegionsDropdownOpen) ...[
            const SizedBox(height: 8),
            _InlineMultiSelectMenuContainer(
              isDark: isDark,
              child: groupedRegions.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        vm.isLoadingFilterRegions
                            ? 'Bölgeler yükleniyor...'
                            : 'Seçili kıtalar için bölge bulunamadı.',
                        style: TextStyle(
                          fontSize: 12,
                          color: BeenHereColors.textSecondary,
                        ),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int gIdx = 0;
                            gIdx < groupedRegions.length;
                            gIdx++) ...[
                          _DropdownGroupHeader(
                            title: groupedRegions[gIdx].continentName,
                            isFirst: gIdx == 0,
                            isDark: isDark,
                            accent: accent,
                          ),
                          for (final region in groupedRegions[gIdx].regions)
                            _MultiSelectCheckboxRow(
                              itemKey: ValueKey<String>(
                                'region-option-${region.id}',
                              ),
                              label: region.name,
                              trailingMeta: region.countries.isNotEmpty
                                  ? '${region.countries.length} ülke'
                                  : null,
                              isChecked: vm.selectedFilterRegionIds
                                  .contains(region.id),
                              isDark: isDark,
                              accent: accent,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                vm.toggleFilterRegion(region.id);
                              },
                            ),
                        ],
                      ],
                    ),
            ),
          ],
          if (selectedRegionIds.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final id in selectedRegionIds)
                  _RemovableSelectionChip(
                    chipKey: ValueKey<String>('filter-region-chip-$id'),
                    label: vm.getFilterRegionDisplayName(id),
                    accent: accent,
                    isDark: isDark,
                    onRemove: () {
                      HapticFeedback.selectionClick();
                      vm.removeFilterRegion(id);
                    },
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // 3B. AIRBNB CLICK-FOCUS KART 3: ÜLKELER
  // ===========================================================================
  Widget _buildCountriesFocusCard({
    required BuildContext context,
    required RouteBuilderViewModel vm,
    required bool isExpanded,
    required bool isDark,
    required Color accent,
  }) {
    final isLocked = !vm.canSelectFilterCountries;
    final selectedCountryFilterCodes =
        vm.selectedFilterCountryCodes.toList(growable: false);
    final groupedCountries = vm.groupedAvailableFilterCountries;

    return _AirbnbFocusCard(
      cardKey: const ValueKey<String>('location-focus-card-countries'),
      headerKey: const ValueKey<String>('location-focus-header-countries'),
      title: 'Ülkeler',
      summary: vm.filterCountriesSummary,
      hasSelection: selectedCountryFilterCodes.isNotEmpty,
      isLocked: isLocked,
      isExpanded: isExpanded,
      isDark: isDark,
      accent: accent,
      onHeaderTap: () => _handleFocusSectionTap(
        context,
        vm,
        _LocationFilterFocusSection.countriesAndCities,
      ),
      expandedChild: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _DropdownTriggerBox(
            triggerKey: const ValueKey<String>('location-dropdown-countries'),
            icon: PhosphorIcons.flagBanner(PhosphorIconsStyle.duotone),
            label: selectedCountryFilterCodes.isEmpty
                ? 'Ülkeler seçin...'
                : '${selectedCountryFilterCodes.length} ülke seçildi',
            hasSelection: selectedCountryFilterCodes.isNotEmpty,
            isOpen: _isCountriesDropdownOpen,
            isLoading: vm.isLoadingFilterCountries,
            isDark: isDark,
            accent: accent,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() {
                _isCountriesDropdownOpen = !_isCountriesDropdownOpen;
              });
            },
          ),
          if (_isCountriesDropdownOpen) ...[
            const SizedBox(height: 8),
            _InlineMultiSelectMenuContainer(
              isDark: isDark,
              child: groupedCountries.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        vm.isLoadingFilterCountries
                            ? 'Ülkeler yükleniyor...'
                            : 'Seçili bölgeler için ülke bulunamadı.',
                        style: TextStyle(
                          fontSize: 12,
                          color: BeenHereColors.textSecondary,
                        ),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int gIdx = 0;
                            gIdx < groupedCountries.length;
                            gIdx++) ...[
                          _DropdownGroupHeader(
                            title: groupedCountries[gIdx]
                                    .continentName
                                    .isNotEmpty
                                ? '${groupedCountries[gIdx].regionName} · ${groupedCountries[gIdx].continentName}'
                                : groupedCountries[gIdx].regionName,
                            isFirst: gIdx == 0,
                            isDark: isDark,
                            accent: accent,
                          ),
                          for (final country in groupedCountries[gIdx].countries)
                            _MultiSelectCheckboxRow(
                              itemKey: ValueKey<String>(
                                'country-option-${country.code}',
                              ),
                              label: '${country.flagEmoji} ${country.name}',
                              trailingMeta: '${country.cities.length} şehir',
                              isChecked: vm.selectedFilterCountryCodes
                                  .contains(country.code.toUpperCase()),
                              isDark: isDark,
                              accent: accent,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                vm.toggleFilterCountry(country.code);
                              },
                            ),
                        ],
                      ],
                    ),
            ),
          ],
          if (selectedCountryFilterCodes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final code in selectedCountryFilterCodes)
                  Builder(
                    builder: (_) {
                      final meta = vm.getFilterCountryDisplayMeta(code);
                      return _RemovableSelectionChip(
                        chipKey: ValueKey<String>('filter-country-chip-$code'),
                        label: '${meta.flagEmoji} ${meta.name}',
                        accent: accent,
                        isDark: isDark,
                        onRemove: () {
                          HapticFeedback.selectionClick();
                          vm.removeFilterCountry(code);
                        },
                      );
                    },
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildIndependentResultsSectionHeader({
    required int countriesCount,
    required bool isLoading,
    required bool showTopDivider,
    required bool isDark,
    required Color accent,
  }) {
    return Column(
      key: const ValueKey<String>('route_builder_independent_results_section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showTopDivider) ...[
          Divider(
            height: 1,
            color: BeenHereColors.borderSubtle.withValues(alpha: 0.75),
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            PhosphorIcon(
              PhosphorIcons.compass(PhosphorIconsStyle.duotone),
              size: 18,
              color: accent,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Ülkeler ve Şehirler',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                  color: BeenHereColors.textPrimary,
                ),
              ),
            ),
            if (isLoading) ...[
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: accent,
                ),
              ),
              const SizedBox(width: 8),
            ],
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: isDark ? 0.16 : 0.12),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: accent.withValues(alpha: isDark ? 0.35 : 0.28),
                ),
              ),
              child: Text(
                '$countriesCount ülke',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEmptyCountriesCard({
    required bool isLoading,
    required bool isManualSearch,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: BeenHereColors.surface.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: BeenHereColors.borderSubtle.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLoading) ...[
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: accent,
              ),
            ),
            const SizedBox(height: 10),
          ],
          Text(
            isLoading
                ? 'Konumlar yükleniyor...'
                : isManualSearch
                    ? 'Aradığınız filtreye uygun ülke veya şehir bulunamadı.'
                    : 'Seçili bölgeler için gösterilecek ülke bulunamadı.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: BeenHereColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Airbnb Click-Focus kademeli özet/detay kartı.
class _AirbnbFocusCard extends StatelessWidget {
  const _AirbnbFocusCard({
    required this.cardKey,
    required this.headerKey,
    required this.title,
    required this.summary,
    required this.hasSelection,
    required this.isLocked,
    required this.isExpanded,
    required this.isDark,
    required this.accent,
    required this.onHeaderTap,
    required this.expandedChild,
  });

  final Key cardKey;
  final Key headerKey;
  final String title;
  final String summary;
  final bool hasSelection;
  final bool isLocked;
  final bool isExpanded;
  final bool isDark;
  final Color accent;
  final VoidCallback onHeaderTap;
  final Widget expandedChild;

  @override
  Widget build(BuildContext context) {
    final cardColor = isDark
        ? (isExpanded
            ? BeenHereDarkColors.surfaceElevated
            : BeenHereDarkColors.surfaceElevated.withValues(alpha: 0.85))
        : Colors.white;
    final borderColor = isExpanded
        ? accent.withValues(alpha: isDark ? 0.6 : 0.5)
        : (isLocked
            ? BeenHereColors.borderSubtle.withValues(alpha: 0.55)
            : BeenHereColors.borderSubtle);

    return AnimatedContainer(
      key: cardKey,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(isExpanded ? 24 : 18),
        border: Border.all(
          color: borderColor,
          width: isExpanded ? 1.35 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: isDark
                  ? (isExpanded ? 0.34 : 0.22)
                  : (isExpanded ? 0.11 : 0.06),
            ),
            blurRadius: isExpanded ? 22 : 12,
            offset: Offset(0, isExpanded ? 8 : 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: headerKey,
                onTap: onHeaderTap,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    18,
                    isExpanded ? 16 : 15,
                    18,
                    isExpanded ? 12 : 15,
                  ),
                  child: isExpanded
                      ? Row(
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                  color: BeenHereColors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.keyboard_arrow_up_rounded,
                              size: 20,
                              color: BeenHereColors.textSecondary,
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: isLocked
                                    ? BeenHereColors.textSecondary
                                        .withValues(alpha: 0.72)
                                    : BeenHereColors.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  if (isLocked) ...[
                                    PhosphorIcon(
                                      PhosphorIcons.lockSimple(
                                        PhosphorIconsStyle.bold,
                                      ),
                                      size: 13.5,
                                      color: BeenHereColors.textSecondary
                                          .withValues(alpha: 0.78),
                                    ),
                                    const SizedBox(width: 5),
                                  ],
                                  Flexible(
                                    child: Text(
                                      summary,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: hasSelection
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: isLocked
                                            ? BeenHereColors.textSecondary
                                                .withValues(alpha: 0.78)
                                            : (hasSelection
                                                ? BeenHereColors.textPrimary
                                                : BeenHereColors.textPrimary
                                                    .withValues(alpha: 0.85)),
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
            ),
            if (isExpanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: expandedChild,
              ),
          ],
        ),
      ),
    );
  }
}

/// Açık Airbnb kartı içindeki çoklu seçim dropdown tetikleyicisi.
class _DropdownTriggerBox extends StatelessWidget {
  const _DropdownTriggerBox({
    required this.triggerKey,
    required this.icon,
    required this.label,
    required this.hasSelection,
    required this.isOpen,
    required this.isDark,
    required this.accent,
    required this.onTap,
    this.isLoading = false,
  });

  final Key triggerKey;
  final PhosphorIconData icon;
  final String label;
  final bool hasSelection;
  final bool isOpen;
  final bool isDark;
  final Color accent;
  final VoidCallback onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? BeenHereDarkColors.background : BeenHereLightColors.background;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: triggerKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isOpen
                  ? accent.withValues(alpha: 0.75)
                  : BeenHereColors.borderSubtle,
              width: isOpen ? 1.3 : 1.0,
            ),
          ),
          child: Row(
            children: [
              PhosphorIcon(
                icon,
                size: 17,
                color: hasSelection || isOpen
                    ? accent
                    : BeenHereColors.textSecondary,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        hasSelection ? FontWeight.w700 : FontWeight.w500,
                    color: hasSelection
                        ? BeenHereColors.textPrimary
                        : BeenHereColors.textSecondary,
                  ),
                ),
              ),
              if (isLoading) ...[
                const SizedBox(width: 8),
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: accent,
                  ),
                ),
              ],
              const SizedBox(width: 6),
              Icon(
                isOpen
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: BeenHereColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kart içi çoklu seçim checkbox listesi kapsayıcısı (taşmasız kaydırılabilir).
class _InlineMultiSelectMenuContainer extends StatelessWidget {
  const _InlineMultiSelectMenuContainer({
    required this.isDark,
    required this.child,
  });

  final bool isDark;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bg = isDark
        ? BeenHereDarkColors.background.withValues(alpha: 0.92)
        : BeenHereLightColors.background;
    return Container(
      constraints: const BoxConstraints(maxHeight: 230),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BeenHereColors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: child,
      ),
    );
  }
}

/// Gruplanmış dropdown içi bölüm başlığı (Kıta veya Bölge başlığı).
class _DropdownGroupHeader extends StatelessWidget {
  const _DropdownGroupHeader({
    required this.title,
    required this.isFirst,
    required this.isDark,
    required this.accent,
  });

  final String title;
  final bool isFirst;
  final bool isDark;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(top: isFirst ? 2 : 6),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.1 : 0.08),
        border: isFirst
            ? null
            : Border(
                top: BorderSide(
                  color: BeenHereColors.borderSubtle.withValues(alpha: 0.6),
                ),
              ),
      ),
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
          color: accent,
        ),
      ),
    );
  }
}

/// Çoklu seçim checkbox satırı.
class _MultiSelectCheckboxRow extends StatelessWidget {
  const _MultiSelectCheckboxRow({
    required this.itemKey,
    required this.label,
    required this.isChecked,
    required this.isDark,
    required this.accent,
    required this.onTap,
    this.trailingMeta,
  });

  final Key itemKey;
  final String label;
  final String? trailingMeta;
  final bool isChecked;
  final bool isDark;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final checkFg = isDark ? BeenHereDarkColors.background : Colors.white;
    return Material(
      color: isChecked
          ? accent.withValues(alpha: isDark ? 0.12 : 0.09)
          : Colors.transparent,
      child: InkWell(
        key: itemKey,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: isChecked ? accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: isChecked ? accent : BeenHereColors.borderSubtle,
                    width: 1.5,
                  ),
                ),
                child: isChecked
                    ? Icon(Icons.check_rounded, size: 14, color: checkFg)
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isChecked ? FontWeight.w700 : FontWeight.w500,
                    color: BeenHereColors.textPrimary,
                  ),
                ),
              ),
              if (trailingMeta != null && trailingMeta!.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  trailingMeta!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: BeenHereColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Kaldırılabilir seçim/filtre çipi (`Avrupa ×`, `Sevilla ×`, vb.).
class _RemovableSelectionChip extends StatelessWidget {
  const _RemovableSelectionChip({
    required this.chipKey,
    required this.label,
    required this.accent,
    required this.isDark,
    required this.onRemove,
  });

  final Key chipKey;
  final String label;
  final Color accent;
  final bool isDark;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final bg = accent.withValues(alpha: isDark ? 0.18 : 0.13);
    final border = accent.withValues(alpha: isDark ? 0.52 : 0.42);
    final fg = isDark ? BeenHereDarkColors.textPrimary : BeenHereLightColors.verifiedEmerald;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 230),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          key: chipKey,
          onTap: onRemove,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.fromLTRB(11, 6, 8, 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: fg,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Taslaktaki ÜLKE (Tüm Satır) + ALTINDA ŞEHİRLER (Yatay Slider) Bloğu:
/// Ülke satırın tamamına yayılır (Banner), hemen altında o ülkenin şehirleri slider şeklinde dizilir.
class _CountryAndCitiesSection extends StatelessWidget {
  const _CountryAndCitiesSection({
    required this.country,
    required this.viewModel,
    required this.countryBannerHeight,
    required this.cityCardWidth,
    required this.cityCardHeight,
    required this.onCountryTap,
    required this.onCountryLongPress,
  });

  final BuilderCountryCatalogItem country;
  final RouteBuilderViewModel viewModel;
  final double countryBannerHeight;
  final double cityCardWidth;
  final double cityCardHeight;
  final VoidCallback onCountryTap;
  final VoidCallback onCountryLongPress;

  @override
  Widget build(BuildContext context) {
    final selectedCityNames = viewModel.getSelectedCityNamesForCountry(country);
    final isCountryHighlighted = selectedCityNames.isNotEmpty;
    final areAllCitiesSelected =
        viewModel.areAllCitiesInCountrySelected(country);
    final cities = viewModel.getCascadingDisplayedCitiesForCountry(country);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. ÜLKE KARTI: Satırın tamamına yayılan estetik Banner (Şehir odaklı toplu seçim)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _CountryBannerCard(
            key: ValueKey<String>('country-banner-${country.code}'),
            country: country,
            height: countryBannerHeight,
            isSelected: isCountryHighlighted,
            areAllCitiesSelected: areAllCitiesSelected,
            selectedCityNames: selectedCityNames,
            onTap: onCountryTap,
            onLongPress: onCountryLongPress,
          ),
        ),

        // 2. HEMEN ALTINDA: O ÜLKENİN ŞEHİRLERİ (Yatay Slider)
        if (cities.isNotEmpty) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: cityCardHeight + 16,
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: const {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.trackpad,
                },
              ),
              child: ListView.separated(
                key: PageStorageKey<String>('cities-row-${country.code}'),
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                clipBehavior: Clip.none,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                itemCount: cities.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  final city = cities[idx];
                  final isCitySelected = viewModel.isCitySelected(city);

                  return RepaintBoundary(
                    child: SizedBox(
                      width: cityCardWidth,
                      child: _LocationPhotoCard(
                        key: ValueKey<String>(
                          'city-card-${city.countryCode}:${city.name}',
                        ),
                        title: city.name,
                        imageUrl: city.imageUrl,
                        isSelected: isCitySelected,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          viewModel.toggleCitySelection(city);
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Satırın tamamına yayılan geniş Ülke Banner Kartı:
/// Sol tarafta özel dikey Bayrak Bölmesi (Flag Strip) | Sağ tarafta fotoğraflı Ülke Banner'ı
class _CountryBannerCard extends StatelessWidget {
  const _CountryBannerCard({
    super.key,
    required this.country,
    required this.height,
    required this.isSelected,
    required this.areAllCitiesSelected,
    required this.selectedCityNames,
    required this.onTap,
    required this.onLongPress,
  });

  final BuilderCountryCatalogItem country;
  final double height;
  final bool isSelected;
  final bool areAllCitiesSelected;
  final List<String> selectedCityNames;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final flagBorderColor = Colors.white.withValues(alpha: 0.16);
    const double flagBorderWidth = 0.9;

    final bannerBorderColor = Colors.white.withValues(alpha: 0.16);
    const double bannerBorderWidth = 0.9;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        height: height,
        margin: const EdgeInsets.symmetric(vertical: 4),
        transform: isSelected
            ? Matrix4.translationValues(0, -4.0, 0)
            : Matrix4.identity(),
        decoration: BoxDecoration(
          color: BeenHereColors.surface,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            if (isSelected) ...[
              BoxShadow(
                color: BeenHereColors.verifiedEmerald.withValues(alpha: 0.38),
                blurRadius: 18,
                spreadRadius: 1,
                offset: const Offset(0, 8),
              ),
              BoxShadow(
                color: BeenHereColors.verifiedEmerald.withValues(alpha: 0.18),
                blurRadius: 28,
                spreadRadius: 2,
                offset: const Offset(0, 14),
              ),
            ] else ...[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // =================================================================
            // 1. SOL: DİKEY BÖLME — BAYRAK ALANI (90° Sola Döndürülmüş Dikey Bayrak)
            // =================================================================
            Container(
              width: 50,
              decoration: BoxDecoration(
                color: areAllCitiesSelected
                    ? const Color(0xFF06291E).withValues(alpha: 0.92)
                    : const Color(0xFF0F1B2B).withValues(alpha: 0.95),
                border: Border(
                  left: BorderSide(
                    color: flagBorderColor,
                    width: flagBorderWidth,
                  ),
                  top: BorderSide(
                    color: flagBorderColor,
                    width: flagBorderWidth,
                  ),
                  bottom: BorderSide(
                    color: flagBorderColor,
                    width: flagBorderWidth,
                  ),
                  right: BorderSide(
                    color: Colors.white.withValues(alpha: 0.14),
                    width: 1.0,
                  ),
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RotatedBox(
                    quarterTurns: 3,
                    child: Image.network(
                      'https://flagcdn.com/w80/${country.code.toLowerCase()}.png',
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                      cacheWidth: 120,
                      filterQuality: FilterQuality.low,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => Center(
                        child: Text(
                          country.flagEmoji,
                          style: const TextStyle(fontSize: 26),
                        ),
                      ),
                    ),
                  ),

                  // Bayrak üzeri gölge & tint katmanı (aşırı çiğ parlamayı önler, derinlik katar)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        stops: const [0.0, 0.45, 1.0],
                        colors: [
                          areAllCitiesSelected
                              ? const Color(0x6006291E)
                              : const Color(0x55000000),
                          areAllCitiesSelected
                              ? const Color(0x3506291E)
                              : const Color(0x30000000),
                          areAllCitiesSelected
                              ? const Color(0x7006291E)
                              : const Color(0x65000000),
                        ],
                      ),
                    ),
                  ),

                  // Sağ sınır boyunca yumuşak iç gölge (Banner geçiş derinliği için)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.28),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // =================================================================
            // 2. SAĞ: FOTOĞRAFLI BANNER (Ülke Fotoğrafı, Degrade, İsim & Rozet)
            // =================================================================
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: bannerBorderColor,
                      width: bannerBorderWidth,
                    ),
                    bottom: BorderSide(
                      color: bannerBorderColor,
                      width: bannerBorderWidth,
                    ),
                    right: BorderSide(
                      color: bannerBorderColor,
                      width: bannerBorderWidth,
                    ),
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _DynamicLocationBackgroundImage(
                      imageUrl: country.imageUrl,
                      cacheWidth: 640,
                    ),

                    // Karartma ve Degrade Katmanı
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          stops: const [0.0, 0.45, 1.0],
                          colors: [
                            isSelected
                                ? const Color(0xB806291E)
                                : const Color(0xB0060B13),
                            isSelected
                                ? const Color(0x6006291E)
                                : const Color(0x45060B13),
                            isSelected
                                ? const Color(0x7506291E)
                                : const Color(0x75060B13),
                          ],
                        ),
                      ),
                    ),

                    // Üst Sağ: Şehir Sayısı Rozeti
                    Positioned(
                      top: 8,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                            width: 0.6,
                          ),
                        ),
                        child: Text(
                          '${country.cities.length} Şehir',
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white70,
                          ),
                        ),
                      ),
                    ),

                    // Sol Alt: Ülke İsmi & Altında Seçilen Şehirler Listesi
                    Positioned(
                      left: 12,
                      bottom: 8,
                      right: 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            country.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.3,
                              shadows: [
                                Shadow(
                                  color: Colors.black87,
                                  offset: Offset(0, 1),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                          ),
                          if (selectedCityNames.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              selectedCityNames.join(', '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: BeenHereColors.verifiedEmerald,
                                letterSpacing: -0.2,
                                shadows: const [
                                  Shadow(
                                    color: Colors.black87,
                                    offset: Offset(0, 1),
                                    blurRadius: 3,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Taslaktaki Fotoğraflı Lokasyon Kartı (Kıta ve Şehirler İçin)
class _LocationPhotoCard extends StatelessWidget {
  const _LocationPhotoCard({
    super.key,
    required this.title,
    required this.imageUrl,
    required this.isSelected,
    required this.onTap,
  });

  final String title;
  final String imageUrl;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: isSelected
            ? Matrix4.translationValues(0, -4.0, 0)
            : Matrix4.identity(),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? BeenHereColors.verifiedEmerald.withValues(alpha: 0.78)
                : Colors.white.withValues(alpha: 0.16),
            width: isSelected ? 1.4 : 0.9,
          ),
          boxShadow: [
            if (isSelected) ...[
              BoxShadow(
                color: BeenHereColors.verifiedEmerald.withValues(alpha: 0.38),
                blurRadius: 18,
                spreadRadius: 1,
                offset: const Offset(0, 8),
              ),
              BoxShadow(
                color: BeenHereColors.verifiedEmerald.withValues(alpha: 0.18),
                blurRadius: 28,
                spreadRadius: 2,
                offset: const Offset(0, 14),
              ),
            ] else ...[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _DynamicLocationBackgroundImage(
              imageUrl: imageUrl,
              cacheWidth: 440,
            ),

            // Karartma Katmanı
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.40, 1.0],
                  colors: [
                    isSelected
                        ? const Color(0x6506291E)
                        : const Color(0x35060B13),
                    isSelected
                        ? const Color(0x3506291E)
                        : const Color(0x10060B13),
                    isSelected
                        ? const Color(0xEB06291E)
                        : const Color(0xDE060B13),
                  ],
                ),
              ),
            ),

            if (isSelected)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: BeenHereColors.verifiedEmerald,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: 15,
                    color: BeenHereThemeController.instance.isDark
                        ? BeenHereDarkColors.background
                        : Colors.white,
                  ),
                ),
              ),

            // Sol Alt: İsim (Sevilla, Cadiz, Madrid...)
            Positioned(
              left: 10,
              right: 10,
              bottom: 8,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: -0.3,
                  shadows: [
                    Shadow(
                      color: Colors.black87,
                      offset: Offset(0, 1),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Şehir ve ülke kartlarının arka plan görselini yöneten ortak bileşen.
/// Geçerli ağ görseli yoksa yerel skyline yer tutucu görselini kullanır.
class _DynamicLocationBackgroundImage extends StatelessWidget {
  const _DynamicLocationBackgroundImage({
    required this.imageUrl,
    this.cacheWidth = 640,
  });

  final String imageUrl;
  final int cacheWidth;

  @override
  Widget build(BuildContext context) {
    final trimmed = imageUrl.trim();
    if (trimmed.isEmpty) {
      return Image.asset(
        RouteBuilderViewModel.cityPlaceholderAsset,
        fit: BoxFit.cover,
        cacheWidth: cacheWidth,
        filterQuality: FilterQuality.low,
      );
    }

    return Image.network(
      trimmed,
      fit: BoxFit.cover,
      cacheWidth: cacheWidth,
      gaplessPlayback: true,
      filterQuality: FilterQuality.low,
      errorBuilder: (_, _, _) => Image.asset(
        RouteBuilderViewModel.cityPlaceholderAsset,
        fit: BoxFit.cover,
        cacheWidth: cacheWidth,
        filterQuality: FilterQuality.low,
      ),
    );
  }
}

// =============================================================================
// YENİDEN KULLANILABİLİR PARAMETRE GÖVDESİ 2: ZİYARETÇİ SAYISI SEÇİMİ
// =============================================================================
class RouteTravelersSelectorBody extends StatelessWidget {
  const RouteTravelersSelectorBody({
    super.key,
    required this.viewModel,
  });

  final RouteBuilderViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final isDark = BeenHereThemeController.instance.isDark;
        final accent = isDark
            ? BeenHereColors.primaryCompass
            : BeenHereColors.verifiedEmerald;

        return ListView(
          key: const ValueKey<String>('wizard-step-travelers'),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: BeenHereColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: BeenHereColors.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      PhosphorIcon(
                        PhosphorIcons.usersThree(PhosphorIconsStyle.duotone),
                        size: 20,
                        color: accent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Ziyaretçi Sayısı',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: BeenHereColors.textPrimary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          viewModel.compactTravelersSummaryLabel,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _TravelerCounterRow(
                    title: 'Yetişkin',
                    subtitle: '13 yaş ve üzeri',
                    count: viewModel.adultsCount,
                    canDecrement: viewModel.adultsCount > 1,
                    decKey: const ValueKey<String>('route-travelers-adults-dec'),
                    incKey: const ValueKey<String>('route-travelers-adults-inc'),
                    onDecrement: () {
                      HapticFeedback.selectionClick();
                      viewModel.updateAdultsCount(-1);
                    },
                    onIncrement: () {
                      HapticFeedback.selectionClick();
                      viewModel.updateAdultsCount(1);
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Divider(
                      height: 1,
                      color: BeenHereColors.borderSubtle,
                    ),
                  ),
                  _TravelerCounterRow(
                    title: 'Çocuk',
                    subtitle: '0–12 yaş arası',
                    count: viewModel.childrenCount,
                    canDecrement: viewModel.childrenCount > 0,
                    decKey: const ValueKey<String>(
                      'route-travelers-children-dec',
                    ),
                    incKey: const ValueKey<String>(
                      'route-travelers-children-inc',
                    ),
                    onDecrement: () {
                      HapticFeedback.selectionClick();
                      viewModel.updateChildrenCount(-1);
                    },
                    onIncrement: () {
                      HapticFeedback.selectionClick();
                      viewModel.updateChildrenCount(1);
                    },
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TravelerCounterRow extends StatelessWidget {
  const _TravelerCounterRow({
    required this.title,
    required this.subtitle,
    required this.count,
    required this.canDecrement,
    required this.decKey,
    required this.incKey,
    required this.onDecrement,
    required this.onIncrement,
  });

  final String title;
  final String subtitle;
  final int count;
  final bool canDecrement;
  final Key decKey;
  final Key incKey;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: BeenHereColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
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
        const SizedBox(width: 12),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _TravelerStepButton(
              buttonKey: decKey,
              icon: PhosphorIcons.minus(PhosphorIconsStyle.bold),
              enabled: canDecrement,
              onTap: onDecrement,
            ),
            SizedBox(
              width: 34,
              child: Text(
                '$count',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: BeenHereColors.textPrimary,
                ),
              ),
            ),
            _TravelerStepButton(
              buttonKey: incKey,
              icon: PhosphorIcons.plus(PhosphorIconsStyle.bold),
              enabled: true,
              onTap: onIncrement,
            ),
          ],
        ),
      ],
    );
  }
}

class _TravelerStepButton extends StatelessWidget {
  const _TravelerStepButton({
    required this.buttonKey,
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final Key buttonKey;
  final PhosphorIconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: BeenHereColors.background,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        key: buttonKey,
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: enabled
                  ? BeenHereColors.borderSubtle
                  : BeenHereColors.borderSubtle.withValues(alpha: 0.45),
            ),
          ),
          child: Center(
            child: PhosphorIcon(
              icon,
              size: 15,
              color: enabled
                  ? BeenHereColors.textPrimary
                  : BeenHereColors.textSecondary.withValues(alpha: 0.4),
            ),
          ),
        ),
      ),
    );
  }
}
