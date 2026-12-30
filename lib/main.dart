import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'chess_engine.dart';

// -----------------------------------------------------------------------------
// Palette
// -----------------------------------------------------------------------------

const Color _background = Color(0xFF11151C);
const Color _surface = Color(0xFF1A202A);
const Color _surfaceRaised = Color(0xFF232B38);
const Color _border = Color(0xFF2D3849);
const Color _accent = Color(0xFFE9B65C);
const Color _accentSoft = Color(0xFFF8DDA8);
const Color _textPrimary = Color(0xFFF4F1EA);
const Color _textMuted = Color(0xFF98A4B7);
const Color _lightSquare = Color(0xFFF0D9B5);
const Color _darkSquare = Color(0xFFB58863);
const Color _winGreen = Color(0xFF5BCB8D);
const Color _danger = Color(0xFFEF7474);
const Color _drawBlue = Color(0xFF8BB8E8);

const Color _whitePieceFill = Color(0xFFFFF8E8);
const Color _whitePieceOutline = Color(0xFF3B2A1B);
const Color _blackPieceFill = Color(0xFF1C2128);
const Color _blackPieceOutline = Color(0xFFF3E3C3);

const List<String> _symbolFallbackFonts = <String>[
  'Noto Sans Symbols 2',
  'Noto Sans Symbols',
  'DejaVu Sans',
  'Segoe UI Symbol',
  'Arial Unicode MS',
];

const List<PieceType> _promotionChoices = <PieceType>[
  PieceType.queen,
  PieceType.rook,
  PieceType.bishop,
  PieceType.knight,
];

// -----------------------------------------------------------------------------
// App shell
// -----------------------------------------------------------------------------

void main() {
  runApp(const ChessApp());
}

class ChessApp extends StatelessWidget {
  const ChessApp({super.key, this.home});

  /// Optional custom home screen, useful for tests and previews.
  final Widget? home;

  @override
  Widget build(BuildContext context) {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: _accent,
          brightness: Brightness.dark,
        ).copyWith(
          primary: _accent,
          onPrimary: const Color(0xFF221709),
          surface: _surface,
          onSurface: _textPrimary,
          outline: _border,
        );

    return MaterialApp(
      title: 'Chess',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: _background,
      ),
      home: home ?? const ChessHomePage(),
    );
  }
}

// -----------------------------------------------------------------------------
// Home page
// -----------------------------------------------------------------------------

class ChessHomePage extends StatefulWidget {
  const ChessHomePage({super.key, this.initialGame});

  /// Optional starting position. When omitted, play begins from the standard
  /// chess setup.
  final ChessGame? initialGame;

  @override
  State<ChessHomePage> createState() => _ChessHomePageState();
}

class _ChessHomePageState extends State<ChessHomePage> {
  late ChessGame _game;
  Square? _selectedSquare;
  List<ChessMove> _selectedMoves = const <ChessMove>[];

  @override
  void initState() {
    super.initState();
    _game = widget.initialGame ?? ChessGame.initial();
  }

  ChessGame _freshGame() {
    final startingPosition = widget.initialGame;
    return startingPosition == null
        ? ChessGame.initial()
        : ChessGame.fromFen(startingPosition.fen);
  }

  // ---------------------------------------------------------------------------
  // Game actions
  // ---------------------------------------------------------------------------

  void _resetGame() {
    setState(() {
      _game = _freshGame();
      _selectedSquare = null;
      _selectedMoves = const <ChessMove>[];
    });
  }

  void _undoLastMove() {
    if (!_game.canUndo) {
      return;
    }
    setState(() {
      _game.undo();
      _selectedSquare = null;
      _selectedMoves = const <ChessMove>[];
    });
  }

  void _commitMove(ChessMove move) {
    setState(() {
      _game.applyMove(move);
      _selectedSquare = null;
      _selectedMoves = const <ChessMove>[];
    });
  }

