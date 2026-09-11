# Sources Registry — CHANGELOG

## 2026-09-04
- **itunes-search** — mới, healthy. Search podcast VN 200, không cần key (surface được vnexpress, have a sip, vietnam innovators, vov, khang thuong...). Provider directory đầu tiên.
- **vnexpress-rss** — mới, healthy. 6+ feed thật 200. Dedupe theo nhà đài (1 entity).
- **fyyd** — mới, untested (endpoint không respond trong lần test).
- CÒN THIẾU: vẫn chưa đủ 10 nguồn. Candidate chưa verify: VOV anchor.fm, Spiderum/Vietcetera (503 lần test), Podcast Index (cần key). Backend app vẫn fallback feed demo — chưa nối feed thật (cần MODE=implement).

## 2026-09-04 (lượt 2)
- **chandlernguyen-dialogue** — mới, healthy. Feed 200 + XML. Kênh tin AI tiếng Việt riêng.
- **nguoiviet-waves** — mới, healthy. Feed 200 + XML. Tin người Việt toàn cầu.
- toi-ke (VnExpress) verify 200 — dedupe vào `vnexpress-rss` (cùng nhà đài). Còn thiếu ~4 nữa.

## 2026-09-04 (lượt 3)
- **vov** — mới healthy. Feed VOV Thời sự 200 (7746 item). Dedupe các kênh VOV theo nhà đài.
- **vietnamnet** — mới healthy. Báo lớn, feed 200.
- **noxmag** — mới healthy. 337 item.
- **vietnam-innovators** — mới healthy. Brand Vietcetera, 168 item.
- Đạt **10 nguồn** (4 healthy cũ + 3 public + itunes-search + ...). Backend app vẫn fallback feed demo — nối feed thật là MODE=implement.

## 2026-09-04 (lượt 3, tiếp)
- **have-a-sip** — mới healthy (255 item). **khang-thuong** — mới healthy (32 item). Show độc lập.
- Đạt **10 healthy** (mục tiêu ≥10). Backend app vẫn fallback demo — chờ MODE=implement để nối feed thật.

## 2026-09-04 (MODE=implement — nối feed thật vào app)
- **rss-source** — đổi `degraded` → `healthy`. Thay hết `example.invalid` bằng feed thật đã probe trong `RssFeedCatalog` (9 kênh: vnexpress, chandlernguyen, nguoiviet, vov, vietnamnet, noxmag, vietnam-innovators, have-a-sip, khang-thuong). `demoFeed` chỉ còn là fallback offline. `RssBackend` thêm tham số `client` (test) + phương thức `channelPodcast` (parse không mạng).
- **itunes-search** — đã vào app thành provider directory: `itunes_backend.dart` + `itunes_parser.dart` + `itunes_catalog.dart` + `itunes_source.dart` (id `itunes-search`). Search qua `itunes.apple.com/search`; kênh VN nổi bật nối sẵn `collectionId` → feed RSS thật. `capabilities: search+detail` (không categories — API không trả danh mục tĩnh; không fetchMore — search một trang).
- **rss-source-v2** (demo cũ, 3 kênh example.invalid) — **xoá**, thay bằng `itunes-search` trong `SourceRegistry.all`. Demo v2 trùng chức năng với rss-source thật và vi phạm "demo không là đường chính".
- **Dedupe nhà đài**: VnExpress (nhiều show → 1 entity 'vnexpress'), VOV (nhiều kênh → 1 entity 'vov'; title nằm trong CDATA single-line).

## 2026-09-04
- **itunes-search** — mới, healthy. Search podcast VN 200, không cần key (surface được vnexpress, have a sip, vietnam innovators, vov, khang thuong...). Provider directory đầu tiên.
## 2026-09-10 — health-check tuần hoàn
Kết quả: không có thay đổi. Cả 4 repo ≥10 nguồn healthy.
## 2026-09-10 (lượt lặp :07) — health-check: không có thay đổi. ≥10 healthy ở cả 4 repo; truyen-tranh đã re-check mangadex/truyenqq/comick, podcast re-check vnexpress/pinecast/vietnamnet — tất cả 200.
## 2026-09-10 (lượt lặp) — health-check xoay vòng: jikan, kitsu, mangadex, vnexpress-rss, pinecast đều 200. Không có thay đổi.
