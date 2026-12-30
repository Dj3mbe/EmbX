import 'dart:math' as math;

import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../preference/user_preferences.dart';
import '../../../navigation/destinations.dart';
import '../../../theme/focus_foreground.dart';
import '../../../widgets/adaptive/sf_symbol.dart';
import '../../../widgets/bottom_nav/bottom_nav_sheet.dart';
import '../../../widgets/overlay_sheet.dart';
import '../../../widgets/settings/settings_preview_scope.dart';
import '../detail_backdrop.dart';
import '../detail_hold.dart';

/// The measures and colours the phone's title pages share.
abstract final class PhoneDetail {
  static const side = 20.0;

  /// The widest a page's text and buttons grow on a tablet.
  static const _textWidth = 620.0;

  static Color get text => AppColorScheme.onSurface;
  static Color get soft => text.withValues(alpha: 0.78);
  static Color get faint => text.withValues(alpha: 0.6);
  static Color get fill => text.withValues(alpha: 0.12);
  static Color get hairline => text.withValues(alpha: 0.16);

  /// The heading over a section or a row.
  static TextStyle get headingStyle =>
      TextStyle(color: text, fontSize: 19, fontWeight: FontWeight.w700);

  static bool isWide(BuildContext context) =>
      MediaQuery.orientationOf(context) == Orientation.landscape;

  /// A phone on its side, with no height to spare.
  static bool isShort(BuildContext context) =>
      MediaQuery.sizeOf(context).height < 500;

  /// The page's margin, clear of a notch when the phone is on its side.
  static double sideOf(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return side + math.max(padding.left, padding.right);
  }

  /// TMDB's 1280 wide copy in place of its original, which no phone needs.
  static String? sized(String? url) =>
      url?.replaceFirst('/t/p/original/', '/t/p/w1280/');
}

/// A title page on a phone: the artwork fades out before the text starts and
/// moves off with it, and Back and [trailing] stay on top.
class PhoneDetailPage extends StatelessWidget {
  const PhoneDetailPage({
    super.key,
    required this.prefs,
    required this.artUrl,
    required this.header,
    required this.slivers,
    this.titleAt = 0.33,
    this.titleHeight = PhoneTitle.height,
    this.trailing,
  });

  final UserPreferences prefs;
  final String? artUrl;

  /// The title, facts and buttons over the artwork.
  final Widget header;

  /// The rest of the page. Each keeps its own margins.
  final List<Widget> slivers;

  /// Where [header] starts, as a share of the screen's height. On its side
  /// the phone has no height to spare, and it starts under the Back button.
  final double titleAt;

  /// How much of [header] is title, which is large enough to read over more
  /// of the picture than the text under it.
  final double titleHeight;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final wide = PhoneDetail.isWide(context);
    final side = PhoneDetail.sideOf(context);
    final top = wide ? padding.top + 60 : size.height * titleAt;
    final art = PhoneArtShade(
      wide: wide,
      textTop: top + titleHeight,
      fade: size.height * 0.12,
      darker: detailBackdropAmount(prefs) / 25 * 0.6,
      child: DetailBackdropImage(
        url: PhoneDetail.sized(artUrl),
        prefs: prefs,
        alignment: wide ? Alignment.centerRight : Alignment.topCenter,
        fit: false,
      ),
    );
    return PhonePageFrame(
      trailing: trailing,
      slivers: [
        SliverToBoxAdapter(
          child: Stack(
            children: [
              if (wide)
                Positioned.fill(child: art)
              else
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: top + titleHeight + size.height * 0.12,
                  child: art,
                ),
              Container(
                padding: EdgeInsets.fromLTRB(side, top, side, 0),
                alignment: AlignmentDirectional.topStart,
                child: DetailHold(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: wide
                          ? math.min(
                              PhoneDetail._textWidth,
                              size.width * 0.6 - side,
                            )
                          : PhoneDetail._textWidth,
                    ),
                    child: header,
                  ),
                ),
              ),
            ],
          ),
        ),
        ...slivers,
        SliverToBoxAdapter(child: SizedBox(height: padding.bottom + 32)),
      ],
    );
  }
}