  Future<void> _handleSquareTap(Square square) async {
    if (_game.isGameOver) {
      return;
    }

    if (_selectedSquare != null) {
      final candidates = _selectedMoves
          .where((move) => move.to == square)
          .toList();

      if (candidates.isNotEmpty) {
        // A pawn reaching the last rank has four legal moves to the same
        // square; ask which piece it should become.
        if (candidates.first.promotion != null) {
          final color = candidates.first.piece.color;
          final choice = await _askPromotion(color);
          if (!mounted || choice == null) {
            return;
          }
          for (final move in candidates) {
            if (move.promotion == choice) {
              _commitMove(move);
              return;
            }
          }
          return;
        }
        _commitMove(candidates.first);
        return;
      }
    }

    final piece = _game.pieceAt(square);
    if (piece != null && piece.color == _game.turn) {
      if (_selectedSquare == square) {
        setState(() {
          _selectedSquare = null;
          _selectedMoves = const <ChessMove>[];
        });
        return;
      }
      final moves = _game.legalMovesFrom(square);
      setState(() {
        _selectedSquare = square;
        _selectedMoves = moves;
      });
      return;
    }

    if (_selectedSquare != null) {
      setState(() {
        _selectedSquare = null;
        _selectedMoves = const <ChessMove>[];
      });
    }
  }

