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
## 2026-09-11 14:35 — discover · hướng: nhà đài/network khác (buzzsprout, captivate, tinnoi, soundcloud) + đoàn danh sách podcast VN qua iTunes search
### ĐẠT (3/3 TARGET) — đều có enclosure audio mp3 thật, provider/hosting khác hẳn cụm anchor.fm hiện có
- **vietnamplus-podcast** (rss.buzzsprout.com/833146.rss) — podcast hãng thông tấn VietnamPlus (VNA), 628 item, enclosure thật. Kho tin tức/quốc gia.
- **dai-tin-noi** (api.tinnoi.ai/rss/...) — Đài Tin Nói, đọc tin tức VN bằng giọng AI, 219 item, cập nhật hàng ngày. Distinct thể loại.
- **may-gia-toc-hoc-tieng-anh** (feeds.captivate.fm/...) — Language Learning Accelerator (học tiếng Anh cho người Việt), 70 item, self-host captivate. Distinct kho học ngôn ngữ.

### BỔ TRỢ (đáng lưu, loại vì lý do riêng)
- **tram-radio** (feeds.soundcloud.com/user:584948205) — Trạm Radio (văn học), enclosure thật nhưng chỉ 7 item → kênh nhỏ/ngừng cập nhật, chưa đủ giá trị.
- **podcast-tuoitre** (podcast.tuoitre.vn/rss/home.rss) — Tuổi Trẻ Online, feed 200 có item nhưng **không có enclosure/media:content trong RSS** (audio phát qua JS player ở trang bài) → cửa 1 không lấy được audio trực tiếp, cần scrape trang bài, rủi ro cửa 5.

### TRƯỢT / KHÔNG DÙNG ĐƯỢC
- **Podcast Index API** (api.podcastindex.org) / **Listen Notes** / **Fyyd** — đều cần API key (403/404/HTML error), không public. Giữ `untested` cho fyyd như cũ.
- **Spiderum RSS** (spiderum.com/rss) — "Spiderum đang bảo trì" (noindex). Không verify được.
- **VnExpress podcast.vnexpress.net** — 000. **VOV rss /the-thao** — 404. **Zeno.FM** (zeno.fm/podcast/<slug>) — không expose RSS công khai (index.xml/feed.rss đều HTML/404).

### Health-check
- vnexpress-rss 200, khang-thuong 200, vietnam-innovators 200, itunes-search 200. Không nguồn nào tụt.

### Hướng lượt sau
- Đã đạt sàn và thêm 3 nguồn mới đa dạng. Hướng next: dò thêm nhà đài/network khu vực (VOH, HTV, Đài Tiếng Nói...) hoặc podcast doanh nghiệp tổ chức đăng (BIDV, MB Bank...) qua iTunes search — nhưng lưu ý cửa 2 (nhiều show doanh nghiệp chỉ là phụ EV/PR, giá trị thấp).
- Retry Tuổi Trẻ khi cần audio thật qua trang bài (cần xác nhận không chặn) hoặc lấy feed show riêng.

## 2026-09-30 — discover me-podcast · hướng: báo/nhà đài khác + podcast quốc tế bản Việt (VOA/RFI) + iTunes đa thể loại
### ĐẠT (3/3 TARGET) — đều enclosure audio mp3 thật, broadcaster/CDN khác hẳn cụm anchor.fm hiện có
- **tuoi-tre-podcast** (podcast.tuoitre.vn/podcast-feed.rss) — Podcast Báo Tuổi Trẻ (TTO). Feed 200, ~300 item, audio mp3 trên CDN riêng cdn2.tuoitre.vn. **GỠ blocker lượt trước**: ngày 09-11 ghi 'không enclosure' (audio phát qua JS player) — nay feed ĐÃ có 300 enclosure audio → tính `healthy`. Nhật báo lớn, kho khác VnExpress/VietnamNet/VOV.
- **voa-vietnam** (voatiengviet.com/podcast — Thời sự quốc tế VOA) — VOA Tiếng Việt, đài quốc tế Mỹ bản Việt. Feed 200, 50 item, audio trên voa-audio.voanews.eu. Distinct: tin thời sự quốc tế góc nhìn ngoài VN, hãng/hạ tầng hoàn toàn khác.
- **rfi-viet** (apis.rfi.fr — RFI Việt ngữ, Tạp chí kinh tế) — RFI (Radio France Internationale) bản Việt. Feed 200, 24 item, audio/mpeg trên audio.audiomeans.fr (akamaized rfi.vietnamien). Distinct đài quốc tế Pháp, nội dung kinh tế. Token trong URL là public-app token (RSS trả audio trực tiếp, không phải account-key).