/// A page that scrolls under Back and [trailing].
class PhonePageFrame extends StatelessWidget {
  const PhonePageFrame({super.key, required this.slivers, this.trailing});

  final List<Widget> slivers;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ColoredBox(color: AppColorScheme.background),
      PhoneScrollShade(
        height: 84,
        child: CustomScrollView(slivers: slivers),
      ),
      PhoneTopBar(trailing: trailing),
    ],
  );
}

/// Settles a shade over the clock and the [height] under it as [child]
/// scrolls, so nothing runs through what stands there.
class PhoneScrollShade extends StatefulWidget {
  const PhoneScrollShade({
    super.key,
    required this.height,
    required this.child,
  });

  final double height;
  final Widget child;

  @override
  State<PhoneScrollShade> createState() => _PhoneScrollShadeState();
}

class _PhoneScrollShadeState extends State<PhoneScrollShade> {
  /// How far the page scrolls before the shade is settled.
  static const _settled = 64.0;

  final _shade = ValueNotifier(0.0);

  @override
  void dispose() {
    _shade.dispose();
    super.dispose();
  }

  /// Turning the phone can move the page without a scroll, so its new
  /// measures count too.
  bool _onScroll(Notification notification) {
    final pixels = switch (notification) {
      ScrollUpdateNotification(depth: 0, :final metrics) ||
      ScrollMetricsNotification(depth: 0, :final metrics) => metrics.pixels,
      _ => null,
    };
    if (pixels != null) _shade.value = (pixels / _settled).clamp(0.0, 1.0);
    return false;
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      NotificationListener<Notification>(
        onNotification: _onScroll,
        child: widget.child,
      ),
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        height: MediaQuery.paddingOf(context).top + widget.height,
        child: IgnorePointer(
          child: ValueListenableBuilder(
            valueListenable: _shade,
            builder: (_, amount, _) {
              if (amount == 0) return const SizedBox.shrink();
              Color shade(double alpha) =>
                  AppColorScheme.background.withValues(alpha: alpha * amount);
              return _Shade(
                colors: [shade(0.98), shade(0.9), shade(0)],
                stops: const [0, 0.62, 1],
              );
            },
          ),
        ),
      ),
    ],
  );
}

/// Artwork under a phone page's text: light over the top of the picture, dark
/// where the small text starts, and gone into the page below it.
class PhoneArtShade extends StatelessWidget {
  const PhoneArtShade({
    super.key,
    required this.wide,
    required this.textTop,
    required this.fade,
    required this.child,
    this.darker = 0,
  });

  final bool wide;

  /// Where the small text starts, which is where the shade is settled.
  final double textTop;

  /// How far under [textTop] the picture is gone.
  final double fade;
  final Widget child;

  /// A shade over the whole picture.
  final double darker;

