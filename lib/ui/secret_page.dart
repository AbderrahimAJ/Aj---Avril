import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import '../data/store.dart';
import '../data/vault.dart';
import '../engine/live.dart';
import 'common.dart';

const List<(String, Color, Color)> kSecretThemes = [
  ('Violet', Color(0xFF9B5CFF), Color(0xFFD9B8FF)),
  ('Rose', Color(0xFFFF4D88), Color(0xFFFFB3CC)),
  ('Crimson', Color(0xFFD4213D), Color(0xFFFF8A9A)),
  ('Midnight', Color(0xFF5B7CFF), Color(0xFFB4C4FF)),
];
const List<List<Color>> kSecretBgs = [
  [Color(0xFF05010A), Color(0xFF1A0833)],
  [Color(0xFF0A0108), Color(0xFF2B0A1F)],
  [Color(0xFF020409), Color(0xFF0B1033)],
  [Color(0xFF0B0B0B), Color(0xFF2A1033)],
];
const TextStyle kSerif = TextStyle(fontFamily: 'serif', fontStyle: FontStyle.italic);

Path heartPath(Offset c, double s) {
  final x = c.dx, y = c.dy;
  return Path()
    ..moveTo(x, y + s * .35)
    ..cubicTo(x - s * 1.1, y - s * .4, x - s * .45, y - s * 1.0, x, y - s * .35)
    ..cubicTo(x + s * .45, y - s * 1.0, x + s * 1.1, y - s * .4, x, y + s * .35)
    ..close();
}

// ----------------------------------------------------------- background

class SparkleBackground extends StatefulWidget {
  final Color color;
  final bool hearts, stars;
  final int heartCount;
  final bool transparent;
  const SparkleBackground({super.key, required this.color, this.hearts = true, this.stars = true, this.heartCount = 12, this.transparent = true});
  @override
  State<SparkleBackground> createState() => _SparkleBackgroundState();
}

class _SparkleBackgroundState extends State<SparkleBackground> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 30))..repeat();
  final rnd = math.Random(5);
  late final List<List<double>> stars = [for (var i = 0; i < 70; i++) [rnd.nextDouble(), rnd.nextDouble(), 0.8 + rnd.nextDouble() * 1.8, rnd.nextDouble() * 6.28, 0.5 + rnd.nextDouble() * 2]];
  late final List<List<double>> hearts = [for (var i = 0; i < widget.heartCount; i++) [rnd.nextDouble(), rnd.nextDouble(), 5 + rnd.nextDouble() * 9, 0.02 + rnd.nextDouble() * 0.04, rnd.nextDouble() * 6.28]];

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(
          size: Size.infinite,
          painter: _SparklePainter(c, stars, hearts, widget.color, widget.hearts, widget.stars),
        ),
      );
}

