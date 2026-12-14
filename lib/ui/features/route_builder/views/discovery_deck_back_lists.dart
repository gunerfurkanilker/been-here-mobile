import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/been_here_theme.dart';
import '../view_models/route_builder_view_model.dart';

// =============================================================================
// KEŞİF DESTESİ: KART ARKA YÜZÜ LİSTE GÖRÜNÜMLERİ
// Stitch "Discovery Deck v8" tasarımı. Ön yüzün sağ üstündeki iki buton kartı
// çevirir ve arka yüzde mekan detayı yerine şu görünümlerden birini açar:
// - Büyüteç  -> "Manuel Mekan Arama" ([DiscoveryDeckSearchFace])
// - Bayrak   -> "Flaglenen Mekanlar" ([DiscoveryDeckFlaggedFace])
// İki görünüm de aynı satır tasarımını kullanır: (fotoğraf) + ad,
// "Kategori · Şehir", puan · Açık/Kapalı ve rotaya ekle / eklendi butonu.
// Tasarımdaki tür hapları ("Kafe", "Müze") için mobilde mekan başına deste
// kategorisi olmadığından yalnızca şehir hapları uygulanır.
// =============================================================================

/// Arka yüz liste görünümlerinin ortak kabuğu: başlık, haplar, liste başlığı
/// ve kaydırılabilir gövde.
class _DeckBackListShell extends StatelessWidget {
  const _DeckBackListShell({
    required this.surfaceKey,
    required this.leadingIcon,
    required this.title,
    required this.subtitle,
    required this.onFlipToFront,
    required this.children,
  });