  @override
  Widget build(BuildContext context) {
    final page = AppColorScheme.background;
    Color shade(double alpha) => page.withValues(alpha: alpha);
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          child,
          if (darker > 0) ColoredBox(color: shade(darker)),
          if (wide) ...[
            _Shade(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [shade(0.94), shade(0.86), shade(0.12)],
              stops: const [0, 0.6, 1],
            ),
            _Shade(
              colors: [shade(0.35), shade(0), shade(0), page],
              stops: const [0, 0.25, 0.6, 1],
            ),
          ] else
            LayoutBuilder(
              builder: (context, constraints) {
                final height = constraints.maxHeight;
                double at(double y) => (y / height).clamp(0.0, 1.0);
                return _Shade(
                  colors: [
                    shade(0.55),
                    shade(0.16),
                    shade(0.16),
                    shade(0.5),
                    shade(0.84),
                    page,
                  ],
                  stops: [
                    0,
                    at(textTop * 0.3),
                    at(textTop - fade * 1.9),
                    at(textTop - fade * 0.8),
                    at(textTop),
                    1,
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _Shade extends StatelessWidget {
  const _Shade({
    required this.colors,
    required this.stops,
    this.begin = Alignment.topCenter,
    this.end = Alignment.bottomCenter,
  });

  final List<Color> colors;
  final List<double> stops;
  final Alignment begin;
  final Alignment end;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: begin,
        end: end,
        colors: colors,
        stops: stops,
      ),
    ),
  );
}

/// Back on the left and [trailing] on the right, over the page. While the page
/// is still filling in, the screen's own Back button stands in the same place.
class PhoneTopBar extends StatelessWidget {
  const PhoneTopBar({super.key, this.trailing});

  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    if (DetailHoldScope.isHeld(context)) return const SizedBox.shrink();
    final side = PhoneDetail.sideOf(context) - 5;
    return PositionedDirectional(
      top: MediaQuery.paddingOf(context).top + 15,
      start: side,
      end: side,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          PhoneRoundButton(
            icon: Icons.arrow_back,
            label: AppLocalizations.of(context).back,
            onTap: () => context.popOrHome(),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// A round button that reads over any picture.
class PhoneRoundButton extends StatelessWidget {
  const PhoneRoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Pressable(
    label: label,
    onTap: onTap,
    color: AppColorScheme.background.withValues(alpha: 0.6),
    border: PhoneDetail.text.withValues(alpha: 0.2),
    child: SizedBox.square(
      dimension: 42,
      child: Icon(icon, size: 22, color: PhoneDetail.text),
    ),
  );
}

/// The title art, or the title itself, resting on the facts under it. Its
/// height is the same for every title, so the text always starts where the
/// shade is.
class PhoneTitle extends StatelessWidget {
  const PhoneTitle({super.key, required this.title, this.logo});

  final String title;
  final Widget? logo;

  static const height = 104.0;
  static const logoWidth = 260.0;
  static const _gap = 12.0;

  static double logoHeightOf(BuildContext context) =>
      PhoneDetail.isShort(context) ? 54 : height - _gap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: logoHeightOf(context) + _gap,
    child: Padding(
      padding: const EdgeInsets.only(bottom: _gap),
      child: Align(
        alignment: AlignmentDirectional.bottomStart,
        child:
            logo ??
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.bottomStart,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: math.min(
                    MediaQuery.sizeOf(context).width -
                        PhoneDetail.sideOf(context) * 2,
                    PhoneDetail._textWidth,
                  ),
                ),
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: titleStyle,
                ),
              ),
            ),
      ),
    ),
  );

  static TextStyle get titleStyle => TextStyle(
    color: PhoneDetail.text,
    fontSize: 32,
    height: 1.1,
    letterSpacing: -0.6,
    fontWeight: FontWeight.w800,
    shadows: const [Shadow(blurRadius: 12, color: Color(0x99000000))],
  );
}

/// A line of facts that wraps, text or a widget each.
class PhoneFacts extends StatelessWidget {
  const PhoneFacts({super.key, required this.facts});

  final List<Object> facts;

  static TextStyle get style => TextStyle(
    color: PhoneDetail.text.withValues(alpha: 0.92),
    fontSize: 14,
    height: 1.3,
    fontWeight: FontWeight.w600,
  );

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (final fact in facts)
        fact is Widget
            ? fact
            : Text(
                '$fact',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
    ],
  );
}

/// The age rating in its outlined box.
class PhoneAgeRating extends StatelessWidget {
  const PhoneAgeRating(this.rating, {super.key});

  final String rating;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      border: Border.all(color: PhoneDetail.text.withValues(alpha: 0.5)),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(rating, style: PhoneFacts.style.copyWith(fontSize: 12)),
  );
}

/// Play, across the page.
class PhonePlayButton extends StatelessWidget {
  const PhonePlayButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon = Icons.play_arrow_rounded,
    this.onLongPress,
    this.focusNode,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final fill = AppColorScheme.buttonFocused;
    final ink = readableOnFocusFill(fill);
    return _Pressable(
      label: label,
      onTap: onTap,
      onLongPress: onLongPress,
      focusNode: focusNode,
      color: fill,
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 26, color: ink),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One of the buttons under Play: a picture alone, with its name for a screen
/// reader and a long press.
class PhoneActionButton extends StatelessWidget {
  const PhoneActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.onLongPress,
    this.active = false,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool active;
  final Color? color;