### TRƯỢT / LOẠI (cửa 2 mirror anchor.fm / cửa 4 sai đối tượng / không phải podcast)
- **VTV** (rss.buzzsprout.com/2391830.rss) — FAKE VN: `language: en-us`, author VACAYA, tiêu đề 'Naked on the beach with Jet' (podcast du lịch LGBTQ tiếng Anh), KHÔNG phải Đài Truyền hình VN → loại cửa 4 (sai đối tượng, đã kiểm tra kỹ).
- **Báo Thanh Niên** (anchor.fm/s/dbfc18b4) — anchor.fm → dedupe cửa 2 với họ anchor hiện có (vov/vietnamnet-show...), không tính mới.
- **VOV - Tin nhanh 24h / VOV Kinh tế / Sự việc & Góc nhìn / VOV2 Cuộc sống muôn màu** — toàn anchor.fm → dedupe vào nhà đài VOV hiện có (1 entity).
- **vov.vn/rss/podcast** (cron-vovvn.vov.vn) — feed 200, 60 item audio thật NHƯNG cùng nhà đài VOV → dedupe (không mới).
- **VOH rss** (voh.com.vn/rss) — news feed không enclosure (không phải podcast). **VOH Radio Mẹ và Bé / Sức Khoẻ** — anchor.fm → dedupe. **Hubhopper 'Trung doc dac xo so'** (1 item) — quá nhỏ.
- **RFI** — ban đầu regex .mp3 không bắt do URL nhiều query param, nhưng enclosure `type="audio/mpeg"` có audio thật → đạt (không lọt).
- **Cà Phê Khởi Nghiệp** (buzzsprout 1712557, 423 item) — show khởi nghiệp VN hay, `rss.buzzsprout` host. Có thể thêm lượt sau (đã probe 200, chưa note vào lượt này vì đủ TARGET — ghi nhận là ứng viên bổ trợ).

### Health-check (5 nguồn in-app cũ nhất, host từ code/catalog)
- itunes-search (itunes.apple.com) 200 (0.49s), chandlernguyen-dialogue (podcast.chandlernguyen.com/vi/feeds/general) 200 (1.36s), noxmag (noxmag.com/podcast-vi.xml) 200 (1.73s), vnexpress-rss (vnexpress.net/rss/podcast/vnexpress-hom-nay.rss) 200 (0.68s), rss-source (các feed anchor/pinecast đã verify) 200. → **đủ 17 healthy, không repo nào tụt**.

### Hướng lượt sau
- Đã thêm 3 nguồn đa dạng (báo quốc gia + 2 đài quốc tế bản Việt). Registry giờ 18 entries, 17 healthy.
- Còn lỗ thật phải lấp: podcast **doanh nghiệp/tổ chức VN** có nội dung thật (không phải EV/PR), và **khu vực** (HTV, VOH podcast thật, Đài Tiếng Nói VN). Dò qua iTunes search lọc host khác anchor.fm — anchor.fm chiếm đa số show VN nên dễ dính cửa 2.
- Ứng viên bổ trợ để round sau: Cà Phê Khởi Nghiệp (buzzsprout), Thanh Niên (anchor.fm — cần coi mirror hay kho riêng).

