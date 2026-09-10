import 'package:flutter/material.dart';

import '../services/podcast/podcast_source.dart';
import '../services/podcast/source_registry.dart';
import '../services/podcast_backend.dart';
import '../services/prefs.dart';
import '../services/sync/sync_service.dart';
import '../theme/tokens.dart';
import '../utils/responsive.dart';
import '../widgets/glass_card.dart';
import '../widgets/status_views.dart';

/// Tab "Nguồn podcast" — liệt kê thẳng từ [SourceRegistry]. Màn này làm **hai
/// việc tách bạch**:
///
/// * **Chọn nguồn** (bấm vào dòng): nguồn ưu tiên khi một kênh có mặt ở nhiều
///   nguồn — bản của nó đứng làm đại diện cho thẻ gộp. Trang chủ **không** còn
///   phụ thuộc lựa chọn này.
/// * **Tắt / bật nguồn** (nút bên phải): nguồn tắt thì không góp kênh vào trang
///   chủ lẫn tìm kiếm nữa. Đây mới là thứ đổi nội dung người dùng thấy.
class SourcePage extends StatefulWidget {
  final Prefs prefs;
  final PodcastSource current;

  /// Backend của nguồn **đang dùng** — đọc cờ sức khoẻ để báo nguồn còn sống.
  final PodcastBackend backend;

  final ValueChanged<PodcastSource> onSwitch;
  const SourcePage({
    super.key,
    required this.prefs,
    required this.current,
    required this.backend,
    required this.onSwitch,
  });

  @override
  State<SourcePage> createState() => _SourcePageState();
}

