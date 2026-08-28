import 'package:flutter/material.dart';

import '../services/library/library_store.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../utils/responsive.dart';
import '../widgets/glass_card.dart';
import 'account/profile_header.dart';
import 'account/stat_row.dart';

/// Tab "Tài khoản" — hồ sơ local (không login thật, podcast không có backend
/// tài khoản) + thống kê thư viện người dùng. Copy style bản me-truyen-chu:
/// hero card + các dòng thông số trong GlassCard.
class AccountPage extends StatelessWidget {
  final LibraryStore library;
  const AccountPage({super.key, required this.library});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tài khoản')),
      body: ContentWidth(
        maxWidth: 520,
        child: ListenableBuilder(
          listenable: library,
          builder: (context, _) => _Profile(library: library),
        ),
      ),
    );
  }
}

class _Profile extends StatelessWidget {
  final LibraryStore library;
  const _Profile({required this.library});

  @override
  Widget build(BuildContext context) {
    final continueList = library.continueListening;
    final savedChannels = library.savedChannelIds.length;
    final savedEpisodes = library.savedEpisodes.length;
    final totalListened = continueList.fold<Duration>(
      Duration.zero,
      (sum, e) => sum + e.position,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.loose,
        AppSpace.normal,
        AppSpace.loose,
        AppSpace.section,
      ),
      children: [
        const ProfileHeader(),
        const SizedBox(height: AppSpace.loose),
        GlassCard(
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
                icon: Icons.timelapse_rounded,
                label: 'Đã nghe',
                value: formatDuration(totalListened),
                last: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.section),
        if (continueList.isNotEmpty)
          OutlinedButton.icon(
            onPressed: () => _confirmClearHistory(context),
            icon: const Icon(
              Icons.delete_sweep_outlined,
              size: AppControl.iconSize,
            ),
            label: const Text('Xoá lịch sử đang nghe'),
          ),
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