class _SparklePainter extends CustomPainter {
  final AnimationController c;
  final List<List<double>> stars, hearts;
  final Color color;
  final bool showHearts, showStars;
  _SparklePainter(this.c, this.stars, this.hearts, this.color, this.showHearts, this.showStars) : super(repaint: c);
  @override
  void paint(Canvas canvas, Size size) {
    final t = c.value * 30;
    if (showStars) {
      final p = Paint();
      for (final s in stars) {
        final a = (0.5 + 0.5 * math.sin(t * s[4] + s[3])).clamp(0.0, 1.0);
        p.color = Colors.white.withAlpha((40 + a * 200).round());
        final o = Offset(s[0] * size.width, s[1] * size.height);
        canvas.drawCircle(o, s[2] * .6, p);
        if (s[2] > 2.2 && a > .8) {
          final l = Paint()..color = color.withAlpha(180)..strokeWidth = 1;
          canvas.drawLine(o.translate(-5, 0), o.translate(5, 0), l);
          canvas.drawLine(o.translate(0, -5), o.translate(0, 5), l);
        }
      }
    }
    if (showHearts) {
      for (final h in hearts) {
        final y = ((h[1] - t * h[3]) % 1.0 + 1.0) % 1.0;
        final x = h[0] * size.width + math.sin(t * .8 + h[4]) * 14;
        final fade = math.sin(y * math.pi);
        final path = heartPath(Offset(x, y * size.height), h[2]);
        canvas.drawPath(path, Paint()
          ..color = color.withAlpha((90 * fade).round())
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
        canvas.drawPath(path, Paint()..color = color.withAlpha((150 * fade).round()));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SparklePainter old) => false;
}

// -------------------------------------------------------------- envelope

class SecretEnvelope extends StatefulWidget {
  final String title;
  final Color color;
  final VoidCallback onOpened;
  const SecretEnvelope({super.key, required this.title, required this.color, required this.onOpened});
  @override
  State<SecretEnvelope> createState() => _SecretEnvelopeState();
}

class _SecretEnvelopeState extends State<SecretEnvelope> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  bool fired = false;

  @override
  void initState() {
    super.initState();
    c.addStatusListener((s) {
      if (s == AnimationStatus.completed && !fired) {
        fired = true;
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) widget.onOpened();
        });
      }
    });
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Widget _flap(double angle) => Positioned(
        top: 100,
        left: 0,
        right: 0,
        height: 105,
        child: Transform(
          alignment: Alignment.topCenter,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateX(angle),
          child: CustomPaint(painter: _TrianglePainter(widget.color)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (c.status == AnimationStatus.dismissed) c.forward();
      },
      child: AnimatedBuilder(
        animation: c,
        builder: (_, __) {
          final t = Curves.easeInOut.transform(c.value);
          final angle = math.pi * math.min(1.0, t * 2);
          final up = math.max(0.0, (t - .5) * 2);
          return SizedBox(
            width: 300,
            height: 320,
            child: Stack(clipBehavior: Clip.none, children: [
              if (t >= .5) _flap(angle),
              Positioned(
                left: 24,
                right: 24,
                top: 130 - up * 120,
                height: 150,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF4F8),
                    borderRadius: BorderRadius.circular(6),
                    boxShadow: [BoxShadow(color: widget.color.withAlpha(120), blurRadius: 18)],
                  ),
                  child: Column(children: [
                    Text(widget.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: kSerif.copyWith(color: Colors.black87, fontSize: 20)),
                    const SizedBox(height: 8),
                    for (var i = 0; i < 4; i++) Container(margin: const EdgeInsets.symmetric(vertical: 4), height: 2, color: Colors.black12),
                  ]),
                ),
              ),
              Positioned(left: 0, right: 0, top: 100, height: 200, child: CustomPaint(painter: _BodyPainter(widget.color))),
              if (t < .5) _flap(angle),
              if (t < .15)
                Positioned(top: 150, left: 0, right: 0, child: Icon(Icons.favorite, color: Colors.white.withAlpha(230), size: 34)),
              if (c.status == AnimationStatus.dismissed)
                const Positioned(bottom: 0, left: 0, right: 0, child: Text('Tap to open', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70))),
            ]),
          );
        },
      ),
    );
  }
}

class _BodyPainter extends CustomPainter {
  final Color color;
  _BodyPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12));
    canvas.drawRRect(r, Paint()..color = Color.lerp(color, Colors.black, .55)!);
    final l = Paint()
      ..color = color.withAlpha(150)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawLine(Offset(0, 0), Offset(size.width / 2, size.height * .62), l);
    canvas.drawLine(Offset(size.width, 0), Offset(size.width / 2, size.height * .62), l);
    canvas.drawLine(Offset(0, size.height), Offset(size.width * .45, size.height * .45), l);
    canvas.drawLine(Offset(size.width, size.height), Offset(size.width * .55, size.height * .45), l);
    canvas.drawRRect(r, Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant _BodyPainter old) => old.color != color;
}

class _TrianglePainter extends CustomPainter {
  final Color color;
  _TrianglePainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(p, Paint()..color = Color.lerp(color, Colors.black, .35)!);
    canvas.drawPath(p, Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant _TrianglePainter old) => old.color != color;
}

// ------------------------------------------------------------------ gate

class SecretGate extends StatefulWidget {
  const SecretGate({super.key});
  @override
  State<SecretGate> createState() => _SecretGateState();
}

class _SecretGateState extends State<SecretGate> {
  final pass = TextEditingController(), pass2 = TextEditingController();
  bool busy = false;
  String? error;
  bool get creating => !Vault.I.exists;

  Future<void> _go() async {
    final p = pass.text;
    if (creating) {
      if (p.length < 4) {
        setState(() => error = 'Choose a passcode with at least 4 characters.');
        return;
      }
      if (p != pass2.text) {
        setState(() => error = 'The two passcodes do not match.');
        return;
      }
    }
    setState(() {
      busy = true;
      error = null;
    });
    bool ok = true;
    if (creating) {
      await Vault.I.create(p);
    } else {
      ok = await Vault.I.unlock(p);
    }
    if (!mounted) return;
    if (!ok) {
      setState(() {
        busy = false;
        error = 'That passcode is not right.';
      });
      return;
    }
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SecretHome()));
  }

  @override
  Widget build(BuildContext context) {
    final pal = kSecretThemes[0];
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: kSecretBgs[0])),
        child: Stack(children: [
          Positioned.fill(child: SparkleBackground(color: pal.$2)),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.favorite, size: 64, color: pal.$2, shadows: [Shadow(color: pal.$2, blurRadius: 28)]),
                  const SizedBox(height: 12),
                  Text('Our Little Secret ♡', textAlign: TextAlign.center, style: kSerif.copyWith(fontSize: 32, color: pal.$3)),
                  const SizedBox(height: 8),
                  Text(creating ? 'Choose a passcode to lock this private space.' : 'Enter your passcode to open.',
                      textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 20),
                  TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'Passcode', border: OutlineInputBorder())),
                  if (creating) ...[
                    const SizedBox(height: 12),
                    TextField(controller: pass2, obscureText: true, decoration: const InputDecoration(labelText: 'Repeat passcode', border: OutlineInputBorder())),
                    const SizedBox(height: 10),
                    const Text('Your letters and attached audio are encrypted on this phone with a key made from this passcode. '
                        'There is no way to recover it if you forget it.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 12)),
                  ],
                  if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
                  const SizedBox(height: 18),
                  busy
                      ? const CircularProgressIndicator()
                      : FilledButton(style: FilledButton.styleFrom(backgroundColor: pal.$2), onPressed: _go, child: Text(creating ? 'Create & enter' : 'Unlock')),
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('Back')),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ home

