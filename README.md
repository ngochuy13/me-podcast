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
| Tài khoản | Đồng bộ nhiều máy, thống kê thư viện, sao lưu / phục hồi |
| Tải xuống | Hàng đợi đang tải + danh sách đã tải kèm dung lượng |

- **Trang chủ** — lưới kênh (bìa, tác giả, số tập), hero carousel thu gọn khi
  cuộn, kéo-refresh, cuộn vô hạn.
- **Tìm kiếm** — gợi ý theo lịch sử tìm, xoá từng từ khoá (gõ nhầm một lần thì
  không phải dọn sạch cả lịch sử).
- **Chi tiết kênh** — header kênh + danh sách tập, **Phát tất cả**, tải từng tập.
- **Player toàn màn hình** — bìa lớn, thanh seek, **lùi 15s**, tập sau, tốc độ
  1x–2x; bố cục hai cột trên màn rộng.
- **Mini-player** — thanh dưới nổi khi đang phát, play/pause + progress, nút
  đóng, bấm để mở player. Sống xuyên mọi màn hình.
- **Nghe nền & điều khiển ngoài app** — khoá màn hình hay chuyển sang app khác
  thì tiếng vẫn chạy; thông báo Android / màn hình khoá iOS có **lùi 15s –
  play/pause – tiến 30s – tập kế** kèm thanh tua, và nút trên tai nghe /
  Bluetooth cũng ăn. Mọi nút ngoài đó chạy qua đúng hàm mà nút trong app chạy,
  nên chỗ nghe dở vẫn được ghi vào thư viện.
- **Tự chuyển tập**, **nhớ vị trí phát** (resume lần mở sau) & **nhớ tốc độ**.
- **Tải offline** — hàng đợi có tiến độ theo phần trăm (không phải vòng xoay vô
  định), huỷ giữa chừng, danh sách đã tải hiện **tổng dung lượng** ngay ở tiêu
  đề mục — người mở tab này thường vì máy hết chỗ.
- **Thư viện** — lưu kênh / lưu tập, "Đang nghe dở", thống kê **tổng thời gian
  nghe** và **số tập đã nghe xong**.
- **Ẩn tập khỏi "Nghe tiếp"** — mở thử một tập rồi bỏ thì vuốt trái cho nó
  rời danh sách — **ẩn chứ không xoá**, vị trí nghe dở còn nguyên, nghe lại là
  tự hiện ra (thống kê tổng thời gian nghe vẫn tính đủ). Thanh "Đang ẩn N
  tập" + **Xem** luôn còn đó để lấy lại, snackbar có **Hoàn tác**. Trạng thái ẩn **đồng bộ giữa các máy** theo dấu thời gian riêng của nó, tách khỏi dấu tiến độ: máy A nghe thêm còn máy B giấu thì giữ **cả hai** việc, và bỏ ẩn ở máy này không bị gói cũ của máy kia ẩn lại.
- **Sao lưu & phục hồi** — xuất/nhập JSON toàn bộ thư viện + tiến độ.
- **Đồng bộ nhiều máy** — bật ở một máy để lấy **mã đồng bộ 20 ký tự**, gõ lại
  mã đó ở máy khác là chung thư viện, chung chỗ nghe dở. Không có backend riêng:
  dữ liệu **mã hoá AES-256-GCM** bằng chính mã đó rồi mới nằm trên Firestore —
  mất mã là không ai đọc được, kể cả chỗ lưu. Cài đặt riêng từng máy (nguồn, tốc
  độ phát) **không** bị máy kia đè.
- **Chấm "N tập mới"** — kênh đã lưu tự dò định kỳ, có tập mới thì hiện số ngay
  trên thẻ; mở kênh ra là mốc "đã thấy" nhảy lên, không báo lại.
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
│   ├── player/
│   │   ├── audio_player_controller.dart  # Singleton phát audio (não)
│   │   └── podcast_audio_handler.dart    # Cầu nối audio_service ↔ hệ điều hành
│   ├── download/download_service.dart        # Hàng đợi tải offline
│   ├── library/library_store.dart            # Thư viện + lịch sử nghe
│   ├── sync/                                 # Đồng bộ Firestore (mã hoá)
│   ├── firebase_auth_rest.dart               # Đăng nhập ẩn danh (REST)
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

`PodcastAudioHandler` (trên [audio_service](https://pub.dev/packages/audio_service))
là **cầu nối ra hệ điều hành**, không phải một máy phát thứ hai: nó cầm đúng
instance `AudioPlayer` mà controller đang dùng, nên trạng thái trong app và trên
khay thông báo không thể lệch nhau. Lệnh từ ngoài (nút khay, tai nghe) được
**chuyển tiếp về controller** qua callback chứ không gọi thẳng máy phát — chỉ
controller mới biết tập kế trong queue và mới ghi được tiến độ vào thư viện.

Nền tảng không có khay điều khiển (Windows, Linux, web) thì `create()` trả về
handler trần: app phát bình thường, chỉ là không vẽ gì ra ngoài.

### Đồng bộ nhiều máy

Không dựng backend: Firestore REST làm hộp thư, đăng nhập **ẩn danh** qua
Identity Toolkit REST. Mã đồng bộ 20 ký tự (Crockford base32, 100 bit) là **danh
tính duy nhất** — băm hai lần với hai vùng khác nhau ra `docId` (đi trong URL) và
khoá AES-256 (không bao giờ rời máy), nên biết docId cũng không suy ra được khoá.
Vùng băm mang tiền tố riêng của app (`mepodcast.`), vậy nên cùng một mã ở Mê Phim
hay Mê Truyện Chữ vẫn ra document hoàn toàn khác.

Một lượt luôn là **kéo → trộn → đẩy**, dựa trên đúng bộ trộn của luồng sao lưu
file. Trộn "chỉ tiến, không lùi" và lặp lại bao nhiêu lần cũng cho cùng kết quả
nên không cần transaction hay khoá. Đẩy có **vân tay dữ liệu** chặn lượt ghi
thừa, và mỗi lần ghi thư viện chỉ *hẹn* đẩy sau 25 giây — nghe liên tục hàng chục
tập không đốt hết hạn mức ghi mỗi ngày.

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
flutter test        # 102 test
```

Bao phủ: parser RSS, `LibraryStore` (tiến độ, tổng thời gian nghe, số tập đã
xong), chấm "tập mới", lịch sử tìm kiếm, sao lưu/phục hồi, ẩn/hiện nguồn (không
tự nhốt mình vào danh sách rỗng, Hoàn tác lấy lại được), và **đồng bộ hai máy**
chạy trên Firestore giả: mã sai một ký tự là mở không ra, gói bay lên mạng không
lộ tên kênh, máy nghe xa hơn không bị dữ liệu cũ kéo lùi, token hết hạn thì tự
làm mới, và không có gì đổi thì không tốn lượt ghi.

Lớp phát audio không có test đơn vị — nó cần plugin nền tảng thật, nên được kiểm
bằng tay trên máy thật (khoá màn hình, bấm nút tai nghe, gạt bỏ thông báo).
