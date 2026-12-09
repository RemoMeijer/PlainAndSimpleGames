import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/klondike/board.dart';
import 'package:plainsimplegames/games/klondike/prefs.dart';
import 'package:plainsimplegames/games/klondike/screen.dart';
import 'package:plainsimplegames/retro/background.dart';
import 'package:plainsimplegames/session/win_card.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'harness.dart';

/// Pins where the Solitaire screen puts its chips, title, board, a few cards and the win card,
/// in points, at several sizes, insets, text scales and deck sides. Written on the screen
/// before it moved onto the shared game frame (#121): the frame must not move a single point.

typedef _Case = ({
  String name,
  Size screen,
  EdgeInsets padding,
  double gestureBottom,
  double textScale,
  DeckSide deck,
});

const List<_Case> _cases = [
  (
    name: '360x640',
    screen: Size(360, 640),
    padding: EdgeInsets.zero,
    gestureBottom: 0,
    textScale: 1,
    deck: DeckSide.right,
  ),
  (
    name: '412x915 insets',
    screen: Size(412, 915),
    padding: EdgeInsets.only(top: 24, bottom: 48),
    gestureBottom: 0,
    textScale: 1,
    deck: DeckSide.right,
  ),
  (
    name: '412x915 2x text deck left',
    screen: Size(412, 915),
    padding: EdgeInsets.only(top: 24),
    gestureBottom: 0,
    textScale: 2,
    deck: DeckSide.left,
  ),
  (
    name: '360x780 gesture zone',
    screen: Size(360, 780),
    padding: EdgeInsets.only(bottom: 20),
    gestureBottom: 60,
    textScale: 1,
    deck: DeckSide.right,
  ),
  (
    name: '800x360',
    screen: Size(800, 360),
    padding: EdgeInsets.only(top: 24),
    gestureBottom: 0,
    textScale: 1,
    deck: DeckSide.right,
  ),
  (
    name: '844x390 side insets',
    screen: Size(844, 390),
    padding: EdgeInsets.fromLTRB(47, 0, 47, 21),
    gestureBottom: 0,
    textScale: 1,
    deck: DeckSide.right,
  ),
  (
    name: '844x390 side insets deck left',
    screen: Size(844, 390),
    padding: EdgeInsets.fromLTRB(47, 0, 47, 21),
    gestureBottom: 0,
    textScale: 1,
    deck: DeckSide.left,
  ),
  (
    name: '844x390 2x text',
    screen: Size(844, 390),
    padding: EdgeInsets.fromLTRB(47, 0, 47, 21),
    gestureBottom: 0,
    textScale: 2,
    deck: DeckSide.right,
  ),
  (
    name: '844x390 2x text deck left',
    screen: Size(844, 390),
    padding: EdgeInsets.fromLTRB(47, 0, 47, 21),
    gestureBottom: 0,
    textScale: 2,
    deck: DeckSide.left,
  ),
  (
    name: '1024x768 tablet',
    screen: Size(1024, 768),
    padding: EdgeInsets.only(top: 24),
    gestureBottom: 0,
    textScale: 1,
    deck: DeckSide.right,
  ),
];

Future<KlondikeController> _pump(
  WidgetTester tester,
  _Case c, {
  bool won = false,
}) async {
  if (c.gestureBottom > 0) {
    tester.view.systemGestureInsets = FakeViewPadding(
      bottom: c.gestureBottom * 3,
    );
  }
  final settings = await loadSettings(tester, tempStorage());
  settings.setPrefs(klondikePrefs, KlondikePrefs(deck: c.deck));
  return pumpScreen(
    tester,
    settings: settings,
    screen: c.screen,
    padding: c.padding,
    textScale: c.textScale,
    rules: won ? TestRules(startState: nearWon) : null,
    reduceMotion: won,
  );
}