class SecretHome extends StatefulWidget {
  const SecretHome({super.key});
  @override
  State<SecretHome> createState() => _SecretHomeState();
}

class _SecretHomeState extends State<SecretHome> with WidgetsBindingObserver {
  final v = Vault.I;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    FilePlayer.I.stop();
    v.lock();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused && mounted) {
      Navigator.of(context).popUntil((r) => r.isFirst); // locks via dispose
    }
  }

  Future<void> save() async {
    await v.persist();
    if (mounted) setState(() {});
  }

  int get ti => (v.profile['theme'] as int).clamp(0, kSecretThemes.length - 1).toInt();
  int get bi => (v.profile['bg'] as int).clamp(0, kSecretBgs.length - 1).toInt();

  @override
  Widget build(BuildContext context) {
    if (!v.unlocked) return const Scaffold();
    final pal = kSecretThemes[ti];
    final base = Theme.of(context);
    final me = v.profile['me'] as String, partner = v.profile['partner'] as String;
    final title = me.isNotEmpty && partner.isNotEmpty ? '$me & $partner ♡' : 'Our Little Secret ♡';
    return Theme(
      data: base.copyWith(colorScheme: base.colorScheme.copyWith(primary: pal.$2, secondary: pal.$3)),
      child: DefaultTabController(
        length: 5,
        child: Container(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: kSecretBgs[bi])),
          child: Stack(children: [
            Positioned.fill(child: SparkleBackground(color: pal.$2)),
            Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                title: Text(title, style: kSerif.copyWith(fontSize: 24, color: pal.$3)),
                actions: [IconButton(tooltip: 'Lock', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.lock))],
                bottom: TabBar(isScrollable: true, indicatorColor: pal.$2, tabs: const [
                  Tab(text: 'Letters'), Tab(text: 'Secret messages'), Tab(text: 'Memories'), Tab(text: 'Love notes'), Tab(text: 'Our space'),
                ]),
              ),
              body: TabBarView(children: [
                _LettersTab(this), _MessagesTab(this), _MemoriesTab(this), _NotesTab(this), _SpaceTab(this),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

String _fmtDate(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _countdown(DateTime t) {
  final d = t.difference(DateTime.now());
  if (d.inDays >= 1) return '${d.inDays} day${d.inDays == 1 ? '' : 's'} ${d.inHours % 24} h';
  if (d.inHours >= 1) return '${d.inHours} h ${d.inMinutes % 60} min';
  return '${math.max(1, d.inMinutes)} min';
}

DateTime? _reveal(Map m) => m['revealAt'] == null ? null : DateTime.tryParse(m['revealAt'] as String);
bool _locked(Map m) {
  final r = _reveal(m);
  return r != null && DateTime.now().isBefore(r);
}

Future<void> _shareText(BuildContext c, String text) async {
  final ok = await confirm(c, 'Share a plain copy?',
      'Sharing sends an unencrypted copy through the app you choose. It is not a private link and cannot be revoked afterwards.');
  if (ok) await Share.share(text);
}

// --------------------------------------------------------------- letters

class _LettersTab extends StatelessWidget {
  final _SecretHomeState h;
  const _LettersTab(this.h);

  @override
  Widget build(BuildContext context) {
    final letters = Vault.I.list('letters');
    final msg = Vault.I.profile['msg'] as String;
    return Stack(children: [
      ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
        if (msg.isNotEmpty)
          Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('“$msg”', textAlign: TextAlign.center, style: kSerif.copyWith(fontSize: 18, color: glowOf(context)))),
        if (letters.isEmpty) const Padding(padding: EdgeInsets.all(40), child: Text('No letters yet.\nTap “Write” to pour your heart out.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60))),
        for (final l in letters.cast<Map<String, dynamic>>())
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              onTap: () => _open(context, l),
              child: Row(children: [
                Icon(l['draft'] == true ? Icons.edit_note : (_locked(l) ? Icons.lock_clock : Icons.mail), size: 30),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l['title'] as String, style: kSerif.copyWith(fontSize: 18)),
                  Text(l['draft'] == true ? 'Draft' : _locked(l) ? 'Surprise: opens in ${_countdown(_reveal(l)!)}' : 'Sealed letter${l['audio'] != null ? ' · with music ♪' : ''}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                ])),
                PopupMenuButton<String>(
                  onSelected: (a) async {
                    if (a == 'edit') {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => LetterEditor(l)));
                      h.save();
                    } else if (a == 'share') {
                      if (l['draft'] != true && !_locked(l)) await _shareText(context, '${l['title']}\n\n${l['body']}');
                      else if (context.mounted) snack(context, 'Only finished, opened letters can be shared.');
                    } else if (a == 'delete' && await confirm(context, 'Delete letter?', 'This cannot be undone.')) {
                      if (l['audio'] != null) Vault.I.deleteAudio((l['audio'] as Map)['id'] as String);
                      Vault.I.list('letters').remove(l);
                      h.save();
                    }
                  },
                  itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('Edit')), PopupMenuItem(value: 'share', child: Text('Share a copy')), PopupMenuItem(value: 'delete', child: Text('Delete'))],
                ),
              ]),
            ),
          ),
      ]),
      Positioned(
        right: 16,
        bottom: 16,
        child: FloatingActionButton.extended(
          onPressed: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => const LetterEditor(null)));
            h.save();
          },
          icon: const Icon(Icons.edit),
          label: const Text('Write'),
        ),
      ),
    ]);
  }

  Future<void> _open(BuildContext c, Map<String, dynamic> l) async {
    if (l['draft'] == true) {
      await Navigator.push(c, MaterialPageRoute(builder: (_) => LetterEditor(l)));
      h.save();
      return;
    }
    await Navigator.push(c, MaterialPageRoute(builder: (_) => EnvelopePage(l)));
  }
}