  Future<PieceType?> _askPromotion(PieceColor color) {
    return showDialog<PieceType>(
      context: context,
      barrierColor: const Color(0xB3000000),
      builder: (dialogContext) {
        return Dialog(
          key: const ValueKey('promotion-dialog'),
          backgroundColor: _surface,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: _border),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Promote your pawn',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _textPrimary,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('promotion-cancel'),
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      tooltip: 'Cancel',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: _textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                const Text(
                  'Choose the piece your pawn becomes.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: _textMuted,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    for (final type in _promotionChoices) ...[
                      Expanded(
                        child: _PromotionOption(
                          pieceType: type,
                          color: color,
                          onTap: () => Navigator.of(dialogContext).pop(type),
                        ),
                      ),
                      if (type != _promotionChoices.last)
                        const SizedBox(width: 7),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Derived display state
  // ---------------------------------------------------------------------------

  _StatusInfo _statusInfo() {
    if (_game.isCheckmate) {
      final winner = _game.winner!;
      return _StatusInfo(
        title: 'Checkmate',
        detail: '${winner.label} wins by checkmate',
        icon: Icons.emoji_events_rounded,
        accent: _accent,
        emphasized: true,
      );
    }

    if (_game.isStalemate) {
      return _StatusInfo(
        title: 'Stalemate',
        detail: 'Draw \u2014 ${_game.turn.label} has no legal moves',
        icon: Icons.handshake_outlined,
        accent: _drawBlue,
        emphasized: true,
      );
    }

    if (_game.isInsufficientMaterial) {
      return const _StatusInfo(
        title: 'Draw',
        detail: 'Insufficient material to checkmate',
        icon: Icons.handshake_outlined,
        accent: _drawBlue,
        emphasized: true,
      );
    }

    if (_game.isFiftyMoveDraw) {
      return const _StatusInfo(
        title: 'Draw',
        detail: 'Fifty-move rule',
        icon: Icons.handshake_outlined,
        accent: _drawBlue,
        emphasized: true,
      );
    }

    if (_game.isThreefoldDraw) {
      return const _StatusInfo(
        title: 'Draw',
        detail: 'Threefold repetition',
        icon: Icons.handshake_outlined,
        accent: _drawBlue,
        emphasized: true,
      );
    }

    final turn = _game.turn;
    if (_game.isInCheck()) {
      return _StatusInfo(
        title: '${turn.label} is in check',
        detail: 'Find a move to get out of check.',
        icon: Icons.warning_amber_rounded,
        accent: _danger,
        kingColor: turn,
      );
    }

    return _StatusInfo(
      title: '${turn.label} to move',
      detail: _game.history.isEmpty
          ? 'Tap a piece to begin.'
          : 'Tap a piece, then a highlighted square.',
      icon: Icons.play_arrow_rounded,
      accent: _accent,
      kingColor: turn,
    );
  }

  Widget _buildPlayerPanel(PieceColor color) {
    final isWhite = color == PieceColor.white;
    final isActive = !_game.isGameOver && _game.turn == color;
    return _PlayerPanel(
      color: color,
      capturedPieces: isWhite ? _game.capturedByWhite : _game.capturedByBlack,
      materialLead: _game.materialLeadFor(color),
      isActive: isActive,
      isInCheck: isActive && _game.isInCheck(),
    );
  }

  // ---------------------------------------------------------------------------
  // Layout
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFF171E29), _background, Color(0xFF0C1016)],
            stops: <double>[0.0, 0.42, 1.0],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 920;
              final horizontalPadding = constraints.maxWidth < 370
                  ? 12.0
                  : (isWide ? 32.0 : 18.0);

              return Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    16,
                    horizontalPadding,
                    28,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: isWide ? 1160 : 640),
                    child: isWide ? _buildWideLayout() : _buildNarrowLayout(),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildNarrowLayout() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(),
        const SizedBox(height: 14),
        _buildPlayerPanel(PieceColor.black),
        const SizedBox(height: 10),
        _StatusBanner(info: _statusInfo()),
        const SizedBox(height: 10),
        _buildBoard(),
        const SizedBox(height: 10),
        _buildPlayerPanel(PieceColor.white),
        const SizedBox(height: 14),
        _buildControlBar(),
        const SizedBox(height: 18),
        _MoveHistoryCard(history: _game.history),
      ],
    );
  }

  Widget _buildWideLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              const SizedBox(height: 20),
              _buildBoard(),
              const SizedBox(height: 16),
              _buildControlBar(),
            ],
          ),
        ),
        const SizedBox(width: 28),
        Expanded(
          flex: 4,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatusBanner(info: _statusInfo()),
              const SizedBox(height: 12),
              _buildPlayerPanel(PieceColor.black),
              const SizedBox(height: 10),
              _buildPlayerPanel(PieceColor.white),
              const SizedBox(height: 16),
              _MoveHistoryCard(history: _game.history),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(
              colors: <Color>[Color(0xFFF7D996), Color(0xFFC9913E)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: _accent.withValues(alpha: 0.22),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: const _ChessGlyph(
            symbol: '\u265E',
            fontSize: 31,
            color: Color(0xFF23190A),
            outlineColor: Color(0x33FFFFFF),
            strokeWidth: 0.6,
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Chess',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: _textPrimary,
                  letterSpacing: 0.4,
                  height: 1.05,
                ),
              ),
              SizedBox(height: 3),
              Text(
                'Local two-player',
                style: TextStyle(
                  fontSize: 12.5,
                  color: _textMuted,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: _surfaceRaised,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: _border),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.groups_rounded, size: 15, color: _accent),
              SizedBox(width: 6),
              Text(
                '2 players',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _textMuted,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBoard() {
    final lastMove = _game.history.isNotEmpty ? _game.history.last : null;
    final checkedKing = _game.isInCheck() ? _game.kingSquare(_game.turn) : null;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF5C412B), Color(0xFF2B1D13)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: const Color(0x996E4F35)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF000000).withValues(alpha: 0.5),
            blurRadius: 28,
            offset: const Offset(0, 14),
            spreadRadius: -6,
          ),
        ],
      ),
      padding: const EdgeInsets.all(7),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: AspectRatio(
          aspectRatio: 1,
          child: _ChessBoard(
            game: _game,
            selectedSquare: _selectedSquare,
            selectedMoves: _selectedMoves,
            lastMove: lastMove,
            checkedKing: checkedKing,
            onSquareTap: _handleSquareTap,
          ),
        ),
      ),
    );
  }

  Widget _buildControlBar() {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: FilledButton.icon(
            key: const ValueKey('reset-game-button'),
            onPressed: _resetGame,
            icon: const Icon(Icons.refresh_rounded, size: 20),
            label: const Text('Reset game'),
            style: FilledButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: const Color(0xFF211708),
              padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
              textStyle: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.1,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              elevation: 0,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: OutlinedButton.icon(
            key: const ValueKey('undo-button'),
            onPressed: _game.canUndo ? _undoLastMove : null,
            icon: const Icon(Icons.undo_rounded, size: 19),
            label: const Text('Undo'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _textPrimary,
              disabledForegroundColor: _textMuted.withValues(alpha: 0.45),
              backgroundColor: _surface,
              padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
              side: const BorderSide(color: _border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Status banner
// -----------------------------------------------------------------------------

class _StatusInfo {
  const _StatusInfo({
    required this.title,
    required this.detail,
    required this.icon,
    required this.accent,
    this.kingColor,
    this.emphasized = false,
  });

  final String title;
  final String detail;
  final IconData icon;
  final Color accent;
  final PieceColor? kingColor;
  final bool emphasized;
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.info});

  final _StatusInfo info;

  @override
  Widget build(BuildContext context) {
    final Widget leading = info.kingColor != null
        ? _PieceGlyph(piece: Piece(PieceType.king, info.kingColor!), size: 27)
        : Icon(info.icon, color: info.accent, size: 24);

    return Container(
      key: const ValueKey('status-banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[
            info.accent.withValues(alpha: info.emphasized ? 0.28 : 0.16),
            _surface,
          ],
        ),
        border: Border.all(
          color: info.accent.withValues(alpha: info.emphasized ? 0.65 : 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: info.accent.withValues(alpha: 0.16),
              border: Border.all(color: info.accent.withValues(alpha: 0.28)),
            ),
            alignment: Alignment.center,
            child: leading,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  info.title,
                  key: const ValueKey('status-title'),
                  style: TextStyle(
                    fontSize: info.emphasized ? 18 : 16,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                    height: 1.15,
                    letterSpacing: 0.1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  info.detail,
                  key: const ValueKey('status-detail'),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: _textMuted,
                    fontWeight: FontWeight.w500,
                    height: 1.25,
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

// -----------------------------------------------------------------------------
// Chess board
// -----------------------------------------------------------------------------

class _ChessBoard extends StatelessWidget {
  const _ChessBoard({
    required this.game,
    required this.selectedSquare,
    required this.selectedMoves,
    required this.lastMove,
    required this.checkedKing,
    required this.onSquareTap,
  });

  final ChessGame game;
  final Square? selectedSquare;
  final List<ChessMove> selectedMoves;
  final ChessMove? lastMove;
  final Square? checkedKing;
  final void Function(Square) onSquareTap;

  @override
  Widget build(BuildContext context) {
    final targets = <Square, List<ChessMove>>{};
    for (final move in selectedMoves) {
      targets.putIfAbsent(move.to, () => <ChessMove>[]).add(move);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final squareSize =
            math.min(constraints.maxWidth, constraints.maxHeight) / 8;

        return Column(
          children: [
            for (var row = 0; row < 8; row++)
              Expanded(
                child: Row(
                  children: [
                    for (var col = 0; col < 8; col++)
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            final square = Square(row, col);
                            return _SquareTile(
                              square: square,
                              piece: game.pieceAt(square),
                              squareSize: squareSize,
                              isSelected: selectedSquare == square,
                              isLastMove:
                                  lastMove != null &&
                                  (lastMove!.from == square ||
                                      lastMove!.to == square),
                              targetMoves:
                                  targets[square] ?? const <ChessMove>[],
                              isCheckedKing: checkedKing == square,
                              onTap: () => onSquareTap(square),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SquareTile extends StatelessWidget {
  const _SquareTile({
    required this.square,
    required this.piece,
    required this.squareSize,
    required this.isSelected,
    required this.isLastMove,
    required this.targetMoves,
    required this.isCheckedKing,
    required this.onTap,
  });

  final Square square;
  final Piece? piece;
  final double squareSize;
  final bool isSelected;
  final bool isLastMove;
  final List<ChessMove> targetMoves;
  final bool isCheckedKing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final baseColor = square.isLight ? _lightSquare : _darkSquare;
    final coordinateColor = square.isLight
        ? const Color(0xA67B5A3C)
        : const Color(0xCCF7E8D0);
    final hasTarget = targetMoves.isNotEmpty;
    final isCaptureTarget = targetMoves.any((move) => move.captured != null);
    final labelParts = <String>[
      square.name,
      piece == null
          ? 'empty'
          : '${piece!.color.label.toLowerCase()} ${piece!.name}',
      if (hasTarget) 'legal move',
    ];

    return Semantics(
      label: labelParts.join(', '),
      button: true,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('square-${square.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: baseColor),
            if (isCheckedKing)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: <Color>[Color(0xE6E53B3B), Color(0x00E53B3B)],
                    stops: <double>[0.18, 0.92],
                  ),
                ),
              ),
            if (isLastMove) const ColoredBox(color: Color(0x42FFE08A)),
            if (isSelected) const ColoredBox(color: Color(0x78FFD35C)),
            if (isSelected)
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: const Color(0xE6FFE08A),
                    width: math.max(2.0, squareSize * 0.045),
                  ),
                ),
              ),
            if (square.row == 7)
              Positioned(
                right: squareSize * 0.07,
                bottom: squareSize * 0.03,
                child: Text(
                  String.fromCharCode(97 + square.col),
                  style: TextStyle(
                    fontSize: math.max(9, squareSize * 0.16),
                    fontWeight: FontWeight.w700,
                    color: coordinateColor,
                    height: 1,
                  ),
                ),
              ),
            if (square.col == 0)
              Positioned(
                left: squareSize * 0.07,
                top: squareSize * 0.04,
                child: Text(
                  '${8 - square.row}',
                  style: TextStyle(
                    fontSize: math.max(9, squareSize * 0.16),
                    fontWeight: FontWeight.w700,
                    color: coordinateColor,
                    height: 1,
                  ),
                ),
              ),
            if (piece != null)
              Center(
                child: _PieceGlyph(piece: piece!, size: squareSize * 0.78),
              ),
            if (hasTarget && !isCaptureTarget)
              Center(
                child: Container(
                  width: squareSize * 0.27,
                  height: squareSize * 0.27,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0x8C1F5E45),
                    border: Border.all(
                      color: const Color(0x66FFFFFF),
                      width: math.max(1, squareSize * 0.015),
                    ),
                  ),
                ),
              )
            else if (hasTarget && isCaptureTarget)
              Padding(
                padding: EdgeInsets.all(squareSize * 0.055),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xD91F5E45),
                      width: math.max(2.0, squareSize * 0.075),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Player panel and captured pieces
// -----------------------------------------------------------------------------

class _PlayerPanel extends StatelessWidget {
  const _PlayerPanel({
    required this.color,
    required this.capturedPieces,
    required this.materialLead,
    required this.isActive,
    required this.isInCheck,
  });

  final PieceColor color;
  final List<Piece> capturedPieces;
  final int materialLead;
  final bool isActive;
  final bool isInCheck;

  @override
  Widget build(BuildContext context) {
    final isWhite = color == PieceColor.white;
    final activeColor = isInCheck ? _danger : _accent;

    return AnimatedContainer(
      key: ValueKey('player-panel-${color.name}'),
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: isActive ? const Color(0xFF202836) : _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isActive ? activeColor.withValues(alpha: 0.8) : _border,
          width: isActive ? 1.5 : 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF000000)
                .withValues(alpha: isActive ? 0.28 : 0.15),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isWhite
                        ? const <Color>[Color(0xFF6B5946), Color(0xFF3B2F25)]
                        : const <Color>[Color(0xFF2D3645), Color(0xFF151A22)],
                  ),
                  border: Border.all(
                    color: isWhite ? _accent.withValues(alpha: 0.35) : _border,
                  ),
                ),
                alignment: Alignment.center,
                child: _PieceGlyph(
                  piece: Piece(PieceType.king, color),
                  size: 27,
                ),
              ),
              if (isActive)
                Positioned(
                  right: -1,
                  bottom: -1,
                  child: Container(
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: activeColor,
                      border: Border.all(color: _background, width: 2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      color.label,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: _textPrimary,
                        letterSpacing: 0.2,
                      ),
                    ),
                    if (isActive) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: activeColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          isInCheck ? 'IN CHECK' : 'TO MOVE',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: activeColor,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      'Captured',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _textMuted.withValues(alpha: 0.85),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: capturedPieces.isEmpty
                          ? const Text(
                              'None yet',
                              style: TextStyle(
                                fontSize: 12,
                                color: _textMuted,
                                fontStyle: FontStyle.italic,
                              ),
                            )
                          : Wrap(
                              runSpacing: 3,
                              children: [
                                for (final captured in capturedPieces)
                                  _CapturedGlyph(piece: captured),
                              ],
                            ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (materialLead > 0) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: _winGreen.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _winGreen.withValues(alpha: 0.3)),
              ),
              child: Text(
                '+$materialLead',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: _winGreen,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CapturedGlyph extends StatelessWidget {
  const _CapturedGlyph({required this.piece});

  final Piece piece;

  @override
  Widget build(BuildContext context) {
    final isBlackPiece = piece.color == PieceColor.black;
    return Container(
      width: 24,
      height: 24,
      margin: const EdgeInsets.only(right: 3),
      decoration: BoxDecoration(
        color: isBlackPiece ? const Color(0xFFE8DAC2) : const Color(0xFF35404F),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: isBlackPiece
              ? const Color(0xFFCBB894)
              : const Color(0xFF4A586C),
        ),
      ),
      alignment: Alignment.center,
      child: _PieceGlyph(piece: piece, size: 17),
    );
  }
}

// -----------------------------------------------------------------------------
// Move history
// -----------------------------------------------------------------------------

class _MoveHistoryCard extends StatelessWidget {
  const _MoveHistoryCard({required this.history});

  final List<ChessMove> history;

  @override
  Widget build(BuildContext context) {
    final tokens = <Widget>[];
    for (var index = 0; index < history.length; index += 2) {
      final number = index ~/ 2 + 1;
      final whiteMove = history[index].san;
      final blackMove = index + 1 < history.length
          ? history[index + 1].san
          : null;
      final isLatest = index + 2 >= history.length;

      tokens.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: isLatest ? _accent.withValues(alpha: 0.14) : _surfaceRaised,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: isLatest
                  ? _accent.withValues(alpha: 0.35)
                  : _border.withValues(alpha: 0.6),
            ),
          ),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$number. ',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: isLatest ? _accentSoft : _textMuted,
                  ),
                ),
                TextSpan(
                  text: whiteMove,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _textPrimary,
                  ),
                ),
                if (blackMove != null)
                  TextSpan(
                    text: '  $blackMove',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _textPrimary,
                    ),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }

    return Container(
      key: const ValueKey('move-history'),
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.history_rounded, size: 18, color: _accent),
              const SizedBox(width: 8),
              const Text(
                'Move history',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: _textPrimary,
                  letterSpacing: 0.1,
                ),
              ),
              const Spacer(),
              Text(
                history.isEmpty
                    ? 'No moves'
                    : '${history.length} ${history.length == 1 ? 'move' : 'moves'}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (tokens.isEmpty)
            const Text(
              'No moves yet. White moves first.',
              style: TextStyle(
                fontSize: 12.5,
                color: _textMuted,
                fontStyle: FontStyle.italic,
              ),
            )
          else
            Wrap(spacing: 6, runSpacing: 6, children: tokens),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Promotion dialog option
// -----------------------------------------------------------------------------

class _PromotionOption extends StatelessWidget {
  const _PromotionOption({
    required this.pieceType,
    required this.color,
    required this.onTap,
  });

  final PieceType pieceType;
  final PieceColor color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _surfaceRaised,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('promotion-${pieceType.name}'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PieceGlyph(piece: Piece(pieceType, color), size: 36),
              const SizedBox(height: 6),
              Text(
                _pieceTypeLabel(pieceType),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: _textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Unicode chess glyphs
// -----------------------------------------------------------------------------

class _PieceGlyph extends StatelessWidget {
  const _PieceGlyph({required this.piece, required this.size});

  final Piece piece;
  final double size;

  @override
  Widget build(BuildContext context) {
    final isWhite = piece.color == PieceColor.white;
    return _ChessGlyph(
      symbol: piece.symbol,
      fontSize: size,
      color: isWhite ? _whitePieceFill : _blackPieceFill,
      outlineColor: isWhite ? _whitePieceOutline : _blackPieceOutline,
      strokeWidth: size * (isWhite ? 0.038 : 0.022),
    );
  }
}

/// Draws a solid Unicode chess glyph with a thin outline underneath so the
/// white and black pieces stay legible on both square colours and on panels.
class _ChessGlyph extends StatelessWidget {
  const _ChessGlyph({
    required this.symbol,
    required this.fontSize,
    required this.color,
    this.outlineColor,
    this.strokeWidth = 0,
  });

  final String symbol;
  final double fontSize;
  final Color color;
  final Color? outlineColor;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final fill = Text(
      symbol,
      textAlign: TextAlign.center,
      softWrap: false,
      overflow: TextOverflow.visible,
      style: TextStyle(
        fontSize: fontSize,
        height: 1,
        fontWeight: FontWeight.w400,
        fontFamilyFallback: _symbolFallbackFonts,
        color: color,
      ),
    );

    if (outlineColor == null || strokeWidth <= 0) {
      return fill;
    }

    final outline = Text(
      symbol,
      textAlign: TextAlign.center,
      softWrap: false,
      overflow: TextOverflow.visible,
      style: TextStyle(
        fontSize: fontSize,
        height: 1,
        fontWeight: FontWeight.w400,
        fontFamilyFallback: _symbolFallbackFonts,
        foreground: Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeJoin = StrokeJoin.round
          ..color = outlineColor!,
      ),
    );

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: <Widget>[outline, fill],
    );
  }
}

String _pieceTypeLabel(PieceType type) => switch (type) {
  PieceType.king => 'King',
  PieceType.queen => 'Queen',
  PieceType.rook => 'Rook',
  PieceType.bishop => 'Bishop',
  PieceType.knight => 'Knight',
  PieceType.pawn => 'Pawn',
};