/// Every pinned rect on screen, by name.
Map<String, Rect> _measure(WidgetTester tester, KlondikeState state) {
  final boardFinder = find.byType(KlondikeBoard);
  final board = tester.widget<KlondikeBoard>(boardFinder);
  final background = tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((p) => p.painter)
      .whereType<BackgroundPainter>()
      .single;
  return {
    for (final name in ['Home', 'Settings', 'Statistics', 'Undo', 'Deal again'])
      name: tester.getRect(chip(name)),
    'title': tester.getRect(find.text('SOLITAIRE')),
    'moves': tester.getRect(find.textContaining('MOVES')),
    'board': tester.getRect(boardFinder),
    // The room the board keeps free, and the background's top bar.
    'board.keep': Rect.fromLTRB(
      board.rail,
      board.top,
      background.top,
      board.bottom,
    ),
    'stock': shownRect(tester, state.piles[stockPile].last),
    for (var c = 0; c < columnCount; c++)
      'column $c': shownRect(tester, state.piles[firstColumnPile + c].last),
  };
}

String _show(Rect r) => [
  r.left,
  r.top,
  r.right,
  r.bottom,
].map((v) => v.toStringAsFixed(3)).join(', ');

void main() {
  for (final c in _cases) {
    testWidgets('${c.name}: chips, title, board and cards stay put', (
      tester,
    ) async {
      final controller = await _pump(tester, c);
      final measured = _measure(tester, controller.state);
      final pinned = _pinned[c.name];
      if (pinned == null) {
        // No pins for a new case yet: the failure lists what to pin.
        fail(
          [
            '${c.name}:',
            for (final MapEntry(:key, :value) in measured.entries)
              "  '$key': '${_show(value)}',",
          ].join('\n'),
        );
      }
      expect(measured.keys.toSet(), pinned.keys.toSet());
      for (final MapEntry(:key, :value) in measured.entries) {
        expect(_show(value), pinned[key], reason: key);
      }
    });
  }

  for (final c in [_cases[1], _cases[5], _cases[6]]) {
    testWidgets('${c.name}: the win card lies where it did', (tester) async {
      await _pump(tester, c, won: true);
      await tapCard(tester, card('Qd'));
      await tester.pump();
      final rect = _show(tester.getRect(find.byType(WinCard)));
      expect(rect, _pinnedWin[c.name], reason: rect);
    });
  }

  for (final c in [_cases[5], _cases[6]]) {
    testWidgets('${c.name}: the title stays put once the win card is up', (
      tester,
    ) async {
      await _pump(tester, c, won: true);
      await tapCard(tester, card('Qd'));
      await tester.pumpAndSettle();
      expect(find.byType(WinCard), findsOneWidget);
      // The table's title comes before the win card's caption and figures.
      final rects = [
        _show(tester.getRect(find.text('SOLITAIRE').first)),
        _show(tester.getRect(find.textContaining('MOVES').first)),
      ];
      expect(rects, _pinnedWonTitle[c.name], reason: '$rects');
    });
  }
}

