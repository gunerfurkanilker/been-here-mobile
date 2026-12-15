import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/been_here_theme.dart';

/// Harita uygulamaları: yalnızca koordinat ile açılır (Google Places verisine
/// bağlı değildir; mekan adı, adres veya place_id gönderilmez).
enum MapApp { google, apple, yandex }

class MapLinks {
  MapLinks._();

  static String appLabel(MapApp app) => switch (app) {
    MapApp.google => 'Google Haritalar',
    MapApp.apple => 'Apple Haritalar',
    MapApp.yandex => 'Yandex Haritalar',
  };

  static String _coord(double value) => value.toStringAsFixed(6);

  /// Konumu haritada gösteren bağlantı.
  static Uri location(MapApp app, double lat, double lng) {
    final ll = '${_coord(lat)},${_coord(lng)}';
    return switch (app) {
      MapApp.google => Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': ll,
      }),
      MapApp.apple => Uri.https('maps.apple.com', '/', {'ll': ll, 'q': ll}),
      // Yandex `pt` parametresi boylam,enlem sırasıyla bekler.
      MapApp.yandex => Uri.https('yandex.com.tr', '/maps/', {
        'pt': '${_coord(lng)},${_coord(lat)}',
        'z': '16',
        'l': 'map',
      }),
    };
  }

  /// Kullanıcının bulunduğu yerden koordinata yol tarifi.
  static Uri directions(MapApp app, double lat, double lng) {
    final ll = '${_coord(lat)},${_coord(lng)}';
    return switch (app) {
      MapApp.google => Uri.https('www.google.com', '/maps/dir/', {
        'api': '1',
        'destination': ll,
      }),
      MapApp.apple => Uri.https('maps.apple.com', '/', {'daddr': ll}),
      // Başlangıç boş bırakılınca Yandex mevcut konumu kullanır.
      MapApp.yandex => Uri.https('yandex.com.tr', '/maps/', {
        'rtext': '~$ll',
        'rtt': 'auto',
      }),
    };
  }
}

/// "Haritada Gör" için uygulama seçici: her uygulamada konumu göster veya
/// yol tarifi al.
Future<void> showMapAppPickerSheet(
  BuildContext context, {
  required double latitude,
  required double longitude,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: BeenHereColors.surfaceContainerHigh,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => MapAppPickerSheet(
      latitude: latitude,
      longitude: longitude,
    ),
  );
}

class MapAppPickerSheet extends StatelessWidget {
  const MapAppPickerSheet({
    super.key,
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;

  Future<void> _open(BuildContext context, Uri uri) async {
    HapticFeedback.selectionClick();
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (navigator.canPop()) navigator.pop();
    if (!opened) {
      messenger?.showSnackBar(
        const SnackBar(content: Text('Harita açılamadı.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      key: const ValueKey<String>('map-app-picker-sheet'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Haritada Aç',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: BeenHereColors.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}',
              style: TextStyle(
                fontSize: 12.5,
                color: BeenHereColors.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 12),
            for (final app in MapApp.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    PhosphorIcon(
                      PhosphorIcons.mapTrifold(PhosphorIconsStyle.duotone),
                      size: 20,
                      color: BeenHereColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        MapLinks.appLabel(app),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: BeenHereColors.onSurface,
                        ),
                      ),
                    ),
                    _ActionPill(
                      key: ValueKey<String>('map-app-${app.name}-location'),
                      label: 'Konum',
                      onTap: () => _open(
                        context,
                        MapLinks.location(app, latitude, longitude),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _ActionPill(
                      key: ValueKey<String>('map-app-${app.name}-directions'),
                      label: 'Yol Tarifi',
                      filled: true,
                      onTap: () => _open(
                        context,
                        MapLinks.directions(app, latitude, longitude),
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

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    super.key,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? BeenHereColors.primary : BeenHereColors.surface,
      shape: StadiumBorder(
        side: BorderSide(
          color: filled ? BeenHereColors.primary : BeenHereColors.outlineVariant,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: filled
                  ? BeenHereColors.onPrimary
                  : BeenHereColors.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