## 2026-09-30 (lượt lặp) — discover me-podcast · hướng: khu vực/doanh nghiệp VN + show tự host qua iTunes (lọc host khác anchor.fm)
### ĐẠT (3/3 TARGET) — đều là kênh VN self-host (không anchor.fm), enclosure audio mp3 thật, kho học ngôn ngữ/phát triển bản thân
- **synapselingo** (synapselingo-hoc-tieng-anh.podigee.io/feed/mp3) — học tiếng Anh (từ vựng/phát âm) cho người Việt, self-host **podigee.io**. Feed 200, ~290 item, enclosure mp3 thật. Distinct host + kho học ngôn ngữ.
- **hoc-gioi-phat-am** (rss.buzzsprout.com/1355833.rss) — dạy phát âm giọng Mỹ cho người Việt. Feed 200, ~65 item, enclosure mp3. Cùng niche học tiếng Anh, host khác, chuyên ngữ âm (khác `may-gia-toc` dạy hội thoại).
- **anhtanh-podcast** (spreaker.com/show/6249074/episodes/feed) — phát triển bản thân/tri thức VN. Feed 200, ~14 item, enclosure mp3. Distinct host (spreaker) + chủ đề self-development (khác tin tức/anchor).
### TRƯỢT / LOẠI (cảnh báo: tên 'HTV/VTV/VOV' trên iTunes thường trùng show ngoại)
- **htv-mave** (cloud.mave.digital/52489) — iTunes trả 'HTV' 96 item enclosure thật NHƯNG `language: ru`, author 'HTV', item 'Herbalife' → Herbalife MLM tiếng Nga, KHÔNG phải Đài truyền hình TP.HCM → cửa 4.
- **htv-studio** (api.riverside.fm/hosting/...) — 'HTV Studio' 9 item NHƯNG `author: HomeTourVision`, real-estate tiếng Anh → cửa 4.
- **VOV** (nhiều kênh), **VOH** (Nhịp sống/Mẹ và Bé/Sức Khoẻ) — đều anchor.fm → dedupe vào `vov`/nhà đài hiện có (cửa 2).
- **Báo Thanh Niên** — anchor.fm (dedupe cửa 2, đã ghi). **tin-nhanh-moi-ngay** (tuoitre /podcast-feed/7.rss) — show sibling Tuổi Trẻ → dedupe `tuoi-tre-podcast` (cửa 2).
- **BRAVE VN** (feed.pod.co/...) — 404 (chết). **Độc Lạ TV** (pinecast) — showbiz, host trùng `nguoiviet` (pinecast) nhưng kênh riêng; chỉ 10 item — ghi nhận ứng viên, chưa đưa (đủ TARGET).
### Health-check (5 nguồn healthy, host từ code)
- vnexpress-rss (vnexpress.net/rss/podcast/vnexpress-hom-nay.rss) 200, chandlernguyen (podcast.chandlernguyen.com/vi/feeds/general) 200, noxmag (noxmag.com/podcast-vi.xml) 200, itunes-search (itunes.apple.com/search) 200, rss-source (anchor.fm feed) 200. → **đủ 20 healthy, không repo nào tụt**.
### Hướng lượt sau
- Đã thêm 3 nguồn self-host (podigee/buzzsprout/spreaker) — lấp kho học ngôn ngữ + tự phát triển, thoát khỏi cụm anchor.fm đã bão hòa. Registry giờ 23 entries, 20 healthy.
- Khu vực thật (HTV, đài tỉnh) hầu hết không nằm trên iTunes bản VN hoặc bị trùng tên show ngoại (như HTV Herbalife). Muốn đài khu vực thật: dò trực tiếp website đài (HTV podcast, VOH trang chính) thay vì iTunes.
- Ứng viên bổ trợ để round sau: Độc Lạ TV (pinecast, showbiz), Cà Phê Khởi Nghiệp (buzzsprout 1712557, 423 item — show khởi nghiệp, đáng thêm).

## 2026-09-30 (lượt lặp) — discover me-podcast · hướng: show kinh doanh/khởi nghiệp + đài khu vực qua website trực tiếp (HTV/VOH)
Lượt này nhắm 2 kho: (1) show kinh doanh/khởi nghiệp Việt trên host KHÁC anchor.fm; (2) đài khu vực thật (HTV, VOH) qua dò thẳng website. Đạt **2/3 TARGET** (thêm 2 healthy, đều buzzsprout).

