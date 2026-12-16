# Been Here Mobile: dosya haritası

Flutter uygulaması (`http` paketi, ChangeNotifier tabanlı view model'ler). Backend: `gunerfurkanilker/been-here-backend`. UX akışları ve manifesto `docs/` altında (Türkçe), tasarım ekran görüntüleri `docs/screenshots/`.

> **Kural:** Ekran, widget, servis, model ya da test dosyası ekleyen, taşıyan veya silen her değişiklik bu dosyayı da aynı PR içinde güncellemelidir.

## Giriş ve kabuk
- `lib/main.dart`: `BeenHereApp`, servis/store/view model kurulumu, alt sekme gövdeleri (Ligler ve Profil şimdilik `_PhaseOnePreviewPlaceholder`).
- `lib/ui/core/view_models/navigation_shell_view_model.dart`: `BeenHereNavTab` (home, leaderboards, compassRouteBuilder, placeSearch, profile).
- `lib/ui/core/widgets/been_here_shell_scaffold.dart`: üst bar, cam alt navigasyon, tema değiştirme butonu.

## Ekranlar (`lib/ui/features/`)
| Ekran | View | View model |
|---|---|---|
| Ana sayfa (rota akışı) | `home/views/home_feed_screen.dart`, kart: `home/views/showcase_route_feed_card.dart` | `home/view_models/home_feed_view_model.dart` |
| Rota detayı | `home/views/route_detail_screen.dart` (ana sayfa ve mekan aramadan açılır) | |
| Mekan arama | `search/views/place_search_screen.dart` (bayrak/liste sheet) | `search/view_models/place_search_view_model.dart` |
| Mekan kartları | `search/views/place_discovery_card.dart`, `search/views/place_discovery_compact_card.dart` | |
| Rota oluşturma (pusula sekmesi) | `route_builder/views/route_builder_screen.dart` → `route_swipe_deck_screen.dart` | `route_builder/view_models/route_builder_view_model.dart` (çok büyük, `RouteCreationStage`, `RouteWizardStep`) |

### Rota oluşturma aşamaları (`lib/ui/features/route_builder/views/`)
`route_swipe_deck_screen.dart`, `RouteCreationStage` değerine göre aşamayı seçer:
- `modeSelection`: aynı dosyada `_RouteModeSelectionStageView`. `privateToursRedirect`: `_PrivateToursRedirectStageView`.
- `swipeDeck`: aynı dosyada `_RouteSwipeDeckStageView` (deste, yükleme/hata/boş durumları, rota ayarları sheet'i, `_DecisionVeil` animasyonu).
  - Kartın ön/arka yüzü, üst bar, kategori ve batch overlay: `discovery_deck_faces.dart` (`DiscoveryDeckTopBar`, `DiscoveryDeckFrontFace`, `DiscoveryDeckBackFace`, `DiscoveryDeckCategoryOverlay`, `DiscoveryDeckBatchOverlay` (seçimler, kart arkasında)).
  - Mekan detay bölümleri (başlık, istatistik, fotoğraf, adres, açılış saatleri): `place_detail_sheet_sections.dart`; veri: `lib/domain/models/place_detail_info.dart`.
  - Konum filtresi gövdesi: `route_parameters_selectors.dart` (`RouteLocationsSelectorBody`).
  - Ön yüzün sağ üstündeki büyüteç / bayrak butonları kartı çevirir; arka yüzde mekan detayı yerine `discovery_deck_back_lists.dart` açılır (`DiscoveryDeckSearchFace`: tür hapları, Keşif Listesi / Arama Sonuçları grupları; `DiscoveryDeckFlaggedFace`: Keşif Listelerin, liste hapları, `GET /routes/discovery-deck/flagged`). Üstteki mini kartlar da "Seçimleriniz"i (`DiscoveryDeckBatchOverlay`) arka yüzde açar; arka yüz açıkken `DiscoveryDeckTopBar` başlık gösterir (Arama / Kaydedilenler / Seçimleriniz).
- `dayPlanning`: `route_day_planning_view.dart`; tarih ve bütçe sheet'leri `route_date_selector_step.dart`, `route_budget_selector_step.dart`.
- `requirements`: `route_requirements_view.dart` (konaklama, ulaşım, evraklar, son özet sheet'i).
- Aşama üst barı (planlama ve gereksinimler): `route_stage_top_bar.dart`.

## Ortak widget'lar ve filtreler (`lib/ui/core/`)
- `widgets/geography_tree_filter_bar.dart`: ana sayfa ve mekan aramadaki ortak arama çubuğu + filtre hapları; tam ekran panel `widgets/been_here_search_panel.dart`.
- `filters/been_here_search_filter_controller.dart`: bu ikisinin view model sözleşmesi (interface); `filters/geography_tree_filter_mixin.dart` ortak uygulaması.
- `widgets/glowing_live_tracker_button.dart`: kabuktaki canlı takip butonu.
- `widgets/osm_attribution_note.dart`: "Mekan verisi © OpenStreetMap katkıcıları" atfı (`OsmAttributionNote`, kart arka yüzü ve mekan arama listesinin sonu) + `openAttributionLink`.
- `widgets/map_app_picker_sheet.dart`: "Haritada Gör" sheet'i; yalnızca koordinatla Google / Apple / Yandex Haritalar'da konum veya yol tarifi açar (`MapLinks`).

## Tema, renk, ikon, font
- `lib/ui/core/theme/been_here_theme.dart`: sabit paletler `BeenHereDarkColors`, `BeenHereLightColors`, `BeenHereBrandColors`; koda **`BeenHereColors.<rol>`** ile eriş (temaya göre dinamik, Material 3 rol isimlerini tercih et). `BeenHereThemeController.instance` açık/koyu modu tutar; `BeenHereTheme.lightTheme/darkTheme`.
- Font: Poppins (`assets/fonts/`, `BeenHereTheme.fontFamily`).
- İkonlar: ağırlıklı olarak Phosphor (`PhosphorIcons.<ad>(PhosphorIconsStyle.duotone|fill|...)`), yerel paket `packages/phosphor_flutter/`. Bazı yerlerde Material `Icons.*` de var.
- Görseller: `assets/images/`.

## Veri katmanı (`lib/data/`, `lib/domain/`)
- `data/services/been_here_api_client.dart`: HTTP istemcisi ve `BeenHereApiConfig` (`--dart-define=BEEN_HERE_API_URL`, `BEEN_HERE_AUTH_TOKEN`; Android emülatörde `10.0.2.2:3000`).
- **Google Places kaldırıldı:** "Google Haritalar'da Ara" kartları, deste Google araması ve Google alanları (`google_place_id`, `is_from_google_fallback`, `can_fetch_from_google`) koddan çıktı; backend'de de karşılığı yok. Mekan verisi OSM'den gelir (`source: osm`): açılış saatleri `opening_hours.periods` + `utc_offset_minutes`, Commons fotoğraflarında `media_gallery` yazar/lisans (`PlaceGalleryPhoto.creditLabel`, kapakta `place-detail-photo-credit`). Boş mekan alanları `PlaceDataLabels` (`place_detail_info.dart`) ile "Veri yok" / "Tanımsız mekan" / "Konum tanımsız" / "Fotoğraf yok" yazar, gizlenmez.
- Backend modül başına servisler: `places_api_service.dart`, `routes_api_service.dart`, `geography_api_service.dart`, `media_api_service.dart`.
- Store'lar (önbellek + durum): `data/stores/places_store.dart`, `data/stores/geography_store.dart`.
- Statik yedek veri: `data/repositories/static_home_routes_repository.dart`, `static_place_discovery_repository.dart`.
- Modeller (`domain/models/`): `route_feed_models.dart` (akış, rota detayı), `place_discovery_models.dart` (mekan arama), `route_builder_deck_models.dart` (deste, konaklama/ulaşım), `place_detail_info.dart`, `geography_models.dart`, `json_parsing_utils.dart`.

## Testler (`test/`)
Dosya adı, konuyu söyler: ör. `place_detail_sheet_test.dart`, `discovery_deck_top_bar_test.dart`, `route_builder_widget_test.dart`, `discovery_deck_flagged_places_test.dart`, `manual_place_search_test.dart` (deste elle arama, "Daha fazla sonuç gör"), `osm_place_attribution_test.dart`, `home_feed_remote_test.dart`, `been_here_api_client_test.dart`, `theme_toggle_widget_test.dart`. Çalıştırma: `flutter test`, `flutter analyze`.
