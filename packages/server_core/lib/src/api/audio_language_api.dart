/// Optional extra for an `ItemsApi` whose server lists the audio languages a
/// library holds. The app checks for it with `itemsApi is AudioLanguageApi`,
/// and servers without one need nothing.
abstract interface class AudioLanguageApi {
  /// The language codes on the audio tracks of [itemType] items in [parentId],
  /// spelled as the server's own `AudioLanguages` filter takes them.
  Future<List<String>> audioLanguages({
    required String itemType,
    String? parentId,
  });

  /// The shows in [parentId] with an episode in one of [languages]. A show has
  /// no audio tracks of its own, so the server can't filter shows by them.
  Future<List<String>> seriesWithAudio(
    List<String> languages, {
    String? parentId,
  });
}
