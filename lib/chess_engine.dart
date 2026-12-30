/// Core chess rules for the local two-player game.
///
/// This library has no Flutter imports so it can be tested in isolation.
/// It supports the full set of standard moves (castling, en passant and
/// promotion), check, checkmate, stalemate, and automatic draw detection
/// (insufficient material, the fifty-move rule and threefold repetition).
library;

enum PieceColor {
  white,
  black;

  PieceColor get opposite =>
      this == PieceColor.white ? PieceColor.black : PieceColor.white;

  String get label => this == PieceColor.white ? 'White' : 'Black';
}

enum PieceType { king, queen, rook, bishop, knight, pawn }

class Piece {
  const Piece(this.type, this.color);

  final PieceType type;
  final PieceColor color;

  /// A solid Unicode chess glyph. The UI applies the piece colour itself so
  /// both sides share the same crisp, filled shapes.
  String get symbol => switch (type) {
    PieceType.king => '\u265A',
    PieceType.queen => '\u265B',
    PieceType.rook => '\u265C',
    PieceType.bishop => '\u265D',
    PieceType.knight => '\u265E',
    PieceType.pawn => '\u265F',
  };

  String get name => switch (type) {
    PieceType.king => 'king',
    PieceType.queen => 'queen',
    PieceType.rook => 'rook',
    PieceType.bishop => 'bishop',
    PieceType.knight => 'knight',
    PieceType.pawn => 'pawn',
  };

  /// Standard material value; kings are priceless (and never captured).
  int get value => switch (type) {
    PieceType.queen => 9,
    PieceType.rook => 5,
    PieceType.bishop => 3,
    PieceType.knight => 3,
    PieceType.pawn => 1,
    PieceType.king => 0,
  };

  @override
  bool operator ==(Object other) =>
      other is Piece && other.type == type && other.color == color;

  @override
  int get hashCode => Object.hash(type, color);

  @override
  String toString() => '${color.name} ${type.name}';
}

class Square {
  const Square(this.row, this.col);

  /// Creates a square from algebraic notation such as `e4`.
  factory Square.fromName(String name) {
    final value = name.trim();
    if (value.length != 2) {
      throw FormatException('Invalid square: $name');
    }
    final col = value.codeUnitAt(0) - 97;
    final rank = int.tryParse(value[1]);
    if (col < 0 || col > 7 || rank == null || rank < 1 || rank > 8) {
      throw FormatException('Invalid square: $name');
    }
    return Square(8 - rank, col);
  }

  /// Row 0 is rank 8 (Black's back rank); row 7 is rank 1.
  final int row;

  /// Column 0 is file a; column 7 is file h.
  final int col;

  /// Algebraic name, for example `e4`.
  String get name => '${String.fromCharCode(97 + col)}${8 - row}';

  /// Whether this is a light-coloured square on a standard board.
  bool get isLight => (row + col).isEven;

  @override
  bool operator ==(Object other) =>
      other is Square && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => name;
}

class ChessMove {
  const ChessMove({
    required this.from,
    required this.to,
    required this.piece,
    this.captured,
    this.promotion,
    this.isEnPassant = false,
    this.isCastleKingside = false,
    this.isCastleQueenside = false,
    this.san = '',
  });

  final Square from;
  final Square to;
  final Piece piece;
  final Piece? captured;
  final PieceType? promotion;
  final bool isEnPassant;
  final bool isCastleKingside;
  final bool isCastleQueenside;

  /// Standard algebraic notation. Legal move candidates start without SAN;
  /// the recorded move returned after playing includes it.
  final String san;

  bool get isCastle => isCastleKingside || isCastleQueenside;
  bool get isCapture => captured != null;

  ChessMove withSan(String value) => ChessMove(
    from: from,
    to: to,
    piece: piece,
    captured: captured,
    promotion: promotion,
    isEnPassant: isEnPassant,
    isCastleKingside: isCastleKingside,
    isCastleQueenside: isCastleQueenside,
    san: value,
  );

  @override
  String toString() => san.isNotEmpty ? san : '${from.name}${to.name}';
}

/// Snapshot of everything needed to undo a single move.
class _GameSnapshot {
  const _GameSnapshot({
    required this.board,
    required this.turn,
    required this.whiteKingSide,
    required this.whiteQueenSide,
    required this.blackKingSide,
    required this.blackQueenSide,
    required this.enPassantTarget,
    required this.halfmoveClock,
    required this.fullmoveNumber,
    required this.history,
    required this.positionCounts,
    required this.checkmate,
    required this.stalemate,
    required this.insufficientMaterial,
    required this.fiftyMoveDraw,
    required this.threefoldDraw,
  });