class EnvelopePage extends StatelessWidget {
  final Map<String, dynamic> letter;
  const EnvelopePage(this.letter, {super.key});
  @override
  Widget build(BuildContext context) {
    final locked = _locked(letter);
    final at = _reveal(letter);
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent),
      extendBodyBehindAppBar: true,
      body: Container(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: kSecretBgs[(Vault.I.profile['bg'] as int).clamp(0, 3).toInt()])),
        child: Stack(children: [
          Positioned.fill(child: SparkleBackground(color: accentOf(context))),
          SafeArea(
            child: Center(
              child: locked
                  ? Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.lock_clock, size: 72, color: accentOf(context)),
                      const SizedBox(height: 16),
                      Text('A surprise is waiting…', style: kSerif.copyWith(fontSize: 26)),
                      const SizedBox(height: 8),
                      Text('Opens on ${_fmtDate(at!)} (in ${_countdown(at)})', style: const TextStyle(color: Colors.white70)),
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => _OpenEnvelope(letter, preview: true))),
                        icon: const Icon(Icons.visibility),
                        label: const Text('Preview the surprise'),
                      ),
                    ])
                  : _OpenEnvelope(letter, embedded: true),
            ),
          ),
        ]),
      ),
    );
  }
}

class _OpenEnvelope extends StatelessWidget {
  final Map<String, dynamic> letter;
  final bool preview, embedded;
  const _OpenEnvelope(this.letter, {this.preview = false, this.embedded = false});
  @override
  Widget build(BuildContext context) {
    final env = SecretEnvelope(
      title: letter['title'] as String,
      color: accentOf(context),
      onOpened: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => LetterView(letter, preview: preview))),
    );
    if (embedded) return env;
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('Surprise preview')),
      body: Container(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: kSecretBgs[(Vault.I.profile['bg'] as int).clamp(0, 3).toInt()])),
        child: Stack(children: [
          Positioned.fill(child: SparkleBackground(color: accentOf(context))),
          Center(child: env),
        ]),
      ),
    );
  }
}

