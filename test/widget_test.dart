import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prueba_flutter/chess_engine.dart';
import 'package:prueba_flutter/main.dart';

Future<void> tapSquare(WidgetTester tester, String name) async {
  final finder = find.byKey(ValueKey('square-$name'));
  expect(finder, findsOneWidget, reason: 'Square $name should be on the board');
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> playSequence(WidgetTester tester, List<String> squares) async {
  for (final square in squares) {
    await tapSquare(tester, square);
  }
}

Future<void> pumpChessApp(WidgetTester tester, {Widget? home}) async {
  await tester.pumpWidget(ChessApp(home: home));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the initial position, status and controls', (
    tester,
  ) async {
    await pumpChessApp(tester);

    expect(find.text('Chess'), findsOneWidget);
    expect(find.text('Local two-player'), findsOneWidget);
    expect(find.byKey(const ValueKey('status-banner')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('status-title'))).data,
      'White to move',
    );
    expect(find.text('Tap a piece to begin.'), findsOneWidget);
    expect(find.text('No moves yet. White moves first.'), findsOneWidget);

    expect(find.byKey(const ValueKey('player-panel-white')), findsOneWidget);
    expect(find.byKey(const ValueKey('player-panel-black')), findsOneWidget);
    expect(find.text('None yet'), findsNWidgets(2));

    for (final file in 'abcdefgh'.split('')) {
      expect(find.byKey(ValueKey('square-${file}1')), findsOneWidget);
      expect(find.byKey(ValueKey('square-${file}8')), findsOneWidget);
    }

    final undoButton = tester.widget<OutlinedButton>(
      find.byKey(const ValueKey('undo-button')),
    );
    expect(undoButton.onPressed, isNull);
    expect(find.byKey(const ValueKey('reset-game-button')), findsOneWidget);
  });

  testWidgets('selects a piece, plays a legal move and undoes it', (
    tester,
  ) async {
    await pumpChessApp(tester);

    // Tapping a piece shows its legal destinations, and tapping it again
    // deselects it without making a move.
    await tapSquare(tester, 'e2');
    await tapSquare(tester, 'e2');
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('status-title'))).data,
      'White to move',
    );
    expect(find.text('1. e4'), findsNothing);

    // Illegal destination: selection is cleared and no move is recorded.
    await tapSquare(tester, 'e2');
    await tapSquare(tester, 'e5');
    expect(find.text('No moves yet. White moves first.'), findsOneWidget);

    await playSequence(tester, <String>['e2', 'e4']);

    expect(
      tester.widget<Text>(find.byKey(const ValueKey('status-title'))).data,
      'Black to move',
    );
    expect(find.textContaining('1.'), findsWidgets);
    expect(find.textContaining('e4'), findsWidgets);
    expect(find.text('No moves yet. White moves first.'), findsNothing);

    final undoAfterMove = tester.widget<OutlinedButton>(
      find.byKey(const ValueKey('undo-button')),
    );
    expect(undoAfterMove.onPressed, isNotNull);

    await tester.ensureVisible(find.byKey(const ValueKey('undo-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('undo-button')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const ValueKey('status-title'))).data,
      'White to move',
    );
    expect(find.text('No moves yet. White moves first.'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(const ValueKey('undo-button')))
          .onPressed,
      isNull,
    );
  });

  testWidgets("checkmate ends the game and reports Black's win", (
    tester,
  ) async {
    await pumpChessApp(tester);

    // Fool's Mate: 1. f3 e5 2. g4 Qh4#
    await playSequence(tester, <String>[
      'f2',
      'f3',
      'e7',
      'e5',
      'g2',
      'g4',
      'd8',
      'h4',
    ]);

    expect(
      tester.widget<Text>(find.byKey(const ValueKey('status-title'))).data,
      'Checkmate',
    );
    expect(find.text('Black wins by checkmate'), findsOneWidget);

    // The board is locked once the game is over.
    await tapSquare(tester, 'e2');
    await tapSquare(tester, 'e4');
    expect(find.textContaining('f3'), findsWidgets);
    expect(find.textContaining('e4'), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('status-title'))).data,
      'Checkmate',
    );
  });

  testWidgets('reset game restores the starting position', (tester) async {
    await pumpChessApp(tester);

    await playSequence(tester, <String>['e2', 'e4', 'd7', 'd5', 'e4', 'd5']);
    expect(find.text('Captured'), findsNWidgets(2));
    expect(find.text('+1'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('reset-game-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reset-game-button')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const ValueKey('status-title'))).data,
      'White to move',
    );
    expect(find.text('No moves yet. White moves first.'), findsOneWidget);
    expect(find.text('+1'), findsNothing);
    expect(find.text('None yet'), findsNWidgets(2));
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(const ValueKey('undo-button')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('asks which piece a pawn should promote to', (tester) async {
    final promotionGame = ChessGame.fromFen('7k/P7/8/8/8/8/8/K7 w - - 0 1');
    await pumpChessApp(tester, home: ChessHomePage(initialGame: promotionGame));

    await tapSquare(tester, 'a7');
    await tapSquare(tester, 'a8');

    expect(find.byKey(const ValueKey('promotion-dialog')), findsOneWidget);
    expect(find.text('Promote your pawn'), findsOneWidget);
    expect(find.byKey(const ValueKey('promotion-queen')), findsOneWidget);
    expect(find.byKey(const ValueKey('promotion-rook')), findsOneWidget);
    expect(find.byKey(const ValueKey('promotion-bishop')), findsOneWidget);
    expect(find.byKey(const ValueKey('promotion-knight')), findsOneWidget);

    // Cancelling leaves the pawn on the seventh rank.
    await tester.tap(find.byKey(const ValueKey('promotion-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('promotion-dialog')), findsNothing);
    expect(find.text('No moves yet. White moves first.'), findsOneWidget);

    // Choosing a knight records the underpromotion.
    await tapSquare(tester, 'a8');
    expect(find.byKey(const ValueKey('promotion-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('promotion-knight')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('promotion-dialog')), findsNothing);
    expect(find.textContaining('a8=N'), findsWidgets);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('status-title'))).data,
      'Black to move',
    );
  });

  testWidgets('renders the wide two-column layout without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpChessApp(tester);

    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('status-banner')), findsOneWidget);
    expect(find.byKey(const ValueKey('square-a1')), findsOneWidget);
    expect(find.byKey(const ValueKey('square-h8')), findsOneWidget);
    expect(find.byKey(const ValueKey('move-history')), findsOneWidget);
  });
}
