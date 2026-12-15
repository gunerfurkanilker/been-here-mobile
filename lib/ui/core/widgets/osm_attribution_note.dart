import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/been_here_theme.dart';

/// Harici bir sayfayı (OSM telif sayfası, Commons dosya sayfası) tarayıcıda açar.
Future<void> openAttributionLink(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    // Tarayıcı açılamazsa sessizce geç; atıf metni zaten görünür.
  }
}

/// OpenStreetMap verisi için ODbL atfı: "Mekan verisi © OpenStreetMap
/// katkıcıları". Dokununca openstreetmap.org/copyright açılır.
class OsmAttributionNote extends StatelessWidget {
  const OsmAttributionNote({super.key, this.textAlign = TextAlign.start});

  static const String label = 'Mekan verisi © OpenStreetMap katkıcıları';
  static const String copyrightUrl = 'https://www.openstreetmap.org/copyright';

  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      label: label,
      child: InkWell(
        key: const ValueKey<String>('osm-attribution'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => openAttributionLink(copyrightUrl),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            label,
            textAlign: textAlign,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: BeenHereColors.textSecondary,
              decoration: TextDecoration.underline,
              decorationColor: BeenHereColors.textSecondary.withValues(
                alpha: 0.5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
