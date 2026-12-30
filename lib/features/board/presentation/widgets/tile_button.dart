import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme.dart';
import '../../../../core/assets/stored_image.dart';
import '../../../../core/models/enums.dart';
import '../../../../core/models/tile.dart';

/// A single communication tile. Renders a symbol (emoji or image) and label,
/// honours the symbol/text display mode, enforces a large touch target, and
/// exposes a meaningful [Semantics] label with the correct role.
class TileButton extends StatefulWidget {
  const TileButton({
    super.key,
    required this.tile,
    required this.themeMode,
    required this.symbolMode,
    required this.onActivate,
    this.activationDelay = Duration.zero,
    this.haptics = false,
    this.selected = false,
    this.showEditAffordance = false,
    this.onLongPress,
    this.brightBlink = false,
    this.onTap,
  });

  final Tile tile;
  final AppThemeMode themeMode;
  final SymbolDisplayMode symbolMode;
  final VoidCallback onActivate;
  final Duration activationDelay;
  final bool haptics;
  final bool selected;
  final bool showEditAffordance;
  final VoidCallback? onLongPress;

  /// When true, tapping triggers a bright flash overlay animation.
  final bool brightBlink;

  /// Called synchronously on tap, before any activation delay. Used for
  /// immediate feedback (SFX, etc.) that should not wait for the delay.
  final VoidCallback? onTap;

  @override
  State<TileButton> createState() => _TileButtonState();
}

class _TileButtonState extends State<TileButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _blinkCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );

  late final Animation<double> _blinkAnim = TweenSequence<double>([
    TweenSequenceItem(
        tween: Tween(begin: 0.0, end: 0.85)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 20),
    TweenSequenceItem(
        tween: Tween(begin: 0.85, end: 0.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 80),
  ]).animate(_blinkCtrl);

  @override
  void dispose() {
    _blinkCtrl.dispose();
    super.dispose();
  }

  bool get _isCategory => widget.tile.kind == TileKind.category;
  bool get _isEmpty => widget.tile.kind == TileKind.empty;

  void _triggerBlink() {
    if (widget.brightBlink) {
      _blinkCtrl.forward(from: 0.0);
    }
  }

  Future<void> _handleTap() async {
    if (widget.haptics) HapticFeedback.selectionClick();
    widget.onTap?.call(); // SFX / other immediate callbacks
    _triggerBlink();
    if (widget.activationDelay > Duration.zero) {
      await Future<void>.delayed(widget.activationDelay);
    }
    widget.onActivate();
  }

  @override
  Widget build(BuildContext context) {
    if (_isEmpty && !widget.showEditAffordance) {
      return _EmptySlot(themeMode: widget.themeMode);
    }

    final colors = AppTheme.tileColors(widget.tile.colorRole, widget.themeMode);
    final showSymbol = widget.symbolMode != SymbolDisplayMode.textOnly;
    final showText = widget.symbolMode != SymbolDisplayMode.symbolOnly;

    return Semantics(
      label: _semanticLabel(),
      button: true,
      selected: widget.selected,
      container: true,
      child: Material(
        color: colors.background,
        borderRadius: BorderRadius.circular(AppTheme.tileRadius),
        child: InkWell(
          onTap: _handleTap,
          onLongPress: widget.onLongPress,
          borderRadius: BorderRadius.circular(AppTheme.tileRadius),
          child: Container(
            constraints: const BoxConstraints(minHeight: 72, minWidth: 72),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.tileRadius),
              border: Border.all(
                color: widget.selected ? AppTheme.accent : colors.border,
                width: widget.selected ? 3 : 1.5,
              ),
            ),
            padding: const EdgeInsets.all(8),
            child: Stack(
              children: [
                if (_isCategory)
                  Align(
                    alignment: Alignment.topRight,
                    child: Icon(
                      Icons.folder_rounded,
                      size: 18,
                      color: colors.foreground.withValues(alpha: 0.65),
                    ),
                  ),
                if (widget.showEditAffordance)
                  Align(
                    alignment: Alignment.topLeft,
                    child: Icon(
                      Icons.drag_indicator,
                      size: 18,
                      color: colors.foreground.withValues(alpha: 0.5),
                    ),
                  ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (showSymbol) _symbol(colors.foreground),
                      if (showSymbol && showText) const SizedBox(height: 6),
                      if (showText)
                        Flexible(
                          child: Text(
                            widget.tile.label,
                            textAlign: TextAlign.center,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.foreground,
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              height: 1.1,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                // Bright blink overlay
                if (widget.brightBlink)
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _blinkAnim,
                      builder: (_, __) => IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(AppTheme.tileRadius),
                            color: Colors.white
                                .withValues(alpha: _blinkAnim.value),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _symbol(Color foreground) {
    final ref = widget.tile.assetRef;
    if (ref != null && ref.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 44,
          width: 44,
          child: StoredImage(ref, fallback: _emojiText(foreground)),
        ),
      );
    }
    return _emojiText(foreground);
  }

  Widget _emojiText(Color foreground) {
    final glyph = widget.tile.emoji;
    if (glyph == null || glyph.isEmpty) {
      return Icon(
        _isCategory
            ? Icons.folder_rounded
            : Icons.chat_bubble_outline_rounded,
        size: 34,
        color: foreground,
      );
    }
    return Text(glyph, style: const TextStyle(fontSize: 34));
  }

  String _semanticLabel() {
    final kindWord = switch (widget.tile.kind) {
      TileKind.category => 'category folder',
      TileKind.word => 'word',
      TileKind.empty => 'empty slot',
    };
    return '${widget.tile.label}, $kindWord';
  }
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot({required this.themeMode});
  final AppThemeMode themeMode;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.tileColors(ColorRole.neutral, themeMode);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.background.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(AppTheme.tileRadius),
          border: Border.all(
            color: colors.border.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
      ),
    );
  }
}