class LetterView extends StatelessWidget {
  final Map<String, dynamic> letter;
  final bool preview;
  const LetterView(this.letter, {super.key, this.preview = false});
  @override
  Widget build(BuildContext context) {
    final audio = letter['audio'] as Map<String, dynamic>?;
    final bg = (letter['bg'] as int? ?? 0).clamp(0, kSecretBgs.length - 1).toInt();
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent, actions: [
        if (!preview) IconButton(onPressed: () => _shareText(context, '${letter['title']}\n\n${letter['body']}'), icon: const Icon(Icons.share)),
      ]),
      extendBodyBehindAppBar: true,
      body: Container(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: kSecretBgs[bg])),
        child: Stack(children: [
          Positioned.fill(child: SparkleBackground(color: accentOf(context), heartCount: 8)),
          SafeArea(
            child: ListView(padding: const EdgeInsets.all(24), children: [
              if (preview)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.amber.withAlpha(40), borderRadius: BorderRadius.circular(12)),
                  child: const Text('Preview: this is how the surprise will look when it opens.', textAlign: TextAlign.center),
                ),
              Text(letter['title'] as String, textAlign: TextAlign.center, style: kSerif.copyWith(fontSize: 30, color: glowOf(context))),
              const SizedBox(height: 6),
              Text(letter['updated'] != null ? _fmtDate(DateTime.parse(letter['updated'] as String)) : '', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54)),
              const SizedBox(height: 20),
              Text(letter['body'] as String, style: kSerif.copyWith(fontSize: 19, height: 1.6)),
              const SizedBox(height: 34),
              Center(
                child: Column(children: [
                  IconButton(
                    tooltip: 'A tiny hidden note',
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        backgroundColor: const Color(0xFF1A0B25),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                        content: Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.favorite, color: glowOf(context), size: 34),
                          const SizedBox(height: 14),
                          Text('A little secret for Avril', textAlign: TextAlign.center,
                              style: kSerif.copyWith(fontSize: 23, color: glowOf(context))),
                          const SizedBox(height: 12),
                          Text('If you found this tiny corner, remember: even on the quietest days, you are still someone’s favourite melody.\n\n— Abderrahim ♡',
                              textAlign: TextAlign.center,
                              style: kSerif.copyWith(fontSize: 18, height: 1.5)),
                        ]),
                        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Keep this close ♡'))],
                      ),
                    ),
                    icon: Icon(Icons.favorite_border_rounded, color: glowOf(context).withAlpha(150), size: 22),
                  ),
                  Text('a little hidden note', style: TextStyle(color: Colors.white.withAlpha(95), fontSize: 10, letterSpacing: 1.2)),
                ]),
              ),
              if (audio != null) ...[
                const SizedBox(height: 28),
                ValueListenableBuilder<String?>(
                  valueListenable: FilePlayer.I.playing,
                  builder: (_, cur, __) => FilledButton.tonalIcon(
                    onPressed: () => FilePlayer.I.toggle(Vault.I.audioPath(audio['id'] as String)),
                    icon: Icon(cur != null ? Icons.stop : Icons.music_note),
                    label: Text(cur != null ? 'Stop' : 'Play “${audio['name']}” ♪'),
                  ),
                ),
              ],
              const SizedBox(height: 40),
            ]),
          ),
        ]),
      ),
    );
  }
}

class LetterEditor extends StatefulWidget {
  final Map<String, dynamic>? letter;
  const LetterEditor(this.letter, {super.key});
  @override
  State<LetterEditor> createState() => _LetterEditorState();
}

class _LetterEditorState extends State<LetterEditor> {
  late final Map<String, dynamic> l = widget.letter ?? {'id': Store.I.newId(), 'title': '', 'body': '', 'draft': true, 'bg': 0, 'revealAt': null, 'audio': null};
  late final title = TextEditingController(text: l['title'] as String);
  late final body = TextEditingController(text: l['body'] as String);

  Future<void> _save(bool draft) async {
    if (title.text.trim().isEmpty && body.text.trim().isEmpty) {
      snack(context, 'Write something first ♡');
      return;
    }
    l['title'] = title.text.trim().isEmpty ? 'Untitled' : title.text.trim();
    l['body'] = body.text;
    l['draft'] = draft;
    l['updated'] = DateTime.now().toIso8601String();
    final all = Vault.I.list('letters');
    if (!all.contains(l)) all.insert(0, l);
    await Vault.I.persist();
    if (mounted) {
      snack(context, draft ? 'Draft saved' : 'Letter sealed ♡');
      Navigator.pop(context);
    }
  }

  Future<void> _attach() async {
    final recs = Store.I.recs;
    if (recs.isEmpty) {
      snack(context, 'Record a melody or song first (Instruments / Studio).');
      return;
    }
    final r = await showModalBottomSheet<Rec>(
      context: context,
      builder: (_) => ListView(children: [
        for (final r in recs) ListTile(leading: const Icon(Icons.music_note), title: Text(r.name), subtitle: Text(fmtDur(r.dur)), onTap: () => Navigator.pop(context, r)),
      ]),
    );
    if (r == null) return;
    final old = l['audio'] as Map<String, dynamic>?;
    if (old != null) Vault.I.deleteAudio(old['id'] as String);
    final id = Vault.I.addAudio(Store.I.pathOf(r));
    setState(() => l['audio'] = {'id': id, 'name': r.name});
  }

