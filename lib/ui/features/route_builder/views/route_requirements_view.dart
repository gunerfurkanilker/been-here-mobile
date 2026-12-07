import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../data/services/media_api_service.dart';
import '../../../core/theme/been_here_theme.dart';
import '../view_models/route_builder_view_model.dart';

/// Aşama 3: Gereksinimler Ekranı (Konaklama Türü, Ulaşım Türü & Kişiye Özel Evraklar).
///
/// Planlama ekranındaki `Sonraki Adım` ile açılır:
/// - Konaklama türleri çoklu seçimi (opsiyonel)
/// - Ulaşım türleri çoklu seçimi (opsiyonel)
/// - Yalnızca rota sahibine özel PDF/görsel seyahat evrakları ekleme, önizleme ve silme (opsiyonel)
/// - Sabit alt navigasyon çubuğu (`←` Planlama'ya dönüş & `Özeti Gör & Kaydet` final özet modalı)
class RouteRequirementsView extends StatefulWidget {
  const RouteRequirementsView({
    super.key,
    required this.viewModel,
    this.onPickDocumentFile,
  });

  final RouteBuilderViewModel viewModel;

  /// Testlerde veya özel ortamlarda cihaz dosya seçicisini taklit etmek için opsiyonel enjeksiyon.
  final Future<PickedRouteDocumentFile?> Function()? onPickDocumentFile;

  @override
  State<RouteRequirementsView> createState() => _RouteRequirementsViewState();
}

class _RouteRequirementsViewState extends State<RouteRequirementsView> {
  final TextEditingController _docTitleController = TextEditingController();
  PickedRouteDocumentFile? _stagedFile;
  String? _docFormError;
  bool _isPickingFile = false;

  RouteBuilderViewModel get _vm => widget.viewModel;

  @override
  void dispose() {
    _docTitleController.dispose();
    super.dispose();
  }

