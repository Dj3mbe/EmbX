import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:moonfin_design/moonfin_design.dart';
import 'package:server_core/server_core.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/viewmodels/item_detail_view_model.dart';
import '../../../../preference/user_preferences.dart';
import '../../../widgets/offline_aware_image.dart';
import '../embx_trailer_player.dart';
import '../item_detail_screen.dart';

/// What EmbX's show and movie pages hold below the first screen, in BK's
/// order: cast, the collections it is in, trailers and extras, what to watch
/// next, then the facts. All of it reads from what the page already loaded,
/// and the rows build their cards only as they scroll into view.
class EmbxDetailSections extends StatelessWidget {
  const EmbxDetailSections({
    super.key,
    required this.viewModel,
    required this.prefs,
  });

  final ItemDetailViewModel viewModel;
  final UserPreferences prefs;

  static const _inset = 64.0;

  @override
  Widget build(BuildContext context) {
    final item = viewModel.item;
    if (item == null) return const SizedBox.shrink();
    final actors = viewModel.actors;
    final collections = viewModel.parentCollections;
    final remote = item.remoteTrailers
        .where((t) => _youtubeId('${t['Url'] ?? ''}') != null)
        .toList();
    final features = viewModel.features;
    final similar = viewModel.similar
        .where((s) => !_isSameTitle(item, s))
        .toList(growable: false);
    final isSeries = item.type == 'Series';

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0xE6000000)],
          stops: [0, 0.06],
        ),
        color: Color(0xE6000000),
      ),
      padding: const EdgeInsets.fromLTRB(_inset, 8, _inset, 64),
      child: FocusTraversalGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (actors.isNotEmpty)
              _Section(
                title: 'Cast & Crew',
                child: DetailCastRow(
                  people: actors,
                  imageApi: viewModel.imageApi,
                  serverId: item.serverId,
                ),
              ),
            if (collections.isNotEmpty)
              _Section(
                title: 'Also in',
                child: DetailSimilarRow(
                  items: [for (final c in collections) c.boxSetItem],
                  imageApi: viewModel.imageApi,
                  prefs: prefs,
                ),
              ),
            if (features.isNotEmpty || remote.isNotEmpty)
              _Section(
                title: 'Trailers & More',
                child: _TrailersRow(
                  features: features,
                  remote: remote,
                  viewModel: viewModel,
                  prefs: prefs,
                ),
              ),
            if (similar.isNotEmpty)
              _Section(
                title: isSeries ? 'Recommended Series' : 'Recommended Movies',
                child: DetailSimilarRow(
                  items: similar,
                  imageApi: viewModel.imageApi,
                  prefs: prefs,
                ),
              ),
            _Section(title: 'Details', child: _DetailsTable(item: item)),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          _RowEntry(child: child),
        ],
      ),
    );
  }
}

/// Makes a row take focus the way BK's rows do: coming in from another row
/// lands on the card you last had in this row, or its first card, instead of
/// whichever card sits nearest on screen.
class _RowEntry extends StatefulWidget {
  const _RowEntry({required this.child});

  final Widget child;

  @override
  State<_RowEntry> createState() => _RowEntryState();
}

class _RowEntryState extends State<_RowEntry> {
  final _node = FocusNode(
    debugLabel: 'embx row',
    canRequestFocus: false,
    skipTraversal: true,
  );
  FocusNode? _last;
  bool _inside = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocusChange);
    _node.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    final focused = FocusManager.instance.primaryFocus;
    final inside = focused != null && focused.ancestors.contains(_node);
    if (inside && !_inside) {
      final last = _last;
      final target = last != null && last.ancestors.contains(_node)
          ? last
          : _node.traversalDescendants.firstOrNull;
      if (target != null && target != focused) {
        _inside = true;
        target.requestFocus();
        return;
      }
    }
    if (inside) _last = focused;
    _inside = inside;
  }

  @override
  Widget build(BuildContext context) =>
      Focus(focusNode: _node, child: widget.child);
}

/// The video id in a YouTube link, or null for any other address.
String? _youtubeId(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return null;
  if (uri.host.contains('youtu.be')) {
    return uri.pathSegments.isEmpty ? null : uri.pathSegments.first;
  }
  if (uri.host.contains('youtube.com')) return uri.queryParameters['v'];
  return null;
}

/// The item's own extras, then its online trailers. A trailer's picture is
/// fetched only when its card is built, so nothing is requested for a row
/// nobody scrolls to.
class _TrailersRow extends StatelessWidget {
  const _TrailersRow({
    required this.features,
    required this.remote,
    required this.viewModel,
    required this.prefs,
  });

  final List<AggregatedItem> features;
  final List<Map<String, dynamic>> remote;
  final ItemDetailViewModel viewModel;
  final UserPreferences prefs;