  @override
  Widget build(BuildContext context) {
    final at = _reveal(l);
    final audio = l['audio'] as Map<String, dynamic>?;
    return Scaffold(
      appBar: AppBar(title: Text(widget.letter == null ? 'New letter' : 'Edit letter', style: kSerif)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: title, style: kSerif.copyWith(fontSize: 22), decoration: const InputDecoration(hintText: 'Title', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: body, minLines: 12, maxLines: null, style: kSerif.copyWith(fontSize: 18), decoration: const InputDecoration(hintText: 'Dear…', border: OutlineInputBorder())),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(onPressed: _attach, icon: const Icon(Icons.library_music), label: Text(audio == null ? 'Attach music' : '♪ ${audio['name']}')),
          if (audio != null)
            IconButton(
                onPressed: () {
                  Vault.I.deleteAudio(audio['id'] as String);
                  setState(() => l['audio'] = null);
                },
                icon: const Icon(Icons.close)),
          OutlinedButton.icon(
            onPressed: () async {
              final d = await showDatePicker(context: context, initialDate: at ?? DateTime.now().add(const Duration(days: 1)), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 3650)));
              if (d != null) setState(() => l['revealAt'] = DateTime(d.year, d.month, d.day, 8).toIso8601String());
            },
            icon: const Icon(Icons.cake),
            label: Text(at == null ? 'Surprise date' : 'Opens ${_fmtDate(at)}'),
          ),
          if (at != null) IconButton(onPressed: () => setState(() => l['revealAt'] = null), icon: const Icon(Icons.close)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          const Text('Paper: '),
          for (var i = 0; i < kSecretBgs.length; i++)
            GestureDetector(
              onTap: () => setState(() => l['bg'] = i),
              child: Container(
                margin: const EdgeInsets.all(4),
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: kSecretBgs[i]),
                  border: Border.all(color: l['bg'] == i ? Colors.white : Colors.white24, width: 2),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => _save(true), child: const Text('Save draft'))),
          const SizedBox(width: 12),
          Expanded(child: FilledButton.icon(onPressed: () => _save(false), icon: const Icon(Icons.mail), label: const Text('Seal letter'))),
        ]),
        const SizedBox(height: 8),
        if (at != null) Text('Sealed letters with a surprise date stay closed until that day (you can preview them).', style: const TextStyle(color: Colors.white54, fontSize: 12)),
      ]),
    );
  }
}

// -------------------------------------------------------------- messages

class _MessagesTab extends StatefulWidget {
  final _SecretHomeState h;
  const _MessagesTab(this.h);
  @override
  State<_MessagesTab> createState() => _MessagesTabState();
}

class _MessagesTabState extends State<_MessagesTab> {
  final shown = <String>{};
  @override
  Widget build(BuildContext context) {
    final list = Vault.I.list('messages').cast<Map<String, dynamic>>();
    return Stack(children: [
      ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
        const Text('Short hidden messages. Tap one to reveal it.', style: TextStyle(color: Colors.white60)),
        const SizedBox(height: 10),
        for (final m in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              onTap: () {
                if (_locked(m)) {
                  snack(context, 'Hidden until ${_fmtDate(_reveal(m)!)}');
                } else {
                  setState(() => shown.contains(m['id']) ? shown.remove(m['id']) : shown.add(m['id'] as String));
                }
              },
              child: Row(children: [
                Icon(_locked(m) ? Icons.lock : (shown.contains(m['id']) ? Icons.visibility : Icons.visibility_off)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _locked(m) ? 'Opens in ${_countdown(_reveal(m)!)}' : (shown.contains(m['id']) ? m['text'] as String : '•••••••• tap to reveal'),
                    style: kSerif.copyWith(fontSize: 17),
                  ),
                ),
                IconButton(
                  onPressed: () {
                    Vault.I.list('messages').remove(m);
                    widget.h.save();
                  },
                  icon: const Icon(Icons.delete_outline),
                ),
              ]),
            ),
          ),
      ]),
      Positioned(
        right: 16,
        bottom: 16,
        child: FloatingActionButton.extended(
          onPressed: _add,
          icon: const Icon(Icons.add),
          label: const Text('New message'),
        ),
      ),
    ]);
  }

  Future<void> _add() async {
    final ctl = TextEditingController();
    DateTime? when;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Secret message'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: ctl, maxLength: 140, maxLines: 3, decoration: const InputDecoration(hintText: 'Write something short…')),
            TextButton.icon(
              onPressed: () async {
                final d = await showDatePicker(context: ctx, initialDate: DateTime.now().add(const Duration(days: 1)), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 3650)));
                if (d != null) set(() => when = DateTime(d.year, d.month, d.day, 8));
              },
              icon: const Icon(Icons.cake),
              label: Text(when == null ? 'Reveal on a date (optional)' : 'Reveals ${_fmtDate(when!)}'),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hide it')),
          ],
        ),
      ),
    );
    if (ok == true && ctl.text.trim().isNotEmpty) {
      Vault.I.list('messages').insert(0, {'id': Store.I.newId(), 'text': ctl.text.trim(), 'revealAt': when?.toIso8601String()});
      widget.h.save();
    }
  }
}

