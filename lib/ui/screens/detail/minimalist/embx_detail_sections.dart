import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:embx_design/embx_design.dart';
import 'package:server_core/server_core.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/viewmodels/item_detail_view_model.dart';
import '../../../../preference/detail_section_layout.dart';
import '../../../../preference/preference_constants.dart';
import '../../../../preference/user_preferences.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../util/focus/dpad_keys.dart';
import '../../../navigation/destinations.dart';
import '../../../widgets/media_card.dart';
import '../../../widgets/offline_aware_image.dart';
import '../detail_layout_metrics.dart';
import '../embx_trailer_player.dart';
import '../item_detail_screen.dart';
import '../phone/phone_detail_parts.dart';

/// What EmbX's show and movie pages hold below the first screen, in BK's
/// order: cast, trailers and extras, a movie's franchise, the other
/// collections it is in, what to watch next, then the facts. All of it reads from what the page already loaded,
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
    final sections = _detailSections(context, viewModel, prefs);
    if (sections == null) return const SizedBox.shrink();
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
          children: sections,
        ),
      ),
    );
  }
}

/// The same sections as a sliver on a phone's page, each built as it scrolls
/// into view, without the ones the viewer hid.
class EmbxPhoneSections extends StatelessWidget {
  const EmbxPhoneSections({
    super.key,
    required this.viewModel,
    required this.prefs,
    this.about,
  });

  final ItemDetailViewModel viewModel;
  final UserPreferences prefs;

  /// The show's own description, for a page that opens on an episode's.
  final String? about;

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: EdgeInsets.symmetric(horizontal: PhoneDetail.sideOf(context)),
    sliver: SliverList.list(
      children:
          _detailSections(
            context,
            viewModel,
            prefs,
            phone: true,
            about: about,
          ) ??
          const [],
    ),
  );
}

/// BK's Cast & Crew rail: up to three directors, then up to three writers,
/// then the cast. Someone credited for both jobs shows once with both, and
/// each group after the first opens with its name.
({List<Map<String, dynamic>> people, List<String?> labels})
_castAndCrew(ItemDetailViewModel viewModel, AppLocalizations l10n) {
  final crew = <String, Map<String, dynamic>>{};
  final groupOf = <String, String>{};
  void add(List<Map<String, dynamic>> people, String job, String group) {
    for (final person in people.take(3)) {
      final name = '${person['Name'] ?? ''}'.trim();
      if (name.isEmpty) continue;
      final key = '${person['Id'] ?? name.toLowerCase()}';
      final known = crew[key];
      if (known == null) {
        crew[key] = {...person, 'Role': job};
        groupOf[key] = group;
      } else {
        known['Role'] = '${known['Role']}, $job';
      }
    }
  }

  add(
    viewModel.directors,
    l10n.adminMetadataPersonKindDirector,
    l10n.directors,
  );
  add(viewModel.writers, l10n.adminMetadataPersonKindWriter, l10n.writers);
  final actors = viewModel.actors;
  final people = [...crew.values, ...actors];
  final cast = l10n.detailSectionCast.toUpperCase();
  final groups = [...groupOf.values, for (final _ in actors) cast];
  return (
    people: people,
    labels: [
      for (var i = 0; i < groups.length; i++)
        i > 0 && groups[i] != groups[i - 1] ? groups[i] : null,
    ],
  );
}

/// The collection BK gives a movie its own row for: its franchise, a TMDB
/// collection with at least one other film, the one TMDB names for the film
/// when the server has that. Lists the server builds itself, which carry no
/// TMDB id (charts, holidays), stay under Also in.
ParentCollection? _franchise(
  AggregatedItem item,
  List<ParentCollection> collections,
) {
  if (item.type != 'Movie') return null;
  final own = _providerId(item.rawData, 'TmdbCollection');
  ParentCollection? best;
  for (final collection in collections) {
    if (collection.items.length < 2) continue;
    final tmdb = _providerId(collection.boxSetItem.rawData, 'Tmdb');
    if (tmdb == null) continue;
    if (tmdb == own) return collection;
    if (best == null || collection.items.length < best.items.length) {
      best = collection;
    }
  }
  return best;
}