  final Key surfaceKey;
  final PhosphorIconData leadingIcon;
  final String title;
  final String subtitle;
  final VoidCallback onFlipToFront;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: surfaceKey,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: BeenHereColors.background,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: BeenHereColors.borderSubtle),
      ),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: BeenHereColors.primaryContainer.withValues(
                    alpha: 0.2,
                  ),
                  border: Border.all(
                    color: BeenHereColors.primary.withValues(alpha: 0.4),
                  ),
                ),
                alignment: Alignment.center,
                child: PhosphorIcon(
                  leadingIcon,
                  size: 18,
                  color: BeenHereColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: BeenHereColors.onSurface,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: BeenHereColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Semantics(
                button: true,
                label: 'Kartın ön yüzüne dön',
                child: Material(
                  color: BeenHereColors.surfaceContainerHigh,
                  shape: CircleBorder(
                    side: BorderSide(color: BeenHereColors.outlineVariant),
                  ),
                  child: InkWell(
                    key: const ValueKey<String>('deck-back-list-flip-to-front'),
                    customBorder: const CircleBorder(),
                    onTap: onFlipToFront,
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
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

/// "Tümü / Viyana / Budapeşte" hap satırı.
class _DeckBackChipRow extends StatelessWidget {
  const _DeckBackChipRow({
    required this.keyPrefix,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  final String keyPrefix;
  final List<String> labels;

  /// Seçili hap; `null` = Tümü.
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final entries = <String?>[null, ...labels];
    return SizedBox(
      height: 30,
      child: ListView.separated(
        key: ValueKey<String>('$keyPrefix-chips'),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final value = entries[index];
          final isActive = value == selected;
          return Material(
            color: isActive
                ? BeenHereColors.primaryContainer
                : BeenHereColors.surfaceContainer,
            shape: StadiumBorder(
              side: BorderSide(
                color: isActive
                    ? Colors.transparent
                    : BeenHereColors.outlineVariant,
              ),
            ),
            child: InkWell(
              key: ValueKey<String>('$keyPrefix-chip-${value ?? 'all'}'),
              customBorder: const StadiumBorder(),
              onTap: () {
                HapticFeedback.selectionClick();
                onSelected(value);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    value ?? 'Tümü',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isActive
                          ? BeenHereColors.onPrimaryContainer
                          : BeenHereColors.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// "Önerilen mekanlar ........ 5 sonuç" satırı.
class _DeckBackListHeader extends StatelessWidget {
  const _DeckBackListHeader({
    required this.label,
    required this.countLabel,
    this.countKey,
  });

  final String label;
  final String? countLabel;
  final Key? countKey;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: BeenHereColors.onSurfaceVariant,
            ),
          ),
        ),
        if (countLabel != null)
          Text(
            countLabel!,
            key: countKey,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: BeenHereColors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
      ],
    );
  }
}

/// Satır sonundaki yuvarlak buton (rotaya ekle / eklendi / flag kaldır).
class _DeckRowCircleButton extends StatelessWidget {
  const _DeckRowCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.fill,
    required this.iconColor,
    this.borderColor,
  });

  final PhosphorIconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final Color fill;
  final Color iconColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: fill,
        shape: CircleBorder(
          side: borderColor == null
              ? BorderSide.none
              : BorderSide(color: borderColor!),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Center(
              child: PhosphorIcon(icon, size: 18, color: iconColor),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rotaya ekle (mavi/yeşil dolgu) ↔ eklendi (soluk dolgu + tik) butonu.
Widget _addToggleButton({
  required SwipeDeckPlaceItem place,
  required bool isAdded,
  required String keyPrefix,
  required VoidCallback onTap,
}) {
  return _DeckRowCircleButton(
    key: ValueKey<String>('$keyPrefix-add-${place.id}'),
    icon: isAdded
        ? PhosphorIcons.checkCircle(PhosphorIconsStyle.bold)
        : PhosphorIcons.mapPinPlus(PhosphorIconsStyle.bold),
    tooltip: isAdded ? '${place.name} rotaya eklendi' : '${place.name} rotaya ekle',
    onTap: onTap,
    fill: isAdded
        ? BeenHereColors.primaryContainer.withValues(alpha: 0.2)
        : BeenHereColors.primaryContainer,
    iconColor: isAdded
        ? BeenHereColors.primary
        : BeenHereColors.onPrimaryContainer,
    borderColor: isAdded
        ? BeenHereColors.primary.withValues(alpha: 0.5)
        : null,
  );
}

/// Arama / flaglenen mekan satırı.
class DiscoveryDeckPlaceListRow extends StatelessWidget {
  const DiscoveryDeckPlaceListRow({
    super.key,
    required this.place,
    required this.trailing,
    this.showPhoto = true,
  });

  final SwipeDeckPlaceItem place;
  final Widget trailing;
  final bool showPhoto;

  /// "Müze · Budapeşte" (kategori yoksa yalnızca konum).
  static String metaLine(SwipeDeckPlaceItem place) {
    final category = place.detail.categoryLabel?.trim() ?? '';
    final city = place.cityName.trim().isNotEmpty
        ? place.cityName.trim()
        : place.countryName.trim();
    return [
      if (category.isNotEmpty) category,
      if (city.isNotEmpty) city,
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final detail = place.detail;
    final isOpen = detail.isOpenAt(DateTime.now().toUtc());
    final photo = place.photoUrls.isNotEmpty ? place.photoUrls.first : null;
    final hasStatusLine = detail.hasRating || isOpen != null;

    return Container(
      key: ValueKey<String>('deck-place-row-${place.id}'),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: BeenHereColors.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BeenHereColors.outlineVariant),
      ),
      child: Row(
        children: [
          if (showPhoto) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 56,
                height: 56,
                child: photo != null
                    ? Image.network(
                        photo,
                        fit: BoxFit.cover,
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
            const SizedBox(width: 10),
          ] else
            const SizedBox(width: 4),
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
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: BeenHereColors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  metaLine(place),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: BeenHereColors.onSurfaceVariant,
                  ),
                ),
                if (hasStatusLine) ...[
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (detail.hasRating) ...[
                        PhosphorIcon(
                          PhosphorIcons.star(PhosphorIconsStyle.fill),
                          size: 12,
                          color: BeenHereColors.warning,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          detail.rating!.toStringAsFixed(1),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: BeenHereColors.onSurface,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ],
                      if (detail.hasRating && isOpen != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: Text(
                            '·',
                            style: TextStyle(
                              fontSize: 12,
                              color: BeenHereColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      if (isOpen != null)
                        Text(
                          isOpen ? 'Açık' : 'Kapalı',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isOpen
                                ? BeenHereColors.primary
                                : BeenHereColors.error,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }
}

/// Boş / hata / bilgi durumu: ikon dairesi + başlık + açıklama (+ buton).
class _DeckBackMessage extends StatelessWidget {
  const _DeckBackMessage({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.actionLabel,
    this.actionKey,
    this.onAction,
    this.footer,
  });

  final PhosphorIconData icon;
  final String title;
  final String? body;
  final String? actionLabel;
  final Key? actionKey;
  final VoidCallback? onAction;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: BeenHereColors.surfaceContainerHigh,
                border: Border.all(color: BeenHereColors.outlineVariant),
              ),
              alignment: Alignment.center,
              child: PhosphorIcon(
                icon,
                size: 22,
                color: BeenHereColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: BeenHereColors.onSurface,
              ),
            ),
            if (body != null) ...[
              const SizedBox(height: 4),
              Text(
                body!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: BeenHereColors.onSurfaceVariant,
                ),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
              FilledButton(
                key: actionKey,
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: BeenHereColors.primaryContainer,
                  foregroundColor: BeenHereColors.onPrimaryContainer,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 10,
                  ),
                ),
                child: Text(
                  actionLabel!,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
            if (footer != null) ...[const SizedBox(height: 10), footer!],
          ],
        ),
      ),
    );
  }
}

Widget _loadingBody(Key key) {
  return Center(
    key: key,
    child: const SizedBox(
      width: 26,
      height: 26,
      child: CircularProgressIndicator(strokeWidth: 2.6),
    ),
  );
}

/// Mekan listesindeki şehirler, ilk görünme sırasıyla.
List<String> _distinctCities(Iterable<SwipeDeckPlaceItem> places) {
  final seen = <String>{};
  final result = <String>[];
  for (final place in places) {
    final city = place.cityName.trim();
    if (city.isNotEmpty && seen.add(city)) result.add(city);
  }
  return result;
}

String _countriesTitle(RouteBuilderViewModel vm) =>
    vm.swipeDeckHeaderCountriesLabel ?? vm.swipeDeckHeaderTitleLabel;

// -----------------------------------------------------------------------------
// MANUEL MEKAN ARAMA (büyüteç)
// -----------------------------------------------------------------------------

class DiscoveryDeckSearchFace extends StatefulWidget {
  const DiscoveryDeckSearchFace({
    super.key,
    required this.viewModel,
    required this.onFlipToFront,
  });

  final RouteBuilderViewModel viewModel;
  final VoidCallback onFlipToFront;

  @override
  State<DiscoveryDeckSearchFace> createState() =>
      _DiscoveryDeckSearchFaceState();
}

class _DiscoveryDeckSearchFaceState extends State<DiscoveryDeckSearchFace> {
  final TextEditingController _controller = TextEditingController();
  String? _cityFilter;

  String get _query => _controller.text;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() => _cityFilter = null);
    if (widget.viewModel.isSwipeDeckRemoteEnabled) {
      unawaited(widget.viewModel.searchDeckPlacesRemote(value));
    }
  }

  void _clear() {
    _controller.clear();
    _onQueryChanged('');
  }

  Widget _buildInput() {
    final hasText = _query.isNotEmpty;
    return TextField(
      key: const ValueKey<String>('manual-place-search-input'),
      controller: _controller,
      onChanged: _onQueryChanged,
      textInputAction: TextInputAction.search,
      style: TextStyle(fontSize: 13.5, color: BeenHereColors.onSurface),
      decoration: InputDecoration(
        isDense: true,
        hintText: 'Mekan adı, semt veya tür yaz...',
        hintStyle: TextStyle(
          fontSize: 13,
          color: BeenHereColors.onSurfaceVariant,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 14, right: 8),
          child: PhosphorIcon(
            PhosphorIcons.magnifyingGlass(PhosphorIconsStyle.bold),
            size: 18,
            color: BeenHereColors.primary,
          ),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 40),
        suffixIcon: hasText
            ? IconButton(
                key: const ValueKey<String>('manual-place-search-clear'),
                tooltip: 'Aramayı temizle',
                onPressed: _clear,
                icon: PhosphorIcon(
                  PhosphorIcons.x(PhosphorIconsStyle.bold),
                  size: 14,
                  color: BeenHereColors.onSurfaceVariant,
                ),
              )
            : null,
        filled: true,
        fillColor: BeenHereColors.surfaceContainerLow,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 11,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: BeenHereColors.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: BeenHereColors.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: BeenHereColors.primary),
        ),
      ),
    );
  }

  Widget _buildResultList(
    List<SwipeDeckPlaceItem> places,
    Set<String> selectedIds,
  ) {
    final vm = widget.viewModel;
    return ListView.separated(
      key: const ValueKey<String>('manual-search-results'),
      padding: const EdgeInsets.only(bottom: 20),
      physics: const BouncingScrollPhysics(),
      itemCount: places.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, index) {
        final place = places[index];
        final isAdded = selectedIds.contains(place.id);
        return DiscoveryDeckPlaceListRow(
          place: place,
          trailing: _addToggleButton(
            place: place,
            isAdded: isAdded,
            keyPrefix: 'manual-search',
            onTap: () {
              HapticFeedback.selectionClick();
              vm.toggleManualPlaceSelection(place);
            },
          ),
        );
      },
    );
  }

  Widget _searchedLocationsLine() {
    final label = widget.viewModel.manualGoogleSearchLocationsLabel;
    if (label.isEmpty) return const SizedBox.shrink();
    return Text.rich(
      key: const ValueKey<String>('manual-google-search-locations'),
      TextSpan(
        children: [
          TextSpan(
            text: 'Aranan konumlar: ',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: BeenHereColors.onSurface,
            ),
          ),
          TextSpan(text: label),
        ],
      ),
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 12, color: BeenHereColors.onSurfaceVariant),
    );
  }

  /// Sonuç yokken: Google araması önerisi / durumu ya da boş durum.
  Widget _buildNoResultsBody(Set<String> selectedIds) {
    final vm = widget.viewModel;
    final trimmed = _query.trim();
    final remote = vm.isSwipeDeckRemoteEnabled;

    if (remote && vm.manualGoogleSearchQuery == trimmed) {
      switch (vm.manualGoogleSearchStatus) {
        case ManualGoogleSearchStatus.searching:
          return Column(
            key: const ValueKey<String>('manual-google-search-loading'),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2.6),
              ),
              const SizedBox(height: 14),
              _searchedLocationsLine(),
            ],
          );
        case ManualGoogleSearchStatus.error:
          return _DeckBackMessage(
            icon: PhosphorIcons.warningCircle(PhosphorIconsStyle.regular),
            title: 'Arama yapılamadı',
            body: vm.manualGoogleSearchErrorMessage ??
                'Arama motorunda arama yapılırken bir hata oluştu.',
            actionLabel: 'Tekrar Dene',
            onAction: () => unawaited(vm.searchDeckPlacesOnGoogle(trimmed)),
          );
        case ManualGoogleSearchStatus.done:
          final googleResults = vm.manualGoogleSearchResults;
          if (googleResults.isEmpty) {
            return _DeckBackMessage(
              key: const ValueKey<String>('manual-google-search-empty'),
              icon: PhosphorIcons.magnifyingGlassMinus(
                PhosphorIconsStyle.regular,
              ),
              title: 'Seçili konumlarda bu mekanı bulamadık',
              footer: _searchedLocationsLine(),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _searchedLocationsLine(),
              ),
              Expanded(child: _buildResultList(googleResults, selectedIds)),
            ],
          );
        case ManualGoogleSearchStatus.idle:
          break;
      }
    }

    if (vm.shouldOfferManualGoogleSearch(_query)) {
      return _DeckBackMessage(
        key: const ValueKey<String>('manual-google-search-prompt'),
        icon: PhosphorIcons.magnifyingGlass(PhosphorIconsStyle.regular),
        title: 'Arattığınız mekanı bulamadık',
        body: 'Bu mekanı arama motorlarında aramak ister misiniz?',
        actionLabel: 'Ara',
        actionKey: const ValueKey<String>('manual-google-search-button'),
        onAction: () {
          HapticFeedback.selectionClick();
          unawaited(vm.searchDeckPlacesOnGoogle(trimmed));
        },
      );
    }

    return _DeckBackMessage(
      key: const ValueKey<String>('manual-search-empty'),
      icon: PhosphorIcons.magnifyingGlassMinus(PhosphorIconsStyle.regular),
      title: 'Eşleşen mekan bulunamadı',
      body: 'Farklı bir isim veya şehir deneyebilirsin.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final remote = vm.isSwipeDeckRemoteEnabled;
        final allResults = vm.searchCatalogPlaces(_query);
        final cities = _distinctCities(allResults);
        final cityFilter = cities.contains(_cityFilter) ? _cityFilter : null;
        final results = cityFilter == null
            ? allResults
            : allResults
                  .where((p) => p.cityName.trim() == cityFilter)
                  .toList(growable: false);
        final selectedIds = vm.selectedDeckPlaces.map((p) => p.id).toSet();
        final isLoading =
            remote && vm.isSearchingRemoteDeckPlaces && allResults.isEmpty;
        final hasError = remote &&
            vm.remoteManualSearchErrorMessage != null &&
            allResults.isEmpty;

        final Widget body;
        if (isLoading) {
          body = _loadingBody(
            const ValueKey<String>('manual-search-loading-indicator'),
          );
        } else if (hasError) {
          body = _DeckBackMessage(
            icon: PhosphorIcons.warningCircle(PhosphorIconsStyle.regular),
            title: 'Arama yapılamadı',
            body: vm.remoteManualSearchErrorMessage,
            actionLabel: 'Tekrar Dene',
            onAction: () => unawaited(vm.searchDeckPlacesRemote(_query)),
          );
        } else if (results.isNotEmpty) {
          body = _buildResultList(results, selectedIds);
        } else {
          body = _buildNoResultsBody(selectedIds);
        }

        return _DeckBackListShell(
          surfaceKey: const ValueKey<String>('swipe-deck-manual-search-face'),
          leadingIcon: PhosphorIcons.mapPin(PhosphorIconsStyle.fill),
          title: _countriesTitle(vm),
          subtitle: 'Seçili ülkelerde mekan ara',
          onFlipToFront: widget.onFlipToFront,
          children: [
            _buildInput(),
            if (cities.length > 1) ...[
              const SizedBox(height: 12),
              _DeckBackChipRow(
                keyPrefix: 'manual-search',
                labels: cities,
                selected: cityFilter,
                onSelected: (value) => setState(() => _cityFilter = value),
              ),
            ],
            const SizedBox(height: 12),
            _DeckBackListHeader(
              label: _query.trim().isEmpty ? 'Önerilen mekanlar' : 'Sonuçlar',
              countLabel: results.isEmpty ? null : '${results.length} sonuç',
              countKey: const ValueKey<String>('manual-search-count'),
            ),
            const SizedBox(height: 10),
            Expanded(child: body),
          ],
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// FLAGLENEN MEKANLAR (bayrak)
// -----------------------------------------------------------------------------

class DiscoveryDeckFlaggedFace extends StatefulWidget {
  const DiscoveryDeckFlaggedFace({
    super.key,
    required this.viewModel,
    required this.onFlipToFront,
  });

  final RouteBuilderViewModel viewModel;
  final VoidCallback onFlipToFront;

  @override
  State<DiscoveryDeckFlaggedFace> createState() =>
      _DiscoveryDeckFlaggedFaceState();
}

class _DiscoveryDeckFlaggedFaceState extends State<DiscoveryDeckFlaggedFace> {
  String? _cityFilter;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final flagged = vm.flaggedDeckPlaces;
        final cities = _distinctCities(flagged.map((f) => f.place));
        final cityFilter = cities.contains(_cityFilter) ? _cityFilter : null;
        final visible = cityFilter == null
            ? flagged
            : flagged
                  .where((f) => f.place.cityName.trim() == cityFilter)
                  .toList(growable: false);
        final selectedIds = vm.selectedDeckPlaces.map((p) => p.id).toSet();
        final error = vm.flaggedDeckPlacesErrorMessage;

        final Widget body;
        if (vm.isLoadingFlaggedDeckPlaces && flagged.isEmpty) {
          body = _loadingBody(const ValueKey<String>('flagged-places-loading'));
        } else if (error != null && flagged.isEmpty) {
          body = _DeckBackMessage(
            key: const ValueKey<String>('flagged-places-error'),
            icon: PhosphorIcons.warningCircle(PhosphorIconsStyle.regular),
            title: 'Flaglenen mekanlar yüklenemedi',
            body: error,
            actionLabel: 'Tekrar Dene',
            onAction: () => unawaited(vm.loadFlaggedDeckPlaces()),
          );
        } else if (visible.isEmpty) {
          body = _DeckBackMessage(
            key: const ValueKey<String>('flagged-places-empty'),
            icon: PhosphorIcons.flag(PhosphorIconsStyle.regular),
            title: 'Flaglenen mekan yok',
            body:
                'Mekan Arama\'da beğendiğin mekanları flagleyip burada görebilirsin.',
          );
        } else {
          body = ListView.separated(
            key: const ValueKey<String>('flagged-places-list'),
            padding: const EdgeInsets.only(bottom: 20),
            physics: const BouncingScrollPhysics(),
            itemCount: visible.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, index) {
              final item = visible[index];
              final place = item.place;
              return DiscoveryDeckPlaceListRow(
                place: place,
                showPhoto: false,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _DeckRowCircleButton(
                      key: ValueKey<String>('flagged-remove-${place.id}'),
                      icon: PhosphorIcons.flag(PhosphorIconsStyle.fill),
                      tooltip: 'Flag kaldır',
                      onTap: vm.isUnflaggingDeckPlace(place.id)
                          ? null
                          : () {
                              HapticFeedback.selectionClick();
                              unawaited(vm.unflagDeckPlace(item));
                            },
                      fill: BeenHereColors.surfaceContainerHigh,
                      iconColor: BeenHereColors.primary,
                      borderColor: BeenHereColors.outlineVariant,
                    ),
                    const SizedBox(width: 6),
                    _addToggleButton(
                      place: place,
                      isAdded: selectedIds.contains(place.id),
                      keyPrefix: 'flagged',
                      onTap: () {
                        HapticFeedback.selectionClick();
                        vm.toggleManualPlaceSelection(place);
                      },
                    ),
                  ],
                ),
              );
            },
          );
        }

        return _DeckBackListShell(
          surfaceKey: const ValueKey<String>('swipe-deck-flagged-face'),
          leadingIcon: PhosphorIcons.flag(PhosphorIconsStyle.fill),
          title: 'Flaglenen Mekanlar',
          subtitle: '${_countriesTitle(vm)} · Kayıtlı mekanlar',
          onFlipToFront: widget.onFlipToFront,
          children: [
            if (cities.length > 1) ...[
              _DeckBackChipRow(
                keyPrefix: 'flagged',
                labels: cities,
                selected: cityFilter,
                onSelected: (value) => setState(() => _cityFilter = value),
              ),
              const SizedBox(height: 12),
            ],
            _DeckBackListHeader(
              label: 'İşaretlediğin mekanlar',
              countLabel: '${visible.length} mekan',
              countKey: const ValueKey<String>('flagged-count'),
            ),
            if (error != null && flagged.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                error,
                key: const ValueKey<String>('flagged-inline-error'),
                style: TextStyle(fontSize: 12, color: BeenHereColors.error),
              ),
            ],
            const SizedBox(height: 10),
            Expanded(child: body),
          ],
        );
      },
    );
  }
}