// -------------------------------------------------------------- memories

class _MemoriesTab extends StatelessWidget {
  final _SecretHomeState h;
  const _MemoriesTab(this.h);
  @override
  Widget build(BuildContext context) {
    final list = Vault.I.list('memories').cast<Map<String, dynamic>>().toList()..sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
    return Stack(children: [
      ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
        if (list.isEmpty) const Padding(padding: EdgeInsets.all(40), child: Text('Save the dates and moments that matter.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60))),
        for (final m in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              onTap: () => _edit(context, m),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.auto_awesome),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m['title'] as String, style: kSerif.copyWith(fontSize: 18)),
                  Text(m['date'] as String, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                  if ((m['note'] as String).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(m['note'] as String, style: kSerif)),
                ])),
              ]),
            ),
          ),
      ]),
      Positioned(right: 16, bottom: 16, child: FloatingActionButton.extended(onPressed: () => _edit(context, null), icon: const Icon(Icons.add), label: const Text('Add memory'))),
    ]);
  }

  Future<void> _edit(BuildContext c, Map<String, dynamic>? m) async {
    final t = TextEditingController(text: m?['title'] as String? ?? '');
    final n = TextEditingController(text: m?['note'] as String? ?? '');
    var date = m?['date'] as String? ?? _fmtDate(DateTime.now());
    final res = await showDialog<String>(
      context: c,
      builder: (_) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(m == null ? 'New memory' : 'Edit memory'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: t, decoration: const InputDecoration(labelText: 'Title')),
              TextField(controller: n, minLines: 2, maxLines: 5, decoration: const InputDecoration(labelText: 'Note')),
              TextButton.icon(
                onPressed: () async {
                  final d = await showDatePicker(context: ctx, initialDate: DateTime.tryParse(date) ?? DateTime.now(), firstDate: DateTime(1990), lastDate: DateTime(2100));
                  if (d != null) set(() => date = _fmtDate(d));
                },
                icon: const Icon(Icons.event),
                label: Text(date),
              ),
            ]),
          ),
          actions: [
            if (m != null) TextButton(onPressed: () => Navigator.pop(ctx, 'delete'), child: const Text('Delete')),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, 'save'), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (res == 'delete') {
      Vault.I.list('memories').remove(m);
    } else if (res == 'save' && t.text.trim().isNotEmpty) {
      if (m == null) {
        Vault.I.list('memories').add({'id': Store.I.newId(), 'title': t.text.trim(), 'note': n.text, 'date': date});
      } else {
        m['title'] = t.text.trim();
        m['note'] = n.text;
        m['date'] = date;
      }
    } else {
      return;
    }
    h.save();
  }
}

// ----------------------------------------------------------- love notes

class LoveCard extends StatelessWidget {
  final String text;
  final int bg;
  final String effect; // hearts, stars, none
  const LoveCard({super.key, required this.text, required this.bg, required this.effect});
  @override
  Widget build(BuildContext context) {
    final pal = kSecretThemes[(Vault.I.profile['theme'] as int).clamp(0, 3).toInt()];
    return AspectRatio(
      aspectRatio: 1.6,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Container(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kSecretBgs[bg][1], kSecretBgs[bg][0]])),
          child: Stack(children: [
            if (effect != 'none') Positioned.fill(child: SparkleBackground(color: pal.$2, hearts: effect == 'hearts', stars: true, heartCount: 9)),
            Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(text.isEmpty ? 'Your message here' : text, textAlign: TextAlign.center, style: kSerif.copyWith(fontSize: 22, color: pal.$3)))),
          ]),
        ),
      ),
    );
  }
}

