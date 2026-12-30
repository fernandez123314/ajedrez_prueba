import 'package:flutter_test/flutter_test.dart';
import 'package:prueba_flutter/chess_engine.dart';

/// Counts leaf nodes of the legal move tree to verify move generation.
int perft(ChessGame game, int depth) {
  if (depth == 0) {
    return 1;
  }
  final moves = game.allLegalMoves();
  if (depth == 1) {
    return moves.length;
  }
  var nodes = 0;
  for (final move in moves) {
    game.applyMove(move);
    nodes += perft(game, depth - 1);
    game.undo();
  }
  return nodes;
}

ChessMove play(ChessGame game, String from, String to, {PieceType? promotion}) {
  final move = game.makeMove(
    Square.fromName(from),
    Square.fromName(to),
    promotion: promotion,
  );
  expect(move, isNotNull, reason: 'Expected $from-$to to be legal');
  return move!;
}

void main() {
  group('Starting position', () {
    test('has the standard setup and twenty legal moves', () {
      final game = ChessGame.initial();
      expect(game.turn, PieceColor.white);
      expect(game.isWhiteTurn, isTrue);
      expect(game.isGameOver, isFalse);
      expect(game.allLegalMoves(), hasLength(20));
      expect(
        game.pieceAt(const Square(7, 4)),
        const Piece(PieceType.king, PieceColor.white),
      );
      expect(
        game.pieceAt(const Square(0, 4)),
        const Piece(PieceType.king, PieceColor.black),
      );
      expect(game.pieceAt(const Square(4, 4)), isNull);
      expect(game.capturedByWhite, isEmpty);
      expect(game.capturedByBlack, isEmpty);
      expect(game.materialLeadFor(PieceColor.white), 0);
    });

    test('matches reference perft counts', () {
      final start = ChessGame.initial();
      expect(perft(start, 1), 20);
      expect(perft(start, 2), 400);
      expect(perft(start, 3), 8902);

      final kiwipete = ChessGame.fromFen(
        'r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1',
      );
      expect(perft(kiwipete, 1), 48);
      expect(perft(kiwipete, 2), 2039);
      expect(perft(kiwipete, 3), 97862);

      final enPassantAndPins = ChessGame.fromFen(
        '8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1',
      );
      expect(perft(enPassantAndPins, 1), 14);
      expect(perft(enPassantAndPins, 2), 191);
      expect(perft(enPassantAndPins, 3), 2812);
      expect(perft(enPassantAndPins, 4), 43238);

      final promotions = ChessGame.fromFen(
        'r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1',
      );
      expect(perft(promotions, 1), 6);
      expect(perft(promotions, 2), 264);
      expect(perft(promotions, 3), 9467);

      final tactical = ChessGame.fromFen(
        'rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8',
      );
      expect(perft(tactical, 1), 44);
      expect(perft(tactical, 2), 1486);
      expect(perft(tactical, 3), 62379);
    });

    test('rejects illegal moves without changing the position', () {
      final game = ChessGame.initial();
      expect(
        game.makeMove(Square.fromName('e2'), Square.fromName('e5')),
        isNull,
      );
      expect(
        game.makeMove(Square.fromName('e7'), Square.fromName('e5')),
        isNull,
      );
      expect(
        game.makeMove(Square.fromName('b1'), Square.fromName('b3')),
        isNull,
      );
      expect(
        game.makeMove(Square.fromName('e2'), Square.fromName('d3')),
        isNull,
      );
      expect(game.history, isEmpty);
      expect(game.turn, PieceColor.white);
      expect(game.fen, ChessGame.initialFen);
    });
  });

  group('Checkmate and stalemate', () {
    test("detects Fool's Mate and records checkmate notation", () {
      final game = ChessGame.initial();
      expect(play(game, 'f2', 'f3').san, 'f3');
      expect(play(game, 'e7', 'e5').san, 'e5');
      expect(play(game, 'g2', 'g4').san, 'g4');
      final mate = play(game, 'd8', 'h4');

      expect(mate.san, 'Qh4#');
      expect(game.isInCheck(), isTrue);
      expect(game.isCheckmate, isTrue);
      expect(game.isStalemate, isFalse);
      expect(game.isDraw, isFalse);
      expect(game.isGameOver, isTrue);
      expect(game.winner, PieceColor.black);
      expect(game.legalMovesFrom(Square.fromName('e2')), isEmpty);
      expect(
        game.makeMove(Square.fromName('e2'), Square.fromName('e4')),
        isNull,
      );
    });

    test("detects Scholar's Mate", () {
      final game = ChessGame.initial();
      play(game, 'e2', 'e4');
      play(game, 'e7', 'e5');
      play(game, 'f1', 'c4');
      play(game, 'b8', 'c6');
      play(game, 'd1', 'h5');
      play(game, 'g8', 'f6');
      final mate = play(game, 'h5', 'f7');

      expect(mate.san, 'Qxf7#');
      expect(game.isCheckmate, isTrue);
      expect(game.winner, PieceColor.white);
      expect(game.kingSquare(PieceColor.black), const Square(0, 4));
    });

    test('flags check without ending the game', () {
      final game = ChessGame.fromFen(
        'rnbqkbnr/ppp2ppp/8/1B1pp3/4P3/8/PPPP1PPP/RNBQK1NR b KQkq - 1 3',
      );
      expect(game.isInCheck(PieceColor.black), isTrue);
      expect(game.isInCheck(PieceColor.white), isFalse);
      expect(game.isCheckmate, isFalse);
      expect(game.isGameOver, isFalse);
      expect(game.winner, isNull);
    });

    test('recognises checkmate from a FEN position', () {
      final game = ChessGame.fromFen('7k/6Q1/6K1/8/8/8/8/8 b - - 0 1');
      expect(game.isCheckmate, isTrue);
      expect(game.winner, PieceColor.white);
      expect(game.isInCheck(), isTrue);
    });

    test('recognises stalemate as a draw', () {
      final game = ChessGame.fromFen('7k/5Q2/6K1/8/8/8/8/8 b - - 0 1');
      expect(game.isInCheck(), isFalse);
      expect(game.isStalemate, isTrue);
      expect(game.isCheckmate, isFalse);
      expect(game.isDraw, isTrue);
      expect(game.isGameOver, isTrue);
      expect(game.winner, isNull);
      expect(game.allLegalMoves(), isEmpty);
    });
  });

  group('Special moves', () {
    test('allows kingside and queenside castling and moves the rook', () {
      final game = ChessGame.fromFen('r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1');
      final whiteCastle = play(game, 'e1', 'g1');
      expect(whiteCastle.isCastleKingside, isTrue);
      expect(whiteCastle.san, 'O-O');
      expect(
        game.pieceAt(Square.fromName('g1')),
        const Piece(PieceType.king, PieceColor.white),
      );
      expect(
        game.pieceAt(Square.fromName('f1')),
        const Piece(PieceType.rook, PieceColor.white),
      );
      expect(game.pieceAt(Square.fromName('h1')), isNull);
      expect(game.pieceAt(Square.fromName('e1')), isNull);
      expect(game.canWhiteCastleKingside, isFalse);
      expect(game.canWhiteCastleQueenside, isFalse);

      final blackCastle = play(game, 'e8', 'c8');
      expect(blackCastle.isCastleQueenside, isTrue);
      expect(blackCastle.san, 'O-O-O');
      expect(
        game.pieceAt(Square.fromName('c8')),
        const Piece(PieceType.king, PieceColor.black),
      );
      expect(
        game.pieceAt(Square.fromName('d8')),
        const Piece(PieceType.rook, PieceColor.black),
      );
      expect(game.pieceAt(Square.fromName('a8')), isNull);
      expect(game.canBlackCastleKingside, isFalse);
      expect(game.canBlackCastleQueenside, isFalse);
    });

    test('forbids castling out of, through, or into check', () {
      final throughCheck = ChessGame.fromFen(
        'r3k2r/8/8/8/5r2/8/8/R3K2R w KQkq - 0 1',
      );
      expect(
        throughCheck.movesBetween(Square.fromName('e1'), Square.fromName('g1')),
        isEmpty,
      );
      expect(
        throughCheck.movesBetween(Square.fromName('e1'), Square.fromName('c1')),
        hasLength(1),
      );

      final inCheck = ChessGame.fromFen(
        'r3k2r/8/8/8/4r3/8/8/R3K2R w KQkq - 0 1',
      );
      expect(
        inCheck.movesBetween(Square.fromName('e1'), Square.fromName('g1')),
        isEmpty,
      );
      expect(
        inCheck.movesBetween(Square.fromName('e1'), Square.fromName('c1')),
        isEmpty,
      );
    });

    test('revokes castling rights when rooks move or are captured', () {
      final game = ChessGame.fromFen('r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1');
      play(game, 'a1', 'b1');
      expect(game.canWhiteCastleQueenside, isFalse);
      expect(game.canWhiteCastleKingside, isTrue);
      play(game, 'e8', 'e7');
      expect(game.canBlackCastleKingside, isFalse);
      expect(game.canBlackCastleQueenside, isFalse);

      final captureRook = ChessGame.fromFen(
        'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1',
      );
      final capture = play(captureRook, 'a1', 'a8');
      expect(capture.san, 'Rxa8+');
      expect(captureRook.canBlackCastleQueenside, isFalse);
      expect(captureRook.canBlackCastleKingside, isTrue);
      expect(captureRook.isInCheck(), isTrue);
    });

    test('supports en passant and removes the captured pawn', () {
      final game = ChessGame.initial();
      play(game, 'e2', 'e4');
      play(game, 'a7', 'a6');
      play(game, 'e4', 'e5');
      play(game, 'd7', 'd5');

      expect(game.enPassantTarget, Square.fromName('d6'));
      final candidates = game.movesBetween(
        Square.fromName('e5'),
        Square.fromName('d6'),
      );
      expect(candidates, hasLength(1));
      expect(candidates.single.isEnPassant, isTrue);
      expect(
        candidates.single.captured,
        const Piece(PieceType.pawn, PieceColor.black),
      );

      final move = play(game, 'e5', 'd6');
      expect(move.san, 'exd6');
      expect(
        game.pieceAt(Square.fromName('d6')),
        const Piece(PieceType.pawn, PieceColor.white),
      );
      expect(game.pieceAt(Square.fromName('d5')), isNull);
      expect(game.pieceAt(Square.fromName('e5')), isNull);
      expect(game.enPassantTarget, isNull);
      expect(game.capturedByWhite, hasLength(1));
      expect(game.capturedByWhite.single.type, PieceType.pawn);
    });

    test('en passant is only available immediately', () {
      final game = ChessGame.initial();
      play(game, 'e2', 'e4');
      play(game, 'a7', 'a6');
      play(game, 'e4', 'e5');
      play(game, 'd7', 'd5');
      play(game, 'a2', 'a3');
      play(game, 'h7', 'h6');

      expect(game.enPassantTarget, isNull);
      expect(
        game.movesBetween(Square.fromName('e5'), Square.fromName('d6')),
        isEmpty,
      );
      expect(
        game.makeMove(Square.fromName('e5'), Square.fromName('d6')),
        isNull,
      );
    });

    test('offers four promotion choices and promotes correctly', () {
      final game = ChessGame.fromFen('7k/P7/8/8/8/8/8/K7 w - - 0 1');
      final options = game.movesBetween(
        Square.fromName('a7'),
        Square.fromName('a8'),
      );
      expect(options, hasLength(4));
      expect(options.map((move) => move.promotion).toSet(), <PieceType>{
        PieceType.queen,
        PieceType.rook,
        PieceType.bishop,
        PieceType.knight,
      });

      final knightGame = ChessGame.fromFen('7k/P7/8/8/8/8/8/K7 w - - 0 1');
      final knightMove = play(
        knightGame,
        'a7',
        'a8',
        promotion: PieceType.knight,
      );
      expect(knightMove.san, 'a8=N');
      expect(
        knightGame.pieceAt(Square.fromName('a8')),
        const Piece(PieceType.knight, PieceColor.white),
      );

      final captureGame = ChessGame.fromFen('1r5k/P7/8/8/8/8/8/K7 w - - 0 1');
      final queenMove = play(captureGame, 'a7', 'b8');
      expect(queenMove.promotion, PieceType.queen);
      expect(queenMove.san, 'axb8=Q+');
      expect(queenMove.captured, const Piece(PieceType.rook, PieceColor.black));
      expect(captureGame.isInCheck(), isTrue);
      expect(captureGame.capturedByWhite.single.type, PieceType.rook);
    });

    test('pinned pieces cannot expose their king', () {
      final game = ChessGame.fromFen('4r2k/8/8/8/8/8/4R3/4K3 w - - 0 1');
      final moves = game.legalMovesFrom(Square.fromName('e2'));
      expect(moves, hasLength(6));
      expect(moves.every((move) => move.to.col == 4), isTrue);
      expect(
        game.makeMove(Square.fromName('e2'), Square.fromName('d2')),
        isNull,
      );
    });
  });

  group('Captured pieces, material and undo', () {
    test('tracks captures, sorting and material advantage', () {
      final game = ChessGame.initial();
      play(game, 'e2', 'e4');
      play(game, 'd7', 'd5');
      play(game, 'e4', 'd5');
      expect(game.capturedByWhite.map((piece) => piece.type), <PieceType>[
        PieceType.pawn,
      ]);
      play(game, 'd8', 'd5');
      play(game, 'b1', 'c3');
      play(game, 'd5', 'g2');

      expect(game.capturedByWhite, hasLength(1));
      expect(game.capturedByBlack, hasLength(2));
      expect(
        game.capturedByBlack.every((piece) => piece.type == PieceType.pawn),
        isTrue,
      );
      expect(game.materialLeadFor(PieceColor.white), -1);
      expect(game.materialLeadFor(PieceColor.black), 1);

      final bishopCapture = play(game, 'f1', 'g2');
      expect(bishopCapture.san, 'Bxg2');
      expect(game.capturedByWhite.map((piece) => piece.type), <PieceType>[
        PieceType.queen,
        PieceType.pawn,
      ]);
      expect(game.capturedByBlack, hasLength(2));
      expect(game.materialLeadFor(PieceColor.white), 8);
      expect(game.materialLeadFor(PieceColor.black), -8);
      expect(game.history.map((move) => move.san), <String>[
        'e4',
        'd5',
        'exd5',
        'Qxd5',
        'Nc3',
        'Qxg2',
        'Bxg2',
      ]);
    });

    test('undo restores board, captures, status and move numbering', () {
      final game = ChessGame.initial();
      expect(game.canUndo, isFalse);
      game.undo();
      expect(game.fen, ChessGame.initialFen);

      play(game, 'f2', 'f3');
      play(game, 'e7', 'e5');
      play(game, 'g2', 'g4');
      play(game, 'd8', 'h4');
      expect(game.isCheckmate, isTrue);
      expect(game.history, hasLength(4));
      expect(game.fullmoveNumber, 3);
      expect(game.canUndo, isTrue);

      game.undo();
      expect(game.isCheckmate, isFalse);
      expect(game.isGameOver, isFalse);
      expect(game.winner, isNull);
      expect(game.turn, PieceColor.black);
      expect(game.history, hasLength(3));
      expect(game.fullmoveNumber, 2);
      expect(game.pieceAt(Square.fromName('h4')), isNull);
      expect(
        game.pieceAt(Square.fromName('d8')),
        const Piece(PieceType.queen, PieceColor.black),
      );

      final mateAgain = play(game, 'd8', 'h4');
      expect(mateAgain.san, 'Qh4#');
      expect(game.isCheckmate, isTrue);

      while (game.canUndo) {
        game.undo();
      }
      expect(game.fen, ChessGame.initialFen);
      expect(game.history, isEmpty);
      expect(game.capturedByWhite, isEmpty);
      expect(game.capturedByBlack, isEmpty);
    });

    test('undo restores en passant rights and captured pawns', () {
      final game = ChessGame.initial();
      play(game, 'e2', 'e4');
      play(game, 'a7', 'a6');
      play(game, 'e4', 'e5');
      play(game, 'd7', 'd5');
      play(game, 'e5', 'd6');

      expect(game.capturedByWhite, hasLength(1));
      game.undo();

      expect(game.capturedByWhite, isEmpty);
      expect(game.turn, PieceColor.white);
      expect(game.enPassantTarget, Square.fromName('d6'));
      expect(
        game.pieceAt(Square.fromName('d5')),
        const Piece(PieceType.pawn, PieceColor.black),
      );
      expect(game.pieceAt(Square.fromName('d6')), isNull);
      expect(
        game.makeMove(Square.fromName('e5'), Square.fromName('d6')),
        isNotNull,
      );
    });
  });

  group('Draw rules', () {
    test('detects insufficient material', () {
      bool insufficient(String fen) =>
          ChessGame.fromFen(fen).isInsufficientMaterial;

      expect(insufficient('8/8/4k3/8/8/4K3/8/8 w - - 0 1'), isTrue);
      expect(insufficient('8/8/4k3/8/8/4K3/8/5B2 w - - 0 1'), isTrue);
      expect(insufficient('8/8/4k3/8/8/4K3/8/5N2 w - - 0 1'), isTrue);
      expect(insufficient('5b2/4k3/8/8/8/4K3/8/2B5 w - - 0 1'), isTrue);
      expect(insufficient('5b2/4k3/8/8/8/4K3/8/5B2 w - - 0 1'), isFalse);
      expect(insufficient('8/8/4k3/8/8/4K3/8/4NN2 w - - 0 1'), isFalse);
      expect(insufficient('8/5n2/4k3/8/8/4K3/8/5B2 w - - 0 1'), isFalse);
      expect(insufficient('8/8/4k3/8/8/4K3/P7/8 w - - 0 1'), isFalse);
      expect(
        insufficient(
          'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
        ),
        isFalse,
      );

      final kingsOnly = ChessGame.fromFen('8/8/4k3/8/8/4K3/8/8 w - - 0 1');
      expect(kingsOnly.isDraw, isTrue);
      expect(kingsOnly.isGameOver, isTrue);
      expect(kingsOnly.isCheckmate, isFalse);
      expect(kingsOnly.isStalemate, isFalse);
      expect(kingsOnly.winner, isNull);
    });

    test('applies the fifty-move rule on a quiet move', () {
      final rookGame = ChessGame.fromFen('8/8/4k3/8/8/4K3/8/7R w - - 99 60');
      expect(rookGame.isFiftyMoveDraw, isFalse);
      expect(rookGame.isGameOver, isFalse);

      play(rookGame, 'h1', 'h2');
      expect(rookGame.halfmoveClock, 100);
      expect(rookGame.isFiftyMoveDraw, isTrue);
      expect(rookGame.isDraw, isTrue);
      expect(rookGame.isGameOver, isTrue);
      expect(rookGame.winner, isNull);

      final pawnGame = ChessGame.fromFen('8/8/4k3/8/8/4K3/P7/7R w - - 99 60');
      play(pawnGame, 'a2', 'a3');
      expect(pawnGame.halfmoveClock, 0);
      expect(pawnGame.isFiftyMoveDraw, isFalse);
      expect(pawnGame.isGameOver, isFalse);
    });

    test('applies threefold repetition', () {
      final game = ChessGame.initial();
      play(game, 'g1', 'f3');
      play(game, 'g8', 'f6');
      play(game, 'f3', 'g1');
      play(game, 'f6', 'g8');
      expect(game.isThreefoldDraw, isFalse);

      play(game, 'g1', 'f3');
      play(game, 'g8', 'f6');
      play(game, 'f3', 'g1');
      expect(game.isThreefoldDraw, isFalse);
      play(game, 'f6', 'g8');

      expect(game.isThreefoldDraw, isTrue);
      expect(game.isDraw, isTrue);
      expect(game.isGameOver, isTrue);
      expect(game.isCheckmate, isFalse);
      expect(game.winner, isNull);
      expect(game.history, hasLength(8));
    });
  });

  group('Notation', () {
    test('disambiguates by file and by rank', () {
      final knights = ChessGame.fromFen('4k3/8/8/8/8/8/8/1N2KN2 w - - 0 1');
      expect(play(knights, 'b1', 'd2').san, 'Nbd2');

      final otherKnight = ChessGame.fromFen('4k3/8/8/8/8/8/8/1N2KN2 w - - 0 1');
      expect(play(otherKnight, 'f1', 'd2').san, 'Nfd2');

      final lowerRook = ChessGame.fromFen('4k3/8/8/8/8/R7/8/R3K3 w - - 0 1');
      expect(play(lowerRook, 'a1', 'a2').san, 'R1a2');

      final upperRook = ChessGame.fromFen('4k3/8/8/8/8/R7/8/R3K3 w - - 0 1');
      expect(play(upperRook, 'a3', 'a2').san, 'R3a2');
    });

    test('records a check suffix on a checking move', () {
      final game = ChessGame.fromFen('4k3/8/8/8/8/8/8/4K2R w - - 0 1');
      final move = play(game, 'h1', 'h8');
      expect(move.san, 'Rh8+');
      expect(game.history.last.san, 'Rh8+');
      expect(game.isInCheck(), isTrue);
      expect(game.isCheckmate, isFalse);
    });
  });
}
