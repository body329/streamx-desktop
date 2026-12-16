/// Pure-Dart text helpers (no Flutter imports, so they are unit-testable).

/// Lower-cases and folds Arabic letter variants so search ignores
/// diacritics, tatweel and alef/yaa/taa-marbuta differences.
String normalizeText(String input) {
  final b = StringBuffer();
  for (final r in input.toLowerCase().runes) {
    if (r == 0x0640) continue; // tatweel
    if (r >= 0x064B && r <= 0x065F) continue; // harakat
    if (r == 0x0670) continue; // superscript alef
    switch (r) {
      case 0x0623: // أ
      case 0x0625: // إ
      case 0x0622: // آ
      case 0x0671: // ٱ
        b.writeCharCode(0x0627); // ا
        break;
      case 0x0649: // ى
      case 0x06CC: // ی (Persian yeh)
        b.writeCharCode(0x064A); // ي
        break;
      case 0x06A9: // ک (Persian kaf)
        b.writeCharCode(0x0643); // ك
        break;
      case 0x0629: // ة
        b.writeCharCode(0x0647); // ه
        break;
      default:
        b.writeCharCode(r);
    }
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

List<String> tokenize(String query) {
  final n = normalizeText(query);
  if (n.isEmpty) return const [];
  return n.split(' ');
}

bool matchesTokens(String normalizedName, List<String> tokens) {
  for (final t in tokens) {
    if (!normalizedName.contains(t)) return false;
  }
  return true;
}

String formatDuration(Duration d) {
  if (d.isNegative) d = Duration.zero;
  String two(int n) => n.toString().padLeft(2, '0');
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}