  Future<void> _handlePickFile() async {
    if (_isPickingFile) return;
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isPickingFile = true;
      _docFormError = null;
    });

    try {
      final PickedRouteDocumentFile? picked;
      if (widget.onPickDocumentFile != null) {
        picked = await widget.onPickDocumentFile!();
      } else {
        final platformFile = await FilePicker.pickFile(
          type: FileType.custom,
          allowedExtensions: const <String>['pdf', 'jpg', 'jpeg', 'png', 'webp'],
        );
        if (platformFile == null) {
          picked = null;
        } else {
          final bytes = await platformFile.readAsBytes();
          final resolvedMime =
              MediaApiService.resolveDocumentMimeType(platformFile.name) ?? '';
          final sizeBytes =
              platformFile.lengthSync() ?? await platformFile.length() ?? bytes.length;
          picked = PickedRouteDocumentFile(
            fileName: platformFile.name,
            mimeType: resolvedMime,
            bytes: bytes,
            sizeBytes: sizeBytes,
          );
        }
      }

      if (!mounted) return;
      if (picked == null) {
        setState(() => _isPickingFile = false);
        return;
      }

      setState(() {
        _stagedFile = picked;
        _docFormError = null;
        _isPickingFile = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isPickingFile = false;
        _docFormError = 'Dosya seçilirken bir hata oluştu. Tekrar deneyin.';
      });
    }
  }

  void _handleAddDocument() {
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    final staged = _stagedFile;
    if (staged == null) {
      setState(() {
        _docFormError = 'Lütfen önce bir PDF veya görsel dosyası seçin.';
      });
      return;
    }

    final error = _vm.addPrivateDocument(
      title: _docTitleController.text,
      file: staged,
    );
    if (error != null) {
      setState(() => _docFormError = error);
      return;
    }

    _docTitleController.clear();
    setState(() {
      _stagedFile = null;
      _docFormError = null;
    });
  }

  void _showDocumentPreviewDialog(
    BuildContext context,
    RoutePrivateDocumentItem doc,
  ) {
    HapticFeedback.selectionClick();
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final isDark = BeenHereThemeController.instance.isDark;
        final accent = isDark
            ? BeenHereColors.primaryCompass
            : BeenHereColors.verifiedEmerald;

        return AlertDialog(
          key: const ValueKey<String>('requirements-doc-preview-dialog'),
          backgroundColor: BeenHereColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: BeenHereColors.borderSubtle),
          ),
          titlePadding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
          contentPadding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
          actionsPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          title: Row(
            children: [
              PhosphorIcon(
                doc.isPdf
                    ? PhosphorIcons.filePdf(PhosphorIconsStyle.duotone)
                    : PhosphorIcons.image(PhosphorIconsStyle.duotone),
                size: 20,
                color: doc.isPdf
                    ? BeenHereColors.primaryCompass
                    : BeenHereColors.verifiedEmerald,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  doc.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: BeenHereColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                icon: Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: BeenHereColors.textSecondary,
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 320,
              maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.52,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (doc.isImage && doc.localBytes != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        constraints: const BoxConstraints(maxHeight: 240),
                        color: BeenHereColors.background,
                        child: Image.memory(
                          doc.localBytes!,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                PhosphorIcon(
                                  PhosphorIcons.image(
                                    PhosphorIconsStyle.duotone,
                                  ),
                                  size: 36,
                                  color: BeenHereColors.textSecondary,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Görsel önizlemesi oluşturulamadı',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: BeenHereColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ] else if (doc.isImage &&
                      doc.downloadUrl != null &&
                      doc.downloadUrl!.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        constraints: const BoxConstraints(maxHeight: 240),
                        color: BeenHereColors.background,
                        child: Image.network(
                          doc.downloadUrl!,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: BeenHereColors.background,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: BeenHereColors.borderSubtle),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PhosphorIcon(
                            doc.isPdf
                                ? PhosphorIcons.filePdf(
                                    PhosphorIconsStyle.duotone,
                                  )
                                : PhosphorIcons.fileText(
                                    PhosphorIconsStyle.duotone,
                                  ),
                            size: 40,
                            color: doc.isPdf
                                ? BeenHereColors.primaryCompass
                                : accent,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            doc.fileName,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: BeenHereColors.textPrimary,
                            ),
                          ),
                          if (doc.formattedFileSize.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              '${doc.isPdf ? 'PDF Belgesi' : doc.mimeType} • ${doc.formattedFileSize}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: BeenHereColors.textSecondary,
                              ),
                            ),
                          ],
                          if (doc.downloadUrl != null &&
                              doc.downloadUrl!.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Güvenli indirme bağlantısı hazır',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: BeenHereColors.goldLeague.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: BeenHereColors.goldLeague.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        PhosphorIcon(
                          PhosphorIcons.lockSimple(PhosphorIconsStyle.duotone),
                          size: 15,
                          color: BeenHereColors.goldLeague,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Bu evrak yalnızca sana özeldir; diğer gezginlere görünmez.',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: BeenHereColors.textPrimary,
                              height: 1.3,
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
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                'Kapat',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showFinalSummarySheet(BuildContext context) {
    HapticFeedback.mediumImpact();
    FocusManager.instance.primaryFocus?.unfocus();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeenHereColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return _RouteFinalSummarySheetContent(
          viewModel: _vm,
          onClose: () => Navigator.of(sheetContext).pop(),
        );
      },
    );
  }

  static PhosphorIconData _iconForAccommodation(RouteAccommodationType type) {
    switch (type) {
      case RouteAccommodationType.hotel:
        return PhosphorIcons.buildings(PhosphorIconsStyle.duotone);
      case RouteAccommodationType.boutiqueHotel:
        return PhosphorIcons.houseLine(PhosphorIconsStyle.duotone);
      case RouteAccommodationType.hostel:
        return PhosphorIcons.bed(PhosphorIconsStyle.duotone);
      case RouteAccommodationType.bungalow:
        return PhosphorIcons.houseSimple(PhosphorIconsStyle.duotone);
      case RouteAccommodationType.apartmentVilla:
        return PhosphorIcons.house(PhosphorIconsStyle.duotone);
      case RouteAccommodationType.campingCaravan:
        return PhosphorIcons.tent(PhosphorIconsStyle.duotone);
      case RouteAccommodationType.friendFamily:
        return PhosphorIcons.users(PhosphorIconsStyle.duotone);
    }
  }

  static PhosphorIconData _iconForTransport(RouteTransportType type) {
    switch (type) {
      case RouteTransportType.rentalCar:
        return PhosphorIcons.carProfile(PhosphorIconsStyle.duotone);
      case RouteTransportType.publicTransit:
        return PhosphorIcons.bus(PhosphorIconsStyle.duotone);
      case RouteTransportType.personalVehicle:
        return PhosphorIcons.car(PhosphorIconsStyle.duotone);
      case RouteTransportType.flight:
        return PhosphorIcons.airplaneTilt(PhosphorIconsStyle.duotone);
      case RouteTransportType.trainBus:
        return PhosphorIcons.train(PhosphorIconsStyle.duotone);
      case RouteTransportType.taxiTransfer:
        return PhosphorIcons.taxi(PhosphorIconsStyle.duotone);
      case RouteTransportType.walkingBike:
        return PhosphorIcons.bicycle(PhosphorIconsStyle.duotone);
    }
  }

  static String _formatStagedFileSize(PickedRouteDocumentFile file) {
    final bytes = file.sizeBytes ?? file.bytes?.length;
    if (bytes == null || bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).round()} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final bottomPad = bottomSafe > 0 ? bottomSafe + 8.0 : 12.0;

    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final isDark = BeenHereThemeController.instance.isDark;
        final accent = isDark
            ? BeenHereColors.primaryCompass
            : BeenHereColors.verifiedEmerald;
        final primaryFg =
            isDark ? BeenHereDarkColors.background : Colors.white;
        final dangerColor =
            isDark ? const Color(0xFFFF8A80) : const Color(0xFFC62828);

        final selectedAccommodations = _vm.selectedAccommodationTypes;
        final selectedTransports = _vm.selectedTransportTypes;
        final documents = _vm.privateDocuments;

        return ColoredBox(
          color: BeenHereColors.background,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                  child: ListView(
                    key: const ValueKey<String>(
                      'route-requirements-scroll-list',
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    children: [
                      // -------------------------------------------------------
                      // 1. KONAKLAMA TÜRLERİ
                      // -------------------------------------------------------
                      _RequirementsSectionCard(
                        sectionKey: const ValueKey<String>(
                          'route-requirements-accommodation-section',
                        ),
                        icon: PhosphorIcons.bed(PhosphorIconsStyle.duotone),
                        title: 'Konaklama',
                        subtitle: 'Konaklamayı planladığın türleri seç (opsiyonel).',
                        badgeText: selectedAccommodations.isNotEmpty
                            ? '${selectedAccommodations.length} Seçili'
                            : null,
                        accent: accent,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final type in RouteAccommodationType.values)
                              _RequirementSelectChip(
                                chipKey: ValueKey<String>(
                                  'accommodation-type-${type.apiValue}',
                                ),
                                icon: _iconForAccommodation(type),
                                label: type.labelTr,
                                isSelected:
                                    selectedAccommodations.contains(type),
                                accent: accent,
                                isDark: isDark,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  _vm.toggleAccommodationType(type);
                                },
                              ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // -------------------------------------------------------
                      // 2. ULAŞIM TÜRLERİ
                      // -------------------------------------------------------
                      _RequirementsSectionCard(
                        sectionKey: const ValueKey<String>(
                          'route-requirements-transport-section',
                        ),
                        icon: PhosphorIcons.car(PhosphorIconsStyle.duotone),
                        title: 'Ulaşım',
                        subtitle:
                            'Seyahatte kullanacağın ulaşım türlerini seç (opsiyonel).',
                        badgeText: selectedTransports.isNotEmpty
                            ? '${selectedTransports.length} Seçili'
                            : null,
                        accent: accent,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final type in RouteTransportType.values)
                              _RequirementSelectChip(
                                chipKey: ValueKey<String>(
                                  'transport-type-${type.apiValue}',
                                ),
                                icon: _iconForTransport(type),
                                label: type.labelTr,
                                isSelected: selectedTransports.contains(type),
                                accent: accent,
                                isDark: isDark,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  _vm.toggleTransportType(type);
                                },
                              ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // -------------------------------------------------------
                      // 3. EVRAKLAR (OPSİYONEL — KİŞİYE ÖZEL)
                      // -------------------------------------------------------
                      _RequirementsSectionCard(
                        sectionKey: const ValueKey<String>(
                          'route-requirements-documents-section',
                        ),
                        icon: PhosphorIcons.fileText(PhosphorIconsStyle.duotone),
                        title: 'Evraklar',
                        subtitle:
                            'Uçak bileti, otel rezervasyonu veya vize belgelerini ekle (opsiyonel).',
                        badgeText: documents.isNotEmpty
                            ? '${documents.length} Evrak'
                            : 'Opsiyonel',
                        accent: accent,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Belirgin gizlilik rozeti
                            Container(
                              key: const ValueKey<String>(
                                'requirements-documents-privacy-badge',
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: BeenHereColors.goldLeague.withValues(
                                  alpha: isDark ? 0.14 : 0.12,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: BeenHereColors.goldLeague.withValues(
                                    alpha: isDark ? 0.45 : 0.50,
                                  ),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 1),
                                    child: PhosphorIcon(
                                      PhosphorIcons.lockKey(
                                        PhosphorIconsStyle.duotone,
                                      ),
                                      size: 16,
                                      color: BeenHereColors.goldLeague,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '🔒 Yalnızca sana özel · Rota paylaşılsa bile diğer gezginlere görünmez',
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

                            const SizedBox(height: 12),

                            // Evrak Adı alanı
                            Text(
                              'Evrak Adı',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: BeenHereColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              key: const ValueKey<String>(
                                'requirements-doc-title-field',
                              ),
                              controller: _docTitleController,
                              maxLength: 150,
                              textInputAction: TextInputAction.done,
                              onChanged: (_) {
                                if (_docFormError != null) {
                                  setState(() => _docFormError = null);
                                }
                              },
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: BeenHereColors.textPrimary,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                counterText: '',
                                hintText:
                                    'Örn: Gidiş Uçak Bileti, Otel Rezervasyonu',
                                hintStyle: TextStyle(
                                  fontSize: 12.5,
                                  color: BeenHereColors.textSecondary
                                      .withValues(alpha: 0.72),
                                ),
                                filled: true,
                                fillColor: BeenHereColors.background,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 11,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: BeenHereColors.borderSubtle,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: BeenHereColors.borderSubtle,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: accent,
                                    width: 1.4,
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 10),

                            // Dosya seçici veya seçili dosya önizlemesi
                            if (_stagedFile == null)
                              OutlinedButton.icon(
                                key: const ValueKey<String>(
                                  'requirements-doc-pick-file-button',
                                ),
                                onPressed:
                                    _isPickingFile ? null : _handlePickFile,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(44),
                                  backgroundColor: BeenHereColors.background,
                                  foregroundColor: BeenHereColors.textPrimary,
                                  side: BorderSide(
                                    color: BeenHereColors.borderSubtle,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: PhosphorIcon(
                                  PhosphorIcons.paperclip(
                                    PhosphorIconsStyle.bold,
                                  ),
                                  size: 16,
                                  color: accent,
                                ),
                                label: Text(
                                  _isPickingFile
                                      ? 'Dosya açılıyor...'
                                      : 'Evrak Seç (PDF / Görsel)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              )
                            else
                              Container(
                                key: const ValueKey<String>(
                                  'requirements-doc-staged-file-card',
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: accent.withValues(
                                    alpha: isDark ? 0.12 : 0.08,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.45),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    PhosphorIcon(
                                      _stagedFile!.mimeType
                                              .toLowerCase()
                                              .contains('pdf')
                                          ? PhosphorIcons.filePdf(
                                              PhosphorIconsStyle.duotone,
                                            )
                                          : PhosphorIcons.image(
                                              PhosphorIconsStyle.duotone,
                                            ),
                                      size: 20,
                                      color: accent,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            _stagedFile!.fileName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: BeenHereColors.textPrimary,
                                            ),
                                          ),
                                          if (_formatStagedFileSize(
                                                _stagedFile!,
                                              ).isNotEmpty)
                                            Text(
                                              _formatStagedFileSize(
                                                _stagedFile!,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: BeenHereColors
                                                    .textSecondary,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    TextButton(
                                      key: const ValueKey<String>(
                                        'requirements-doc-pick-file-button',
                                      ),
                                      onPressed: _isPickingFile
                                          ? null
                                          : _handlePickFile,
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: Text(
                                        'Değiştir',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: accent,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      key: const ValueKey<String>(
                                        'requirements-doc-clear-staged-file',
                                      ),
                                      onPressed: () {
                                        HapticFeedback.lightImpact();
                                        setState(() {
                                          _stagedFile = null;
                                          _docFormError = null;
                                        });
                                      },
                                      constraints: const BoxConstraints(
                                        minWidth: 32,
                                        minHeight: 32,
                                      ),
                                      padding: EdgeInsets.zero,
                                      tooltip: 'Seçili dosyayı kaldır',
                                      icon: Icon(
                                        Icons.close_rounded,
                                        size: 17,
                                        color: BeenHereColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                            if (_docFormError != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                _docFormError!,
                                key: const ValueKey<String>(
                                  'requirements-doc-form-error',
                                ),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: dangerColor,
                                ),
                              ),
                            ],

                            const SizedBox(height: 10),

                            SizedBox(
                              height: 42,
                              child: FilledButton.icon(
                                key: const ValueKey<String>(
                                  'requirements-doc-add-button',
                                ),
                                onPressed: _handleAddDocument,
                                style: FilledButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: primaryFg,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: PhosphorIcon(
                                  PhosphorIcons.uploadSimple(
                                    PhosphorIconsStyle.bold,
                                  ),
                                  size: 16,
                                  color: primaryFg,
                                ),
                                label: const Text(
                                  'Evrak Ekle',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),

                            // Eklenen evraklar listesi
                            if (documents.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Divider(
                                height: 1,
                                color: BeenHereColors.borderSubtle,
                              ),
                              const SizedBox(height: 12),
                              for (int i = 0; i < documents.length; i++) ...[
                                _PrivateDocumentRowCard(
                                  document: documents[i],
                                  accent: accent,
                                  dangerColor: dangerColor,
                                  isDark: isDark,
                                  onPreview: () => _showDocumentPreviewDialog(
                                    context,
                                    documents[i],
                                  ),
                                  onRemove: () {
                                    HapticFeedback.lightImpact();
                                    _vm.removePrivateDocument(
                                      documents[i].localId,
                                    );
                                  },
                                ),
                                if (i < documents.length - 1)
                                  const SizedBox(height: 8),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ---------------------------------------------------------------
              // SABİT ALT NAVİGASYON ÇUBUĞU: [ ← ] [ Özeti Gör & Kaydet ]
              // ---------------------------------------------------------------
              Container(
                key: const ValueKey<String>('route-requirements-bottom-bar'),
                padding: EdgeInsets.fromLTRB(16, 8, 16, bottomPad),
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
                      message: 'Planlamaya Dön',
                      child: Material(
                        color: BeenHereColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          key: const ValueKey<String>(
                            'requirements-back-button',
                          ),
                          onTap: () {
                            HapticFeedback.lightImpact();
                            _vm.returnToDayPlanningFromRequirements();
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 54,
                            height: 46,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: BeenHereColors.borderSubtle,
                              ),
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
                          key: const ValueKey<String>(
                            'requirements-save-button',
                          ),
                          onPressed: () => _showFinalSummarySheet(context),
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: primaryFg,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Özeti Gör & Kaydet',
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
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RequirementsSectionCard extends StatelessWidget {
  const _RequirementsSectionCard({
    required this.sectionKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.child,
    this.badgeText,
  });

  final Key sectionKey;
  final PhosphorIconData icon;
  final String title;
  final String subtitle;
  final String? badgeText;
  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: sectionKey,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BeenHereColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: BeenHereColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: PhosphorIcon(icon, size: 17, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: BeenHereColors.textPrimary,
                  ),
                ),
              ),
              if (badgeText != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badgeText!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: BeenHereColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _RequirementSelectChip extends StatelessWidget {
  const _RequirementSelectChip({
    required this.chipKey,
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.accent,
    required this.isDark,
    required this.onTap,
  });

  final Key chipKey;
  final PhosphorIconData icon;
  final String label;
  final bool isSelected;
  final Color accent;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bgColor = isSelected
        ? accent.withValues(alpha: isDark ? 0.20 : 0.14)
        : BeenHereColors.background;
    final borderColor = isSelected ? accent : BeenHereColors.borderSubtle;
    final textColor = isSelected
        ? (isDark ? accent : BeenHereColors.textPrimary)
        : BeenHereColors.textPrimary;

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: chipKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: borderColor,
              width: isSelected ? 1.4 : 0.95,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PhosphorIcon(
                icon,
                size: 15,
                color: isSelected ? accent : BeenHereColors.textSecondary,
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
                    color: textColor,
                  ),
                ),
              ),
              if (isSelected) ...[
                const SizedBox(width: 5),
                Icon(Icons.check_rounded, size: 14, color: accent),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PrivateDocumentRowCard extends StatelessWidget {
  const _PrivateDocumentRowCard({
    required this.document,
    required this.accent,
    required this.dangerColor,
    required this.isDark,
    required this.onPreview,
    required this.onRemove,
  });

  final RoutePrivateDocumentItem document;
  final Color accent;
  final Color dangerColor;
  final bool isDark;
  final VoidCallback onPreview;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final subtitleParts = <String>[
      document.fileName,
      if (document.formattedFileSize.isNotEmpty) document.formattedFileSize,
    ];

    return Container(
      key: ValueKey<String>('requirements-doc-item-${document.localId}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: BeenHereColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BeenHereColors.borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: (document.isPdf
                      ? BeenHereColors.primaryCompass
                      : BeenHereColors.verifiedEmerald)
                  .withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child: document.isImage && document.localBytes != null
                ? Image.memory(
                    document.localBytes!,
                    width: 40,
                    height: 40,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => PhosphorIcon(
                      PhosphorIcons.image(PhosphorIconsStyle.duotone),
                      size: 20,
                      color: BeenHereColors.verifiedEmerald,
                    ),
                  )
                : PhosphorIcon(
                    document.isPdf
                        ? PhosphorIcons.filePdf(PhosphorIconsStyle.duotone)
                        : PhosphorIcons.image(PhosphorIconsStyle.duotone),
                    size: 20,
                    color: document.isPdf
                        ? BeenHereColors.primaryCompass
                        : BeenHereColors.verifiedEmerald,
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  document.title,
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
                  subtitleParts.join(' • '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: BeenHereColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: BeenHereColors.goldLeague.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PhosphorIcon(
                            PhosphorIcons.lockSimple(PhosphorIconsStyle.bold),
                            size: 10,
                            color: BeenHereColors.goldLeague,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'Özel',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? BeenHereColors.goldLeague
                                  : BeenHereColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (document.isSynced)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Kaydedildi',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: accent,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            key: ValueKey<String>(
              'requirements-doc-preview-${document.localId}',
            ),
            onPressed: onPreview,
            tooltip: 'Önizle',
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            padding: EdgeInsets.zero,
            icon: PhosphorIcon(
              PhosphorIcons.eye(PhosphorIconsStyle.bold),
              size: 17,
              color: accent,
            ),
          ),
          IconButton(
            key: ValueKey<String>(
              'requirements-doc-remove-${document.localId}',
            ),
            onPressed: onRemove,
            tooltip: 'Sil',
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            padding: EdgeInsets.zero,
            icon: PhosphorIcon(
              PhosphorIcons.trash(PhosphorIconsStyle.bold),
              size: 17,
              color: dangerColor,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// FİNAL ROTA ÖZETİ & TASLAK KAYDETME MODALI (3 AŞAMANIN TAM ÖZETİ)
// =============================================================================
class _RouteFinalSummarySheetContent extends StatefulWidget {
  const _RouteFinalSummarySheetContent({
    required this.viewModel,
    required this.onClose,
  });

  final RouteBuilderViewModel viewModel;
  final VoidCallback onClose;

  @override
  State<_RouteFinalSummarySheetContent> createState() =>
      _RouteFinalSummarySheetContentState();
}

class _RouteFinalSummarySheetContentState
    extends State<_RouteFinalSummarySheetContent> {
  late final TextEditingController _titleController;
  bool _didSaveSuccessfully = false;

  RouteBuilderViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    final initialTitle = _vm.draftRouteTitle.trim().isNotEmpty
        ? _vm.draftRouteTitle.trim()
        : _vm.suggestedDraftRouteTitle;
    _titleController = TextEditingController(text: initialTitle);
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _handleSaveDraft() async {
    HapticFeedback.mediumImpact();
    setState(() => _didSaveSuccessfully = false);
    final ok = await _vm.saveOrUpdateDraftRoute(
      customTitle: _titleController.text,
    );
    if (!mounted) return;
    setState(() => _didSaveSuccessfully = ok);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (ctx, _) {
        final isDark = BeenHereThemeController.instance.isDark;
        final primaryBg = isDark
            ? BeenHereColors.primaryCompass
            : BeenHereColors.verifiedEmerald;
        final primaryFg =
            isDark ? BeenHereDarkColors.background : Colors.white;
        final errorFg =
            isDark ? const Color(0xFFFF8A80) : const Color(0xFFC62828);
        final errorBg = errorFg.withValues(alpha: isDark ? 0.14 : 0.10);
        final successFg = primaryBg;
        final successBg = primaryBg.withValues(alpha: isDark ? 0.16 : 0.12);

        final isDaily = _vm.planningMode == RoutePlanningMode.daily;
        final hasFixed = _vm.hasFixedDateRangeForPlanning;
        final unassignedCount = _vm.unassignedPoolPlaces.length;
        final totalDuration = isDaily
            ? _vm.totalAssignedPlanDurationMinutes
            : _vm.totalSelectedPlacesDurationMinutes;
        final flexiblePlaces = _vm.flexibleOrderedPlaces;
        final isRemote = _vm.isSwipeDeckRemoteEnabled;
        final isSaving = _vm.isSavingDraftPlan || _vm.isSyncingPrivateDocuments;
        final errorMessage = _vm.draftSyncErrorMessage;
        final hasSavedDraft = _vm.activeDraftRouteId != null;

        final String dateSummaryText;
        if (!isDaily) {
          dateSummaryText =
              'Esnek akış • ${flexiblePlaces.length} seçili mekan';
        } else if (hasFixed &&
            _vm.planStartDate != null &&
            _vm.planEndDate != null) {
          dateSummaryText =
              '${RouteBuilderViewModel.formatDotDate(_vm.planStartDate!)} – ${RouteBuilderViewModel.formatDotDate(_vm.planEndDate!)} • ${_vm.planDaysCount} Gün';
        } else {
          dateSummaryText = '${_vm.planDaysCount} Gün (Esnek Tarih)';
        }

        final viewInsetsBottom = MediaQuery.viewInsetsOf(ctx).bottom;
        final viewportHeight = MediaQuery.sizeOf(ctx).height;
        final maxSheetHeight = (viewportHeight - viewInsetsBottom)
            .clamp(240.0, viewportHeight * 0.88);

        return Padding(
          padding: EdgeInsets.only(bottom: viewInsetsBottom),
          child: SafeArea(
            key: const ValueKey<String>('route-final-summary-sheet'),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxSheetHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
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
                          child: Text(
                            'Rota Planı Özeti',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: BeenHereColors.textPrimary,
                            ),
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
                    const SizedBox(height: 6),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 1. Rota Başlığı
                            Text(
                              'Rota Başlığı',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: BeenHereColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              key: const ValueKey<String>(
                                'route-final-summary-title-field',
                              ),
                              controller: _titleController,
                              enabled: !isSaving,
                              maxLength: 100,
                              textInputAction: TextInputAction.done,
                              onChanged: _vm.updateDraftRouteTitle,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: BeenHereColors.textPrimary,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                counterText: '',
                                hintText: _vm.suggestedDraftRouteTitle,
                                hintStyle: TextStyle(
                                  fontSize: 13,
                                  color: BeenHereColors.textSecondary
                                      .withValues(alpha: 0.7),
                                ),
                                filled: true,
                                fillColor: BeenHereColors.background,
                                prefixIcon: Padding(
                                  padding: const EdgeInsets.all(11),
                                  child: PhosphorIcon(
                                    PhosphorIcons.compass(
                                      PhosphorIconsStyle.duotone,
                                    ),
                                    size: 18,
                                    color: primaryBg,
                                  ),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 11,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: BeenHereColors.borderSubtle,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: BeenHereColors.borderSubtle,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: primaryBg,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 10),

                            // 2. Seyahat Parametreleri (Başlangıç, Tarih, Bütçe, Kişi)
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: BeenHereColors.background,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: BeenHereColors.borderSubtle,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _FinalSummaryInfoRow(
                                    icon: PhosphorIcons.airplaneTakeoff(
                                      PhosphorIconsStyle.duotone,
                                    ),
                                    label: 'Başlangıç',
                                    value: _vm.hasDepartureLocation
                                        ? _vm.departureLocationLabel
                                        : 'Belirtilmedi',
                                    accent: primaryBg,
                                  ),
                                  const SizedBox(height: 6),
                                  _FinalSummaryInfoRow(
                                    icon: PhosphorIcons.calendarBlank(
                                      PhosphorIconsStyle.duotone,
                                    ),
                                    label: 'Tarih',
                                    value: _vm.compactDateSummaryLabel,
                                    accent: primaryBg,
                                  ),
                                  const SizedBox(height: 6),
                                  _FinalSummaryInfoRow(
                                    icon: PhosphorIcons.coins(
                                      PhosphorIconsStyle.duotone,
                                    ),
                                    label: 'Bütçe',
                                    value: _vm.compactBudgetSummaryLabel,
                                    accent: primaryBg,
                                  ),
                                  const SizedBox(height: 6),
                                  _FinalSummaryInfoRow(
                                    icon: PhosphorIcons.usersThree(
                                      PhosphorIconsStyle.duotone,
                                    ),
                                    label: 'Kişi Sayısı',
                                    value: _vm.compactTravelersSummaryLabel,
                                    accent: primaryBg,
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 10),

                            // 3. Gereksinimler Özeti (Konaklama, Ulaşım, Kişisel Evraklar)
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: BeenHereColors.background,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: BeenHereColors.borderSubtle,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _FinalSummaryInfoRow(
                                    icon: PhosphorIcons.bed(
                                      PhosphorIconsStyle.duotone,
                                    ),
                                    label: 'Konaklama',
                                    value: _vm.selectedAccommodationSummaryLabel,
                                    accent: primaryBg,
                                  ),
                                  const SizedBox(height: 6),
                                  _FinalSummaryInfoRow(
                                    icon: PhosphorIcons.car(
                                      PhosphorIconsStyle.duotone,
                                    ),
                                    label: 'Ulaşım',
                                    value: _vm.selectedTransportSummaryLabel,
                                    accent: primaryBg,
                                  ),
                                  const SizedBox(height: 6),
                                  _FinalSummaryInfoRow(
                                    icon: PhosphorIcons.lockKey(
                                      PhosphorIconsStyle.duotone,
                                    ),
                                    label: 'Evraklar',
                                    value:
                                        '🔒 ${_vm.privateDocuments.length} Kişisel Evrak',
                                    accent: BeenHereColors.goldLeague,
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 10),

                            // 4. Planlama Özeti
                            Container(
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
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              primaryBg.withValues(alpha: 0.16),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          _vm.planningMode.labelTr,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: primaryBg,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          dateSummaryText,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.right,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: BeenHereColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 6,
                                    children: [
                                      _FinalSummaryStatChip(
                                        icon: PhosphorIcons.mapPin(
                                          PhosphorIconsStyle.duotone,
                                        ),
                                        label: isDaily
                                            ? '${_vm.totalAssignedPlanPlacesCount} Atanmış • $unassignedCount Havuzda'
                                            : '${flexiblePlaces.length} Mekan',
                                        accent: primaryBg,
                                      ),
                                      _FinalSummaryStatChip(
                                        icon: PhosphorIcons.clock(
                                          PhosphorIconsStyle.duotone,
                                        ),
                                        label:
                                            'Toplam ${RouteBuilderViewModel.formatDurationTr(totalDuration)}',
                                        accent: primaryBg,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            if (isDaily && unassignedCount > 0) ...[
                              const SizedBox(height: 10),
                              Container(
                                key: const ValueKey<String>(
                                  'day-planning-summary-exif-note',
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: primaryBg.withValues(
                                    alpha: isDark ? 0.12 : 0.08,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: primaryBg.withValues(alpha: 0.32),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 1),
                                      child: PhosphorIcon(
                                        PhosphorIcons.camera(
                                          PhosphorIconsStyle.duotone,
                                        ),
                                        size: 16,
                                        color: primaryBg,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Havuzdaki $unassignedCount mekan taslakta açıkta (day_number = null) saklanır; seyahat sonrası fotoğraf EXIF eşleşmesinde otomatik günlere atanabilir.',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          height: 1.35,
                                          fontWeight: FontWeight.w600,
                                          color: BeenHereColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            const SizedBox(height: 10),

                            if (isDaily)
                              ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: _vm.planDaysCount,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, dayIdx) {
                                  final places = _vm.placesForPlanDay(dayIdx);
                                  final duration =
                                      _vm.durationMinutesForPlanDay(dayIdx);
                                  final dayDate = hasFixed
                                      ? _vm.dateForPlanDay(dayIdx)
                                      : null;
                                  return Container(
                                    padding: const EdgeInsets.all(11),
                                    decoration: BoxDecoration(
                                      color: BeenHereColors.background,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: BeenHereColors.borderSubtle,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                dayDate != null
                                                    ? 'Gün ${dayIdx + 1} • ${RouteBuilderViewModel.formatDotDateWithWeekday(dayDate)}'
                                                    : 'Gün ${dayIdx + 1}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: BeenHereColors
                                                      .textPrimary,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              places.isEmpty
                                                  ? 'Boş'
                                                  : RouteBuilderViewModel
                                                      .formatDurationTr(
                                                      duration,
                                                    ),
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: primaryBg,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          places.isEmpty
                                              ? 'Bu güne henüz mekan atanmadı.'
                                              : places
                                                  .map((p) => p.name)
                                                  .join(' • '),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: BeenHereColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              )
                            else if (flexiblePlaces.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                child: Text(
                                  'Henüz mekan seçmediniz.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: BeenHereColors.textSecondary,
                                  ),
                                ),
                              )
                            else
                              ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: flexiblePlaces.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, idx) {
                                  final place = flexiblePlaces[idx];
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 9,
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
                                        Text(
                                          '${idx + 1}.',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            color: primaryBg,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            place.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: BeenHereColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          RouteBuilderViewModel
                                              .formatDurationTr(
                                            place.estimatedDurationMinutes,
                                          ),
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: BeenHereColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (isRemote &&
                        _didSaveSuccessfully &&
                        errorMessage == null &&
                        !isSaving) ...[
                      const SizedBox(height: 10),
                      Container(
                        key: const ValueKey<String>(
                          'route-final-summary-save-success',
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: successBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: successFg.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          children: [
                            PhosphorIcon(
                              PhosphorIcons.checkCircle(
                                PhosphorIconsStyle.duotone,
                              ),
                              size: 18,
                              color: successFg,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Taslak rota veritabanına kaydedildi',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: BeenHereColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (isRemote && errorMessage != null && !isSaving) ...[
                      const SizedBox(height: 10),
                      Container(
                        key: const ValueKey<String>(
                          'route-final-summary-save-error',
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: errorBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: errorFg.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          children: [
                            PhosphorIcon(
                              PhosphorIcons.warningCircle(
                                PhosphorIconsStyle.duotone,
                              ),
                              size: 18,
                              color: errorFg,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                errorMessage,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: errorFg,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 46,
                      child: FilledButton(
                        key: const ValueKey<String>(
                          'route-final-summary-confirm-button',
                        ),
                        onPressed: isRemote
                            ? (isSaving ? null : _handleSaveDraft)
                            : widget.onClose,
                        style: FilledButton.styleFrom(
                          backgroundColor: primaryBg,
                          foregroundColor: primaryFg,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: isRemote && isSaving
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: primaryFg,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'Kaydediliyor...',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              )
                            : Text(
                                !isRemote
                                    ? 'Planı Onayla'
                                    : (hasSavedDraft
                                        ? 'Taslağı Güncelle'
                                        : 'Taslak Olarak Kaydet'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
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

class _FinalSummaryInfoRow extends StatelessWidget {
  const _FinalSummaryInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  final PhosphorIconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        PhosphorIcon(icon, size: 15, color: accent),
        const SizedBox(width: 7),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: BeenHereColors.textSecondary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: BeenHereColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _FinalSummaryStatChip extends StatelessWidget {
  const _FinalSummaryStatChip({
    required this.icon,
    required this.label,
    required this.accent,
  });

  final PhosphorIconData icon;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PhosphorIcon(icon, size: 14, color: accent),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: BeenHereColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