String? _providerId(Map<String, dynamic> data, String provider) {
  if (data['ProviderIds'] case final Map ids) {
    for (final MapEntry(:key, :value) in ids.entries) {
      if ('$key'.toLowerCase() == provider.toLowerCase()) {
        final id = '${value ?? ''}'.trim();
        return id.isEmpty ? null : id;
      }
    }
  }
  return null;
}

/// Every section [viewModel]'s title has something for, or null before it's in.
List<Widget>? _detailSections(
  BuildContext context,
  ItemDetailViewModel viewModel,
  UserPreferences prefs, {
  bool phone = false,
  String? about,
}) {
  final item = viewModel.item;
  if (item == null) return null;
  final l10n = AppLocalizations.of(context);
  final shown = phone
      ? DetailSectionVisibility.of(prefs)
      : DetailSectionVisibility.all;
  final (:people, :labels) = _castAndCrew(viewModel, l10n);
  final franchise = _franchise(item, viewModel.parentCollections);
  final collections = [
    for (final c in viewModel.parentCollections)
      if (c.id != franchise?.id) c,
  ];
  final remote = item.remoteTrailers
      .where((t) => _youtubeId('${t['Url'] ?? ''}') != null)
      .toList();
  final features = viewModel.features;
  final similar = viewModel.similar
      .where((s) => !_isSameTitle(item, s))
      .toList(growable: false);
  final isSeries = item.type == 'Series';

  return [
    if (people.isNotEmpty && shown.shows(DetailSection.cast))
      _Section(
        title: l10n.castAndCrew,
        phone: phone,
        child: DetailCastRow(
          people: people,
          groupLabels: phone ? null : labels,
          imageApi: viewModel.imageApi,
          serverId: item.serverId,
        ),
      ),
    if ((features.isNotEmpty || remote.isNotEmpty) &&
        shown.shows(DetailSection.extras))
      _Section(
        title: l10n.detailTrailersAndMore,
        phone: phone,
        child: _TrailersRow(
          features: features,
          remote: remote,
          viewModel: viewModel,
          prefs: prefs,
        ),
      ),
    if (franchise != null && shown.shows(DetailSection.collections))
      phone
          ? _Section(
              title: franchise.name,
              phone: true,
              onOpen: () => context.push(
                Destinations.itemOrPhoto(
                  franchise.boxSetItem.id,
                  serverId: franchise.boxSetItem.serverId,
                  type: franchise.boxSetItem.type,
                ),
              ),
              child: DetailSimilarRow(
                items: franchise.items,
                imageApi: viewModel.imageApi,
                prefs: prefs,
              ),
            )
          : _BoxSetSection(
              collection: franchise,
              current: item,
              viewModel: viewModel,
              prefs: prefs,
            ),
    if (collections.isNotEmpty && shown.shows(DetailSection.collections))
      _Section(
        title: l10n.detailAlsoIn,
        phone: phone,
        child: DetailSimilarRow(
          items: [for (final c in collections) c.boxSetItem],
          imageApi: viewModel.imageApi,
          prefs: prefs,
        ),
      ),
    if (similar.isNotEmpty && shown.shows(DetailSection.moreLikeThis))
      _Section(
        title: isSeries
            ? l10n.detailRecommendedSeries
            : l10n.detailRelatedMovies,
        phone: phone,
        child: DetailSimilarRow(
          items: similar,
          imageApi: viewModel.imageApi,
          prefs: prefs,
        ),
      ),
    _DetailsSection(
      item: item,
      viewModel: viewModel,
      prefs: prefs,
      phone: phone,
      about: about,
    ),
  ];
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.child,
    this.entry,
    this.phone = false,
    this.onOpen,
  });

  final String title;
  final Widget child;
  final bool phone;

  /// What a tap on the title opens, on a phone.
  final VoidCallback? onOpen;

  /// Where focus lands the first time it comes into the row; its first card
  /// when null.
  final FocusNode? entry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (phone)
            _PhoneSectionTitle(title, onOpen: onOpen)
          else
            _SectionTitle(title),
          const SizedBox(height: 6),
          _RowEntry(entry: entry, child: child),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Text(
    title,
    style: const TextStyle(
      color: Colors.white,
      fontSize: 22,
      fontWeight: FontWeight.w700,
    ),
  );
}