class _SourcePageState extends State<SourcePage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  /// Đọc thẳng từ [Prefs] mỗi lần dựng, không giữ bản chép: một lượt nhập file
  /// sao lưu có thể đổi danh sách này trong lúc màn Nguồn vẫn đang sống trong
  /// tab, bản chép sẽ ở lại với dữ liệu cũ.
  Set<String> get _hidden => widget.prefs.hiddenSources;

  /// Đang xem cả nguồn đã giấu (để hiện lại) hay không.
  bool _showHidden = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _switchSource(PodcastSource s) => widget.onSwitch(s);

  /// Nguồn **đang dùng** không bao giờ tính là đã giấu: file sao lưu từ máy
  /// khác có thể giấu đúng nguồn máy này đang chạy, giấu nốt nó khỏi danh sách
  /// thì không còn dòng nào sáng lên để biết mình đang ở nguồn nào.
  bool _isHidden(PodcastSource s) =>
      s.id != widget.current.id && _hidden.contains(s.id);

  /// Giấu / hiện lại một nguồn, kèm snackbar **Hoàn tác** — bấm nhầm nút mắt
  /// thì lấy lại được ngay, không phải đi tìm trong danh sách đã giấu.
  Future<void> _setHidden(PodcastSource s, bool hidden) async {
    final changed = await widget.prefs.setSourceHidden(s.id, hidden);
    if (!changed) return;
    // Nguồn chết là chết ở mọi máy -> đẩy danh sách ẩn sang máy khác.
    SyncService.instance.schedule();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            hidden
                ? 'Đã tắt ${s.label} — trang chủ không lấy kênh ở đây nữa.'
                : 'Đã bật lại ${s.label}.',
          ),
          action: SnackBarAction(
            label: 'Hoàn tác',
            onPressed: () => _setHidden(s, !hidden),
          ),
        ),
      );
  }

  bool _matches(PodcastSource s) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return s.label.toLowerCase().contains(q) ||
        s.host.toLowerCase().contains(q) ||
        s.description.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final hiddenCount = SourceRegistry.all.where(_isHidden).length;
    final sources = [
      for (final s in SourceRegistry.all)
        if (_matches(s) && (_showHidden || !_isHidden(s))) s,
    ];
    final palette = context.palette;
    return Scaffold(
      appBar: AppBar(title: const Text('Nguồn podcast')),
      body: ContentWidth(
        maxWidth: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.loose,
                AppSpace.normal,
                AppSpace.loose,
                12,
              ),
              child: TextField(
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Lọc theo tên, host, mô tả…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Xoá bộ lọc',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
              ),
            ),
            if (hiddenCount > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.loose,
                  0,
                  AppSpace.normal,
                  AppSpace.normal,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.visibility_off_outlined,
                      size: 16,
                      color: palette.textFaint,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Đang tắt $hiddenCount nguồn',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          setState(() => _showHidden = !_showHidden),
                      child: Text(_showHidden ? 'Thu lại' : 'Xem'),
                    ),
                  ],
                ),
              ),
            // Cờ sức khoẻ đổi khi request mạng hỏng — phải nghe thì huy hiệu
            // mới chuyển màu, không chờ dựng lại. Chỉ có nghĩa với nguồn đang
            // dùng: nguồn khác chưa gọi lần nào thì chưa có gì để nói.
            Expanded(
              child: ValueListenableBuilder<bool>(
                valueListenable: widget.backend.healthy,
                builder: (context, healthy, _) => sources.isEmpty
                    ? EmptyView(
                        icon: Icons.filter_alt_off_outlined,
                        message: 'Không có nguồn nào khớp.',
                        hint: hiddenCount > 0 && !_showHidden
                            ? 'Còn $hiddenCount nguồn đang tắt — xem cả nhóm đó để tìm tiếp.'
                            : 'Thử gõ chính xác hơn — khớp theo tên, host hoặc mô tả.',
                        action: hiddenCount > 0 && !_showHidden
                            ? FilledButton.tonalIcon(
                                onPressed: () =>
                                    setState(() => _showHidden = true),
                                icon: const Icon(Icons.visibility_outlined),
                                label: const Text('Xem nguồn đã tắt'),
                              )
                            : TextButton(
                                onPressed: () {
                                  _search.clear();
                                  setState(() => _query = '');
                                },
                                child: const Text('Xoá bộ lọc'),
                              ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpace.loose,
                          0,
                          AppSpace.loose,
                          AppSpace.section,
                        ),
                        children: [
                          for (var i = 0; i < sources.length; i++) ...[
                            _SourceTile(
                              source: sources[i],
                              selected: sources[i].id == widget.current.id,
                              hidden: _isHidden(sources[i]),
                              healthy: healthy,
                              onTap: () => _switchSource(sources[i]),
                              // Nguồn đang dùng không có nút ẩn: ẩn nó xong là
                              // hết đường quay lại đổi nguồn khác.
                              onToggleHidden: sources[i].id == widget.current.id
                                  ? null
                                  : () => _setHidden(
                                      sources[i],
                                      !_isHidden(sources[i]),
                                    ),
                            ),
                            if (i != sources.length - 1)
                              const SizedBox(height: 8),
                          ],
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  final PodcastSource source;
  final bool selected;

  /// Đang bị giấu — chỉ hiện khi người dùng bấm "Xem", để hiện lại.
  final bool hidden;

  /// Chỉ có nghĩa với nguồn **đang chọn** — các nguồn khác chưa gọi lần nào
  /// thì không có gì để nói về sức khoẻ của chúng.
  final bool healthy;

  final VoidCallback onTap;

  /// `null` = không cho giấu (nguồn đang dùng).
  final VoidCallback? onToggleHidden;
  const _SourceTile({
    required this.source,
    required this.selected,
    required this.hidden,
    required this.healthy,
    required this.onTap,
    required this.onToggleHidden,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    return Opacity(
      // Nguồn đã giấu vẫn đọc được nhưng phải nhìn ra ngay là khác nhóm.
      opacity: hidden ? 0.6 : 1,
      child: GlassCard(
        style: selected ? GlassCardStyle.hero : GlassCardStyle.card,
        padding: AppSpace.rowPadding,
        // Đã giấu thì chọn thẳng cũng vô nghĩa — hiện lại trước đã, nút mắt
        // ngay bên phải.
        onTap: selected || hidden ? null : onTap,
        child: Row(
          children: [
            Icon(
              hidden
                  ? Icons.visibility_off_outlined
                  : selected && !healthy
                  ? Icons.cloud_off_outlined
                  : selected && healthy
                  ? Icons.cloud_done_outlined
                  : Icons.radio_button_unchecked,
              color: selected && !healthy
                  ? palette.warn
                  : selected
                  ? palette.accentOnSurface
                  : palette.textFaint,
              size: 20,
            ),
            const SizedBox(width: AppSpace.normal + 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          source.label,
                          style: theme.textTheme.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (selected && !healthy) ...[
                        const SizedBox(width: AppSpace.tight),
                        Text(
                          'đang lỗi',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: palette.warn,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                      Semantics(
                        label: source.capabilities.search
                            ? 'Có tìm kiếm'
                            : 'Không tìm kiếm',
                        child: Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Tooltip(
                            message: source.capabilities.search
                                ? 'Có tìm kiếm'
                                : 'Không tìm kiếm',
                            child: Icon(
                              source.capabilities.search
                                  ? Icons.search_rounded
                                  : Icons.search_off_rounded,
                              size: 14,
                              color: palette.textFaint,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (source.description.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        source.description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  Text(
                    hidden ? 'Đã tắt · ${source.host}' : source.host,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: palette.textFaint,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (onToggleHidden != null) ...[
              const SizedBox(width: AppSpace.tight),
              IconButton(
                tooltip: hidden
                    ? 'Bật lại — lấy kênh từ nguồn này'
                    : 'Tắt — bỏ nguồn này khỏi trang chủ và tìm kiếm',
                icon: Icon(
                  hidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                ),
                color: palette.textFaint,
                visualDensity: VisualDensity.compact,
                onPressed: onToggleHidden,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