  final List<Piece?> board;
  final PieceColor turn;
  final bool whiteKingSide;
  final bool whiteQueenSide;
  final bool blackKingSide;
  final bool blackQueenSide;
  final Square? enPassantTarget;
  final int halfmoveClock;
  final int fullmoveNumber;
  final List<ChessMove> history;
  final Map<String, int> positionCounts;
  final bool checkmate;
  final bool stalemate;
  final bool insufficientMaterial;
  final bool fiftyMoveDraw;
  final bool threefoldDraw;
}

/// A complete, mutable game of chess.
class ChessGame {
  ChessGame._({
    required this._board,
    required this._turn,
    required this._whiteKingSide,
    required this._whiteQueenSide,
    required this._blackKingSide,
    required this._blackQueenSide,
    required this._enPassantTarget,
    required this._halfmoveClock,
    required this._fullmoveNumber,
    required this._history,
    required this._positionCounts,
    required this._checkmate,
    required this._stalemate,
    required this._insufficientMaterial,
    required this._fiftyMoveDraw,
    required this._threefoldDraw,
  });

  /// The standard starting position in Forsyth–Edwards Notation.
  static const String initialFen =
      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

  static const List<PieceType> _promotionPieces = <PieceType>[
    PieceType.queen,
    PieceType.rook,
    PieceType.bishop,
    PieceType.knight,
  ];

  static const List<(int, int)> _knightOffsets = <(int, int)>[
    (-2, -1),
    (-2, 1),
    (-1, -2),
    (-1, 2),
    (1, -2),
    (1, 2),
    (2, -1),
    (2, 1),
  ];

  static const List<(int, int)> _kingOffsets = <(int, int)>[
    (-1, -1),
    (-1, 0),
    (-1, 1),
    (0, -1),
    (0, 1),
    (1, -1),
    (1, 0),
    (1, 1),
  ];

  static const List<(int, int)> _rookDirections = <(int, int)>[
    (-1, 0),
    (1, 0),
    (0, -1),
    (0, 1),
  ];

  static const List<(int, int)> _bishopDirections = <(int, int)>[
    (-1, -1),
    (-1, 1),
    (1, -1),
    (1, 1),
  ];

  /// Creates a game in the standard starting position.
  factory ChessGame.initial() => ChessGame.fromFen(initialFen);

  /// Creates a game from a FEN string. Castling rights, en passant target,
  /// side to move and both move clocks are read when present.
  factory ChessGame.fromFen(String fen) {
    final value = fen.trim();
    if (value.isEmpty) {
      throw const FormatException('FEN cannot be empty.');
    }
    final parts = value.split(RegExp(r'\s+'));
    if (parts.length < 2) {
      throw FormatException('Invalid FEN: $fen');
    }

    final ranks = parts[0].split('/');
    if (ranks.length != 8) {
      throw FormatException('Invalid FEN board: $fen');
    }
    final board = List<Piece?>.filled(64, null);
    for (var row = 0; row < 8; row++) {
      var col = 0;
      for (final char in ranks[row].split('')) {
        final emptyCount = int.tryParse(char);
        if (emptyCount != null) {
          col += emptyCount;
        } else {
          if (col > 7) {
            throw FormatException('Invalid FEN rank: ${ranks[row]}');
          }
          board[row * 8 + col] = _pieceFromFenChar(char);
          col++;
        }
      }
      if (col != 8) {
        throw FormatException('Invalid FEN rank: ${ranks[row]}');
      }
    }

    final turn = switch (parts[1]) {
      'w' => PieceColor.white,
      'b' => PieceColor.black,
      _ => throw FormatException('Invalid FEN side to move: ${parts[1]}'),
    };

    var whiteKingSide = false;
    var whiteQueenSide = false;
    var blackKingSide = false;
    var blackQueenSide = false;
    final castling = parts.length > 2 ? parts[2] : '-';
    if (castling != '-') {
      for (final char in castling.split('')) {
        switch (char) {
          case 'K':
            whiteKingSide = true;
          case 'Q':
            whiteQueenSide = true;
          case 'k':
            blackKingSide = true;
          case 'q':
            blackQueenSide = true;
          default:
            throw FormatException('Invalid FEN castling field: $castling');
        }
      }
    }

    final enPassantField = parts.length > 3 ? parts[3] : '-';
    final enPassantTarget = enPassantField == '-'
        ? null
        : Square.fromName(enPassantField);
    final halfmoveClock = parts.length > 4 ? int.tryParse(parts[4]) ?? 0 : 0;
    final fullmoveNumber = parts.length > 5 ? int.tryParse(parts[5]) ?? 1 : 1;

    final game = ChessGame._(
      board: board,
      turn: turn,
      whiteKingSide: whiteKingSide,
      whiteQueenSide: whiteQueenSide,
      blackKingSide: blackKingSide,
      blackQueenSide: blackQueenSide,
      enPassantTarget: enPassantTarget,
      halfmoveClock: halfmoveClock,
      fullmoveNumber: fullmoveNumber,
      history: <ChessMove>[],
      positionCounts: <String, int>{},
      checkmate: false,
      stalemate: false,
      insufficientMaterial: false,
      fiftyMoveDraw: false,
      threefoldDraw: false,
    );
    game._positionCounts[game._positionKey()] = 1;
    game._refreshStatus();
    return game;
  }

