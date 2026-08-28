/// Format thời lượng / vị trí phát về dạng `H:MM:SS` hoặc `M:SS`.
String formatDuration(Duration d, {bool alwaysHours = false}) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);
  String two(int v) => v.toString().padLeft(2, '0');
  if (h > 0 || alwaysHours) return '$h:${two(m)}:${two(s)}';
  return '${d.inMinutes}:${two(s)}';
}

/// Định dạng ngày phát hành tập, kiểu `12 thg 1`.
String formatDate(DateTime? d) {
  if (d == null) return '';
  const months = [
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
    '10',
    '11',
    '12',
  ];
  return '${d.day} thg ${months[d.month - 1]}, ${d.year}';
}

/// Giờ:phút của một mốc thời gian — dùng cho nhãn "Làm mới lúc HH:MM".
String clockHm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
