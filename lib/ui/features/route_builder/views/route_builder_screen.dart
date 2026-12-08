import 'dart:async';

import 'package:flutter/material.dart';

import '../view_models/route_builder_view_model.dart';
import 'route_swipe_deck_screen.dart';

export 'route_parameters_selectors.dart';

/// Been Here Rota Oluşturma ana giriş ekranı.
///
/// Kullanıcı "Rota Oluştur" sekmesine geldiğinde doğrudan tam ekran
/// **Swipe & Pick Mekan Seçimi** (`RouteSwipeDeckScreen`) açılır.
/// Konum, Tarih, Bütçe, Ziyaretçi ve Kaynak ayarları sol üstteki birleşik
/// başlıktan açılan 5 sekmeli **Rota Ayarları** çekmecesi üzerinden yönetilir.
class RouteBuilderScreen extends StatefulWidget {
  const RouteBuilderScreen({
    super.key,
    required this.viewModel,
    this.deckStyle = RouteSwipeDeckStyle.helm,
  });

  final RouteBuilderViewModel viewModel;

  /// Keşif destesi görünümü (varsayılan: yeni dümenli tasarım).
  final RouteSwipeDeckStyle deckStyle;

  @override
  State<RouteBuilderScreen> createState() => _RouteBuilderScreenState();
}

class _RouteBuilderScreenState extends State<RouteBuilderScreen> {
  @override
  void initState() {
    super.initState();
    _scheduleInitialRemoteSwipeDeckLoad();
  }

  @override
  void didUpdateWidget(covariant RouteBuilderScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      _scheduleInitialRemoteSwipeDeckLoad();
    }
  }

  void _scheduleInitialRemoteSwipeDeckLoad() {
    final vm = widget.viewModel;
    if (!vm.isSwipeDeckRemoteEnabled ||
        !vm.hasSelectedCityForDeck ||
        vm.hasLoadedRemoteSwipeDeck ||
        vm.isLoadingSwipeDeck) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final currentVm = widget.viewModel;
      if (currentVm.isSwipeDeckRemoteEnabled &&
          currentVm.hasSelectedCityForDeck &&
          !currentVm.hasLoadedRemoteSwipeDeck &&
          !currentVm.isLoadingSwipeDeck) {
        unawaited(currentVm.loadSwipeDeckPlaces());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return RouteSwipeDeckScreen(
      key: const ValueKey<String>('route-builder-swipe-deck-flow'),
      viewModel: widget.viewModel,
      deckStyle: widget.deckStyle,
    );
  }
}
