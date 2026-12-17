String _two(int n) => n.toString().padLeft(2, '0');

/// Contoh: 14/11/2026 09:05
String formatDateTime(DateTime d) =>
    '${_two(d.day)}/${_two(d.month)}/${d.year} ${_two(d.hour)}:${_two(d.minute)}';

/// Contoh: 9500 -> "Rp9.500"
String formatRupiah(int value) {
  final isNegative = value < 0;
  final s = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buffer.write('.');
    buffer.write(s[i]);
  }
  return '${isNegative ? '-' : ''}Rp$buffer';
}

/// Format jarak rute dalam meter menjadi meter atau kilometer.
/// Contoh: 850 -> "850 m", 5000 -> "5,0 km"
String formatDistance(int distanceInMeters) {
  if (distanceInMeters < 1000) {
    return '$distanceInMeters m';
  }
  final kmText = (distanceInMeters / 1000)
      .toStringAsFixed(1)
      .replaceAll('.', ',');
  return '$kmText km';
}
