import 'package:flutter/material.dart';

import '../../services/library/library_store.dart';
import '../../theme/tokens.dart';
import '../../utils/format.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_views.dart';
import 'stat_row.dart';

/// Khối "Thư viện" trong tab Cài đặt: mấy con số tổng kết + nút xoá lịch sử.
///
/// Podcast không có backend đăng nhập nên đây là chỗ duy nhất trả lời câu "tôi
/// đã nghe được bao nhiêu" — trước kia nó là cả một tab "Tài khoản", tên gọi
/// hứa một thứ (đăng nhập) mà app không có.
class LibrarySection extends StatelessWidget {
  final LibraryStore library;

  /// Đưa người dùng sang tab Mới khi thư viện còn rỗng — màn "chưa có gì" mà
  /// không có lối đi tiếp thì là ngõ cụt.
  final VoidCallback? onExplore;

  const LibrarySection({super.key, required this.library, this.onExplore});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) => _body(context),
  );

  Widget _body(BuildContext context) {
    final continueList = library.continueListening;
    final savedChannels = library.savedChannelIds.length;
    final savedEpisodes = library.savedEpisodes.length;
    final finished = library.finishedCount;
    final total = library.totalListened;
    final empty =
        continueList.isEmpty &&
        savedChannels == 0 &&
        savedEpisodes == 0 &&
        finished == 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Thư viện'),
        // Thư viện rỗng: bảng bốn số 0 không nói lên điều gì, chỉ làm màn hình
        // trông như hỏng. Đưa thẳng một lối đi tiếp thay vì bảng trống.
        if (empty)
          EmptyView(
            icon: Icons.podcasts_outlined,
            message: 'Chưa có gì trong thư viện',
            hint: 'Nghe hoặc lưu một kênh, thống kê sẽ hiện ở đây.',
            action: FilledButton.tonalIcon(
              onPressed: onExplore,
              icon: const Icon(Icons.search, size: AppControl.iconSize),
              label: const Text('Tìm kênh để nghe'),
            ),
          )
        else ...[
          Semantics(
            container: true,
            label:
                'Thống kê thư viện: đang nghe dở ${continueList.length}, '
                'kênh đã lưu $savedChannels, tập đã lưu $savedEpisodes, '
                'đã nghe xong $finished tập, tổng ${formatDuration(total)}',
            child: GlassCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  StatRow(
                    icon: Icons.headphones_outlined,
                    label: 'Đang nghe dở',
                    value: '${continueList.length}',
                  ),
                  StatRow(
                    icon: Icons.bookmark_outline,
                    label: 'Kênh đã lưu',
                    value: '$savedChannels',
                  ),
                  StatRow(
                    icon: Icons.bookmark_added_outlined,
                    label: 'Tập đã lưu',
                    value: '$savedEpisodes',
                  ),
                  StatRow(
                    icon: Icons.check_circle_outline,
                    label: 'Đã nghe xong',
                    value: '$finished tập',
                  ),
                  StatRow(
                    icon: Icons.timelapse_rounded,
                    label: 'Tổng thời gian nghe',
                    value: formatDuration(total),
                    last: true,
                  ),
                ],
              ),
            ),
          ),
          if (continueList.isNotEmpty) ...[
            const SizedBox(height: AppSpace.normal),
            OutlinedButton.icon(
              onPressed: () => _confirmClearHistory(context),
              icon: const Icon(
                Icons.delete_sweep_outlined,
                size: AppControl.iconSize,
              ),
              label: const Text('Xoá lịch sử đang nghe'),
            ),
          ],
        ],
      ],
    );
  }

  Future<void> _confirmClearHistory(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xoá lịch sử đang nghe?'),
        content: const Text(
          'Toàn bộ "đang nghe dở" sẽ bị xoá. Kênh và tập đã lưu vẫn còn nguyên.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok == true) await library.clearHistory();
  }
}