  List<Piece?> _board;
  PieceColor _turn;
  bool _whiteKingSide;
  bool _whiteQueenSide;
  bool _blackKingSide;
  bool _blackQueenSide;
  Square? _enPassantTarget;
  int _halfmoveClock;
  int _fullmoveNumber;
  List<ChessMove> _history;
  Map<String, int> _positionCounts;
  bool _checkmate;
  bool _stalemate;
  bool _insufficientMaterial;
  bool _fiftyMoveDraw;
  bool _threefoldDraw;

  final List<_GameSnapshot> _undoStack = <_GameSnapshot>[];

  // ---------------------------------------------------------------------------
  // Public state
  // ---------------------------------------------------------------------------

  /// Read-only view of the 64 squares, indexed by `row * 8 + col`.
  List<Piece?> get board => List<Piece?>.unmodifiable(_board);

  PieceColor get turn => _turn;
  bool get isWhiteTurn => _turn == PieceColor.white;

  /// The square that can be captured en passant, if any.
  Square? get enPassantTarget => _enPassantTarget;

  int get halfmoveClock => _halfmoveClock;
  int get fullmoveNumber => _fullmoveNumber;

  bool get canWhiteCastleKingside => _whiteKingSide;
  bool get canWhiteCastleQueenside => _whiteQueenSide;
  bool get canBlackCastleKingside => _blackKingSide;
  bool get canBlackCastleQueenside => _blackQueenSide;

  /// Moves played so far, each with SAN recorded.
  List<ChessMove> get history => List<ChessMove>.unmodifiable(_history);

  bool get isCheckmate => _checkmate;
  bool get isStalemate => _stalemate;
  bool get isInsufficientMaterial => _insufficientMaterial;
  bool get isFiftyMoveDraw => _fiftyMoveDraw;
  bool get isThreefoldDraw => _threefoldDraw;

  bool get isDraw =>
      _stalemate || _insufficientMaterial || _fiftyMoveDraw || _threefoldDraw;

  bool get isGameOver => _checkmate || isDraw;

  /// The winning side, or `null` while the game is ongoing or drawn.
  PieceColor? get winner => _checkmate ? _turn.opposite : null;

  bool get canUndo => _undoStack.isNotEmpty;

  /// All pieces captured by White (that is, Black's lost pieces), sorted by
  /// value from highest to lowest.
  List<Piece> get capturedByWhite => _capturedPieces(PieceColor.black);

  /// All pieces captured by Black (that is, White's lost pieces), sorted by
  /// value from highest to lowest.
  List<Piece> get capturedByBlack => _capturedPieces(PieceColor.white);

  /// Positive when [color] is ahead in captured material.
  int materialLeadFor(PieceColor color) {
    final whiteScore = capturedByWhite.fold<int>(
      0,
      (total, piece) => total + piece.value,
    );
    final blackScore = capturedByBlack.fold<int>(
      0,
      (total, piece) => total + piece.value,
    );
    final lead = whiteScore - blackScore;
    return color == PieceColor.white ? lead : -lead;
  }

  /// Current position as a FEN string.
  String get fen {
    final castling = StringBuffer();
    if (_whiteKingSide) castling.write('K');
    if (_whiteQueenSide) castling.write('Q');
    if (_blackKingSide) castling.write('k');
    if (_blackQueenSide) castling.write('q');

    return '${_placementString()} '
        '${_turn == PieceColor.white ? 'w' : 'b'} '
        '${castling.isEmpty ? '-' : castling.toString()} '
        '${_enPassantTarget?.name ?? '-'} '
        '$_halfmoveClock '
        '$_fullmoveNumber';
  }

  Piece? pieceAt(Square square) => _board[_index(square.row, square.col)];

