# 🎙️ Mê Podcast

Ứng dụng **nghe podcast** viết bằng **Flutter** — nguồn RSS chuẩn, nghe offline,
thư viện cá nhân. Fork & tái mục đích từ [me-truyen-chu](../me-truyen-chu), giữ
nguyên kiến trúc nguồn-dữ-liệu tách lớp và **cùng một hệ thiết kế** (glass card,
skeleton theo hình thật, empty/error state luôn có lối đi tiếp).

## ✨ Tính năng

App gồm **5 tab**, `NavigationRail` trên màn rộng và thanh dưới trên điện thoại:

| Tab | Nội dung |
|-----|----------|
| Mới | Lưới kênh podcast + hero carousel + tìm kiếm |
| Đang nghe | Nghe dở, tiến độ từng tập, tìm trong danh sách |
| Nguồn | Chọn, ẩn & xem tình trạng nguồn RSS |
| Tài khoản | Thống kê thư viện, sao lưu / phục hồi |
| Tải xuống | Hàng đợi đang tải + danh sách đã tải kèm dung lượng |

- **Trang chủ** — lưới kênh (bìa, tác giả, số tập), hero carousel thu gọn khi
  cuộn, kéo-refresh, cuộn vô hạn.
- **Tìm kiếm** — gợi ý theo lịch sử tìm, xoá từng từ khoá (gõ nhầm một lần thì
  không phải dọn sạch cả lịch sử).
- **Chi tiết kênh** — header kênh + danh sách tập, **Phát tất cả**, tải từng tập.
- **Player toàn màn hình** — bìa lớn, thanh seek, **lùi 15s**, tập sau, tốc độ
  1x–2x; bố cục hai cột trên màn rộng.
- **Mini-player** — thanh dưới nổi khi đang phát, play/pause + progress, bấm để
  mở player. Sống xuyên mọi màn hình.
- **Tự chuyển tập**, **nhớ vị trí phát** (resume lần mở sau) & **nhớ tốc độ**.
- **Tải offline** — hàng đợi có tiến độ theo phần trăm (không phải vòng xoay vô
  định), huỷ giữa chừng, danh sách đã tải hiện **tổng dung lượng** ngay ở tiêu
  đề mục — người mở tab này thường vì máy hết chỗ.
- **Thư viện** — lưu kênh / lưu tập, "Đang nghe dở", thống kê **tổng thời gian
  nghe** và **số tập đã nghe xong**.
- **Sao lưu & phục hồi** — xuất/nhập JSON toàn bộ thư viện + tiến độ.
- **Nguồn RSS chuẩn** + feed demo nhúng sẵn — app luôn chạy được kể cả
  offline/lỗi CORS.
- **Ẩn nguồn đã chết** — feed ngừng cập nhật thì bấm nút mắt ở tab Nguồn cho nó
  rời danh sách; thanh "Đang ẩn N nguồn" + **Xem** luôn còn đó để hiện lại, và
  **không bao giờ ẩn được nguồn đang dùng**. Danh sách đã ẩn **đi theo file sao
  lưu kể cả khi không lấy cài đặt** (feed chết là chết ở mọi máy) và trộn theo
  dấu thời gian riêng của từng nguồn: hai máy giấu hai feed khác nhau thì giữ cả
  hai, còn giấu/hiện cùng một feed thì bên ra tay sau thắng — bỏ ẩn ở máy này
  không bị file cũ của máy kia ẩn lại.

## 📱 Giao diện & mobile

Cùng bộ token và cùng luật bố cục với `me-truyen-chu`:

- **Token tập trung** — `theme/tokens.dart` giữ `AppPalette` / `AppSpace` /
  `AppControl` / `AppMotion`; không có màu hay khoảng cách "chế" rải trong page.
- **Responsive thật** — `Breakpoints` (720 / 1080) + `ContentWidth`; lề rộng hơn
  trên desktop, danh sách/lưới đổi số cột theo bề rộng **nội dung** chứ không
  theo bề rộng màn.
- **Skeleton theo đúng hình** của nội dung sắp hiện, không phải spinner giữa
  màn — dữ liệu về thì không có cú nhảy bố cục.
- **Empty & error luôn có lối ra** — mọi màn "chưa có gì" đều kèm một nút đưa
  người dùng đi tiếp (ví dụ thư viện rỗng → "Tìm kênh để nghe"), mọi lỗi đều có
  "Thử lại". Không có ngõ cụt.
- **Accessibility** — thẻ và ô tải gộp thành **một nhãn** cho trình đọc màn
  hình, thanh tiến độ có giá trị thật.

## 🧱 Kiến trúc

```
lib/
├── models/                       # Podcast, Episode, Category
├── services/
│   ├── podcast_backend.dart          # Hợp đồng nguồn (UI chỉ gọi cái này)
│   ├── podcast/
│   │   ├── podcast_source.dart       # Khai báo 1 nguồn
│   │   ├── podcast_capabilities.dart # Nguồn không hỗ trợ gì thì tắt cờ
│   │   ├── source_registry.dart      # Danh sách nguồn
│   │   └── sources/                  # rss_backend / rss_parser / catalog
│   ├── player/audio_player_controller.dart   # Singleton phát audio
│   ├── download/download_service.dart        # Hàng đợi tải offline
│   ├── library/library_store.dart            # Thư viện + lịch sử nghe
│   ├── backup.dart                           # Xuất / nhập JSON
│   └── prefs.dart                            # SharedPreferences
├── pages/                        # home, detail, player, listening, search,
│                                 # source, account/, download/
├── widgets/                      # mini_player, glass_card, skeleton,
│                                 # status_views, pill_choice, section_header…
└── theme/                        # tokens.dart + app_theme.dart
```

### Thêm nguồn podcast mới

Khai một `PodcastSource` + client cài `PodcastBackend`, rồi thêm vào
`SourceRegistry.all`. Tính năng nào nguồn không có → tắt cờ trong
`PodcastCapabilities`. **UI không cần sửa gì.**

### Player

`AudioPlayerController` dùng [just_audio](https://pub.dev/packages/just_audio) —
một singleton `ChangeNotifier` sống xuyên các màn, để mini-player và màn player
dùng chung đúng một trạng thái. Gồm:

- Serialize lệnh phát bằng **request-token** — loại race khi bấm nhanh nhiều tập
- Queue + tự-advance khi hết tập
- Resume vị trí lưu qua `Prefs`

## 🚀 Chạy

```bash
flutter pub get
flutter run -d windows        # hoặc chrome / macos / android…
```

Nguồn demo nhúng sẵn dùng file audio công khai nên phát được ngay, không cần
cấu hình gì.

## ✅ Chất lượng

```bash
dart format lib/ test/
flutter analyze     # 0 issue
flutter test        # 42 test
```

Bao phủ: parser RSS, `LibraryStore` (tiến độ, tổng thời gian nghe, số tập đã
xong), lịch sử tìm kiếm, sao lưu/phục hồi, ẩn/hiện nguồn (không tự nhốt mình vào
danh sách rỗng, Hoàn tác lấy lại được).
