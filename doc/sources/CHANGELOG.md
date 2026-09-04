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