  @override
  Widget build(BuildContext context) => _Pressable(
    label: label,
    onTap: onTap,
    onLongPress: onLongPress,
    color: active ? AppColorScheme.selectedFill : PhoneDetail.fill,
    border: PhoneDetail.hairline,
    child: SizedBox(
      height: 46,
      child: Center(
        child: AdaptiveIcon(icon, size: 22, color: color ?? PhoneDetail.text),
      ),
    ),
  );
}

/// A pill that picks something, filled while it's the one picked.
class PhonePill extends StatelessWidget {
  const PhonePill({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.iconColor,
    this.detail,
    this.selected = false,
    this.onLongPress,
  });

  final String label;

  /// Fainter, after [label].
  final String? detail;
  final IconData? icon;
  final Color? iconColor;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final ink = selected ? AppColorScheme.selectedContent : PhoneDetail.text;
    final style = TextStyle(
      color: ink,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    );
    return _Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      selected: selected,
      color: selected
          ? AppColorScheme.selectedFill
          : PhoneDetail.text.withValues(alpha: 0.08),
      border: PhoneDetail.hairline,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 15),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon case final icon?) ...[
              Icon(icon, size: 18, color: iconColor ?? ink),
              const SizedBox(width: 7),
            ],
            Text(label, maxLines: 1, style: style),
            if (detail case final detail?) ...[
              const SizedBox(width: 7),
              Text(
                detail,
                maxLines: 1,
                style: style.copyWith(color: ink.withValues(alpha: 0.6)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A row of [PhonePill]s that scrolls sideways when it outgrows the page.
class PhonePillRow extends StatelessWidget {
  const PhonePillRow({super.key, required this.children, this.padding});

  final List<Widget> children;

  /// The page's own margins when null.
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding:
        padding ??
        EdgeInsets.symmetric(horizontal: PhoneDetail.sideOf(context)),
    child: Row(spacing: 8, children: children),
  );
}

class _Pressable extends StatelessWidget {
  const _Pressable({
    required this.onTap,
    required this.color,
    required this.child,
    this.label,
    this.border,
    this.onLongPress,
    this.focusNode,
    this.selected,
  });

  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Color color;
  final Color? border;
  final String? label;
  final bool? selected;
  final FocusNode? focusNode;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final border = this.border;
    final button = Material(
      color: color,
      shape: StadiumBorder(
        side: border == null ? BorderSide.none : BorderSide(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        focusNode: focusNode,
        onTap: onTap,
        onLongPress: onLongPress,
        child: child,
      ),
    );
    return Semantics(
      button: true,
      label: label,
      selected: selected,
      excludeSemantics: label != null,
      onTap: label == null ? null : onTap,
      child: button,
    );
  }
}

/// A description that opens in place. While it's cut short its last line ends
/// in More. With Show Full Descriptions on it is never cut.
class PhoneSynopsis extends StatefulWidget {
  const PhoneSynopsis({
    super.key,
    required this.text,
    this.lead,
    this.maxLines = 4,
  });

  final String text;

  /// Set apart in front of [text], as an episode's name is.
  final String? lead;
  final int maxLines;

  @override
  State<PhoneSynopsis> createState() => _PhoneSynopsisState();
}

class _PhoneSynopsisState extends State<PhoneSynopsis> {
  bool _open = false;

  @override
  void didUpdateWidget(PhoneSynopsis oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _open = false;
  }

  @override
  Widget build(BuildContext context) {
    // With what the text inherits, so it is measured as it is drawn.
    final style = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        color: PhoneDetail.text.withValues(alpha: 0.88),
        fontSize: 14.5,
        height: 1.45,
        fontWeight: FontWeight.w400,
      ),
    );
    final lead = widget.lead == null ? '' : '${widget.lead} · ';
    TextSpan span(String text, {String? more}) => TextSpan(
      style: style,
      children: [
        if (lead.isNotEmpty)
          TextSpan(
            text: lead,
            style: TextStyle(
              color: PhoneDetail.text,
              fontWeight: FontWeight.w600,
            ),
          ),
        TextSpan(text: text),
        if (more != null)
          TextSpan(
            text: more,
            style: TextStyle(
              color: AppColorScheme.accent,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
    final whole = span(widget.text);
    if (previewValue(context, UserPreferences.detailFullDescriptions)) {
      return Text.rich(whole);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: whole,
          maxLines: widget.maxLines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final cut = painter.didExceedMaxLines;
        if (!cut || _open) {
          painter.dispose();
          final text = Text.rich(whole);
          return cut
              ? GestureDetector(
                  onTap: () => setState(() => _open = false),
                  child: text,
                )
              : text;
        }
        final more = '… ${AppLocalizations.of(context).more}';
        final suffix = TextPainter(
          text: TextSpan(
            text: '$more ',
            style: style.copyWith(fontWeight: FontWeight.w600),
          ),
          textDirection: painter.textDirection,
          textScaler: painter.textScaler,
        )..layout();
        final rtl = painter.textDirection == TextDirection.rtl;
        final end = painter
            .getPositionForOffset(
              Offset(
                rtl ? suffix.width : painter.width - suffix.width,
                painter.height - 4,
              ),
            )
            .offset;
        painter.dispose();
        suffix.dispose();
        final kept = (end - lead.length).clamp(0, widget.text.length);
        return GestureDetector(
          onTap: () => setState(() => _open = true),
          child: Text.rich(
            span(widget.text.substring(0, kept).trimRight(), more: more),
            maxLines: widget.maxLines,
            overflow: TextOverflow.clip,
          ),
        );
      },
    );
  }
}

/// A watched mark for the corner of a picture.
class PhoneWatchedMark extends StatelessWidget {
  const PhoneWatchedMark({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    decoration: const BoxDecoration(
      color: Color(0xAD000000),
      shape: BoxShape.circle,
    ),
    child: const Icon(Icons.check_rounded, size: 15, color: Colors.white),
  );
}

/// One choice in [showPhoneMenu].
class PhoneMenuEntry {
  const PhoneMenuEntry({
    required this.label,
    required this.onTap,
    this.icon,
    this.iconBuilder,
    this.iconColor,
    this.value,
  });

  final String label;
  final IconData? icon;
  final Widget Function(double size, Color color)? iconBuilder;
  final Color? iconColor;

  /// What it's set to, on the far side of the row.
  final String? value;
  final VoidCallback onTap;
}

/// A sheet of choices from the bottom of the screen. The one picked runs once
/// the sheet has closed, since it may open another.
Future<void> showPhoneMenu(
  BuildContext context, {
  required String title,
  required List<PhoneMenuEntry> entries,
}) async {
  if (entries.isEmpty) return;
  final picked = await showFocusRestoringModalBottomSheet<VoidCallback>(
    context: context,
    backgroundColor: AppColorScheme.surface,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (sheet) => SingleChildScrollView(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(sheet).bottom + 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BottomNavSheetGrabber(color: PhoneDetail.text),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 6, 22, 8),
            child: Text(
              title,
              style: PhoneDetail.headingStyle,
            ),
          ),
          for (final entry in entries)
            ListTile(
              minTileHeight: 54,
              contentPadding: const EdgeInsets.symmetric(horizontal: 22),
              leading: switch (entry) {
                PhoneMenuEntry(:final icon?) => AdaptiveIcon(
                  icon,
                  size: 24,
                  color: entry.iconColor ?? PhoneDetail.soft,
                ),
                PhoneMenuEntry(:final iconBuilder?) => iconBuilder(
                  24,
                  entry.iconColor ?? PhoneDetail.soft,
                ),
                _ => null,
              },
              title: Text(
                entry.label,
                style: TextStyle(
                  color: PhoneDetail.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              trailing: entry.value == null
                  ? null
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 190),
                      child: Text(
                        entry.value!,
                        maxLines: 2,
                        textAlign: TextAlign.end,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: PhoneDetail.faint,
                          fontSize: 14,
                        ),
                      ),
                    ),
              onTap: () => Navigator.pop(sheet, entry.onTap),
            ),
        ],
      ),
    ),
  );
  picked?.call();
}
