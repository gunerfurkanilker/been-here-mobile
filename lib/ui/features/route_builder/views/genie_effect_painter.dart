import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Sürükleme ve damlacık emilme animasyonları sırasında `setState()` tetiklemeden
/// 60fps `ValueNotifier` üzerinden yayınlanan hafif durum anlık görüntüsü.
@immutable
class GenieDragSnapshot {
  const GenieDragSnapshot({
    required this.progress,
    required this.direction,
    this.isAnimatingSwipeOut = false,
    this.isAnimatingSnapBack = false,
  });

  static const GenieDragSnapshot idle = GenieDragSnapshot(
    progress: 0.0,
    direction: 0,
  );

  /// Aktif bükülme/damlacık ilerlemesi (`0.0` dinlenme .. `1.0` desteye tam emilim).
  final double progress;

  /// Aktif yön (`+1` sağ orta seçili deste, `-1` sol orta seçilmemiş deste, `0` yok).
  final int direction;

  /// Eşik üstü bırakma sonrası hedef desteye emilme animasyonu sürüyor mu?
  final bool isAnimatingSwipeOut;

  /// Eşik altı bırakma sonrası tam ekrana geri açılma animasyonu sürüyor mu?
  final bool isAnimatingSnapBack;

  /// Kart şu anda sürükleniyor veya animasyon altında mı?
  bool get isSwiping =>
      progress > 0.001 || isAnimatingSwipeOut || isAnimatingSnapBack;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GenieDragSnapshot &&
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

/// Genie / damlacık akışı sırasında tek bir yatay sütunun (`u ∈ [0, 1]`)
/// ekrandaki x konumu ile üst/alt y sınırlarını temsil eder.
class GenieColumnBounds {
  const GenieColumnBounds({
    required this.x,
    required this.yTop,
    required this.yBottom,
  });

  final double x;
  final double yTop;
  final double yBottom;

  double get height => yBottom - yTop;
}

/// Saf GPU hızlandırmalı yatay damlacık (teardrop) & Genie emilme geometrisi.
///
/// Kartı sağa çekildiğinde sivri ucu sağ ortadaki seçilmiş mekan destesine
/// (`(W, H/2)`), sola çekildiğinde sivri ucu sol ortadaki seçilmemiş mekan
/// destesine (`(0, H/2)`) bakan yumuşak bir su damlası (damlacık) formuna
/// dönüştürür ve hedef `42x42` mini deste kutusuna akıtır.
class GenieEffectGeometry {
  const GenieEffectGeometry._();

  /// Kenar boşluğu (`Padding(left/right: 14)` ile birebir uyumlu).
  static const double dockEdgeInset = 14.0;

  /// Hedef mini kart boyutu (`_SideEdgeCounterButton.miniCardSize` ile uyumlu).
  static const double dockSize = 42.0;

  /// Kontur örnekleme sütun sayısı.
  static const int contourColumns = 32;

  /// Kartın tam yatay damlacık (teardrop) formuna ulaştığı ilerleme eşiği.
  static const double dropletMorphEndProgress = 0.55;

