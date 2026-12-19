import 'package:flutter/material.dart';
import '../engine/pitch.dart';
import 'common.dart';

const List<int> _whiteSemis = [0, 2, 4, 5, 7, 9, 11];
const List<int> _blackAfter = [0, 1, 3, 4, 5];
const List<int> _blackSemis = [1, 3, 6, 8, 10];

/// Multi-touch piano keyboard. [firstMidi] should be a C.
class PianoKeyboard extends StatefulWidget {
  final int firstMidi, octaves;
  final void Function(int midi) onDown, onUp;
  final Set<int> guide;
  final Set<int> lit;
  const PianoKeyboard({super.key, required this.firstMidi, required this.octaves, required this.onDown, required this.onUp,
      this.guide = const {}, this.lit = const {}});
  @override
  State<PianoKeyboard> createState() => _PianoKeyboardState();
}

class _PianoKeyboardState extends State<PianoKeyboard> {
  final Map<int, int> _ptr = {};
  final ValueNotifier<Set<int>> _down = ValueNotifier<Set<int>>({});

  int? _hit(Offset p, double w, double h) {
    final whites = widget.octaves * 7 + 1;
    final bh = h * .62, bw = w * .62;
    if (p.dy < bh) {
      for (var o = 0; o < widget.octaves; o++) {
        for (var k = 0; k < 5; k++) {
          final x = (o * 7 + _blackAfter[k] + 1) * w - bw / 2;
          if (p.dx >= x && p.dx < x + bw) return widget.firstMidi + o * 12 + _blackSemis[k];
        }
      }
    }
    final wi = (p.dx / w).floor();
    if (wi < 0 || wi >= whites) return null;
    return widget.firstMidi + (wi ~/ 7) * 12 + _whiteSemis[wi % 7];
  }

  void _press(int pointer, int m) {
    _ptr[pointer] = m;
    _down.value = {..._down.value, m};
    widget.onDown(m);
  }

  void _release(int pointer) {
    final m = _ptr.remove(pointer);
    if (m == null) return;
    if (!_ptr.containsValue(m)) _down.value = {..._down.value}..remove(m);
    widget.onUp(m);
  }

  @override
  void dispose() {
    for (final m in _ptr.values) {
      widget.onUp(m);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = accentOf(context);
    return LayoutBuilder(builder: (context, box) {
      final whites = widget.octaves * 7 + 1;
      final w = box.maxWidth / whites;
      final h = box.maxHeight;
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          final m = _hit(e.localPosition, w, h);
          if (m != null) _press(e.pointer, m);
        },
        onPointerMove: (e) {
          if (!_ptr.containsKey(e.pointer)) return;
          final m = _hit(e.localPosition, w, h);
          if (m != null && m != _ptr[e.pointer]) {
            _release(e.pointer);
            _press(e.pointer, m);
          }
        },
        onPointerUp: (e) => _release(e.pointer),
        onPointerCancel: (e) => _release(e.pointer),
        child: CustomPaint(
          size: Size(box.maxWidth, box.maxHeight),
          painter: _KeysPainter(widget.firstMidi, widget.octaves, _down, widget.guide, widget.lit, accent),
        ),
      );
    });
  }
}

class _KeysPainter extends CustomPainter {
  final int first, octaves;
  final ValueNotifier<Set<int>> down;
  final Set<int> guide, lit;
  final Color accent;
  _KeysPainter(this.first, this.octaves, this.down, this.guide, this.lit, this.accent) : super(repaint: down);

  @override
  void paint(Canvas canvas, Size size) {
    final whites = octaves * 7 + 1;
    final w = size.width / whites, h = size.height;
    final pressed = down.value;
    final fill = Paint();
    final line = Paint()
      ..color = const Color(0xFF2A1840)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < whites; i++) {
      final m = first + (i ~/ 7) * 12 + _whiteSemis[i % 7];
      final r = RRect.fromRectAndCorners(Rect.fromLTWH(i * w + 1, 0, w - 2, h - 2),
          bottomLeft: const Radius.circular(8), bottomRight: const Radius.circular(8));
      fill.color = pressed.contains(m) || lit.contains(m)
          ? accent
          : guide.contains(m)
              ? accent.withAlpha(120)
              : const Color(0xFFF4EEFF);
      canvas.drawRRect(r, fill);
      canvas.drawRRect(r, line);
      if (m % 12 == 0 || guide.contains(m)) {
        final tp = TextPainter(
          text: TextSpan(text: noteName(m), style: TextStyle(color: Colors.black.withAlpha(150), fontSize: (w * .34).clamp(8, 13).toDouble())),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(i * w + (w - tp.width) / 2, h - tp.height - 6));
      }
    }
    for (var o = 0; o < octaves; o++) {
      for (var k = 0; k < 5; k++) {
        final m = first + o * 12 + _blackSemis[k];
        final bw = w * .62;
        final x = (o * 7 + _blackAfter[k] + 1) * w - bw / 2;
        final r = RRect.fromRectAndCorners(Rect.fromLTWH(x, 0, bw, h * .62),
            bottomLeft: const Radius.circular(6), bottomRight: const Radius.circular(6));
        fill.color = pressed.contains(m) || lit.contains(m)
            ? accent
            : guide.contains(m)
                ? accent.withAlpha(170)
                : const Color(0xFF16091F);
        canvas.drawRRect(r, fill);
        canvas.drawRRect(r, Paint()
          ..color = accent.withAlpha(60)
          ..style = PaintingStyle.stroke);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _KeysPainter old) => true;
}
