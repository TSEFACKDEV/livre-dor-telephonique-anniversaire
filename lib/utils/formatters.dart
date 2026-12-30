/// Formatage français léger, sans dépendre de l'initialisation des locales.
library;

const List<String> _weekdays = [
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
];

const List<String> _months = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

String _cap(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// « Samedi 30 décembre »
String formatPartyDate(DateTime d) {
  final weekday = _weekdays[(d.weekday - 1).clamp(0, 6)];
  return _cap('$weekday ${d.day} ${_months[d.month - 1]}');
}

/// « 30 décembre 2026 »
String formatFullDate(DateTime d) {
  return _cap('${d.day} ${_months[d.month - 1]} ${d.year}');
}

/// « 30 décembre »
String formatShortDate(DateTime d) {
  return _cap('${d.day} ${_months[d.month - 1]}');
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Nombre de jours entre aujourd'hui et la fête (négatif si passée).
int daysUntil(DateTime date, {DateTime? now}) {
  final today = dateOnly(now ?? DateTime.now());
  final target = dateOnly(date);
  return target.difference(today).inDays;
}

String countdownLabel(DateTime date, {DateTime? now}) {
  final days = daysUntil(date, now: now);
  if (days == 0) return 'C\'est aujourd\'hui !';
  if (days == 1) return 'C\'est demain !';
  if (days > 1) return 'Dans $days jours';
  if (days == -1) return 'C\'était hier';
  return 'C\'était il y a ${-days} jours';
}

/// « à l'instant », « il y a 5 min », « hier », « il y a 3 j », « 12 juin »
String timeAgo(DateTime date, {DateTime? now}) {
  final ref = now ?? DateTime.now();
  final diff = ref.difference(date);
  if (diff.inSeconds < 60) return 'à l\'instant';
  if (diff.inMinutes < 60) return 'il y a ${diff.inMinutes} min';
  if (diff.inHours < 24 && dateOnly(date) == dateOnly(ref)) {
    return 'il y a ${diff.inHours} h';
  }
  final dayDiff = dateOnly(ref).difference(dateOnly(date)).inDays;
  if (dayDiff == 1) return 'hier';
  if (dayDiff > 1 && dayDiff < 7) return 'il y a $dayDiff j';
  if (date.year == ref.year) return formatShortDate(date);
  return formatFullDate(date);
}

/// « 0:07 », « 2:14 »
String formatDuration(Duration d) {
  final totalSeconds = d.inSeconds.clamp(0, 86400);
  final minutes = totalSeconds ~/ 60;
  final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

String formatMs(int ms) => formatDuration(Duration(milliseconds: ms));

/// « 45 s », « 2 min 14 s », « 3 min »
String formatTotalDuration(int ms) {
  final totalSeconds = (ms / 1000).round();
  if (totalSeconds < 60) return '$totalSeconds s';
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  if (minutes >= 60) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return '$hours h $rest min';
  }
  return seconds == 0 ? '$minutes min' : '$minutes min $seconds s';
}

String pluralize(int count, String singular, [String? plural]) {
  return count <= 1 ? '$count $singular' : '$count ${plural ?? '${singular}s'}';
}

/// « Léa » → « Léa », «  » → « Invité »
String safeName(String name) {
  final trimmed = name.trim();
  return trimmed.isEmpty ? 'Invité' : trimmed;
}

/// Initiale pour les avatars et le PDF.
String initialOf(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '♪';
  return trimmed.substring(0, 1).toUpperCase();
}

String truncate(String input, int max) {
  if (input.length <= max) return input;
  return '${input.substring(0, max - 1).trimRight()}…';
}

/// Typographie française : espaces insécables avant les signes doubles et
/// à l'intérieur des guillemets, pour éviter les retours à la ligne orphelins.
String typo(String input) {
  return input
      .replaceAll(' :', '\u00A0:')
      .replaceAll(' ;', '\u202F;')
      .replaceAll(' !', '\u202F!')
      .replaceAll(' ?', '\u202F?')
      .replaceAll('« ', '«\u00A0')
      .replaceAll(' »', '\u00A0»')
      .replaceAll(' %', '\u00A0%');
}

/// Guillemets français avec espaces insécables.
String guillemets(String input) => '«\u00A0${typo(input)}\u00A0»';