const Map<String, Map<String, String>> _pinned = {
  '360x640': {
    'Home': '14.000, 26.000, 58.000, 70.000',
    'Settings': '302.000, 26.000, 346.000, 70.000',
    'Statistics': '250.000, 26.000, 294.000, 70.000',
    'Undo': '18.000, 566.000, 131.000, 610.000',
    'Deal again': '184.000, 573.829, 342.000, 610.000',
    'title': '83.680, 34.000, 228.400, 51.000',
    'moves': '112.770, 56.000, 197.890, 69.000',
    'board': '0.000, 0.000, 360.000, 640.000',
    'board.keep': '216.200, 78.000, 78.000, 86.000',
    'stock': '305.890, 89.243, 350.000, 151.732',
    'column 0': '10.000, 176.489, 54.110, 238.978',
    'column 1': '59.315, 185.675, 103.425, 248.164',
    'column 2': '108.630, 194.861, 152.740, 257.350',
    'column 3': '157.945, 204.047, 202.055, 266.536',
    'column 4': '207.260, 213.233, 251.370, 275.722',
    'column 5': '256.575, 222.419, 300.685, 284.908',
    'column 6': '305.890, 231.605, 350.000, 294.094',
  },
  '412x915 insets': {
    'Home': '14.000, 26.000, 58.000, 70.000',
    'Settings': '354.000, 26.000, 398.000, 70.000',
    'Statistics': '302.000, 26.000, 346.000, 70.000',
    'Undo': '18.000, 823.000, 131.000, 867.000',
    'Deal again': '210.000, 824.877, 394.000, 867.000',
    'title': '109.680, 34.000, 254.400, 51.000',
    'moves': '138.770, 56.000, 223.890, 69.000',
    'board': '0.000, 24.000, 412.000, 867.000',
    'board.keep': '216.200, 54.000, 78.000, 56.000',
    'stock': '351.144, 88.821, 402.000, 160.868',
    'column 0': '10.000, 186.046, 60.856, 258.093',
    'column 1': '66.857, 196.637, 117.714, 268.684',
    'column 2': '123.715, 207.228, 174.571, 279.274',
    'column 3': '180.572, 217.819, 231.428, 289.865',
    'column 4': '237.429, 228.410, 288.285, 300.456',
    'column 5': '294.286, 239.000, 345.143, 311.047',
    'column 6': '351.144, 249.591, 402.000, 321.638',
  },
  '412x915 2x text deck left': {
    'Home': '14.000, 26.000, 58.000, 70.000',
    'Settings': '354.000, 26.000, 398.000, 70.000',
    'Statistics': '302.000, 26.000, 346.000, 70.000',
    'Undo': '18.000, 841.000, 175.000, 885.000',
    'Deal again': '210.000, 858.210, 394.000, 885.000',
    'title': '69.622, 34.000, 294.000, 64.187',
    'moves': '113.873, 68.626, 248.489, 92.598',
    'board': '0.000, 24.000, 412.000, 915.000',
    'board.keep': '216.200, 83.200, 107.200, 86.000',
    'stock': '10.000, 118.021, 60.856, 190.068',
    'column 0': '10.000, 215.246, 60.856, 287.293',
    'column 1': '66.857, 225.837, 117.714, 297.884',
    'column 2': '123.715, 236.428, 174.571, 308.474',
    'column 3': '180.572, 247.019, 231.428, 319.065',
    'column 4': '237.429, 257.610, 288.285, 329.656',
    'column 5': '294.286, 268.200, 345.143, 340.247',
    'column 6': '351.144, 278.791, 402.000, 350.838',
  },
  '360x780 gesture zone': {
    'Home': '14.000, 26.000, 58.000, 70.000',
    'Settings': '302.000, 26.000, 346.000, 70.000',
    'Statistics': '250.000, 26.000, 294.000, 70.000',
    'Undo': '18.000, 676.000, 131.000, 720.000',
    'Deal again': '184.000, 683.829, 342.000, 720.000',
    'title': '83.680, 34.000, 228.400, 51.000',
    'moves': '112.770, 56.000, 197.890, 69.000',
    'board': '0.000, 0.000, 360.000, 720.000',
    'board.keep': '216.200, 78.000, 78.000, 56.000',
    'stock': '305.890, 89.243, 350.000, 151.732',
    'column 0': '10.000, 176.489, 54.110, 238.978',
    'column 1': '59.315, 185.675, 103.425, 248.164',
    'column 2': '108.630, 194.861, 152.740, 257.350',
    'column 3': '157.945, 204.047, 202.055, 266.536',
    'column 4': '207.260, 213.233, 251.370, 275.722',
    'column 5': '256.575, 222.419, 300.685, 284.908',
    'column 6': '305.890, 231.605, 350.000, 294.094',
  },
  '800x360': {
    'Home': '12.000, 36.000, 204.200, 80.000',
    'Settings': '12.000, 88.000, 204.200, 132.000',
    'Statistics': '12.000, 140.000, 204.200, 184.000',
    'Undo': '12.000, 304.000, 204.200, 348.000',
    'Deal again': '595.800, 36.000, 788.000, 80.000',
    'title': '621.580, 104.000, 766.300, 121.000',
    'moves': '650.670, 126.000, 735.790, 139.000',
    'board': '0.000, 24.000, 800.000, 360.000',
    'board.keep': '216.200, 54.000, 24.000, 86.000',
    'stock': '746.964, 287.301, 788.000, 345.435',
    'column 0': '267.495, 34.000, 308.531, 92.134',
    'column 1': '313.373, 42.546, 354.409, 100.680',
    'column 2': '359.251, 51.091, 400.287, 109.226',
    'column 3': '405.129, 59.637, 446.165, 117.771',
    'column 4': '451.008, 68.183, 492.044, 126.317',
    'column 5': '496.886, 76.729, 537.922, 134.863',
    'column 6': '542.764, 85.274, 583.800, 143.409',
  },
  '844x390 side insets': {
    'Home': '59.000, 12.000, 251.200, 56.000',
    'Settings': '59.000, 64.000, 251.200, 108.000',
    'Statistics': '59.000, 116.000, 251.200, 160.000',
    'Undo': '59.000, 313.000, 251.200, 357.000',
    'Deal again': '592.800, 12.000, 785.000, 56.000',
    'title': '618.580, 80.000, 763.300, 97.000',
    'moves': '647.670, 102.000, 732.790, 115.000',
    'board': '47.000, 0.000, 797.000, 369.000',
    'board.keep': '216.200, 78.000, 0.000, 65.000',
    'stock': '749.546, 304.557, 785.000, 354.784',
    'column 0': '307.518, 10.000, 342.972, 60.227',
    'column 1': '347.156, 17.383, 382.610, 67.610',
    'column 2': '386.794, 24.767, 422.248, 74.994',
    'column 3': '426.432, 32.150, 461.886, 82.377',
    'column 4': '466.070, 39.533, 501.524, 89.760',
    'column 5': '505.708, 46.917, 541.162, 97.144',
    'column 6': '545.346, 54.300, 580.800, 104.527',
  },
  '844x390 side insets deck left': {
    'Home': '59.000, 12.000, 251.200, 56.000',
    'Settings': '59.000, 64.000, 251.200, 108.000',
    'Statistics': '59.000, 116.000, 251.200, 160.000',
    'Undo': '592.800, 313.000, 785.000, 357.000',
    'Deal again': '592.800, 12.000, 785.000, 56.000',
    'title': '618.580, 80.000, 763.300, 97.000',
    'moves': '647.670, 102.000, 732.790, 115.000',
    'board': '47.000, 0.000, 797.000, 369.000',
    'board.keep': '216.200, 78.000, 0.000, 65.000',
    'stock': '59.000, 304.557, 94.454, 354.784',
    'column 0': '263.200, 10.000, 298.654, 60.227',
    'column 1': '302.838, 17.383, 338.292, 67.610',
    'column 2': '342.476, 24.767, 377.930, 74.994',
    'column 3': '382.114, 32.150, 417.568, 82.377',
    'column 4': '421.752, 39.533, 457.206, 89.760',
    'column 5': '461.390, 46.917, 496.844, 97.144',
    'column 6': '501.028, 54.300, 536.482, 104.527',
  },
  '844x390 2x text': {
    'Home': '93.980, 12.000, 216.220, 39.984',
    'Settings': '74.391, 45.072, 235.809, 73.056',
    'Statistics': '59.000, 78.144, 251.200, 106.128',
    'Undo': '59.000, 313.000, 251.200, 357.000',
    'Deal again': '592.800, 12.000, 785.000, 39.984',
    'title': '595.854, 80.000, 785.000, 105.447',
    'moves': '633.156, 109.189, 746.635, 129.397',
    'board': '47.000, 0.000, 797.000, 369.000',
    'board.keep': '216.200, 107.200, 0.000, 65.000',
    'stock': '749.546, 304.557, 785.000, 354.784',
    'column 0': '307.518, 10.000, 342.972, 60.227',
    'column 1': '347.156, 17.383, 382.610, 67.610',
    'column 2': '386.794, 24.767, 422.248, 74.994',
    'column 3': '426.432, 32.150, 461.886, 82.377',
    'column 4': '466.070, 39.533, 501.524, 89.760',
    'column 5': '505.708, 46.917, 541.162, 97.144',
    'column 6': '545.346, 54.300, 580.800, 104.527',
  },
  '844x390 2x text deck left': {
    'Home': '93.980, 12.000, 216.220, 39.984',
    'Settings': '74.391, 45.072, 235.809, 73.056',
    'Statistics': '59.000, 78.144, 251.200, 106.128',
    'Undo': '592.800, 313.000, 785.000, 357.000',
    'Deal again': '592.800, 12.000, 785.000, 39.984',
    'title': '595.854, 80.000, 785.000, 105.447',
    'moves': '633.156, 109.189, 746.635, 129.397',
    'board': '47.000, 0.000, 797.000, 369.000',
    'board.keep': '216.200, 107.200, 0.000, 65.000',
    'stock': '59.000, 304.557, 94.454, 354.784',
    'column 0': '263.200, 10.000, 298.654, 60.227',
    'column 1': '302.838, 17.383, 338.292, 67.610',
    'column 2': '342.476, 24.767, 377.930, 74.994',
    'column 3': '382.114, 32.150, 417.568, 82.377',
    'column 4': '421.752, 39.533, 457.206, 89.760',
    'column 5': '461.390, 46.917, 496.844, 97.144',
    'column 6': '501.028, 54.300, 536.482, 104.527',
  },
  '1024x768 tablet': {
    'Home': '12.000, 36.000, 212.287, 80.000',
    'Settings': '12.000, 88.000, 212.287, 132.000',
    'Statistics': '12.000, 140.000, 212.287, 184.000',
    'Undo': '12.000, 712.000, 212.287, 756.000',
    'Deal again': '811.713, 36.000, 1012.000, 80.000',
    'title': '841.536, 104.000, 986.256, 121.000',
    'moves': '870.626, 126.000, 955.746, 139.000',
    'board': '0.000, 24.000, 1024.000, 768.000',
    'board.keep': '216.200, 54.000, 24.000, 86.000',
    'stock': '947.764, 660.984, 1012.000, 751.985',
    'column 0': '304.582, 34.000, 368.818, 125.001',
    'column 1': '376.398, 47.377, 440.634, 138.378',
    'column 2': '448.214, 60.754, 512.450, 151.755',
    'column 3': '520.029, 74.131, 584.265, 165.132',
    'column 4': '591.845, 87.508, 656.081, 178.509',
    'column 5': '663.661, 100.886, 727.897, 191.886',
    'column 6': '735.477, 114.263, 799.713, 205.264',
  },
};

const Map<String, String> _pinnedWin = {
  '412x915 insets': '56.000, 273.705, 356.000, 661.705',
  '844x390 side insets': '281.278, 0.000, 562.722, 364.000',
  '844x390 side insets deck left': '281.278, 0.000, 562.722, 364.000',
};

const Map<String, List<String>> _pinnedWonTitle = {
  '844x390 side insets': [
    '618.580, 80.000, 763.300, 97.000',
    '647.670, 102.000, 732.790, 115.000',
  ],
  '844x390 side insets deck left': [
    '618.580, 80.000, 763.300, 97.000',
    '647.670, 102.000, 732.790, 115.000',
  ],
};