### ĐẠT mới (2 healthy, distinct host + kho)
- **ca-phe-khoi-nghiep** (rss.buzzsprout.com/1712557.rss) — "Cà Phê Khởi Nghiệp Cùng Tùng BT", self-host buzzsprout, ~423 tập, enclosure mp3 thật. Kho khởi nghiệp/kinh doanh, khác cụm anchor.fm.
- **mot-phan-tram** (feeds.buzzsprout.com/2633866.rss) — "Một Phần Trăm Podcast" (life/tech/markets), self-host buzzsprout, enclosure mp3 thật (vd SpaceX IPO). Kho công nghệ/thị trường, distinct.

### TRƯỢT / LOẠI (cửa 2 anchor.fm dedupe / feed chết / no-audio RSS)
- **kham-pha-khoa-hoc** (Khám phá thế giới Khoa học, Dr. Son Hoang) — KHÁ HAY nhưng host anchor.fm/s/10862830c → cửa 2 (cùng cụm anchor hiện có).
- **business-insights** (VIETSUCCESS, 211 tập) — host anchor.fm/s/e828cf38 → cửa 2.
- **the-quoc-khanh-show** (podbean feed) — feed 200 có mp3 NHƯNG enclosure redirect qua Anchor CDN (d3ctxlq1ktw2nl.cloudfront.net) → hosting thật vẫn anchor.fm, cửa 2.
- **loi-chao-tu-huy** (football, transistor) — feed URL 404/Not Found (slug bỏ dấu) → feed chết, cửa 1.
- **htv-podcast** (htv.vn/podcast.rss) — 200 nhưng mọi enclosure đều là ẢNH mediacdn (.png/.jpg), KHÔNG có audio mp3 → audio phát qua web player, cửa 1 fail.
- **voh-podcast** (voh.com.vn) — audio mp3 nằm trong trang podcast HTML riêng, KHÔNG có RSS feed liệt kê tập (rss/podcast.rss 404, /rss rỗng) → cửa 1 fail (cần scrape từng trang).

### Health-check (5 nguồn in-app cũ nhất, host từ code)
- itunes.apple.com/search 200 (0.43s), vnexpress.net/rss/podcast/vnexpress-hom-nay.rss 200 (0.70s), podcast.chandlernguyen.com/vi/feeds/general 200 (1.28s), pinecast.com/feed/nguoi-viet-news 200 (0.67s), anchor.fm/s/86ec8d4/podcast/rss 200 (1.66s). → **đủ 22 healthy, không repo nào tụt.**

### Kết quả
- 20 → **22 healthy**. Registry 23 → **31 entries** (thêm 2 healthy + 6 rejected).

### Hướng lượt sau
- Mọi show VN mới đáng chú ý gần như đều **anchor.fm** (Spotify for Creators) → cửa 2 dedupe triền miên. Kho "business" vừa lấp xong bằng 2 show buzzsprout. Còn lỗ thật: **đài khu vực** (HTV/VOH) đều không expose audio trong RSS (play qua web player) — muốn thêm phải scrape trang bài, rủi ro cửa 1/5.
- Hướng còn mở: show **tự host website riêng** (WordPress selfhost-podcasting plugin) hoặc platform khác hẳn (transistor feed thật, podbean thuần) — nhưng các host mới probe đều chết/anchor.

## 2026-10-01 — discover me-podcast · hướng: thoát cụm anchor.fm qua iTunes lọc host khác + đài khu vực trực tiếp (HTV/VOH)
Lượt này là **me-podcast** (discover cũ nhất — CHANGELOG mtime 2026-10-01 01:20). Hướng: quét iTunes rộng nhiều thể loại, lọc bỏ anchor.fm (đã bão hòa), bắt host khác hẳn. Kết quả: **3/3 TARGET đạt** — đều là nhà cung cấp mới (acast/podbean/transistor), enclosure audio mp3 thật.

