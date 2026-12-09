import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Sürükleme ve kapı açılma animasyonları sırasında `setState()` tetiklemeden
/// 60fps `ValueNotifier` üzerinden yayınlanan hafif durum anlık görüntüsü.
@immutable
class SwipeDragSnapshot {
  const SwipeDragSnapshot({
    required this.progress,
    required this.direction,
    this.isAnimatingSwipeOut = false,
    this.isAnimatingSnapBack = false,
  });

  static const SwipeDragSnapshot idle = SwipeDragSnapshot(
    progress: 0.0,
    direction: 0,
  );

  /// Kapı açılma ilerlemesi (`0.0` dinlenme .. `1.0` kart menteşe kenarında tam açık).
  final double progress;

  /// Aktif yön (`+1` sağ orta seçili deste, `-1` sol orta seçilmemiş deste, `0` yok).
  final int direction;

  /// Eşik üstü bırakma sonrası kapının tam açılma animasyonu sürüyor mu?
  final bool isAnimatingSwipeOut;

  /// Eşik altı bırakma sonrası kapının geri kapanma animasyonu sürüyor mu?
  final bool isAnimatingSnapBack;

  /// Kart şu anda sürükleniyor veya animasyon altında mı?
  bool get isSwiping =>
      progress > 0.001 || isAnimatingSwipeOut || isAnimatingSnapBack;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SwipeDragSnapshot &&
        other.progress == progress &&
        other.direction == direction &&
        other.isAnimatingSwipeOut == isAnimatingSwipeOut &&
        other.isAnimatingSnapBack == isAnimatingSnapBack;
  }

  @override
  int get hashCode => Object.hash(
    progress,
    direction,
    isAnimatingSwipeOut,
    isAnimatingSnapBack,
  );
}

/// Kartı kaydırma yönüne doğru menteşeli bir kapı gibi açan dönüşüm geometrisi.
///
/// Kart bükülmez ya da kırpılmaz; yalnızca düz bir panel olarak döner:
/// - **Sağa kaydırma (`direction > 0`):** Menteşe sağ kenarda; sol kenar
///   geriye doğru savrularak kart sağ kenara katlanır.
/// - **Sola kaydırma (`direction < 0`):** Menteşe sol kenarda; sağ kenar
///   geriye doğru savrularak kart sol kenara katlanır.
class DoorSwingGeometry {
  const DoorSwingGeometry._();

  /// `progress = 1.0` iken ulaşılan açılma açısı (kart kenardan görünür hale gelir).
  static const double maxSwingAngle = math.pi / 2;

  /// Kapı derinliği için hafif perspektif katsayısı.
  static const double perspective = 0.0011;

  /// Verilen ilerleme ve yön için Y ekseni etrafında dönme açısı (radyan).
  static double swingAngle({required double progress, required int direction}) {
    if (direction == 0) return 0.0;
    final double p = progress.clamp(0.0, 1.0);
    return (direction > 0 ? 1.0 : -1.0) * maxSwingAngle * p;
  }

  /// Kartın yerel koordinatlarında menteşe noktası (kaydırılan yöndeki kenarın ortası).
  static Offset hingeFor(Size size, int direction) {
    return Offset(direction > 0 ? size.width : 0.0, size.height * 0.5);
  }

  /// `Alignment.topLeft` ile kullanılacak kapı açılma dönüşüm matrisi.
  static Matrix4 buildTransformMatrix({
    required Size size,
    required double progress,
    required int direction,
  }) {
    final double angle = swingAngle(progress: progress, direction: direction);
    if (angle.abs() <= 0.0001 || size.isEmpty) {
      return Matrix4.identity();
    }
    final Offset hinge = hingeFor(size, direction);
    final Matrix4 toHinge = Matrix4.translationValues(
      -hinge.dx,
      -hinge.dy,
      0.0,
    );
    final Matrix4 rotation = Matrix4.rotationY(angle);
    final Matrix4 depth = Matrix4.identity()..setEntry(3, 2, perspective);
    final Matrix4 back = Matrix4.translationValues(hinge.dx, hinge.dy, 0.0);
    return back * depth * rotation * toHinge;
  }
}

/// Aktif mekan kartını kaydırma yönüne doğru kapı gibi açan widget.
class DoorSwingCard extends StatelessWidget {
  const DoorSwingCard({
    super.key,
    required this.size,
    required this.progress,
    required this.direction,
    required this.child,
  });

  final Size size;
  final double progress;
  final int direction;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Transform(
      key: const ValueKey<String>('swipe-deck-door-transform'),
      alignment: Alignment.topLeft,
      transform: DoorSwingGeometry.buildTransformMatrix(
        size: size,
        progress: progress,
        direction: direction,
      ),
      child: child,
    );
  }
}
