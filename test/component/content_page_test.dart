import 'package:dlna_player/component/card/album_card.dart';
import 'package:dlna_player/component/card/container_card.dart';
import 'package:dlna_player/component/card/track_card.dart';
import 'package:dlna_player/component/player_widget.dart';
import 'package:dlna_player/component/tile_style.dart';
import 'package:dlna_player/model/content_arguments.dart';
import 'package:dlna_player/model/content_class.dart';
import 'package:dlna_player/model/raw_content.dart';
import 'package:dlna_player/view/content_page.dart';
import 'package:dlna_player/provider/player_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'player_widget_harness.dart';

void main() {
  const wide = Size(1100, 760);

  testWidgets('albums are shown as cover tiles with breadcrumb title', (tester) async {
    final albums = [
      RawContent(id: 'a1', title: 'Suite bergamasque', artist: 'Claude Debussy', numTracks: 4, classType: ContentClass.album),
      RawContent(id: 'a2', title: 'Gymnopédies', artist: 'Erik Satie', numTracks: 3, classType: ContentClass.album),
    ];
    await pumpPage(tester, const ContentPage(), size: wide, arguments: ContentArguments('Music', albums));

    expect(find.text('Music'), findsOneWidget);
    expect(find.text('Album'), findsOneWidget);
    expect(find.byType(AlbumCard), findsNWidgets(2));
    final playing = tester.widget<AlbumCard>(find.byType(AlbumCard).first);
    expect(playing.isPlaying, isTrue);

    await disposePlayerWidget(tester);
  });

  testWidgets('tracks are shown as rows', (tester) async {
    final tracks = [
      RawContent(id: 't1', title: 'Prélude', artist: 'Claude Debussy', duration: '0:04:52', classType: ContentClass.track),
      RawContent(id: 't2', title: 'Menuet', artist: 'Claude Debussy', duration: '0:04:59', classType: ContentClass.track),
    ];
    await pumpPage(tester, const ContentPage(), size: wide, arguments: ContentArguments('Music - Album', tracks));

    expect(find.text('Music / Album'), findsOneWidget);
    expect(find.byType(TrackCard), findsNWidgets(2));
    expect(find.text('04:52'), findsOneWidget);

    await disposePlayerWidget(tester);
  });

  testWidgets('albums in a list of other containers are shown as rows', (tester) async {
    final mixed = [
      RawContent(id: 'f1', title: 'Alle Titel', classType: ContentClass.folder),
      RawContent(id: 'a1', title: 'Suite bergamasque', artist: 'Claude Debussy', numTracks: 4, classType: ContentClass.album),
    ];
    await pumpPage(tester, const ContentPage(), size: const Size(390, 844), arguments: ContentArguments('Music', mixed));

    expect(find.byType(AlbumCard), findsNothing);
    expect(find.byType(ContainerCard), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    await disposePlayerWidget(tester);
  });

  testWidgets('other tiles in a list starting with an album are shown as rows', (tester) async {
    final mixed = [
      RawContent(id: 'a1', title: 'Suite bergamasque', artist: 'Claude Debussy', numTracks: 4, classType: ContentClass.album),
      RawContent(id: 'f1', title: 'Alle Titel', classType: ContentClass.folder),
    ];
    await pumpPage(tester, const ContentPage(), size: const Size(390, 844), arguments: ContentArguments('Music', mixed));

    expect(find.byType(AlbumCard), findsNothing);
    final sizes = find.byType(ContainerCard).evaluate().map((e) => tester.getSize(find.byWidget(e.widget))).toSet();
    expect(sizes, hasLength(1));
    expect(sizes.single.height, lessThan(100));

    await disposePlayerWidget(tester);
  });

  testWidgets('an album hit gets a tinted panel that is scrolled fully into view', (tester) async {
    final albums = [
      for (var i = 0; i < 40; i++) RawContent(id: 'a$i', title: 'Album $i', artist: 'Artist', classType: ContentClass.album),
    ];
    albums[2].title = 'Nocturnes';
    await pumpPage(tester, const ContentPage(), size: const Size(390, 844), arguments: ContentArguments('Music', albums));
    final highlight = TileStyle.highlight(Theme.of(tester.element(find.byType(ContentPage))).colorScheme);
    final panel = find.byWidgetPredicate((w) => w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).color == highlight);
    expect(panel, findsNothing);

    // The tile of the hit is fully visible, only the bottom of its panel is not.
    final grid = tester.getRect(find.byType(GridView));
    final tile = tester.getRect(find.ancestor(of: find.text('Nocturnes'), matching: find.byType(AlbumCard)));
    final controller = tester.widget<GridView>(find.byType(GridView)).controller!;
    controller.jumpTo(controller.offset + tile.bottom - grid.bottom + 3);
    await tester.pump();

    await tester.tap(find.byTooltip('Strg + S\nSucht in der angezeigten Liste'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'noct');
    await tester.pump(const Duration(milliseconds: 760));
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 2));

    expect(panel, findsOneWidget);
    final rect = tester.getRect(panel);
    expect(rect.contains(tester.getCenter(find.text('Nocturnes'))), isTrue);
    final visible = tester.getRect(find.byType(GridView));
    expect(rect.top, greaterThanOrEqualTo(visible.top));
    expect(rect.bottom, lessThanOrEqualTo(visible.bottom));

    await tester.pump(const Duration(seconds: 1));
    await disposePlayerWidget(tester);
  });

  testWidgets('container tiles all get the same size', (tester) async {
    final folders = [
      RawContent(id: 'f1', title: 'Album', classType: ContentClass.folder),
      RawContent(id: 'f2', title: 'Kürzlich hinzugefügt', genre: 'Klassik', numTracks: 12, classType: ContentClass.folder),
      RawContent(id: 'f3', title: 'Wiedergabelisten', classType: ContentClass.folder),
    ];
    await pumpPage(tester, const ContentPage(), size: const Size(390, 844), arguments: ContentArguments('Music', folders));

    final sizes = find.byType(ContainerCard).evaluate().map((e) => tester.getSize(find.byWidget(e.widget))).toSet();
    expect(sizes, hasLength(1));

    await disposePlayerWidget(tester);
  });

  testWidgets('search scrolls to the hit and jumps between hits', (tester) async {
    final tracks = [
      for (var i = 0; i < 80; i++) RawContent(id: 't$i', title: 'Track $i', artist: 'Artist', classType: ContentClass.track),
    ];
    tracks[60].title = 'Nocturne';
    tracks[70].title = 'Nocturne (live)';
    await pumpPage(tester, const ContentPage(), size: const Size(390, 844), arguments: ContentArguments('Music', tracks));
    expect(find.text('Nocturne'), findsNothing);

    await tester.tap(find.byTooltip('Strg + S\nSucht in der angezeigten Liste'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'noct');
    // Searching waits 750 ms after the last key stroke.
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('1 / 2'), findsNothing);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 2));

    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('Nocturne'), findsOneWidget);
    bool highlighted(String title) => tester.widget<TrackCard>(find.ancestor(of: find.text(title), matching: find.byType(TrackCard))).highlighted;
    expect(highlighted('Nocturne'), isTrue);

    await tester.tap(find.byTooltip('Nächster Treffer (↓)'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 2));
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.text('Nocturne (live)'), findsOneWidget);
    expect(highlighted('Nocturne (live)'), isTrue);

    await tester.tap(find.byTooltip('Vorheriger Treffer (↑)'));
    await tester.pump();
    expect(find.text('1 / 2'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(find.text('2 / 2'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(find.text('1 / 2'), findsOneWidget);

    await disposePlayerWidget(tester);
  });

  testWidgets('Ctrl+S still opens the search after it was closed with Escape', (tester) async {
    final tracks = [RawContent(id: 't0', title: 'Track 0', artist: 'Artist', classType: ContentClass.track)];
    await pumpPage(tester, const ContentPage(), size: wide, arguments: ContentArguments('Music', tracks));

    Future<void> pressCtrlS() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
    }

    await pressCtrlS();
    expect(find.byType(TextField), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byType(TextField), findsNothing);

    await pressCtrlS();
    expect(find.byType(TextField), findsOneWidget);

    await disposePlayerWidget(tester);
  });

  testWidgets('Ctrl+S still opens the search after Escape, when nothing had the focus before', (tester) async {
    final tracks = [RawContent(id: 't0', title: 'Track 0', artist: 'Artist', classType: ContentClass.track)];
    await pumpPage(tester, const ContentPage(), size: wide, arguments: ContentArguments('Music', tracks));
    // E.g. after a click, the focus rests on the route's scope above the page's shortcuts.
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();

    await tester.tap(find.byTooltip('Strg + S\nSucht in der angezeigten Liste'));
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byType(TextField), findsNothing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);

    await disposePlayerWidget(tester);
  });

  testWidgets('macOS uses Cmd+S for the search, Cmd+F for the filter and Cmd+Backspace to clear it', (tester) async {
    final tracks = [RawContent(id: 't0', title: 'Track 0', artist: 'Artist', classType: ContentClass.track)];
    await pumpPage(tester, const ContentPage(), size: wide, arguments: ContentArguments('Music', tracks));

    Future<void> press(LogicalKeyboardKey modifier, LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(modifier);
      await tester.pump();
    }

    expect(find.byTooltip('Cmd + S\nSucht in der angezeigten Liste'), findsOneWidget);
    expect(find.byTooltip('Cmd + F\nFiltert die angezeigte Liste'), findsOneWidget);

    await press(LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyS);
    expect(find.byType(TextField), findsNothing);
    await press(LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.keyS);
    expect(find.byType(TextField), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await press(LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.keyF);
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 2));
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'track');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 2));
    expect(find.text('track'), findsOneWidget);
    expect(find.byTooltip('Cmd + Backspace\nLöscht den Suchbegriff'), findsOneWidget);

    await press(LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyX);
    expect(find.text('track'), findsOneWidget);
    await press(LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.backspace);
    expect(find.text('track'), findsNothing);

    // In the find bar Cmd+Backspace edits the text as usual on the Mac.
    await press(LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.keyS);
    await tester.enterText(find.byType(TextField), 'abc');
    await press(LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.backspace);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    await tester.pump(const Duration(seconds: 1));

    await disposePlayerWidget(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('the player gets the focus back after Escape, so the arrow keys reach it', (tester) async {
    final tracks = [RawContent(id: 't0', title: 'Track 0', artist: 'Artist', classType: ContentClass.track)];
    await pumpPage(tester, const ContentPage(), size: wide, arguments: ContentArguments('Music', tracks));
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();

    await tester.tap(find.byTooltip('Strg + S\nSucht in der angezeigten Liste'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    final focused = FocusManager.instance.primaryFocus!.context!;
    expect(focused.findAncestorWidgetOfExactType<PlayerWidget>(), isNotNull);

    await disposePlayerWidget(tester);
  });

  testWidgets('Enter plays the current hit, also while the debounce is pending', (tester) async {
    final tracks = [
      for (var i = 0; i < 80; i++)
        RawContent(
          id: 't$i',
          title: i == 60 ? 'Nocturne' : 'Track $i',
          artist: 'Artist',
          trackUrl: 'http://localhost/t$i.mp3',
          classType: ContentClass.track,
        ),
    ];
    await pumpPage(tester, const ContentPage(), size: const Size(390, 844), arguments: ContentArguments('Music', tracks));

    await tester.tap(find.byTooltip('Strg + S\nSucht in der angezeigten Liste'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'noct');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    await tester.pump();

    expect(find.text('1 / 1'), findsOneWidget);
    final container = ProviderScope.containerOf(tester.element(find.byType(ContentPage)));
    expect(container.read(trackProvider).id, 't60');
    expect(container.read(playlistIndexProvider), 60);
    // The player must start at the chosen track, not at the first one of the list.
    expect((container.read(playlistProvider.notifier) as FakePlaylist).initialIndex, 60);

    await disposePlayerWidget(tester);
  });

  for (final size in [const Size(390, 844), const Size(1100, 760)]) {
    testWidgets('scrolls the active track into view at $size', (tester) async {
      final tracks = [
        for (var i = 0; i < 600; i++) RawContent(id: 't$i', title: 'Track $i', artist: 'Artist', classType: ContentClass.track),
      ];
      await pumpPage(tester, const ContentPage(), size: size, arguments: ContentArguments('Music', tracks));
      final container = ProviderScope.containerOf(tester.element(find.byType(ContentPage)));
      await container.read(playlistProvider.notifier).setPlaylist(tracks);

      for (final index in [70, 400, 401, 550, 3]) {
        container.read(playlistIndexProvider.notifier).setIndex(index);
        await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 2));

        final grid = tester.getRect(find.byType(GridView));
        final tile = tester.getRect(find.ancestor(of: find.text('Track $index'), matching: find.byType(TrackCard)));
        expect(grid.top <= tile.top && tile.bottom <= grid.bottom, isTrue, reason: 'Track $index at $tile outside $grid');
      }

      await disposePlayerWidget(tester);
    });
  }
}