class _NotesTab extends StatefulWidget {
  final _SecretHomeState h;
  const _NotesTab(this.h);
  @override
  State<_NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends State<_NotesTab> {
  final text = TextEditingController();
  int bg = 0;
  String effect = 'hearts';
  final key = GlobalKey();

  Future<void> _shareImage() async {
    try {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      final f = File('${Store.I.dir.path}/love_note.png')..writeAsBytesSync(bytes);
      if (!mounted) return;
      if (await confirm(context, 'Share a plain copy?', 'The image is sent unencrypted through the app you choose.')) {
        await Share.shareXFiles([XFile(f.path)]);
      }
    } catch (e) {
      if (mounted) snack(context, 'Could not create the image: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = Vault.I.list('notes').cast<Map<String, dynamic>>();
    return ListView(padding: const EdgeInsets.all(16), children: [
      RepaintBoundary(key: key, child: LoveCard(text: text.text, bg: bg, effect: effect)),
      const SizedBox(height: 12),
      TextField(controller: text, maxLength: 160, maxLines: 3, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Write a love note…', border: OutlineInputBorder())),
      Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        for (var i = 0; i < kSecretBgs.length; i++)
          GestureDetector(
            onTap: () => setState(() => bg = i),
            child: Container(width: 34, height: 34, decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: kSecretBgs[i]), border: Border.all(color: bg == i ? Colors.white : Colors.white24, width: 2))),
          ),
        const SizedBox(width: 8),
        for (final e in ['hearts', 'stars', 'none']) ChoiceChip(label: Text(e), selected: effect == e, onSelected: (_) => setState(() => effect = e)),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: () {
              if (text.text.trim().isEmpty) return;
              Vault.I.list('notes').insert(0, {'id': Store.I.newId(), 'text': text.text.trim(), 'bg': bg, 'effect': effect});
              text.clear();
              widget.h.save();
            },
            icon: const Icon(Icons.favorite),
            label: const Text('Save note'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: OutlinedButton.icon(onPressed: _shareImage, icon: const Icon(Icons.image), label: const Text('Share image'))),
      ]),
      if (saved.isNotEmpty) const Heading('Saved notes'),
      for (final n in saved)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GestureDetector(
            onLongPress: () async {
              if (await confirm(context, 'Delete this note?', '')) {
                Vault.I.list('notes').remove(n);
                widget.h.save();
              }
            },
            child: LoveCard(text: n['text'] as String, bg: n['bg'] as int, effect: n['effect'] as String),
          ),
        ),
      if (saved.isNotEmpty) const Text('Long-press a saved note to delete it.', style: TextStyle(color: Colors.white54, fontSize: 12)),
    ]);
  }
}

// ----------------------------------------------------------------- space

class _SpaceTab extends StatelessWidget {
  final _SecretHomeState h;
  const _SpaceTab(this.h);
  @override
  Widget build(BuildContext context) {
    final p = Vault.I.profile;
    return ListView(padding: const EdgeInsets.all(16), children: [
      TextField(controller: TextEditingController(text: p['me'] as String), decoration: const InputDecoration(labelText: 'Your name', border: OutlineInputBorder()), onChanged: (v) {
        p['me'] = v;
        Vault.I.persist();
      }, onEditingComplete: () => h.save()),
      const SizedBox(height: 12),
      TextField(controller: TextEditingController(text: p['partner'] as String), decoration: const InputDecoration(labelText: 'Their name', border: OutlineInputBorder()), onChanged: (v) {
        p['partner'] = v;
        Vault.I.persist();
      }, onEditingComplete: () => h.save()),
      const SizedBox(height: 12),
      TextField(controller: TextEditingController(text: p['msg'] as String), maxLines: 2, decoration: const InputDecoration(labelText: 'Personal message (shown on the Letters tab)', border: OutlineInputBorder()), onChanged: (v) {
        p['msg'] = v;
        Vault.I.persist();
      }, onEditingComplete: () => h.save()),
      const Heading('Colors'),
      Wrap(spacing: 8, children: [
        for (var i = 0; i < kSecretThemes.length; i++)
          ChoiceChip(
            avatar: CircleAvatar(backgroundColor: kSecretThemes[i].$2),
            label: Text(kSecretThemes[i].$1),
            selected: p['theme'] == i,
            onSelected: (_) {
              p['theme'] = i;
              h.save();
            },
          ),
      ]),
      const Heading('Background'),
      Wrap(spacing: 10, children: [
        for (var i = 0; i < kSecretBgs.length; i++)
          GestureDetector(
            onTap: () {
              p['bg'] = i;
              h.save();
            },
            child: Container(width: 54, height: 54, decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), gradient: LinearGradient(colors: kSecretBgs[i]), border: Border.all(color: p['bg'] == i ? Colors.white : Colors.white24, width: 2))),
          ),
      ]),
      const Heading('Privacy'),
      const Text(
        '• Letters, messages, memories, love notes and attached audio are stored only on this phone, in a separate encrypted area that does not appear in My Music.\n'
        '• Encryption: AES-256-CBC with a key derived from your passcode (PBKDF2-HMAC-SHA256). It is not audited and has no tamper check.\n'
        '• If you forget the passcode nothing can be recovered.\n'
        '• While open, an attached song is briefly decrypted to a temporary file; it is deleted when you lock.\n'
        '• “Share” sends a plain, unencrypted copy via the app you pick. It is not a secure or expiring link.\n'
        '• The space locks when you leave it or put the app in the background.',
        style: TextStyle(color: Colors.white70, height: 1.5),
      ),
      const SizedBox(height: 16),
      OutlinedButton.icon(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.lock), label: const Text('Lock now')),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent),
        onPressed: () async {
          if (await confirm(context, 'Erase everything?', 'All letters, messages, memories, notes and attached audio will be permanently deleted, and the passcode removed.')) {
            Vault.I.eraseAll();
            if (context.mounted) Navigator.pop(context);
          }
        },
        icon: const Icon(Icons.delete_forever),
        label: const Text('Erase this space'),
      ),
    ]);
  }
}
