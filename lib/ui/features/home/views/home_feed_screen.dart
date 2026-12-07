import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/been_here_theme.dart';
import '../../../core/widgets/geography_tree_filter_bar.dart';
import '../view_models/home_feed_view_model.dart';
import 'route_detail_screen.dart';
import 'showcase_route_feed_card.dart';

class HomeFeedScreen extends StatefulWidget {
  const HomeFeedScreen({
    super.key,
    required this.viewModel,
  });

  final HomeFeedViewModel viewModel;

  @override
  State<HomeFeedScreen> createState() => _HomeFeedScreenState();
}

class _HomeFeedScreenState extends State<HomeFeedScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _scheduleInitialLoadIfNeeded();
  }

  @override
  void didUpdateWidget(covariant HomeFeedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      _scheduleInitialLoadIfNeeded();
    }
  }

  void _scheduleInitialLoadIfNeeded() {
    final vm = widget.viewModel;
    if (vm.isRemoteBackendEnabled &&
        !vm.hasCompletedInitialLoad &&
        !vm.isLoadingFeed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final currentVm = widget.viewModel;
        if (currentVm.isRemoteBackendEnabled &&
            !currentVm.hasCompletedInitialLoad &&
            !currentVm.isLoadingFeed) {
          currentVm.loadInitialFeed();
        }
      });
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.maxScrollExtent <= 0) return;

    final vm = widget.viewModel;
    if (pos.pixels >= pos.maxScrollExtent - 240.0 &&
        vm.hasMoreFeedRoutes &&
        !vm.isLoadingMoreFeed &&
        !vm.isLoadingFeed) {
      vm.loadMoreFeedRoutes();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;

    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final routes = viewModel.feedRoutes;
        final isInitialLoading = viewModel.isRemoteBackendEnabled &&
            viewModel.isLoadingFeed &&
            routes.isEmpty;
        final hasInitialError = viewModel.isRemoteBackendEnabled &&
            viewModel.feedErrorMessage != null &&
            routes.isEmpty;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. ORTAK ARAMA ÇUBUĞU, BÜTÇE FİLTRESİ & FİLTRE HAPLARI
            GeographyTreeFilterBar(
              filterModel: viewModel,
              resultCountLabelBuilder: () =>
                  '${viewModel.geographyFilteredRoutesCount} Rota',
              searchHintText: 'Ülke, konum veya şehir ismi ile ara...',
              showNearbyButton: false,
              showBudgetFilter: true,
              showTreeDrawerButton: false,
              searchBarKey: const ValueKey<String>('home_routes_search_bar_tap'),
              budgetButtonKey:
                  const ValueKey<String>('home_routes_budget_filter_btn'),
            ),

            const SizedBox(height: 8),

            // 2. DİKEY SCROLL ROTA AKIŞI (10'lu sonsuz sayfalama; altta boşluk kalmaz)
            Expanded(
              child: isInitialLoading
                  ? Center(
                      key: const ValueKey<String>('home-feed-loading-indicator'),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 30,
                              height: 30,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.8,
                                color: BeenHereColors.primaryCompass,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Rotalar yükleniyor...',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: BeenHereColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : hasInitialError
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.cloud_off_rounded,
                                  size: 44,
                                  color: BeenHereColors.textSecondary,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  viewModel.feedErrorMessage!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: BeenHereColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                FilledButton.icon(
                                  key: const ValueKey<String>(
                                    'home-feed-retry-button',
                                  ),
                                  onPressed: viewModel.refreshFeed,
                                  icon: const Icon(
                                    Icons.refresh_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Tekrar Dene'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : routes.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.map_outlined,
                                      size: 48,
                                      color: BeenHereColors.textSecondary,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Seçilen bölge/şehir filtresinde henüz yayınlanmış rota bulunmuyor.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: BeenHereColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    OutlinedButton.icon(
                                      onPressed: viewModel.resetToGlobal,
                                      icon: const Icon(
                                        Icons.public_rounded,
                                        size: 17,
                                      ),
                                      label: const Text(
                                        'Tüm Dünya Rotalarını Göster',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ScrollConfiguration(
                              behavior: ScrollConfiguration.of(context).copyWith(
                                dragDevices: const {
                                  PointerDeviceKind.touch,
                                  PointerDeviceKind.mouse,
                                  PointerDeviceKind.trackpad,
                                },
                              ),
                              child: ListView.builder(
                                key: const PageStorageKey<String>(
                                  'home-feed-routes-list',
                                ),
                                controller: _scrollController,
                                physics: const BouncingScrollPhysics(
                                  parent: AlwaysScrollableScrollPhysics(),
                                ),
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  2,
                                  16,
                                  0,
                                ),
                                itemCount: routes.length +
                                    (viewModel.isLoadingMoreFeed ? 1 : 0),
                                itemBuilder: (context, index) {
                                  if (index == routes.length) {
                                    return Padding(
                                      key: const ValueKey<String>(
                                        'home-feed-loading-more-indicator',
                                      ),
                                      padding: const EdgeInsets.fromLTRB(
                                        0,
                                        12,
                                        0,
                                        96,
                                      ),
                                      child: Center(
                                        child: SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color:
                                                BeenHereColors.primaryCompass,
                                          ),
                                        ),
                                      ),
                                    );
                                  }

                                  final route = routes[index];
                                  final isLastRoute =
                                      index == routes.length - 1;

                                  return Column(
                                    key: ValueKey<String>(
                                      'feed-item-${route.id}',
                                    ),
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      // Sabit yüksekliğe sahip rota kartı (Asla sıkışmaz, alttaki kart hemen peşinden gelir)
                                      SizedBox(
                                        height: 452,
                                        child: ShowcaseRouteFeedCard(
                                          route: route,
                                          onTapCard: () {
                                            Navigator.of(context).push(
                                              MaterialPageRoute<void>(
                                                builder: (_) =>
                                                    RouteDetailScreen(
                                                  route: route,
                                                  viewModel: viewModel,
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                      if (!isLastRoute)
                                        const SizedBox(height: 16)
                                      else if (!viewModel.isLoadingMoreFeed)
                                        const SizedBox(height: 92),
                                    ],
                                  );
                                },
                              ),
                            ),
            ),
          ],
        );
      },
    );
  }
}
