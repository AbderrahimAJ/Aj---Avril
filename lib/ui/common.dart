import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/store.dart';

class AccentTheme {
  final String name;
  final Color main, glow;
  const AccentTheme(this.name, this.main, this.glow);
}

const List<AccentTheme> kAccents = [
  AccentTheme('Moonlit Rose', Color(0xFFB85C91), Color(0xFFF0B6D4)),
  AccentTheme('Electric Blue', Color(0xFF4D8DFF), Color(0xFFA8C8FF)),
  AccentTheme('Magenta', Color(0xFFE040FB), Color(0xFFF3A6FF)),
];

const Color kBg = Color(0xFF07030E);
const Color kCard = Color(0xFF150A26);

ThemeData buildTheme(AccentTheme a) {
  final scheme = ColorScheme.dark(
    primary: a.main,
    secondary: a.glow,
    surface: kCard,
    onSurface: Colors.white,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: kBg,
    appBarTheme: const AppBarTheme(backgroundColor: kBg, elevation: 0, centerTitle: false),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xFF0E0618),
      indicatorColor: a.main.withAlpha(70),
    ),
    sliderTheme: SliderThemeData(activeTrackColor: a.main, thumbColor: a.glow),
  );
}

Color accentOf(BuildContext c) => Theme.of(c).colorScheme.primary;
Color glowOf(BuildContext c) => Theme.of(c).colorScheme.secondary;

void snack(BuildContext c, String msg) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
}

void showGained(BuildContext c, List<Achievement> g) {
  if (g.isNotEmpty) snack(c, 'Achievement unlocked: ${g.map((a) => a.title).join(', ')}');
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? tint;
  const GlassCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(14), this.tint});
  @override
  Widget build(BuildContext context) {
    final a = tint ?? accentOf(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [a.withAlpha(46), kCard],
        ),
        border: Border.all(color: a.withAlpha(90)),
        boxShadow: [BoxShadow(color: a.withAlpha(30), blurRadius: 14)],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class Heading extends StatelessWidget {
  final String text;
  const Heading(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Text(text, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: glowOf(context))),
      );
}

String fmtDur(double s) {
  final m = s ~/ 60;
  final r = (s - m * 60);
  return '$m:${r.floor().toString().padLeft(2, '0')}';
}

Future<String?> askText(BuildContext c, String title, {String initial = '', String hint = ''}) {
  final ctl = TextEditingController(text: initial);
  return showDialog<String>(
    context: c,
    builder: (_) => AlertDialog(
      title: Text(title),
      content: TextField(controller: ctl, autofocus: true, decoration: InputDecoration(hintText: hint)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('OK')),
      ],
    ),
  );
}

Future<bool> confirm(BuildContext c, String title, String body) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (_) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes')),
      ],
    ),
  );
  return r ?? false;
}

/// Runs [job] while showing a blocking progress dialog.
Future<T?> withBusy<T>(BuildContext c, String msg, Future<T> Function() job) async {
  showDialog(
    context: c,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(children: [const CircularProgressIndicator(), const SizedBox(width: 20), Expanded(child: Text(msg))]),
      ),
    ),
  );
  try {
    return await job();
  } catch (e) {
    if (c.mounted) snack(c, 'Failed: $e');
    return null;
  } finally {
    if (c.mounted) Navigator.of(c, rootNavigator: true).pop();
  }
}

class WavePainter extends CustomPainter {
  final List<double> peaks;
  final Color color;
  WavePainter(this.peaks, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = math.max(1.5, size.width / (peaks.length * 1.6))
      ..strokeCap = StrokeCap.round;
    final mid = size.height / 2;
    for (var i = 0; i < peaks.length; i++) {
      final x = (i + .5) * size.width / peaks.length;
      final h = math.max(1.5, peaks[i].clamp(0, 1) * size.height * .5);
      canvas.drawLine(Offset(x, mid - h), Offset(x, mid + h), p);
    }
  }

  @override
  bool shouldRepaint(covariant WavePainter old) => true;
}