  /// Klasik Hermite smoothstep (`3t² - 2t³`).
  static double smoothstep(double value) {
    final double t = value.clamp(0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }

  /// Emilme / çekilme fazı için yumuşak ease-in-out eğrisi.
  static double easeInOut(double value) {
    final double t = value.clamp(0.0, 1.0);
    return Curves.easeInOut.transform(t);
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  /// Verilen `progress` için damlacık dönüşüm faktörü (`d ∈ [0.0, 1.0]`).
  ///
  /// `p = 0.0` iken `0.0` (tam dikdörtgen), `p >= 0.55` iken `1.0` (tam damlacık
  /// formu; son emilme fazında da damlacık formunu korur).
  static double dropletMorphFactor(double progress) {
    return smoothstep(progress.clamp(0.0, 1.0) / dropletMorphEndProgress);
  }

  /// Damlacığın sivri ucundaki yarı yüksekliği (`H/2 * (1 - d)`) döndürür.
  ///
  /// `p = 0.0` iken `H / 2` (düz kenar), `p >= 0.55` iken `0.0` (tam sivri uç).
  static double computeDropletTipHalfHeight(Size size, double progress) {
    final double d = dropletMorphFactor(progress);
    return size.height * 0.5 * (1.0 - d);
  }

  /// Belirli bir `progress` (`[0.0, 1.0]`), `direction` (`+1` sağ / `-1` sol)
  /// ve normalize yatay sütun koordinatı `u ∈ [0.0, 1.0]` için
  /// yatay Genie sütun sınırlarını hesaplar.
  static GenieColumnBounds computeColumnBounds({
    required Size size,
    required double progress,
    required int direction,
    required double u,
  }) {
    final double w = size.width;
    final double h = size.height;
    final double p = progress.clamp(0.0, 1.0);
    final double clampedU = u.clamp(0.0, 1.0);

    if (p <= 0.0 || direction == 0) {
      return GenieColumnBounds(
        x: w * clampedU,
        yTop: 0.0,
        yBottom: h,
      );
    }

    // Faz 1: Huni / S-eğrisi daralma (p ∈ [0.0, 0.45])
    final double pinchPhase = smoothstep(p / 0.45);
    // Faz 2: Emilme / Deste içine çekilme (p ∈ [0.08, 1.0])
    final double slidePhase = easeInOut((p - 0.08) / 0.92);

    // s = 0 arka kenar, s = 1 hedef desteye giden ön kenar
    final double s = direction > 0 ? clampedU : (1.0 - clampedU);
    final double span = math.max(1.0, w - dockEdgeInset);

    final double x;
    final double t;
    if (direction > 0) {
      final double xLead = _lerp(w, w - dockEdgeInset, pinchPhase);
      final double xTrail = _lerp(0.0, w - dockEdgeInset - dockSize, slidePhase);
      x = _lerp(xTrail, xLead, s);
      t = (x / span).clamp(0.0, 1.0);
    } else {
      final double xLead = _lerp(0.0, dockEdgeInset, pinchPhase);
      final double xTrail = _lerp(w, dockEdgeInset + dockSize, slidePhase);
      x = _lerp(xTrail, xLead, s);
      t = ((w - x) / span).clamp(0.0, 1.0);
    }

    // Kosinüs S-eğrisi
    final double sCurve =
        (1.0 - math.cos(math.pi * math.pow(t, 1.25).toDouble())) * 0.5;
    final double endFloor = smoothstep((p - 0.75) / 0.25);
    final double effectivePinch =
        math.max(sCurve * pinchPhase, endFloor).clamp(0.0, 1.0);

    final double halfDock = dockSize * 0.5;
    final double targetY = h * 0.5;
    final double yTop = _lerp(0.0, targetY - halfDock, effectivePinch);
    final double yBottom = _lerp(h, targetY + halfDock, effectivePinch);

    return GenieColumnBounds(
      x: x,
      yTop: yTop,
      yBottom: yBottom,
    );
  }

  /// Genie siluetinin kapalı kıvrımlı dış kontur yolunu (`Path`) oluşturur.
  static Path buildContourPath({
    required Size size,
    required double progress,
    required int direction,
    int columns = contourColumns,
  }) {
    final Path path = Path();
    if (size.isEmpty) return path;

    final int cols = math.max(2, columns);
    final List<GenieColumnBounds> samples = List<GenieColumnBounds>.generate(
      cols + 1,
      (int i) => computeColumnBounds(
        size: size,
        progress: progress,
        direction: direction,
        u: i / cols,
      ),
      growable: false,
    );

    path.moveTo(samples.first.x, samples.first.yTop);
    for (int i = 1; i <= cols; i++) {
      path.lineTo(samples[i].x, samples[i].yTop);
    }
    for (int i = cols; i >= 0; i--) {
      path.lineTo(samples[i].x, samples[i].yBottom);
    }
    path.close();
    return path;
  }

  /// Saf GPU kompozitöründe 60fps çalışan hafif 3D perspektif + hedef `42x42`
  /// mini deste emilme dönüşüm matrisini (`Matrix4`) üretir.
  ///
  /// Damlacık formunun okunaklı ve zarif kalması için kartı aşırı bozmayan
  /// hafif bir derinlik perspektifi (`±0.16 rad`) ile pürüzsüz `scale + translate`
  /// uygulayarak kartı sağ/sol ortadaki `42x42` mini deste kutusuna akıtır.
  static Matrix4 buildTransformMatrix({
    required Size size,
    required double progress,
    required int direction,
  }) {
    final double p = progress.clamp(0.0, 1.0);
    if (p <= 0.0001 || direction == 0 || size.isEmpty) {
      return Matrix4.identity();
    }

    final double w = size.width;
    final double h = size.height;
    final int dir = direction > 0 ? 1 : -1;

    final double pinchPhase = smoothstep(p / 0.45);
    final double slidePhase = easeInOut((p - 0.08) / 0.92);
    final double endFloor = smoothstep((p - 0.75) / 0.25);

    final double xLead;
    final double xTrail;
    if (dir > 0) {
      xLead = _lerp(w, w - dockEdgeInset, pinchPhase);
      xTrail = _lerp(0.0, w - dockEdgeInset - dockSize, slidePhase);
    } else {
      xLead = _lerp(0.0, dockEdgeInset, pinchPhase);
      xTrail = _lerp(w, dockEdgeInset + dockSize, slidePhase);
    }

    final double minX = math.min(xLead, xTrail);
    final double maxX = math.max(xLead, xTrail);
    final double targetCenterX = (minX + maxX) * 0.5;
    final double targetCenterY = h * 0.5;

    final double minScaleX = (dockSize / w).clamp(0.02, 1.0);
    final double minScaleY = (dockSize / h).clamp(0.02, 1.0);
    final double scaleX = ((maxX - minX) / w).clamp(minScaleX, 1.0);
    final double verticalShrink = math.pow(slidePhase, 1.25).toDouble();
    final double scaleY = _lerp(1.0, minScaleY, verticalShrink);

    // Damlacık siluetini bozmadan zarif derinlik hissi veren hafif 3D perspektif
    final double funnelBell = pinchPhase * (1.0 - endFloor);
    final double rotateYAngle = -dir * 0.16 * funnelBell;

    final Matrix4 toCenter = Matrix4.translationValues(-w * 0.5, -h * 0.5, 0.0);
    final Matrix4 rotation = Matrix4.rotationY(rotateYAngle);
    final Matrix4 perspective = Matrix4.identity()..setEntry(3, 2, 0.0011);
    final Matrix4 scale = Matrix4.diagonal3Values(scaleX, scaleY, 1.0);
    final Matrix4 toTarget = Matrix4.translationValues(
      targetCenterX,
      targetCenterY,
      0.0,
    );

    return toTarget * scale * perspective * rotation * toCenter;
  }

  /// Kartın yerel `[0..W] x [0..H]` koordinatlarında yalnızca 4 kübik Bezier
  /// (`cubicTo`) ile ultra hafif yatay **su damlası (damlacık)** kesim yolunu üretir.
  ///
  /// - `p = 0.0` (`d = 0.0`): Tam dikdörtgen.
  /// - `p >= 0.55` (`d = 1.0`): Tam yatay damlacık formu (son emilme fazında da korunur):
  ///   - **Sağa çekim (`direction > 0`):** Sol taraf yuvarlak damlacık gövdesi,
  ///     sağ taraf sağ ortada sivri uç `(W, H / 2)`.
  ///   - **Sola çekim (`direction < 0`):** Sağ taraf yuvarlak damlacık gövdesi,
  ///     sol taraf sol ortada sivri uç `(0, H / 2)`.
  /// - Sıfır `MaskFilter.blur`, sıfır `saveLayer` — GPU `ClipPath` ile 60fps çalışır.
  static Path buildSmoothGenieClipPath({
    required Size size,
    required double progress,
    required int direction,
  }) {
    final double w = size.width;
    final double h = size.height;
    final Path path = Path();
    if (size.isEmpty) return path;

    final double p = progress.clamp(0.0, 1.0);
    if (p <= 0.001 || direction == 0) {
      path.addRect(Rect.fromLTWH(0.0, 0.0, w, h));
      return path;
    }

    final double d = dropletMorphFactor(p);
    final double cy = h * 0.5;
    final double padY = h * 0.06 * d;
    final double crownX = w * 0.36 * d;
    final double tipHalfH = computeDropletTipHalfHeight(size, p);
    final double tipTopY = cy - tipHalfH;
    final double tipBottomY = cy + tipHalfH;

    // Sol yuvarlak gövde (belly) üst yay kontrol noktaları (d=0 -> düz sol kenar)
    final double bellyC1Y = _lerp(cy * 0.5, cy - (cy - padY) * 0.58, d);
    final double bellyC2X = _lerp(0.0, crownX * 0.44, d);

    // Sağ sivri uca daralan üst damlacık eğrisi kontrol noktaları (d=0 -> düz üst kenar)
    final double taperC1X = _lerp(w * 0.33, crownX + (w - crownX) * 0.42, d);
    final double taperC2X = _lerp(w * 0.67, w * 0.78, d);
    final double taperC2Y = _lerp(0.0, cy - (cy - padY) * 0.26, d);

    if (direction > 0) {
      // Sağa çekim: sol yuvarlak damlacık gövdesi -> sağ ortada sivri uç (W, H/2)
      path
        ..moveTo(0.0, cy)
        ..cubicTo(0.0, bellyC1Y, bellyC2X, padY, crownX, padY)
        ..cubicTo(taperC1X, padY, taperC2X, taperC2Y, w, tipTopY);
      if (tipHalfH > 0.01) {
        path.lineTo(w, tipBottomY);
      }
      path
        ..cubicTo(
          taperC2X,
          h - taperC2Y,
          taperC1X,
          h - padY,
          crownX,
          h - padY,
        )
        ..cubicTo(bellyC2X, h - padY, 0.0, h - bellyC1Y, 0.0, cy)
        ..close();
    } else {
      // Sola çekim: yatay aynalı (x -> W - x), sağ yuvarlak gövde -> sol ortada sivri uç (0, H/2)
      final double mxCrown = w - crownX;
      final double mxBellyC2 = w - bellyC2X;
      final double mxTaperC1 = w - taperC1X;
      final double mxTaperC2 = w - taperC2X;

      path
        ..moveTo(w, cy)
        ..cubicTo(w, bellyC1Y, mxBellyC2, padY, mxCrown, padY)
        ..cubicTo(mxTaperC1, padY, mxTaperC2, taperC2Y, 0.0, tipTopY);
      if (tipHalfH > 0.01) {
        path.lineTo(0.0, tipBottomY);
      }
      path
        ..cubicTo(
          mxTaperC2,
          h - taperC2Y,
          mxTaperC1,
          h - padY,
          mxCrown,
          h - padY,
        )
        ..cubicTo(mxBellyC2, h - padY, w, h - bellyC1Y, w, cy)
        ..close();
    }

    return path;
  }

  /// Verilen yöne göre sağ orta / sol orta `42x42` hedef mini deste kutusu.
  static Rect targetDockRect(Size size, int direction) {
    final double halfDock = dockSize * 0.5;
    final double top = size.height * 0.5 - halfDock;
    if (direction >= 0) {
      return Rect.fromLTWH(
        size.width - dockEdgeInset - dockSize,
        top,
        dockSize,
        dockSize,
      );
    }
    return Rect.fromLTWH(dockEdgeInset, top, dockSize, dockSize);
  }
}

/// Kartı sağa veya sola çekildikçe yumuşakça yatay su damlası (damlacık)
/// formuna kesen ultra hafif 4-Bezier `CustomClipper`.
class GenieFunnelClipper extends CustomClipper<Path> {
  const GenieFunnelClipper({
    required this.progress,
    required this.direction,
  });

  final double progress;
  final int direction;

  @override
  Path getClip(Size size) {
    return GenieEffectGeometry.buildSmoothGenieClipPath(
      size: size,
      progress: progress,
      direction: direction,
    );
  }

  @override
  bool shouldReclip(covariant GenieFunnelClipper oldClipper) {
    return oldClipper.progress != progress ||
        oldClipper.direction != direction;
  }
}
