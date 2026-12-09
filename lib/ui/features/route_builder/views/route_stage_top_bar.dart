import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/been_here_theme.dart';

/// Rota oluşturma aşamalarının üst satırı. Uygulamanın üst barı bu süreçte
/// gizli olduğu için onun yerini alır: [ ← ]  Aşama başlığı  [ Sonraki adım → ]
class RouteStageTopBar extends StatelessWidget {
  const RouteStageTopBar({
    super.key,
    required this.title,
    required this.backTooltip,
    required this.backButtonKey,
    required this.onBack,
    required this.nextLabel,
    required this.nextButtonKey,
    required this.onNext,
  });

  final String title;
  final String backTooltip;
  final Key backButtonKey;
  final VoidCallback onBack;
  final String nextLabel;
  final Key nextButtonKey;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final isDark = BeenHereThemeController.instance.isDark;
    final primaryBg =
        isDark ? BeenHereColors.primaryCompass : BeenHereColors.verifiedEmerald;
    final primaryFg = isDark ? BeenHereDarkColors.background : Colors.white;

    return Container(
      key: const ValueKey<String>('route-stage-top-bar'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: BeenHereColors.background,
        border: Border(
          bottom: BorderSide(
            color: BeenHereColors.borderSubtle.withValues(alpha: 0.55),
            width: 0.9,
          ),
        ),
      ),
      child: Row(
        children: [
          Tooltip(
            message: backTooltip,
            child: Material(
              color: BeenHereColors.surface,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                key: backButtonKey,
                onTap: onBack,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 44,
                  height: 40,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: BeenHereColors.borderSubtle),
                  ),
                  alignment: Alignment.center,
                  child: PhosphorIcon(
                    PhosphorIcons.arrowLeft(PhosphorIconsStyle.bold),
                    size: 19,
                    color: BeenHereColors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            // Dar ekranda başlık kesilmek yerine hafifçe küçülür.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
              title,
              key: const ValueKey<String>('route-stage-top-bar-title'),
              maxLines: 1,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: BeenHereColors.textPrimary,
              ),
            ),
            ),
          ),
          const SizedBox(width: 12),
          // Düğme etiketine göre boyutlanır; dar ekranda en fazla satırın
          // yarısını alır, kalan yeri başlık kullanır.
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.5,
            ),
            child: SizedBox(
              height: 40,
              child: FilledButton(
                key: nextButtonKey,
                onPressed: onNext,
                style: FilledButton.styleFrom(
                  backgroundColor: primaryBg,
                  foregroundColor: primaryFg,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        nextLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    PhosphorIcon(
                      PhosphorIcons.arrowRight(PhosphorIconsStyle.bold),
                      size: 15,
                      color: primaryFg,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
