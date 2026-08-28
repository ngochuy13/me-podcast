import 'package:flutter/material.dart';

import '../services/podcast/podcast_source.dart';
import '../services/podcast/source_registry.dart';
import '../services/prefs.dart';
import '../theme/tokens.dart';
import '../utils/responsive.dart';
import '../widgets/glass_card.dart';

/// Tab "Nguồn podcast": chọn nguồn — liệt kê thẳng từ [SourceRegistry], thêm
/// nguồn mới là tự hiện ở đây. Mô phỏng đúng bản me-truyen-chu.
class SourcePage extends StatefulWidget {
  final Prefs prefs;
  final PodcastSource current;
  final ValueChanged<PodcastSource> onSwitch;
  const SourcePage({
    super.key,
    required this.prefs,
    required this.current,
    required this.onSwitch,
  });

  @override
  State<SourcePage> createState() => _SourcePageState();
}

class _SourcePageState extends State<SourcePage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _switchSource(PodcastSource s) => widget.onSwitch(s);

  bool _matches(PodcastSource s) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return s.label.toLowerCase().contains(q) ||
        s.host.toLowerCase().contains(q) ||
        s.description.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final sources = [
      for (final s in SourceRegistry.all)
        if (_matches(s)) s,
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
            Expanded(
              child: sources.isEmpty
                  ? Center(
                      child: Text(
                        'Thử gõ chính xác hơn — khớp theo tên, host hoặc mô tả.',
                        style: TextStyle(color: palette.textFaint),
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
                            onTap: () => _switchSource(sources[i]),
                          ),
                          if (i != sources.length - 1)
                            const SizedBox(height: 8),
                        ],
                      ],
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
  final VoidCallback onTap;
  const _SourceTile({
    required this.source,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    return GlassCard(
      style: selected ? GlassCardStyle.hero : GlassCardStyle.card,
      padding: AppSpace.rowPadding,
      onTap: selected ? null : onTap,
      child: Row(
        children: [
          Icon(
            selected
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked,
            color: selected ? palette.accentOnSurface : palette.textFaint,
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
                  source.host,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: palette.textFaint,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
