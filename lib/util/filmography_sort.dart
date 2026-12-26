import '../data/models/aggregated_item.dart';

/// Orders a person's filmography by the person page sort preference. Items
/// with no date at all sink to the bottom whichever way the dates run.
List<AggregatedItem> sortFilmography(
  List<AggregatedItem> items,
  String sortOption,
) {
  final sorted = List<AggregatedItem>.from(items);
  int byName(AggregatedItem a, AggregatedItem b) =>
      a.name.toLowerCase().compareTo(b.name.toLowerCase());
  if (sortOption == 'alphabetical') return sorted..sort(byName);

  final ascending = sortOption == 'releaseDateAsc';
  DateTime? dateOf(AggregatedItem item) =>
      item.premiereDate ??
      (item.productionYear != null ? DateTime(item.productionYear!) : null);
  sorted.sort((a, b) {
    final dateA = dateOf(a);
    final dateB = dateOf(b);
    if (dateA == null && dateB == null) return byName(a, b);
    if (dateA == null) return 1;
    if (dateB == null) return -1;
    final comparison = dateA.compareTo(dateB);
    final order = comparison != 0 ? comparison : byName(a, b);
    return ascending ? order : -order;
  });
  return sorted;
}
