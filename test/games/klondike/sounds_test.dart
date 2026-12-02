import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/klondike/card_motion.dart';
import 'package:plainsimplegames/games/klondike/motion.dart';
import 'package:plainsimplegames/platform/sound.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../platform/fake_sound.dart';
import 'harness.dart';

// Deal 6 (draw 1): 3♦ (pile 9, on a face-down card) fits on 4♠ (pile 6); 7♥ (pile 7) fits
// nowhere.

const _ms = Duration(milliseconds: 1);
const place = SoundEffect.place;
const flip = SoundEffect.flip;
const deal = SoundEffect.deal;

void main() {
  testWidgets(
    'a move places as it sets off, and what it exposes flips with it',
    (tester) async {
      final sound = FakeSound();
      await pumpScreen(tester, sound: sound);
      sound.played.clear();
      await tapCard(tester, card('3d'));
      expect(sound.played, [place, flip]);
      await tester.pumpAndSettle();
      expect(sound.played, [place, flip], reason: 'once per move');
    },
  );

  testWidgets('a draw flips; a recycle riffles', (tester) async {
    final sound = FakeSound();
    final c = await pumpScreen(
      tester,
      sound: sound,
      rules: TestRules(startState: board(piles: {0: 'Ac', 1: '2c 3c'})),
    );
    await tapSlot(tester, c.state, stockPile);
    await tester.pumpAndSettle();
    expect(sound.played, [flip]);
    await tapSlot(tester, c.state, stockPile);
    await tester.pumpAndSettle();
    expect(sound.played, [flip, deal]);
  });

  testWidgets(
    'the finish places each card as it sets off, then the win sounds',
    (tester) async {
      final sound = FakeSound();
      await pumpScreen(
        tester,
        sound: sound,
        rules: TestRules(startState: nearWon),
      );
      await tapCard(tester, card('Qd'));
      expect(sound.played, [place], reason: 'Q♦ sets off');
      await tester.pump();
      await tester.pump(LegStyle.move.length + _ms * 5);
      expect(sound.played, [place, place], reason: 'the first of the finish');
      await pumpFinish(tester);
      expect(sound.played, [...List.filled(8, place), SoundEffect.win]);
    },
  );

  testWidgets('a tap with no legal move plays "can\'t"', (tester) async {
    final sound = FakeSound();
    await pumpScreen(tester, sound: sound);
    sound.played.clear();
    await tapCard(tester, card('7h'));
    await tester.pumpAndSettle();
    expect(sound.played, [SoundEffect.cant]);
  });

  testWidgets('the deal riffles, then places every other card as it sets off', (
    tester,
  ) async {
    final sound = FakeSound();
    await pumpScreen(tester, sound: sound, settle: false);
    await tester.pump();
    expect(sound.played, isEmpty, reason: 'the first card waits 80 ms');
    await tester.pump(dealLead);
    expect(sound.played, [deal, place]);
    await tester.pump(dealGap);
    expect(sound.played, [deal, place], reason: 'every other card');
    await tester.pump(dealGap);
    expect(sound.played, [deal, place, place]);
    await tester.pumpAndSettle();
    expect(sound.played, [deal, ...List.filled(14, place)]);
  });

  testWidgets('Deal again riffles as the cards sweep, then deals', (
    tester,
  ) async {
    final sound = FakeSound();
    await pumpScreen(tester, sound: sound);
    sound.played.clear();
    await tester.tap(chip('Deal again'));
    await tester.pump();
    expect(sound.played, [SoundEffect.press, deal]);
    await tester.pumpAndSettle();
    expect(sound.played, [SoundEffect.press, deal, ...List.filled(14, place)]);
  });

  testWidgets('chips press; Undo makes no card sound of its own', (
    tester,
  ) async {
    final sound = FakeSound();
    await pumpScreen(tester, sound: sound);
    await tapCard(tester, card('3d'));
    await tester.pumpAndSettle();
    sound.played.clear();
    await tester.tap(chip('Undo'));
    await tester.pumpAndSettle();
    expect(sound.played, [SoundEffect.press]);
    await tester.tap(chip('Home'));
    await tester.pumpAndSettle();
    expect(sound.played, [SoundEffect.press, SoundEffect.press]);
  });

  testWidgets('with reduced motion the sounds still play, each once', (
    tester,
  ) async {
    final sound = FakeSound();
    await pumpScreen(
      tester,
      sound: sound,
      reduceMotion: true,
      rules: TestRules(startState: nearWon),
    );
    expect(sound.played, [deal], reason: 'the deal riffles as it appears');
    sound.played.clear();
    await tapCard(tester, card('Qd'));
    await tester.pump();
    // The win card appears with its "place" sound (look.md §9, §10.9) as the game is won.
    expect(sound.played, [place, place, SoundEffect.win]);

    sound.played.clear();
    await tester.tap(chip('Deal again'));
    await tester.pump();
    expect(sound.played, [SoundEffect.press, deal]);
  });

  testWidgets('a group cut short by a tap stays quiet from there on', (
    tester,
  ) async {
    final sound = FakeSound();
    await pumpScreen(
      tester,
      sound: sound,
      rules: TestRules(startState: nearWon),
    );
    await tapCard(tester, card('Qd'));
    await tester.pump();
    // Home finishes the group at once.
    await tester.tap(chip('Home'));
    await tester.pumpAndSettle();
    expect(sound.played, [place, SoundEffect.press]);
  });
}
