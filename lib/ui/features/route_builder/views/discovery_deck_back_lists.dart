import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/been_here_theme.dart';
import '../view_models/route_builder_view_model.dart';

// =============================================================================
// KEŞİF DESTESİ: KART ARKA YÜZÜ LİSTE GÖRÜNÜMLERİ
// Stitch "Discovery Deck v9" tasarımı. Ön yüzün sağ üstündeki iki buton kartı
// çevirir ve arka yüzde mekan detayı yerine şu görünümlerden birini açar:
// - Büyüteç  -> "Arama" ([DiscoveryDeckSearchFace]): tür hapları, sonuçlar
//   Keşif Listesi / Arama Sonuçları / Google Arama Sonuçları gruplarında
// - Bayrak   -> "Kaydedilenler" ([DiscoveryDeckFlaggedFace]): Keşif
//   Listelerin, haplar kullanıcının liste adları
// Satırlar ortaktır: (fotoğraf) + ad, "Kategori · Şehir", puan · Açık/Kapalı
// (ya da liste adı) ve rotaya ekle / eklendi butonu.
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

/// "Tümü / Kafe & Pastane / Müze & Sanat" ya da liste adları hap satırı.
class _DeckBackChipRow extends StatelessWidget {
  const _DeckBackChipRow({
    required this.keyPrefix,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String keyPrefix;

  /// Hap değeri ve etiketi (Tümü otomatik eklenir).
  final List<({String value, String label})> options;

  /// Seçili hap değeri; `null` = Tümü.
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final entries = <({String? value, String label})>[
      (value: null, label: 'Tümü'),
      for (final o in options) (value: o.value, label: o.label),
    ];
    return SizedBox(
      height: 30,
      child: ListView.separated(
        key: ValueKey<String>('$keyPrefix-chips'),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final entry = entries[index];
          final isActive = entry.value == selected;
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
              key: ValueKey<String>(
                '$keyPrefix-chip-${entry.value ?? 'all'}',
              ),
              customBorder: const StadiumBorder(),
              onTap: () {
                HapticFeedback.selectionClick();
                onSelected(entry.value);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    entry.label,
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
    this.photoFallbackIcon,
    this.statusOverride,
  });

  final SwipeDeckPlaceItem place;
  final Widget trailing;
  final bool showPhoto;

  /// Fotoğraf yoksa yer tutucu görsel yerine gösterilecek ikon kutusu
  /// (tasarım: Google sonuçları).
  final PhosphorIconData? photoFallbackIcon;

  /// Puanın yanında Açık/Kapalı yerine gösterilecek öğe (ör. liste adı).
  final Widget? statusOverride;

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
    final Widget? status = statusOverride ??
        (isOpen == null
            ? null
            : Text(
                isOpen ? 'Açık' : 'Kapalı',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isOpen ? BeenHereColors.primary : BeenHereColors.error,
                ),
              ));
    final hasStatusLine = detail.hasRating || status != null;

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
                child: photo == null && photoFallbackIcon != null
                    ? Container(
                        decoration: BoxDecoration(
                          color: BeenHereColors.surfaceContainerHigh,
                          border: Border.all(
                            color: BeenHereColors.outlineVariant,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.center,
                        child: PhosphorIcon(
                          photoFallbackIcon!,
                          size: 24,
                          color: BeenHereColors.primary,
                        ),
                      )
                    : photo != null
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
                      if (detail.hasRating && status != null)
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
                      if (status != null) Flexible(child: status),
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
    this.actionIcon,
    this.actionKey,
    this.onAction,
    this.footer,
    this.inline = false,
  });

  /// Liste içinde (sonuçların altında) kullanılırken kaydırma ve ortalama yok.
  final bool inline;
  final PhosphorIconData icon;
  final String title;
  final String? body;
  final String? actionLabel;
  final PhosphorIconData? actionIcon;
  final Key? actionKey;
  final VoidCallback? onAction;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final content = Column(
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
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (actionIcon != null) ...[
                      PhosphorIcon(
                        actionIcon!,
                        size: 18,
                        color: BeenHereColors.onPrimaryContainer,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        actionLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (footer != null) ...[const SizedBox(height: 10), footer!],
          ],
        );
    if (inline) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: content,
      );
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
        child: content,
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

String _countriesTitle(RouteBuilderViewModel vm) =>
    vm.swipeDeckHeaderCountriesLabel ?? vm.swipeDeckHeaderTitleLabel;

/// Arama sonuç grubu başlığı: ikon + ad ........ adet.
class _DeckSearchGroupHeader extends StatelessWidget {
  const _DeckSearchGroupHeader({
    super.key,
    required this.icon,
    required this.title,
    required this.count,
  });

  final PhosphorIconData icon;
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          PhosphorIcon(icon, size: 14, color: BeenHereColors.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: BeenHereColors.onSurface,
              ),
            ),
          ),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 12,
              color: BeenHereColors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// MANUEL MEKAN ARAMA (büyüteç)
// -----------------------------------------------------------------------------

/// v9: sonuçlar üç grupta listelenir: "Keşif Listesi" (destedeki mekanlar),
/// "Arama Sonuçları" (veritabanı) ve kullanıcı isterse "Google Arama
/// Sonuçları". Haplar mekan türüne (deste kategorisi) göre süzer.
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
  DeckPlaceCategory? _typeFilter;

  String get _query => _controller.text;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Yazarken yalnızca eldeki liste (deste) yerel olarak filtrelenir; API'ye
  /// yalnızca "Daha fazla sonuç gör" ile gidilir.
  void _onQueryChanged(String value) {
    setState(() {});
    if (widget.viewModel.isSwipeDeckRemoteEnabled) {
      widget.viewModel.resetManualSearchForQuery(value);
    }
  }

  void _loadMore() {
    HapticFeedback.selectionClick();
    unawaited(widget.viewModel.searchDeckPlacesRemote(_query));
  }

  /// Sonuçların altındaki bölüm: "Daha fazla sonuç gör" → (sonuçlar bitince)
  /// "Google Haritalar'da Ara" → Google arama durumu.
  Widget? _buildFooter({
    required RouteBuilderViewModel vm,
    required String trimmed,
    required ManualGoogleSearchStatus googleState,
    required bool hasGoogleResults,
  }) {
    if (!vm.isSwipeDeckRemoteEnabled || !vm.hasSelectedCityForDeck) {
      return null;
    }
    if (vm.isSearchingRemoteDeckPlaces) {
      return const Padding(
        key: ValueKey<String>('manual-search-loading-indicator'),
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
        ),
      );
    }
    if (vm.remoteManualSearchErrorMessage != null) {
      return _DeckBackMessage(
        inline: true,
        icon: PhosphorIcons.warningCircle(PhosphorIconsStyle.regular),
        title: 'Arama yapılamadı',
        body: vm.remoteManualSearchErrorMessage,
        actionLabel: 'Tekrar Dene',
        onAction: _loadMore,
      );
    }
    if (vm.canLoadMoreManualSearchResults(_query)) {
      return Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Center(
          child: OutlinedButton(
            key: const ValueKey<String>('manual-search-load-more'),
            onPressed: _loadMore,
            style: OutlinedButton.styleFrom(
              foregroundColor: BeenHereColors.primary,
              side: BorderSide(color: BeenHereColors.outlineVariant),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 10,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PhosphorIcon(
                  PhosphorIcons.caretDown(PhosphorIconsStyle.bold),
                  size: 16,
                  color: BeenHereColors.primary,
                ),
                const SizedBox(width: 6),
                const Flexible(
                  child: Text(
                    'Daha fazla sonuç gör',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Veritabanındaki tüm sonuçlar alındı.
    switch (googleState) {
      case ManualGoogleSearchStatus.searching:
        return Padding(
          key: const ValueKey<String>('manual-google-search-loading'),
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
              const SizedBox(height: 12),
              _searchedLocationsLine(),
            ],
          ),
        );
      case ManualGoogleSearchStatus.error:
        return _DeckBackMessage(
          inline: true,
          icon: PhosphorIcons.warningCircle(PhosphorIconsStyle.regular),
          title: 'Arama yapılamadı',
          body: vm.manualGoogleSearchErrorMessage ??
              'Arama motorunda arama yapılırken bir hata oluştu.',
          actionLabel: 'Tekrar Dene',
          onAction: () => unawaited(vm.searchDeckPlacesOnGoogle(trimmed)),
        );
      case ManualGoogleSearchStatus.done:
        if (hasGoogleResults) return null;
        return _DeckBackMessage(
          key: const ValueKey<String>('manual-google-search-empty'),
          inline: true,
          icon: PhosphorIcons.magnifyingGlassMinus(PhosphorIconsStyle.regular),
          title: 'Seçili konumlarda bu mekanı bulamadık',
          footer: _searchedLocationsLine(),
        );
      case ManualGoogleSearchStatus.idle:
        break;
    }
    if (vm.shouldOfferManualGoogleSearch(_query)) {
      return _DeckBackMessage(
        key: const ValueKey<String>('manual-google-search-prompt'),
        inline: true,
        icon: PhosphorIcons.globeHemisphereEast(PhosphorIconsStyle.regular),
        title: 'Başka sonuç yok',
        body: 'Aradığını bulamadıysan Google Haritalar üzerinden arayabilirsin.',
        actionLabel: "Google Haritalar'da Ara",
        actionIcon: PhosphorIcons.globeHemisphereEast(PhosphorIconsStyle.bold),
        actionKey: const ValueKey<String>('manual-google-search-button'),
        onAction: () {
          HapticFeedback.selectionClick();
          unawaited(vm.searchDeckPlacesOnGoogle(trimmed));
        },
      );
    }
    return Padding(
      key: const ValueKey<String>('manual-search-end'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        trimmed.isNotEmpty &&
                trimmed.length <
                    RouteBuilderViewModel.minManualGoogleSearchQueryLength
            ? 'Başka sonuç yok. Google Haritalar araması için en az 3 harf yaz.'
            : 'Başka sonuç yok.',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 12,
          color: BeenHereColors.onSurfaceVariant,
        ),
      ),
    );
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

  Widget _row(
    SwipeDeckPlaceItem place,
    Set<String> selectedIds, {
    PhosphorIconData? fallbackIcon,
  }) {
    final vm = widget.viewModel;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DiscoveryDeckPlaceListRow(
        place: place,
        photoFallbackIcon: fallbackIcon,
        trailing: _addToggleButton(
          place: place,
          isAdded: selectedIds.contains(place.id),
          keyPrefix: 'manual-search',
          onTap: () {
            HapticFeedback.selectionClick();
            vm.toggleManualPlaceSelection(place);
          },
        ),
      ),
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

  bool _matchesType(SwipeDeckPlaceItem place) =>
      _typeFilter == null || place.deckCategories.contains(_typeFilter);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final remote = vm.isSwipeDeckRemoteEnabled;
        final trimmed = _query.trim();

        // 2) Arama Sonuçları: bu metin için "Daha fazla sonuç gör" ile gelenler
        //    (canlıda bunlar desteye de eklenir; Keşif Listesi'nde tekrar edilmez).
        final catalog = vm.searchCatalogPlaces(_query);
        final catalogIds = catalog.map((p) => p.id).toSet();
        // 1) Keşif Listesi: destede eldeki mekanlar (yerel süzme)
        final localDeck = vm.searchLoadedDeckPlaces(_query);
        final deckAll = remote
            ? localDeck
                  .where((p) => !catalogIds.contains(p.id))
                  .toList(growable: false)
            : localDeck;
        final deckIds = deckAll.map((p) => p.id).toSet();
        final dbAll = remote
            ? catalog
            : catalog
                  .where((p) => !deckIds.contains(p.id))
                  .toList(growable: false);
        // 3) Google Arama Sonuçları: kullanıcı onayıyla
        final googleState = remote && vm.manualGoogleSearchQuery == trimmed
            ? vm.manualGoogleSearchStatus
            : ManualGoogleSearchStatus.idle;
        final googleAll = googleState == ManualGoogleSearchStatus.done
            ? vm.manualGoogleSearchResults
                  .where((p) => !deckIds.contains(p.id))
                  .toList(growable: false)
            : const <SwipeDeckPlaceItem>[];

        final types = <DeckPlaceCategory>{
          for (final p in [...deckAll, ...dbAll, ...googleAll])
            ...p.deckCategories,
        };
        final typeOptions = DeckPlaceCategory.values
            .where(types.contains)
            .toList(growable: false);
        if (_typeFilter != null && !types.contains(_typeFilter)) {
          _typeFilter = null;
        }

        final deck = deckAll.where(_matchesType).toList(growable: false);
        final db = dbAll.where(_matchesType).toList(growable: false);
        final google = googleAll.where(_matchesType).toList(growable: false);
        final total = deck.length + db.length + google.length;
        final selectedIds = vm.selectedDeckPlaces.map((p) => p.id).toSet();

        final footer = _buildFooter(
          vm: vm,
          trimmed: trimmed,
          googleState: googleState,
          hasGoogleResults: googleAll.isNotEmpty,
        );

        final Widget body = ListView(
          key: const ValueKey<String>('manual-search-results'),
          padding: const EdgeInsets.only(bottom: 20),
          physics: const BouncingScrollPhysics(),
          children: [
            // Sonuçlar bitince alttaki bölüm ("Başka sonuç yok") yeterli.
            if (total == 0 &&
                !vm.isManualSearchExhausted(_query) &&
                googleState == ManualGoogleSearchStatus.idle)
              _DeckBackMessage(
                key: const ValueKey<String>('manual-search-empty'),
                inline: true,
                icon: PhosphorIcons.magnifyingGlassMinus(
                  PhosphorIconsStyle.regular,
                ),
                title: 'Sonuç bulunamadı',
                body: remote && vm.hasSelectedCityForDeck
                    ? 'Keşif listesinde eşleşme yok.'
                    : 'Farklı bir isim veya tür deneyebilirsin.',
              ),
            if (deck.isNotEmpty) ...[
              _DeckSearchGroupHeader(
                key: const ValueKey<String>('search-group-deck'),
                icon: PhosphorIcons.stack(PhosphorIconsStyle.bold),
                title: 'Keşif Listesi',
                count: deck.length,
              ),
              for (final p in deck) _row(p, selectedIds),
              const SizedBox(height: 8),
            ],
            if (db.isNotEmpty) ...[
              _DeckSearchGroupHeader(
                key: const ValueKey<String>('search-group-db'),
                icon: PhosphorIcons.database(PhosphorIconsStyle.bold),
                title: 'Arama Sonuçları',
                count: db.length,
              ),
              for (final p in db) _row(p, selectedIds),
              const SizedBox(height: 8),
            ],
            if (google.isNotEmpty) ...[
              _DeckSearchGroupHeader(
                key: const ValueKey<String>('search-group-google'),
                icon: PhosphorIcons.globeHemisphereEast(
                  PhosphorIconsStyle.bold,
                ),
                title: 'Google Arama Sonuçları',
                count: google.length,
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _searchedLocationsLine(),
              ),
              for (final p in google)
                _row(
                  p,
                  selectedIds,
                  fallbackIcon: PhosphorIcons.globeHemisphereEast(
                    PhosphorIconsStyle.regular,
                  ),
                ),
            ],
            ?footer,
          ],
        );

        return _DeckBackListShell(
          surfaceKey: const ValueKey<String>('swipe-deck-manual-search-face'),
          leadingIcon: PhosphorIcons.mapPin(PhosphorIconsStyle.fill),
          title: _countriesTitle(vm),
          subtitle: 'Seçili ülkelerde mekan ara',
          onFlipToFront: widget.onFlipToFront,
          children: [
            _buildInput(),
            if (typeOptions.isNotEmpty) ...[
              const SizedBox(height: 12),
              _DeckBackChipRow(
                keyPrefix: 'manual-search',
                options: [
                  for (final c in typeOptions) (value: c.apiValue, label: c.label),
                ],
                selected: _typeFilter?.apiValue,
                onSelected: (value) => setState(
                  () => _typeFilter = value == null
                      ? null
                      : DeckPlaceCategory.fromApiValue(value),
                ),
              ),
            ],
            const SizedBox(height: 12),
            _DeckBackListHeader(
              label: 'Sınıflandırılmış sonuçlar',
              countLabel: '$total sonuç',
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
// KEŞİF LİSTELERİN (bayrak)
// -----------------------------------------------------------------------------

/// v9: kullanıcının kişisel listelerine kaydettiği mekanlar; haplar liste
/// adlarıdır. Satırda puanın yanında mekanın bulunduğu liste görünür.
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
  String? _listFilter;

  Widget _listLabel(DeckFlaggedPlace item, List<DeckSavedList> lists) {
    final titleById = {for (final l in lists) l.id: l.title};
    final names = <String>[
      for (final l in item.lists)
        if ((titleById[l.id] ?? l.title).trim().isNotEmpty)
          (titleById[l.id] ?? l.title).trim(),
    ];
    final String label;
    if (_listFilter != null && titleById[_listFilter] != null) {
      label = titleById[_listFilter]!;
    } else if (names.isEmpty) {
      label = 'Kayıtlı';
    } else {
      label = names.length > 1
          ? '${names.first} +${names.length - 1}'
          : names.first;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PhosphorIcon(
          PhosphorIcons.bookmarkSimple(PhosphorIconsStyle.fill),
          size: 12,
          color: BeenHereColors.primary,
        ),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: BeenHereColors.primary,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final saved = vm.flaggedDeckPlaces;
        final lists = vm.flaggedDeckLists;
        if (_listFilter != null && !lists.any((l) => l.id == _listFilter)) {
          _listFilter = null;
        }
        final visible = _listFilter == null
            ? saved
            : saved
                  .where((f) => f.isInList(_listFilter!))
                  .toList(growable: false);
        final selectedIds = vm.selectedDeckPlaces.map((p) => p.id).toSet();
        final error = vm.flaggedDeckPlacesErrorMessage;
        final activeListName = _listFilter == null
            ? 'Tüm kayıtlı mekanlar'
            : lists.firstWhere((l) => l.id == _listFilter).title;

        final Widget body;
        if (vm.isLoadingFlaggedDeckPlaces && saved.isEmpty) {
          body = _loadingBody(const ValueKey<String>('flagged-places-loading'));
        } else if (error != null && saved.isEmpty) {
          body = _DeckBackMessage(
            key: const ValueKey<String>('flagged-places-error'),
            icon: PhosphorIcons.warningCircle(PhosphorIconsStyle.regular),
            title: 'Keşif listelerin yüklenemedi',
            body: error,
            actionLabel: 'Tekrar Dene',
            onAction: () => unawaited(vm.loadFlaggedDeckPlaces()),
          );
        } else if (visible.isEmpty) {
          body = _DeckBackMessage(
            key: const ValueKey<String>('flagged-places-empty'),
            icon: PhosphorIcons.bookmarks(PhosphorIconsStyle.regular),
            title: 'Bu listede mekan yok',
            body:
                'Mekan Arama\'da beğendiğin mekanları keşif listelerine ekleyebilirsin.',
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
                statusOverride: _listLabel(item, lists),
                trailing: _addToggleButton(
                  place: place,
                  isAdded: selectedIds.contains(place.id),
                  keyPrefix: 'flagged',
                  onTap: () {
                    HapticFeedback.selectionClick();
                    vm.toggleManualPlaceSelection(place);
                  },
                ),
              );
            },
          );
        }

        return _DeckBackListShell(
          surfaceKey: const ValueKey<String>('swipe-deck-flagged-face'),
          leadingIcon: PhosphorIcons.bookmarks(PhosphorIconsStyle.regular),
          title: 'Keşif Listelerin',
          subtitle: '${_countriesTitle(vm)} · ${lists.length} liste',
          onFlipToFront: widget.onFlipToFront,
          children: [
            if (lists.isNotEmpty) ...[
              _DeckBackChipRow(
                keyPrefix: 'flagged',
                options: [
                  for (final l in lists) (value: l.id, label: l.title),
                ],
                selected: _listFilter,
                onSelected: (value) => setState(() => _listFilter = value),
              ),
              const SizedBox(height: 12),
            ],
            _DeckBackListHeader(
              label: activeListName,
              countLabel: '${visible.length} mekan',
              countKey: const ValueKey<String>('flagged-count'),
            ),
            const SizedBox(height: 10),
            Expanded(child: body),
          ],
        );
      },
    );
  }
}