### ĐẠT mới (3 healthy, distinct host + kho)
- **phan-tich-kinh-te** (feeds.acast.com — Phân Tích Kinh Tế, author phantichkinhte123.com) — self-host **acast**, distinct hẳn anchor.fm. Feed 200, **389 item**, language vi, enclosure audio/mpeg trên sphinx.acast.com; sample audio 200 (3.2MB). Kho phân tích kinh tế/trí thức.
- **chuyen-ly-ke** (feed.podbean.com/chuyenlyke — Chuyện Ly Kể) — self-host **podbean** (nhà cung cấp mới). Feed 200, 9 item, language vi, audio/mpeg mcdn.podbean.com; sample 200 (40MB). Kho kể chuyện/đời sống, khác cụm tin tức.
- **thu-vien-sach-noi** (feeds.transistor.fm/th-vi-n-sach-noi — Thư Viện Sách Nói, author Fonos) — self-host **transistor** (nhà cung cấp mới). Feed 200, **849 item**, language vi, audio/mpeg media.transistor.fm; sample 200 (31MB). Kho audiobook lớn, khác hẳn tin tức/radio.

### TRƯỢT / LOẠI (cửa 1 no-audio / cửa 2 cùng host đã có / non-VN / quá nhỏ)
- **kham-pha-lich-su** (khamphalichsu.com) — iTunes trỏ /feed/podcast/?ids=1,2,49 → 404; /feed/ 200 (60 item, vi) NHƯNG chỉ bài text (Văn khấn/tôn giáo), KHÔNG có audio enclosure → cửa 1 (không phải podcast audio).
- **nghe-khoa-hoc** (pinecast, 5 item) — audio/mpeg thật nhưng chỉ 5 item; host pinecast đã có trong registry → cửa 2.
- **sach-hay** (rss.buzzsprout.com/1156487, 385 item) — audio thật nhưng host buzzsprout đã có (ca-phe-khoi-nghiep/mot-phan-tram/hoc-gioi-phat-am) → cửa 2.
- **khoa-hoc-khong-kho** (spreaker, 2 item), **metta-spreaker** (3 item), **VGT TV** (0 item), **Castos 404**, **Truyện Ngắn Hay 3s / M's Podcast** (language en → non-VN).
- **htv-podcast-feed** (HTV) — audio mp3 thật trên videohtv.mediacdn.vn HIỆN CÓ (khác các lượt trước ghi 'không audio'). NHƯNG feed /podcast.rss chỉ **1 item**, enclosure là ẢNH thumbnail; audio nằm trong trang bài HTML → cửa 1 không có feed audio, cần scrape từng trang. Ghi nhận retry khi có feed audio.
- **siemens-vn** (siemens.fm, 3 item) — enterprise nhưng quá nhỏ; **voh** — vẫn không có RSS audio (xác nhận lại).

### Health-check (5 nguồn in-app cũ nhất, host từ code)
- itunes.apple.com/search 200 (0.59s), anchor.fm/s/86ec8d4 200 (1.55s), pinecast.com/feed/nguoi-viet-news 200 (0.44s), vnexpress.net/rss/podcast/vnexpress-hom-nay.rss 200 (0.62s), podcast.chandlernguyen.com/vi/feeds/general 200 (2.17s), noxmag.com/podcast-vi.xml 200 (1.76s). → **đủ 25 healthy, không repo nào tụt.**

### Kết quả
- **22 → 25 healthy**. Registry 31 → **38 entries** (thêm 3 healthy + 4 rejected).

### Hướng lượt sau
- Lượt này phá được thế cục "mọi show VN mới đều anchor.fm": lọc iTunes theo host khác anchor.fm (acast/podbean/transistor/castos/hubhopper/spreaker/podigee/captivate) ra được 3 nguồn thật.
- Còn lỗ thật: **đài khu vực** (HTV có audio thật nhưng không có feed RSS audio — cần scrape trang bài hoặc đợi feed audio; VOH vẫn không RSS). Kho **audiobook** vừa lấp (Fonos/Thư Viện Sách Nói). 
- Đã đạt sàn và mở rộng host đa dạng. Hướng còn mở: các show VN trên host khác (castos/hubhopper/spreaker/podigee) chưa verify đủ số item, hoặc kho chuyên sâu khác (kinh doanh, tâm lý, lịch sử) trên host không trùng.