class _PhoneSectionTitle extends StatelessWidget {
  const _PhoneSectionTitle(this.title, {this.onOpen});

  final String title;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onOpen,
    child: Row(
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: PhoneDetail.text,
              fontSize: PhoneDetail.headingSize,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (onOpen != null)
          Icon(Icons.chevron_right_rounded, size: 24, color: PhoneDetail.soft),
      ],
    ),
  );
}

/// BK's box set row: the franchise's name over as many of its films, in
/// release order, as fit across the screen, then an Explore all card that
/// opens the collection. The row doesn't scroll: once the film on screen
/// falls past the room, the films shown slide so the one before it leads.
/// The film on screen is outlined and tagged, and focus first lands on it.
class _BoxSetSection extends StatefulWidget {
  const _BoxSetSection({
    required this.collection,
    required this.current,
    required this.viewModel,
    required this.prefs,
  });

  final ParentCollection collection;
  final AggregatedItem current;
  final ItemDetailViewModel viewModel;
  final UserPreferences prefs;

  @override
  State<_BoxSetSection> createState() => _BoxSetSectionState();
}

class _BoxSetSectionState extends State<_BoxSetSection> {
  final _currentNode = FocusNode(debugLabel: 'box set film on screen');

  static const _spacing = 12.0;

  @override
  void dispose() {
    _currentNode.dispose();
    super.dispose();
  }

