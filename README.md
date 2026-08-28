# 🎙️ Mê Podcast

Ứng dụng **nghe podcast audio** — fork & tái mục đích từ [me-truyen-chu](https://github.com/me-truyen-chu) (app đọc chữ), chuyển sang nghe podcast với kiến trúc nguồn-dữ-liệu tách lớp giống hệt.

## ✨ Tính năng hiện tại

- **Trang chủ** — lưới các kênh podcast (bìa, tác giả, số tập), kéo-refresh
- **Trang chi tiết** — header kênh + danh sách tập, nút **Phát tất cả** (chạy liền mạch cả danh sách)
- **Player toàn màn hình** — bìa lớn, thanh seek, play/pause, **lùi 15s**, **tập sau**, chỉnh tốc độ 1x–2x
- **Mini-player** — thanh dưới cùng nổi khi đang phát, có play/pause + progress, bấm để mở player
- **Tự chuyển tập** khi hết bài
- **Nhớ vị trí phát** (resume lần mở sau) & **nhớ tốc độ** phát
- **Nguồn RSS chuẩn** + feed demo nhúng sẵn — app luôn chạy được kể cả offline/lỗi CORS

## 🧱 Kiến trúc

Mượn đúng mô hình "nguồn dữ liệu tách lớp" của me-truyen-chu:

```
lib/
├── models/                  # Podcast, Episode, Category
├── services/
│   ├── podcast_backend.dart      # Facade mà UI gọi
│   ├── podcast/                  # Đăng ký nguồn
│   │   ├── podcast_source.dart       # Khai báo 1 nguồn
│   │   ├── source_registry.dart      # Danh sách nguồn
│   │   └── sources/
│   │       ├── rss_source.dart       # Nguồn RSS
│   │       ├── rss_backend.dart      # Client nguồn RSS
│   │       ├── rss_parser.dart       # Parse RSS 2.0 + itunes: ns
│   │       └── rss_feed_catalog.dart # Kênh demo nhúng sẵn
│   ├── player/
│   │   └── audio_player_controller.dart  # Singleton phát audio
│   └── prefs.dart            # Tuỳ chọn người dùng (SharedPreferences)
├── pages/                    # home_page, detail_page, player_page
├── widgets/                  # mini_player, glass_card, app_logo
└── theme/                    # Theme "Grid" (tokens + app_theme)
```

### Thêm nguồn podcast mới
Tương tự me-phim/mamphim — khai một `PodcastSource` + client cài `PodcastBackend`, rồi thêm vào `SourceRegistry.all`. UI không cần sửa gì.

### Player
`AudioPlayerController` dùng [just_audio](https://pub.dev/packages/just_audio) — một singleton `ChangeNotifier` sống xuyên các màn hình, để mini-player và màn player dùng chung đúng một trạng thái. Gồm:
- Serialize lệnh phát bằng **request-token** — loại race khi bấm nhanh nhiều tập
- Queue + tự-advance khi hết tập
- Resume vị trí lưu qua `Prefs`

## 🚀 Chạy

```bash
flutter pub get
flutter run -d chrome        # web (khuyến nghị cho demo nhanh)
# hoặc:
flutter build web && python3 -m http.server 8723 --directory build/web
# mở http://localhost:8723
```

Nguồn demo nhúng sẵn dùng file audio công khai của SoundHelix nên phát được ngay, không cần cấu hình gì.

## ✅ Chất lượng

```bash
flutter analyze   # 0 lỗi
flutter test      # RSS parser tests
```

Thiết kế theo triết lý **Glass / Grid UI** (bình tĩnh, phẳng, hairline + shadow mềm), token màu tập trung trong `theme/tokens.dart`.
