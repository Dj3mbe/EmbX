import 'dart:math' as math;

import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/models/home_row.dart';
import '../../../../data/services/background_service.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../preference/user_preferences.dart';
import '../../../widgets/bottom_nav/home_top_bar.dart';
import '../../../widgets/fullscreen_backdrop_switcher.dart';
import '../../../widgets/image_source.dart';
import '../../../widgets/info_area.dart';
import '../../detail/phone/phone_detail_parts.dart';

/// What the top of a phone's Home shows. With no focus to follow, it is the
/// title the viewer was last watching.
typedef PhoneHomeLead = ({HomeRow row, AggregatedItem item});

/// The first title of Continue Watching, or of the first row that has one.
/// [pending] while a row that comes first is still loading, so the top never
/// shows one title and then another.
({PhoneHomeLead? lead, bool pending}) phoneHomeLead(List<HomeRow> rows) {
  bool watching(HomeRow row) =>
      row.rowType == HomeRowType.resume || row.rowType == HomeRowType.nextUp;
  for (final row in [
    ...rows.where(watching),
    ...rows.where((row) => !watching(row)),
  ]) {
    final item = row.items
        .where((item) => _leadTypes.contains(item.type))
        .firstOrNull;
    if (item != null) return (lead: (row: row, item: item), pending: false);
    if (row.isLoading) return (lead: null, pending: true);
  }
  return (lead: null, pending: false);
}

const _leadTypes = {'Movie', 'Series', 'Episode'};

/// The artwork and facts over a phone's Home, as the TV has them for the
/// focused card. It scrolls away with the rows.
class PhoneHomeTop extends StatelessWidget {
  const PhoneHomeTop({
    super.key,
    required this.lead,
    required this.prefs,
    required this.onTap,
    this.barExtent = 0,
  });

  /// The room a library's own buttons take under the crown.
  final double barExtent;

  final PhoneHomeLead? lead;
  final UserPreferences prefs;
  final ValueChanged<PhoneHomeLead> onTap;

  /// The room over the text, clear of the crown and the avatar.
  static const _above = HomeTopBar.height;
  static const _below = 14.0;

  /// How far the artwork runs on behind the first row's title.
  static const _artBelow = 44.0;

  /// A title, the facts and a description, on two lines each but the facts.
  static double _textHeightOf(BuildContext context) => _scaled(context, 138);

  /// The facts and the description, under the title.
  static double _smallTextHeightOf(BuildContext context) =>
      _scaled(context, 70);

  static double _scaled(BuildContext context, double height) =>
      MediaQuery.textScalerOf(context).scale(height);

  /// The same for every title, so the rows never move.
  static double heightOf(BuildContext context, {double barExtent = 0}) =>
      MediaQuery.paddingOf(context).top +
      barExtent +
      math.max(
        _above + _textHeightOf(context) + _below + 16,
        MediaQuery.sizeOf(context).height * 0.27,
      );

  @override
  Widget build(BuildContext context) {
    final height = heightOf(context, barExtent: barExtent);
    final lead = this.lead;
    if (lead == null) return SizedBox(height: height);
    final wide = PhoneDetail.isWide(context);
    final textHeight = _textHeightOf(context);
    final side = PhoneDetail.sideOf(context) - 4;
    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: height + _artBelow,
            child: PhoneArtShade(
              wide: wide,
              textTop: height - _below - _smallTextHeightOf(context),
              fade: 60,
              child: _HomeArt(item: lead.item, prefs: prefs, wide: wide),
            ),
          ),
          PositionedDirectional(
            start: side,
            end: side,
            bottom: _below,
            height: textHeight,
            child: Semantics(
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(lead),
                child: Align(
                  alignment: AlignmentDirectional.bottomStart,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: wide
                          ? MediaQuery.sizeOf(context).width * 0.55
                          : 560,
                    ),
                    child: _Facts(item: lead.item, prefs: prefs),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts({required this.item, required this.prefs});

  final AggregatedItem item;
  final UserPreferences prefs;

  @override
  Widget build(BuildContext context) {
    final rating = item.officialRating ?? '';
    final overview = heroOverview(item, prefs);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PhoneHeroTitle(heroTitle(item)),
        const SizedBox(height: 8),
        Row(
          children: [
            if (rating.isNotEmpty) ...[
              PhoneAgeRating(rating),
              const SizedBox(width: 9),
            ],
            Flexible(
              child: Text(
                heroFacts(
                  item,
                  AppLocalizations.of(context),
                  narrow: true,
                ).join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: PhoneDetail.text,
                  fontSize: 14,
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        if (overview.isNotEmpty) ...[
          const SizedBox(height: 7),
          Text(
            overview,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: PhoneDetail.text.withValues(alpha: 0.9),
              fontSize: 14,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }
}

/// A title that takes one large line, or two smaller ones.
@visibleForTesting
class PhoneHeroTitle extends StatelessWidget {
  const PhoneHeroTitle(this.title, {super.key});

  final String title;

  static const largeSize = 31.0;
  static const smallSize = 23.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      TextStyle style(double size) => TextStyle(
        color: PhoneDetail.text,
        fontSize: size,
        height: 1.1,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
      );
      final painter = TextPainter(
        text: TextSpan(
          text: title,
          style: DefaultTextStyle.of(context).style.merge(style(largeSize)),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout(maxWidth: constraints.maxWidth);
      final long = painter.didExceedMaxLines;
      painter.dispose();
      return Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: style(long ? smallSize : largeSize),
      );
    },
  );
}

/// The picture the title's own page opens on, so one download serves both.
class _HomeArt extends StatefulWidget {
  const _HomeArt({required this.item, required this.prefs, required this.wide});

  final AggregatedItem item;
  final UserPreferences prefs;
  final bool wide;

  @override
  State<_HomeArt> createState() => _HomeArtState();
}

class _HomeArtState extends State<_HomeArt>
    with AutomaticKeepAliveClientMixin {
  /// The last picture found, so turning the phone back shows it at once.
  static ({String serverId, String itemId, String? url})? _last;

  String? _url;

  /// Scrolling back up finds the picture where it was.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final last = _last;
    if (last != null &&
        last.itemId == widget.item.id &&
        last.serverId == widget.item.serverId) {
      _url = last.url;
    }
    _find();
  }

  @override
  void didUpdateWidget(_HomeArt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isShown(oldWidget.item)) _find();
  }

  bool _isShown(AggregatedItem item) =>
      item.id == widget.item.id && item.serverId == widget.item.serverId;

  /// The last picture stays up until the new one is known.
  Future<void> _find() async {
    final item = widget.item;
    final url = await GetIt.instance<BackgroundService>().browsingArtFor(item);
    if (!mounted || !_isShown(item)) return;
    final sized = PhoneDetail.sized(url);
    _last = (serverId: item.serverId, itemId: item.id, url: sized);
    if (sized != _url) setState(() => _url = sized);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (widget.prefs.resolveHomeBackdropStyle() ==
        UserPreferences.homeBackdropOff) {
      return const SizedBox.shrink();
    }
    return FullscreenBackdropSwitcher(
      imageUrl: _url,
      duration: const Duration(milliseconds: 350),
      fadeInDuration: const Duration(milliseconds: 250),
      alignment: widget.wide ? Alignment.centerRight : Alignment.topCenter,
      priority: ImageFetchPriority.normal,
    );
  }
}