  static const _cardWidth = 250.0;
  static const _cardHeight = _cardWidth * 9 / 16;

  @override
  Widget build(BuildContext context) {
    if (features.isEmpty) return _remoteList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DetailFeaturesRow(
          items: features,
          imageApi: viewModel.imageApi,
          prefs: prefs,
        ),
        if (remote.isNotEmpty) _remoteList(),
      ],
    );
  }

  Widget _remoteList() => SizedBox(
    height: _cardHeight + 64,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      itemCount: remote.length,
      separatorBuilder: (_, _) => const SizedBox(width: 14),
      itemBuilder: (context, index) {
        final trailer = remote[index];
        final url = '${trailer['Url']}';
        return _TrailerCard(
          name: '${trailer['Name'] ?? 'Trailer'}',
          imageUrl: 'https://img.youtube.com/vi/${_youtubeId(url)}/hqdefault.jpg',
          url: url,
        );
      },
    ),
  );
}

class _TrailerCard extends StatefulWidget {
  const _TrailerCard({
    required this.name,
    required this.imageUrl,
    required this.url,
  });

  final String name;
  final String imageUrl;
  final String url;

  @override
  State<_TrailerCard> createState() => _TrailerCardState();
}

class _TrailerCardState extends State<_TrailerCard> {
  bool _focused = false;

  void _open() => playTrailerInApp(context, widget.url);

  @override
  Widget build(BuildContext context) {
    return Focus(
      onFocusChange: (focused) {
        setState(() => _focused = focused);
        if (focused) {
          Scrollable.ensureVisible(
            context,
            alignment: 0.5,
            duration: const Duration(milliseconds: 150),
          );
        }
      },
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            (event.logicalKey == LogicalKeyboardKey.select ||
                event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.numpadEnter ||
                event.logicalKey == LogicalKeyboardKey.gameButtonA)) {
          _open();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        onTap: _open,
        child: SizedBox(
          width: _TrailersRow._cardWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: _TrailersRow._cardWidth,
                height: _TrailersRow._cardHeight,
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _focused ? AppColorScheme.accent : Colors.transparent,
                    width: 3,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: OfflineAwareImage(
                    imageUrl: widget.imageUrl,
                    fit: BoxFit.cover,
                    placeholder: (_, _) =>
                        ColoredBox(color: AppColorScheme.surfaceVariant),
                    errorWidget: (_, _, _) =>
                        ColoredBox(color: AppColorScheme.surfaceVariant),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'YouTube',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Studio, network, country, genres and the air dates, as BK lists them.
class _DetailsTable extends StatelessWidget {
  const _DetailsTable({required this.item});

  final AggregatedItem item;

  static String _names(Object? list) => [
    if (list is List)
      for (final e in list)
        if (e is Map && e['Name'] != null) '${e['Name']}',
  ].join(', ');

  static String? _date(Object? raw) {
    final date = parseServerDate(raw);
    return date == null ? null : DateFormat.yMMMMd().format(date.toUtc());
  }

  @override
  Widget build(BuildContext context) {
    final isSeries = item.type == 'Series';
    final studios = _names(item.rawData['Studios']);
    final country = (item.rawData['ProductionLocations'] is List)
        ? (item.rawData['ProductionLocations'] as List).join(', ')
        : '';
    final rows = <(String, String)>[
      if (studios.isNotEmpty) (isSeries ? 'NETWORK' : 'STUDIO', studios),
      if (country.isNotEmpty) ('COUNTRY', country),
      if (item.genres.isNotEmpty) ('GENRES', item.genres.join(', ')),
      if (_date(item.rawData['PremiereDate']) case final d?)
        (isSeries ? 'FIRST AIRED' : 'RELEASED', d),
      if (isSeries)
        if (_date(item.rawData['EndDate']) case final d?) ('LAST AIRED', d),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                border: i == 0
                    ? null
                    : Border(
                        top: BorderSide(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                      ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 190,
                    child: Text(
                      rows[i].$1,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      rows[i].$2,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Whether [other] is another library's copy of [item], which Emby lists as its
/// own item with the same name or the same provider ids.
bool _isSameTitle(AggregatedItem item, AggregatedItem other) {
  if (other.id == item.id) return true;
  final ids = item.rawData['ProviderIds'];
  final otherIds = other.rawData['ProviderIds'];
  if (ids is Map && otherIds is Map) {
    for (final key in const ['Tmdb', 'Imdb', 'Tvdb']) {
      final a = ids[key];
      if (a != null && '$a' == '${otherIds[key]}') return true;
    }
  }
  return other.type == item.type &&
      (other.rawData['Name'] ?? '') == (item.rawData['Name'] ?? '');
}
