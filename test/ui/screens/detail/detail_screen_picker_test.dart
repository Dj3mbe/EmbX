import 'package:flutter_test/flutter_test.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/ui/screens/detail/detail_screen_picker.dart';
import 'package:embx/util/platform_detection.dart';

typedef _Row = ({
  String? type,
  DetailScreenStyle style,
  bool tree,
  DetailScreen expected,
});

void main() {
  setUp(() => PlatformDetection.setInterfaceLayout(InterfaceLayout.desktop));
  tearDown(
    () => PlatformDetection.setInterfaceLayout(InterfaceLayout.automatic),
  );

  const s = DetailScreenStyle.values;
  final rows = <_Row>[
    // With no tree, each style draws its own page or hands it on.
    for (final type in ['Movie', 'Series', 'Season', 'Episode', 'BoxSet'])
      for (final (style, screen) in [
        (DetailScreenStyle.classic, DetailScreen.classic),
        (DetailScreenStyle.modern, DetailScreen.modern),
        (DetailScreenStyle.spotlight, DetailScreen.spotlight),
        (DetailScreenStyle.nouveau, DetailScreen.nouveau),
        (DetailScreenStyle.minimalist, DetailScreen.minimalist),
        (DetailScreenStyle.stage, DetailScreen.stage),
        (DetailScreenStyle.premiere, DetailScreen.premiere),
        (DetailScreenStyle.frost, DetailScreen.frost),
        (DetailScreenStyle.marquee, DetailScreen.marquee),
        (DetailScreenStyle.quickLook, DetailScreen.modern),
      ])
        (type: type, style: style, tree: false, expected: screen),
    for (final (type, style, screen) in [
      ('Person', DetailScreenStyle.classic, DetailScreen.classic),
      ('Person', DetailScreenStyle.minimalist, DetailScreen.spotlight),
      ('Person', DetailScreenStyle.stage, DetailScreen.modern),
      ('Person', DetailScreenStyle.marquee, DetailScreen.marquee),
      ('MusicAlbum', DetailScreenStyle.nouveau, DetailScreen.nouveau),
      ('MusicArtist', DetailScreenStyle.nouveau, DetailScreen.nouveau),
      ('AudioBook', DetailScreenStyle.nouveau, DetailScreen.nouveau),
      ('Book', DetailScreenStyle.nouveau, DetailScreen.nouveau),
      ('BookSeries', DetailScreenStyle.nouveau, DetailScreen.nouveau),
      ('MusicAlbum', DetailScreenStyle.frost, DetailScreen.modern),
      ('Playlist', DetailScreenStyle.spotlight, DetailScreen.modern),
      ('Playlist', DetailScreenStyle.minimalist, DetailScreen.modern),
      ('Playlist', DetailScreenStyle.marquee, DetailScreen.marquee),
      ('Book', DetailScreenStyle.classic, DetailScreen.classic),
    ])
      (type: type, style: style, tree: false, expected: screen),

    // With the details tree on, the titles it lays out take it whatever the
    // style.
    for (final type in [
      'Movie',
      'Series',
      'Season',
      'Episode',
      'BoxSet',
      'MusicVideo',
    ])
      for (final style in s)
        (
          type: type,
          style: style,
          tree: true,
          expected: DetailScreen.detailsTree,
        ),

    // Everything else goes where it would with no tree.
    for (final (type, style, screen) in [
      ('MusicAlbum', DetailScreenStyle.classic, DetailScreen.classic),
      ('MusicAlbum', DetailScreenStyle.marquee, DetailScreen.marquee),
      ('MusicAlbum', DetailScreenStyle.stage, DetailScreen.modern),
      ('MusicArtist', DetailScreenStyle.spotlight, DetailScreen.spotlight),
      ('Playlist', DetailScreenStyle.nouveau, DetailScreen.modern),
      ('MusicAlbum', DetailScreenStyle.nouveau, DetailScreen.nouveau),
      ('Book', DetailScreenStyle.nouveau, DetailScreen.nouveau),
      ('AudioBook', DetailScreenStyle.minimalist, DetailScreen.spotlight),
      ('Person', DetailScreenStyle.classic, DetailScreen.classic),
      ('Person', DetailScreenStyle.nouveau, DetailScreen.nouveau),
    ])
      (type: type, style: style, tree: true, expected: screen),
  ];

  test('every kind lands on its page, with the details tree on or off', () {
    for (final row in rows) {
      expect(
        pickDetailScreen(
          type: row.type,
          style: row.style,
          detailsTree: row.tree,
        ),
        row.expected,
        reason: '${row.type} in ${row.style.name}, tree ${row.tree}',
      );
    }
  });

  test('a person takes the person tree whenever the theme has one', () {
    for (final style in s) {
      for (final detailsTree in [false, true]) {
        expect(
          pickDetailScreen(
            type: 'Person',
            style: style,
            detailsTree: detailsTree,
            personTree: true,
          ),
          DetailScreen.personTree,
        );
      }
    }
    // The person tree is for people only.
    expect(
      pickDetailScreen(
        type: 'Movie',
        style: DetailScreenStyle.classic,
        personTree: true,
      ),
      DetailScreen.classic,
    );
  });

  test("a person opens EmbX's own page on TV", () {
    PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
    for (final style in s) {
      expect(
        pickDetailScreen(type: 'Person', style: style),
        DetailScreen.embxPerson,
      );
      expect(
        pickDetailScreen(type: 'Person', style: style, kidsMode: true),
        DetailScreen.spotlight,
      );
    }
  });

  test('a phone has one page for every title, whatever style was picked', () {
    PlatformDetection.setInterfaceLayout(InterfaceLayout.phone);
    for (final style in s) {
      for (final (type, screen) in [
        ('Movie', DetailScreen.embx),
        ('Series', DetailScreen.embx),
        ('Season', DetailScreen.embx),
        ('Episode', DetailScreen.embx),
        (null, DetailScreen.embx),
        ('Person', DetailScreen.embxPerson),
      ]) {
        expect(
          pickDetailScreen(type: type, style: style),
          screen,
          reason: '$type in ${style.name}',
        );
      }
      expect(
        pickDetailScreen(type: 'Movie', style: style, kidsMode: true),
        DetailScreen.kids,
      );
      expect(
        pickDetailScreen(type: 'Movie', style: style, detailsTree: true),
        DetailScreen.embx,
      );
      for (final kidsMode in [false, true]) {
        for (final (type, screen) in [
          ('Episode', DetailScreen.embx),
          ('BoxSet', DetailScreen.embx),
          ('Person', DetailScreen.embxPerson),
          ('Playlist', DetailScreen.phonePlaylist),
        ]) {
          expect(
            pickDetailScreen(
              type: type,
              style: style,
              kidsMode: kidsMode,
              detailsTree: true,
              personTree: true,
            ),
            screen,
            reason: '$type in ${style.name}, Kids Mode $kidsMode',
          );
        }
      }
    }
  });

  test('Kids Mode keeps its own pages and never takes a tree', () {
    for (final style in s) {
      for (final (type, screen) in [
        ('Movie', DetailScreen.kids),
        ('Series', DetailScreen.kids),
        ('Episode', DetailScreen.minimalist),
        ('Person', DetailScreen.spotlight),
        ('Playlist', DetailScreen.modern),
      ]) {
        expect(
          pickDetailScreen(
            type: type,
            style: style,
            kidsMode: true,
            detailsTree: true,
            personTree: true,
          ),
          screen,
          reason: '$type in ${style.name}',
        );
      }
    }
  });

  test("Quick Look's drawer only draws what Stage does", () {
    expect(
      pickDetailScreen(
        type: 'Movie',
        style: DetailScreenStyle.quickLook,
        quickLook: true,
      ),
      DetailScreen.quickLook,
    );
    for (final type in ['Person', 'MusicAlbum', 'Playlist']) {
      expect(
        pickDetailScreen(
          type: type,
          style: DetailScreenStyle.quickLook,
          quickLook: true,
        ),
        DetailScreen.none,
      );
    }
  });

  test('a page opened by id loads as a title until its type is known', () {
    for (final style in s) {
      expect(
        pickDetailScreen(type: null, style: style, detailsTree: true),
        DetailScreen.detailsTree,
        reason: style.name,
      );
    }
    for (final (style, skeleton) in [
      (DetailScreenStyle.stage, DetailScreenStyle.stage),
      (DetailScreenStyle.premiere, DetailScreenStyle.premiere),
      (DetailScreenStyle.frost, DetailScreenStyle.frost),
      (DetailScreenStyle.minimalist, DetailScreenStyle.minimalist),
      (DetailScreenStyle.quickLook, DetailScreenStyle.modern),
    ]) {
      expect(
        pickDetailScreen(type: null, style: style).skeletonStyle,
        skeleton,
        reason: style.name,
      );
    }
    expect(
      pickDetailScreen(
        type: null,
        style: DetailScreenStyle.stage,
        kidsMode: true,
      ).skeletonStyle,
      DetailScreenStyle.minimalist,
    );
  });

  test('a loading tree page wears Stage\'s skeleton', () {
    expect(DetailScreen.detailsTree.skeletonStyle, DetailScreenStyle.stage);
    expect(DetailScreen.personTree.skeletonStyle, DetailScreenStyle.stage);
    expect(DetailScreen.kids.skeletonStyle, DetailScreenStyle.minimalist);
    expect(DetailScreen.marquee.skeletonStyle, DetailScreenStyle.marquee);
  });
}
