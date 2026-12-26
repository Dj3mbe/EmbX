/// The suggested viewer age BK's Show Advisory Age gives for an official
/// rating, such as "Ages 13+" for PG-13, or null when the rating doesn't
/// imply one. Emby only stores the rating, so the age is read from it.
String? advisoryAge(String? rating) {
  if (rating == null) return null;
  var code = rating.trim().toUpperCase();
  // A country prefix, as "DE-16" or "GB/15".
  final prefixed = RegExp(r'^[A-Z]{2}[-/](.+)$').firstMatch(code);
  if (prefixed != null) code = prefixed.group(1)!;
  final age = switch (code) {
    'G' || 'U' || 'TV-G' || 'TV-Y' || 'E' || 'ALL' => 0,
    'TV-Y7' || 'TV-Y7-FV' => 7,
    'PG' || 'TV-PG' => 8,
    'PG-13' => 13,
    'TV-14' => 14,
    'R' || 'TV-MA' => 17,
    'NC-17' || 'X' || 'XXX' => 18,
    _ => int.tryParse(RegExp(r'\d{1,2}').firstMatch(code)?.group(0) ?? ''),
  };
  if (age == null || age > 21) return null;
  return age == 0 ? 'All ages' : 'Ages $age+';
}