  void _open(AggregatedItem item) => context.push(
    Destinations.itemOrPhoto(item.id, serverId: item.serverId, type: item.type),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final films = widget.collection.items;
    final scale = detailDesktopScale(prefs: widget.prefs);
    final cardWidth = 150.0 * scale;
    final spacing = _spacing * scale;
    final cardHeight = MediaCard.layoutHeight(
      context,
      width: cardWidth,
      aspectRatio: MediaCard.aspectRatioForType('Movie'),
    );
    final imageHeight = cardWidth / MediaCard.aspectRatioForType('Movie');
    final focusColor = Color(
      widget.prefs.get(UserPreferences.focusColor).colorValue,
    );
    final watchedBehavior = widget.prefs.get(
      UserPreferences.watchedIndicatorBehavior,
    );
    final currentIndex = films.indexWhere((f) => f.id == widget.current.id);

    return _Section(
      title: widget.collection.name,
      entry: currentIndex >= 0 ? _currentNode : null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slots = math.max(
            2,
            ((constraints.maxWidth + spacing) / (cardWidth + spacing)).floor(),
          );
          final shown = math.min(slots - 1, films.length);
          final start = currentIndex >= shown
              ? math.min(math.max(currentIndex - 1, 0), films.length - shown)
              : 0;
          return SizedBox(
            height: detailRowRingRoom * 2 + cardHeight,
            child: Padding(
              padding: const EdgeInsets.only(top: detailRowRingRoom),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final film in films.skip(start).take(shown)) ...[
                    _film(
                      film,
                      isCurrent: film.id == widget.current.id,
                      cardWidth: cardWidth,
                      imageHeight: imageHeight,
                      focusColor: focusColor,
                      watchedBehavior: watchedBehavior,
                      thisFilm: l10n.boxSetThisFilm,
                    ),
                    SizedBox(width: spacing),
                  ],
                  _ExploreAllCard(
                    width: cardWidth,
                    height: imageHeight,
                    label: l10n.exploreAll,
                    focusColor: focusColor,
                    onOpen: () => _open(widget.collection.boxSetItem),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _film(
    AggregatedItem film, {
    required bool isCurrent,
    required double cardWidth,
    required double imageHeight,
    required Color focusColor,
    required WatchedIndicatorBehavior watchedBehavior,
    required String thisFilm,
  }) => MediaCard(
    posterBadgeItemId: film.id,
    title: film.name,
    imageUrl: film.primaryImageTag != null
        ? widget.viewModel.imageApi.getPrimaryImageUrl(
            film.id,
            maxHeight: (imageHeight * 1.4).round(),
            tag: film.primaryImageTag,
          )
        : null,
    width: cardWidth,
    aspectRatio: MediaCard.aspectRatioForType('Movie'),
    focusColor: focusColor,
    cardFocusExpansion: detailCardFocusExpansion,
    isFavorite: film.isFavorite,
    isPlayed: film.isPlayed,
    playedPercentage: film.playedPercentage,
    watchedBehavior: watchedBehavior,
    itemType: film.type,
    focusNode: isCurrent ? _currentNode : null,
    imageOverlays: isCurrent
        ? [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: AppColorScheme.onSurface.withValues(alpha: 0.85),
                      width: 2,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 6,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  thisFilm,
                  style: TextStyle(
                    color: AppColorScheme.onSurface,
                    fontSize: 14,
                    height: 16 / 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ]
        : const [],
    onTap: isCurrent ? null : () => _open(film),
  );
}

/// The box set row's last card: an arrow in a circle over "Explore all".
class _ExploreAllCard extends StatefulWidget {
  const _ExploreAllCard({
    required this.width,
    required this.height,
    required this.label,
    required this.focusColor,
    required this.onOpen,
  });

  final double width;
  final double height;
  final String label;
  final Color focusColor;
  final VoidCallback onOpen;

  @override
  State<_ExploreAllCard> createState() => _ExploreAllCardState();
}

class _ExploreAllCardState extends State<_ExploreAllCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final onSurface = AppColorScheme.onSurface;
    return Focus(
      onFocusChange: (focused) => setState(() => _focused = focused),
      onKeyEvent: (_, event) {
        if (!isActivateKey(event)) return KeyEventResult.ignored;
        widget.onOpen();
        return KeyEventResult.handled;
      },
      child: GestureDetector(
        onTap: widget.onOpen,
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: onSurface.withValues(alpha: _focused ? 0.16 : 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _focused ? widget.focusColor : Colors.transparent,
              width: 3,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: onSurface.withValues(alpha: _focused ? 0.24 : 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.arrow_forward, color: onSurface, size: 24),
              ),
              const SizedBox(height: 10),
              Text(
                widget.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: onSurface.withValues(alpha: _focused ? 1 : 0.85),
                  fontSize: 15.5,
                  height: 18.5 / 15.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Makes a row take focus the way BK's rows do: coming in from another row
/// lands on the card you last had in this row, or its first card, instead of
/// whichever card sits nearest on screen.
class _RowEntry extends StatefulWidget {
  const _RowEntry({required this.child, this.entry});

  final Widget child;
  final FocusNode? entry;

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
      final entry = widget.entry;
      final target = last != null && last.ancestors.contains(_node)
          ? last
          : entry != null && entry.ancestors.contains(_node)
          ? entry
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
          name: '${trailer['Name'] ?? AppLocalizations.of(context).trailer}',
          imageUrl: 'https://img.youtube.com/vi/${_youtubeId(url)}/hqdefault.jpg',
          url: url,
          focusColor: Color(prefs.get(UserPreferences.focusColor).colorValue),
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
    required this.focusColor,
  });

  final String name;
  final String imageUrl;
  final String url;
  final Color focusColor;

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
                    color: _focused ? widget.focusColor : Colors.transparent,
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

/// BK's Details: the facts under their title, one focus stop so the page can
/// be scrolled down to them. Focused, the box brightens a little, as BK's.
class _DetailsSection extends StatefulWidget {
  const _DetailsSection({
    required this.item,
    required this.viewModel,
    required this.prefs,
    this.phone = false,
    this.about,
  });

  final AggregatedItem item;
  final ItemDetailViewModel viewModel;
  final UserPreferences prefs;
  final bool phone;
  final String? about;

  @override
  State<_DetailsSection> createState() => _DetailsSectionState();
}

class _DetailsSectionState extends State<_DetailsSection> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = _detailFacts(widget.item, widget.viewModel, l10n);
    final about = widget.about;
    if (rows.isEmpty && about == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.phone)
            _PhoneSectionTitle(l10n.details)
          else
            _SectionTitle(l10n.details),
          const SizedBox(height: 6),
          if (about != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: PhoneSynopsis(text: about, maxLines: 6),
            ),
          Focus(
            onFocusChange: (focused) => setState(() => _focused = focused),
            child: ConstrainedBox(
              // BK's table is at most 700 dp wide.
              constraints: const BoxConstraints(maxWidth: 840),
              child: _DetailsTable(
                rows: rows,
                labelWidth: widget.phone ? 116 : 190,
                focused: _focused,
                focusColor: Color(
                  widget.prefs.get(UserPreferences.focusColor).colorValue,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// BK's facts, in its order: directors, writers, studio or network,
/// country, genres and the dates.
List<(String, String)> _detailFacts(
  AggregatedItem item,
  ItemDetailViewModel viewModel,
  AppLocalizations l10n,
) {
  String names(Object? list) => [
    if (list is List)
      for (final e in list)
        if (e is Map && e['Name'] != null) '${e['Name']}',
  ].join(', ');

  String? date(Object? raw) {
    final parsed = parseServerDate(raw);
    return parsed == null ? null : DateFormat.yMMMMd().format(parsed.toUtc());
  }

  // Up to three, sorted, each once, as BK lists credits.
  String credits(List<Map<String, dynamic>> people) {
    final all = {
      for (final person in people)
        if ('${person['Name'] ?? ''}'.trim() case final name
            when name.isNotEmpty)
          name,
    }.toList()..sort();
    return all.take(3).join(', ');
  }

  final isSeries = item.type == 'Series';
  final directors = credits(viewModel.directors);
  final writers = credits(viewModel.writers);
  // BK says Writer when someone is credited for the screenplay.
  final screenplay = viewModel.writers.any(
    (w) => '${w['Role'] ?? ''}'.trim().toLowerCase() == 'screenplay',
  );
  final studios = names(item.rawData['Studios']);
  final country = (item.rawData['ProductionLocations'] is List)
      ? (item.rawData['ProductionLocations'] as List).join(', ')
      : '';
  String upper(String label) => label.toUpperCase();
  return [
    if (directors.isNotEmpty)
      (upper(l10n.adminMetadataPersonKindDirector), directors),
    if (writers.isNotEmpty)
      (
        upper(
          screenplay ? l10n.adminMetadataPersonKindWriter : l10n.detailWrittenBy,
        ),
        writers,
      ),
    if (studios.isNotEmpty)
      (upper(isSeries ? l10n.detailNetwork : l10n.studio), studios),
    if (country.isNotEmpty) (upper(l10n.detailCountry), country),
    if (item.genres.isNotEmpty) (upper(l10n.genres), item.genres.join(', ')),
    if (date(item.rawData['PremiereDate']) case final d?)
      (upper(isSeries ? l10n.detailFirstAired : l10n.detailReleased), d),
    if (isSeries)
      if (date(item.rawData['EndDate']) case final d?)
        (upper(l10n.detailLastAired), d),
  ];
}

class _DetailsTable extends StatelessWidget {
  const _DetailsTable({
    required this.rows,
    required this.labelWidth,
    required this.focused,
    required this.focusColor,
  });

  final List<(String, String)> rows;
  final double labelWidth;
  final bool focused;
  final Color focusColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: focused ? 0.2 : 0.14),
        borderRadius: BorderRadius.circular(16),
      ),
      // Drawn over the table, so focus doesn't move its text.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: focused ? focusColor : Colors.transparent,
          width: 3,
        ),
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
                    width: labelWidth,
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