  /// The square occupied by [color]'s king, if it is on the board.
  Square? kingSquare(PieceColor color) {
    for (var index = 0; index < _board.length; index++) {
      final piece = _board[index];
      if (piece != null &&
          piece.type == PieceType.king &&
          piece.color == color) {
        return Square(index ~/ 8, index % 8);
      }
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Legal move queries
  // ---------------------------------------------------------------------------

  /// Whether [color] (the side to move by default) is currently in check.
  bool isInCheck([PieceColor? color]) {
    final side = color ?? _turn;
    final king = kingSquare(side);
    if (king == null) {
      return false;
    }
    return _isSquareAttacked(_board, king.row, king.col, side.opposite);
  }

  /// Every legal move for the side to move.
  List<ChessMove> allLegalMoves() {
    return <ChessMove>[
      for (final move in _generatePseudoMoves(_turn))
        if (_isLegal(move)) move,
    ];
  }

  /// Legal moves originating from [from]. Empty when the square does not hold
  /// a piece belonging to the side to move, or when the game is over.
  List<ChessMove> legalMovesFrom(Square from) {
    if (isGameOver) {
      return const <ChessMove>[];
    }
    return allLegalMoves().where((move) => move.from == from).toList();
  }

  /// Legal moves from [from] to [to]. There can be four of these when a pawn
  /// reaches the last rank and must promote.
  List<ChessMove> movesBetween(Square from, Square to) {
    return legalMovesFrom(from).where((move) => move.to == to).toList();
  }

  // ---------------------------------------------------------------------------
  // Applying moves
  // ---------------------------------------------------------------------------

  /// Plays [move], which must be one of the currently legal moves (as returned
  /// by [allLegalMoves] or [legalMovesFrom]). Returns the recorded move with
  /// its SAN, including `+` or `#` when appropriate.
  ChessMove applyMove(ChessMove move) {
    ChessMove? legalMove;
    for (final candidate in allLegalMoves()) {
      if (candidate.from == move.from &&
          candidate.to == move.to &&
          candidate.promotion == move.promotion) {
        legalMove = candidate;
        break;
      }
    }
    if (legalMove == null) {
      throw ArgumentError.value(move, 'move', 'Illegal move');
    }
    return _applyLegalMove(legalMove);
  }

  /// Convenience API for the UI: attempts to move the piece on [from] to [to].
  ///
  /// Returns the recorded move if it was legal, otherwise `null`. If several
  /// legal moves exist (a promotion), [promotion] selects the piece; it
  /// defaults to a queen when omitted.
  ChessMove? makeMove(Square from, Square to, {PieceType? promotion}) {
    final candidates = movesBetween(from, to);
    if (candidates.isEmpty) {
      return null;
    }
    if (candidates.length == 1) {
      return _applyLegalMove(candidates.first);
    }
    final chosenType = promotion ?? PieceType.queen;
    for (final candidate in candidates) {
      if (candidate.promotion == chosenType) {
        return _applyLegalMove(candidate);
      }
    }
    return null;
  }

  /// Takes back the most recent move, if any.
  void undo() {
    if (_undoStack.isEmpty) {
      return;
    }
    final snapshot = _undoStack.removeLast();
    _board = List<Piece?>.of(snapshot.board);
    _turn = snapshot.turn;
    _whiteKingSide = snapshot.whiteKingSide;
    _whiteQueenSide = snapshot.whiteQueenSide;
    _blackKingSide = snapshot.blackKingSide;
    _blackQueenSide = snapshot.blackQueenSide;
    _enPassantTarget = snapshot.enPassantTarget;
    _halfmoveClock = snapshot.halfmoveClock;
    _fullmoveNumber = snapshot.fullmoveNumber;
    _history = List<ChessMove>.of(snapshot.history);
    _positionCounts = Map<String, int>.of(snapshot.positionCounts);
    _checkmate = snapshot.checkmate;
    _stalemate = snapshot.stalemate;
    _insufficientMaterial = snapshot.insufficientMaterial;
    _fiftyMoveDraw = snapshot.fiftyMoveDraw;
    _threefoldDraw = snapshot.threefoldDraw;
  }

  ChessMove _applyLegalMove(ChessMove move) {
    final baseSan = _sanFor(move);
    _pushUndoSnapshot();

    final captured = move.captured;
    final mover = move.piece.color;

    // Update castling rights before touching the board.
    if (move.piece.type == PieceType.king) {
      _revokeCastling(color: mover, kingSide: true, queenSide: true);
    } else if (move.piece.type == PieceType.rook) {
      _revokeCastlingForRookSquare(mover, move.from);
    }
    if (captured != null && captured.type == PieceType.rook) {
      _revokeCastlingForRookSquare(captured.color, move.to);
    }

    final isPawnMove = move.piece.type == PieceType.pawn;
    final isCapture = captured != null;
    final isDoublePawnPush =
        isPawnMove && (move.to.row - move.from.row).abs() == 2;
    final nextEnPassantTarget = isDoublePawnPush
        ? Square((move.from.row + move.to.row) ~/ 2, move.from.col)
        : null;

    _applyToBoard(_board, move);
    _enPassantTarget = nextEnPassantTarget;
    _halfmoveClock = isPawnMove || isCapture ? 0 : _halfmoveClock + 1;
    if (mover == PieceColor.black) {
      _fullmoveNumber++;
    }
    _turn = mover.opposite;

    final opponentInCheck = isInCheck();
    final hasLegalMoves = allLegalMoves().isNotEmpty;
    final suffix = opponentInCheck ? (hasLegalMoves ? '+' : '#') : '';
    final recordedMove = move.withSan('$baseSan$suffix');
    _history.add(recordedMove);

    final key = _positionKey();
    _positionCounts[key] = (_positionCounts[key] ?? 0) + 1;
    _refreshStatus(inCheck: opponentInCheck, hasLegalMoves: hasLegalMoves);
    return recordedMove;
  }

  void _pushUndoSnapshot() {
    _undoStack.add(
      _GameSnapshot(
        board: List<Piece?>.of(_board),
        turn: _turn,
        whiteKingSide: _whiteKingSide,
        whiteQueenSide: _whiteQueenSide,
        blackKingSide: _blackKingSide,
        blackQueenSide: _blackQueenSide,
        enPassantTarget: _enPassantTarget,
        halfmoveClock: _halfmoveClock,
        fullmoveNumber: _fullmoveNumber,
        history: List<ChessMove>.of(_history),
        positionCounts: Map<String, int>.of(_positionCounts),
        checkmate: _checkmate,
        stalemate: _stalemate,
        insufficientMaterial: _insufficientMaterial,
        fiftyMoveDraw: _fiftyMoveDraw,
        threefoldDraw: _threefoldDraw,
      ),
    );
  }

  void _revokeCastling({
    required PieceColor color,
    required bool kingSide,
    required bool queenSide,
  }) {
    if (color == PieceColor.white) {
      if (kingSide) _whiteKingSide = false;
      if (queenSide) _whiteQueenSide = false;
    } else {
      if (kingSide) _blackKingSide = false;
      if (queenSide) _blackQueenSide = false;
    }
  }

  void _revokeCastlingForRookSquare(PieceColor color, Square square) {
    if (color == PieceColor.white) {
      if (square == const Square(7, 0)) _whiteQueenSide = false;
      if (square == const Square(7, 7)) _whiteKingSide = false;
    } else {
      if (square == const Square(0, 0)) _blackQueenSide = false;
      if (square == const Square(0, 7)) _blackKingSide = false;
    }
  }

  void _applyToBoard(List<Piece?> board, ChessMove move) {
    final fromIndex = _index(move.from.row, move.from.col);
    final toIndex = _index(move.to.row, move.to.col);
    final color = move.piece.color;

    board[fromIndex] = null;

    if (move.isEnPassant) {
      // The captured pawn sits beside the destination, not on it.
      board[_index(move.from.row, move.to.col)] = null;
    } else if (move.isCastleKingside) {
      board[_index(move.from.row, 7)] = null;
      board[_index(move.from.row, 5)] = Piece(PieceType.rook, color);
    } else if (move.isCastleQueenside) {
      board[_index(move.from.row, 0)] = null;
      board[_index(move.from.row, 3)] = Piece(PieceType.rook, color);
    }

    board[toIndex] = move.promotion != null
        ? Piece(move.promotion!, color)
        : move.piece;
  }

  // ---------------------------------------------------------------------------
  // Pseudo-legal move generation and legality filtering
  // ---------------------------------------------------------------------------

  List<ChessMove> _generatePseudoMoves(PieceColor color) {
    final moves = <ChessMove>[];
    for (var row = 0; row < 8; row++) {
      for (var col = 0; col < 8; col++) {
        final piece = _board[_index(row, col)];
        if (piece == null || piece.color != color) {
          continue;
        }
        switch (piece.type) {
          case PieceType.pawn:
            _addPawnMoves(moves, row, col, piece);
          case PieceType.knight:
            _addStepMoves(moves, row, col, piece, _knightOffsets);
          case PieceType.bishop:
            _addSlidingMoves(moves, row, col, piece, _bishopDirections);
          case PieceType.rook:
            _addSlidingMoves(moves, row, col, piece, _rookDirections);
          case PieceType.queen:
            _addSlidingMoves(moves, row, col, piece, _rookDirections);
            _addSlidingMoves(moves, row, col, piece, _bishopDirections);
          case PieceType.king:
            _addStepMoves(moves, row, col, piece, _kingOffsets);
            _addCastlingMoves(moves, row, col, piece);
        }
      }
    }
    return moves;
  }

  void _addPawnMoves(List<ChessMove> moves, int row, int col, Piece piece) {
    final color = piece.color;
    final direction = color == PieceColor.white ? -1 : 1;
    final startRow = color == PieceColor.white ? 6 : 1;
    final promotionRow = color == PieceColor.white ? 0 : 7;
    final from = Square(row, col);

    final oneRow = row + direction;
    if (_inBounds(oneRow, col) && _board[_index(oneRow, col)] == null) {
      if (oneRow == promotionRow) {
        for (final promotion in _promotionPieces) {
          moves.add(
            ChessMove(
              from: from,
              to: Square(oneRow, col),
              piece: piece,
              promotion: promotion,
            ),
          );
        }
      } else {
        moves.add(ChessMove(from: from, to: Square(oneRow, col), piece: piece));
        final twoRow = row + direction * 2;
        if (row == startRow &&
            _inBounds(twoRow, col) &&
            _board[_index(twoRow, col)] == null) {
          moves.add(
            ChessMove(from: from, to: Square(twoRow, col), piece: piece),
          );
        }
      }
    }

    for (final fileOffset in const <int>[-1, 1]) {
      final targetRow = row + direction;
      final targetCol = col + fileOffset;
      if (!_inBounds(targetRow, targetCol)) {
        continue;
      }
      final targetSquare = Square(targetRow, targetCol);
      final target = _board[_index(targetRow, targetCol)];

      if (target != null) {
        if (target.color == color) {
          continue;
        }
        if (targetRow == promotionRow) {
          for (final promotion in _promotionPieces) {
            moves.add(
              ChessMove(
                from: from,
                to: targetSquare,
                piece: piece,
                captured: target,
                promotion: promotion,
              ),
            );
          }
        } else {
          moves.add(
            ChessMove(
              from: from,
              to: targetSquare,
              piece: piece,
              captured: target,
            ),
          );
        }
      } else if (_enPassantTarget == targetSquare) {
        final adjacent = _board[_index(row, targetCol)];
        if (adjacent != null &&
            adjacent.type == PieceType.pawn &&
            adjacent.color == color.opposite) {
          moves.add(
            ChessMove(
              from: from,
              to: targetSquare,
              piece: piece,
              captured: adjacent,
              isEnPassant: true,
            ),
          );
        }
      }
    }
  }

  void _addStepMoves(
    List<ChessMove> moves,
    int row,
    int col,
    Piece piece,
    List<(int, int)> offsets,
  ) {
    final from = Square(row, col);
    for (final (rowDelta, colDelta) in offsets) {
      final targetRow = row + rowDelta;
      final targetCol = col + colDelta;
      if (!_inBounds(targetRow, targetCol)) {
        continue;
      }
      final target = _board[_index(targetRow, targetCol)];
      if (target == null) {
        moves.add(
          ChessMove(from: from, to: Square(targetRow, targetCol), piece: piece),
        );
      } else if (target.color != piece.color) {
        moves.add(
          ChessMove(
            from: from,
            to: Square(targetRow, targetCol),
            piece: piece,
            captured: target,
          ),
        );
      }
    }
  }

  void _addSlidingMoves(
    List<ChessMove> moves,
    int row,
    int col,
    Piece piece,
    List<(int, int)> directions,
  ) {
    final from = Square(row, col);
    for (final (rowDelta, colDelta) in directions) {
      var targetRow = row + rowDelta;
      var targetCol = col + colDelta;
      while (_inBounds(targetRow, targetCol)) {
        final target = _board[_index(targetRow, targetCol)];
        if (target == null) {
          moves.add(
            ChessMove(
              from: from,
              to: Square(targetRow, targetCol),
              piece: piece,
            ),
          );
        } else {
          if (target.color != piece.color) {
            moves.add(
              ChessMove(
                from: from,
                to: Square(targetRow, targetCol),
                piece: piece,
                captured: target,
              ),
            );
          }
          break;
        }
        targetRow += rowDelta;
        targetCol += colDelta;
      }
    }
  }

  void _addCastlingMoves(List<ChessMove> moves, int row, int col, Piece piece) {
    final color = piece.color;
    final homeRow = color == PieceColor.white ? 7 : 0;
    if (row != homeRow || col != 4) {
      return;
    }

    final enemy = color.opposite;
    final kingSide = color == PieceColor.white
        ? _whiteKingSide
        : _blackKingSide;
    final queenSide = color == PieceColor.white
        ? _whiteQueenSide
        : _blackQueenSide;
    final from = Square(homeRow, 4);

    if (kingSide &&
        _isPieceAt(homeRow, 7, PieceType.rook, color) &&
        _board[_index(homeRow, 5)] == null &&
        _board[_index(homeRow, 6)] == null &&
        !_isSquareAttacked(_board, homeRow, 4, enemy) &&
        !_isSquareAttacked(_board, homeRow, 5, enemy) &&
        !_isSquareAttacked(_board, homeRow, 6, enemy)) {
      moves.add(
        ChessMove(
          from: from,
          to: Square(homeRow, 6),
          piece: piece,
          isCastleKingside: true,
        ),
      );
    }

    if (queenSide &&
        _isPieceAt(homeRow, 0, PieceType.rook, color) &&
        _board[_index(homeRow, 1)] == null &&
        _board[_index(homeRow, 2)] == null &&
        _board[_index(homeRow, 3)] == null &&
        !_isSquareAttacked(_board, homeRow, 4, enemy) &&
        !_isSquareAttacked(_board, homeRow, 3, enemy) &&
        !_isSquareAttacked(_board, homeRow, 2, enemy)) {
      moves.add(
        ChessMove(
          from: from,
          to: Square(homeRow, 2),
          piece: piece,
          isCastleQueenside: true,
        ),
      );
    }
  }

  bool _isLegal(ChessMove move) {
    final boardCopy = List<Piece?>.of(_board);
    _applyToBoard(boardCopy, move);
    final color = move.piece.color;
    for (var index = 0; index < boardCopy.length; index++) {
      final piece = boardCopy[index];
      if (piece != null &&
          piece.type == PieceType.king &&
          piece.color == color) {
        return !_isSquareAttacked(
          boardCopy,
          index ~/ 8,
          index % 8,
          color.opposite,
        );
      }
    }
    return false;
  }

  /// Whether [row], [col] is attacked by any piece of [byColor].
  bool _isSquareAttacked(
    List<Piece?> board,
    int row,
    int col,
    PieceColor byColor,
  ) {
    // Pawns. A white pawn attacks upward (towards row 0), so an attacking
    // white pawn is one row below the target; Black's is one row above.
    final pawnSourceRow = byColor == PieceColor.white ? row + 1 : row - 1;
    for (final fileOffset in const <int>[-1, 1]) {
      final sourceCol = col + fileOffset;
      if (_inBounds(pawnSourceRow, sourceCol) &&
          _matches(
            board[_index(pawnSourceRow, sourceCol)],
            PieceType.pawn,
            byColor,
          )) {
        return true;
      }
    }

    // Knights.
    for (final (rowDelta, colDelta) in _knightOffsets) {
      final sourceRow = row + rowDelta;
      final sourceCol = col + colDelta;
      if (_inBounds(sourceRow, sourceCol) &&
          _matches(
            board[_index(sourceRow, sourceCol)],
            PieceType.knight,
            byColor,
          )) {
        return true;
      }
    }

    // Adjacent enemy king.
    for (final (rowDelta, colDelta) in _kingOffsets) {
      final sourceRow = row + rowDelta;
      final sourceCol = col + colDelta;
      if (_inBounds(sourceRow, sourceCol) &&
          _matches(
            board[_index(sourceRow, sourceCol)],
            PieceType.king,
            byColor,
          )) {
        return true;
      }
    }

    // Rooks and queens along ranks and files.
    for (final (rowDelta, colDelta) in _rookDirections) {
      var sourceRow = row + rowDelta;
      var sourceCol = col + colDelta;
      while (_inBounds(sourceRow, sourceCol)) {
        final piece = board[_index(sourceRow, sourceCol)];
        if (piece != null) {
          if (piece.color == byColor &&
              (piece.type == PieceType.rook || piece.type == PieceType.queen)) {
            return true;
          }
          break;
        }
        sourceRow += rowDelta;
        sourceCol += colDelta;
      }
    }

    // Bishops and queens along diagonals.
    for (final (rowDelta, colDelta) in _bishopDirections) {
      var sourceRow = row + rowDelta;
      var sourceCol = col + colDelta;
      while (_inBounds(sourceRow, sourceCol)) {
        final piece = board[_index(sourceRow, sourceCol)];
        if (piece != null) {
          if (piece.color == byColor &&
              (piece.type == PieceType.bishop ||
                  piece.type == PieceType.queen)) {
            return true;
          }
          break;
        }
        sourceRow += rowDelta;
        sourceCol += colDelta;
      }
    }

    return false;
  }

  // ---------------------------------------------------------------------------
  // Status, notation and draw rules
  // ---------------------------------------------------------------------------

  void _refreshStatus({bool? inCheck, bool? hasLegalMoves}) {
    final check = inCheck ?? isInCheck();
    final hasMoves = hasLegalMoves ?? allLegalMoves().isNotEmpty;
    _checkmate = check && !hasMoves;
    _stalemate = !check && !hasMoves;
    _insufficientMaterial = _hasInsufficientMaterial();
    _fiftyMoveDraw = _halfmoveClock >= 100;
    _threefoldDraw = (_positionCounts[_positionKey()] ?? 0) >= 3;
  }

  bool _hasInsufficientMaterial() {
    final minorPieces = <(Piece, Square)>[];
    for (var index = 0; index < _board.length; index++) {
      final piece = _board[index];
      if (piece == null || piece.type == PieceType.king) {
        continue;
      }
      if (piece.type == PieceType.pawn ||
          piece.type == PieceType.rook ||
          piece.type == PieceType.queen) {
        return false;
      }
      minorPieces.add((piece, Square(index ~/ 8, index % 8)));
    }

    if (minorPieces.isEmpty) {
      return true; // King versus king.
    }
    if (minorPieces.length == 1) {
      return true; // King and one minor piece versus king.
    }
    // Any number of bishops are insufficient when every bishop is confined
    // to squares of the same colour.
    if (minorPieces.every((entry) => entry.$1.type == PieceType.bishop)) {
      final squareColors = minorPieces
          .map((entry) => (entry.$2.row + entry.$2.col) % 2)
          .toSet();
      return squareColors.length == 1;
    }
    return false;
  }

  String _sanFor(ChessMove move) {
    if (move.isCastleKingside) {
      return 'O-O';
    }
    if (move.isCastleQueenside) {
      return 'O-O-O';
    }

    final buffer = StringBuffer();
    if (move.piece.type == PieceType.pawn) {
      if (move.captured != null) {
        buffer
          ..write(_fileChar(move.from.col))
          ..write('x');
      }
    } else {
      buffer.write(_pieceLetter(move.piece.type));

      final ambiguous = allLegalMoves()
          .where(
            (other) =>
                other.piece.type == move.piece.type &&
                other.to == move.to &&
                other.from != move.from,
          )
          .toList();
      if (ambiguous.isNotEmpty) {
        final sameFile = ambiguous.any(
          (other) => other.from.col == move.from.col,
        );
        final sameRank = ambiguous.any(
          (other) => other.from.row == move.from.row,
        );
        if (!sameFile) {
          buffer.write(_fileChar(move.from.col));
        } else if (!sameRank) {
          buffer.write('${8 - move.from.row}');
        } else {
          buffer
            ..write(_fileChar(move.from.col))
            ..write('${8 - move.from.row}');
        }
      }

      if (move.captured != null) {
        buffer.write('x');
      }
    }

    buffer.write(move.to.name);
    if (move.promotion != null) {
      buffer
        ..write('=')
        ..write(_pieceLetter(move.promotion!));
    }
    return buffer.toString();
  }

  String _positionKey() {
    final castling = StringBuffer();
    if (_whiteKingSide) castling.write('K');
    if (_whiteQueenSide) castling.write('Q');
    if (_blackKingSide) castling.write('k');
    if (_blackQueenSide) castling.write('q');

    // Under FIDE rules, an en passant target only distinguishes two positions
    // when an en passant capture is actually legal.
    var enPassant = '-';
    if (_enPassantTarget != null &&
        allLegalMoves().any((move) => move.isEnPassant)) {
      enPassant = _enPassantTarget!.name;
    }

    return '${_placementString()} '
        '${_turn == PieceColor.white ? 'w' : 'b'} '
        '${castling.isEmpty ? '-' : castling.toString()} '
        '$enPassant';
  }

  String _placementString() {
    final buffer = StringBuffer();
    for (var row = 0; row < 8; row++) {
      var emptyCount = 0;
      for (var col = 0; col < 8; col++) {
        final piece = _board[_index(row, col)];
        if (piece == null) {
          emptyCount++;
        } else {
          if (emptyCount > 0) {
            buffer.write(emptyCount);
            emptyCount = 0;
          }
          buffer.write(_fenCharFor(piece));
        }
      }
      if (emptyCount > 0) {
        buffer.write(emptyCount);
      }
      if (row != 7) {
        buffer.write('/');
      }
    }
    return buffer.toString();
  }

  List<Piece> _capturedPieces(PieceColor color) {
    final pieces = <Piece>[
      for (final move in _history)
        if (move.captured != null && move.captured!.color == color)
          move.captured!,
    ];
    pieces.sort((a, b) => b.value.compareTo(a.value));
    return List<Piece>.unmodifiable(pieces);
  }

  // ---------------------------------------------------------------------------
  // Static helpers
  // ---------------------------------------------------------------------------

  static int _index(int row, int col) => row * 8 + col;

  static bool _inBounds(int row, int col) =>
      row >= 0 && row < 8 && col >= 0 && col < 8;

  static bool _matches(Piece? piece, PieceType type, PieceColor color) =>
      piece != null && piece.type == type && piece.color == color;

  bool _isPieceAt(int row, int col, PieceType type, PieceColor color) =>
      _matches(_board[_index(row, col)], type, color);

  static String _fileChar(int col) => String.fromCharCode(97 + col);

  static String _pieceLetter(PieceType type) => switch (type) {
    PieceType.king => 'K',
    PieceType.queen => 'Q',
    PieceType.rook => 'R',
    PieceType.bishop => 'B',
    PieceType.knight => 'N',
    PieceType.pawn => '',
  };

  static String _fenCharFor(Piece piece) {
    final letter = switch (piece.type) {
      PieceType.king => 'k',
      PieceType.queen => 'q',
      PieceType.rook => 'r',
      PieceType.bishop => 'b',
      PieceType.knight => 'n',
      PieceType.pawn => 'p',
    };
    return piece.color == PieceColor.white ? letter.toUpperCase() : letter;
  }

  static Piece _pieceFromFenChar(String char) {
    final type = switch (char.toLowerCase()) {
      'k' => PieceType.king,
      'q' => PieceType.queen,
      'r' => PieceType.rook,
      'b' => PieceType.bishop,
      'n' => PieceType.knight,
      'p' => PieceType.pawn,
      _ => throw FormatException('Invalid FEN piece: $char'),
    };
    final color = char == char.toUpperCase()
        ? PieceColor.white
        : PieceColor.black;
    return Piece(type, color);
  }
}
