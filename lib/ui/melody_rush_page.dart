import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/store.dart';
import '../engine/live.dart';
import '../engine/synth.dart';
import 'common.dart';

class RushSong {
  final String id, title, mood;
  final int bpm;
  final List<int> pattern;
  const RushSong(this.id, this.title, this.mood, this.bpm, this.pattern);
}

const List<RushSong> kRushSongs = [
  RushSong('neon', 'Neon Skyline', 'Bright electronic pulse', 104, [0,1,2,1,3,2,1,0,0,2,3,2,1,2,1,0,2,3,2,1,0,1,2,3,2,1,0,1,2,3,2,1]),
  RushSong('velvet', 'Velvet Orbit', 'Smooth and dreamy', 88, [0,2,1,3,2,1,0,2,1,3,2,0,1,2,3,1,0,1,2,3,1,2,0,2,3,2,1,0,2,1,3,2]),
  RushSong('paper', 'Paper Planets', 'Playful and bouncy', 112, [0,1,0,2,1,3,2,1,0,2,1,3,2,3,1,0,1,2,3,2,0,1,2,1,3,2,1,0,1,2,3,1]),
  RushSong('midnight', 'Midnight Drive', 'Steady late-night groove', 120, [0,2,1,2,3,1,2,0,1,3,2,1,0,2,3,2,0,1,3,2,1,0,2,3,1,2,0,1,3,2,1,0]),
  RushSong('crystal', 'Crystal Rain', 'Flowing arpeggios', 96, [0,1,2,3,2,1,0,2,3,2,1,0,1,2,3,1,2,3,1,0,2,1,3,2,1,0,2,3,1,2,0,1]),
  RushSong('solar', 'Solar Flare', 'Fast and energetic', 132, [0,1,3,2,0,2,1,3,2,0,1,3,1,2,0,3,1,3,2,0,3,1,2,0,2,1,3,0,1,2,3,1]),
  RushSong('gravity', 'Gravity Loop', 'Complex shifting rhythm', 140, [0,2,3,1,2,0,3,1,0,3,2,1,3,0,1,2,2,1,0,3,1,2,0,3,1,3,0,2,3,1,2,0]),
  RushSong('horizon', 'Final Horizon', 'A bold ultimate challenge', 150, [0,3,1,2,0,2,3,1,2,0,3,1,3,2,0,1,1,2,3,0,2,1,3,0,3,1,2,0,1,3,0,2]),
];

const List<String> kRushTiers = ['Beginner', 'Easy', 'Normal', 'Hard', 'Expert', 'Master', 'Ultimate'];
const List<String> _tierHints = ['Learn the lanes', 'Find your rhythm', 'Faster patterns', 'More doubles', 'Quick reactions', 'Precision test', 'No room for error'];
const List<double> _speedFactors = [.82, .92, 1, 1.10, 1.20, 1.30, 1.40];
String _bestKey(RushSong song, int tier) => 'rush_' + song.id + '_' + tier.toString();

const Map<String, String> _rushLoveNotes = {
  'neon': 'Avril, you make even ordinary days glow like a city full of lights. You are my favorite kind of magic.',
  'velvet': 'If I could pause one moment, it would be a quiet one beside you. With you, even silence feels warm.',
  'paper': 'If we were two little planets, I would still find my way into your orbit. I choose you, again and again.',
  'midnight': 'No matter how long the road gets or how far apart we are, you are always worth the journey.',
  'crystal': 'You do not have to be perfect to be precious. I love the real you, on sunny days and rainy ones.',
  'solar': 'You bring a kind of sunshine that no distance and no cloudy day can take away.',
  'gravity': 'Some things just pull you home. For me, that feeling has your name: Avril.',
  'horizon': 'This is not the final song. It is one little page in all the memories I still want to make with you.'
};
int _tierBpm(int base, int tier) => (base * _speedFactors[tier]).round();

class MelodyRushPage extends StatefulWidget {
  const MelodyRushPage({super.key});
  @override
  State<MelodyRushPage> createState() => _MelodyRushPageState();
}

class _MelodyRushPageState extends State<MelodyRushPage> {
  int tier = 0;
  void _play(RushSong song) => Navigator.push(context, MaterialPageRoute(builder: (_) => MelodyRushPlayPage(song: song, tier: tier)));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Melody Rush'), actions: [
      IconButton(tooltip: 'Secret love notes', onPressed: () => showDialog(context: context, builder: (_) => const _RushLoveNotesDialog()), icon: const Icon(Icons.favorite_border, color: Colors.pinkAccent)),
      IconButton(tooltip: 'Achievements', onPressed: () => showDialog(context: context, builder: (_) => const _RushAchievementsDialog()), icon: const Icon(Icons.emoji_events_outlined)),
    ]),
    body: ListenableBuilder(
      listenable: Store.I,
      builder: (context, _) {
        final stats = Store.I.stats;
        final unlocked = stats.rushTierUnlocked.clamp(0, kRushTiers.length - 1);
        if (tier > unlocked) tier = unlocked;
        final progress = ((stats.xp - stats.xpForThis) / (stats.xpForNext - stats.xpForThis)).clamp(0.0, 1.0).toDouble();
        return Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: ListView(padding: const EdgeInsets.all(20), children: [
            GlassCard(tint: Colors.deepPurple, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [const Icon(Icons.bolt, size: 32, color: Colors.amber), const SizedBox(width: 10), const Expanded(child: Text('PLAY THE BEAT. OWN THE STAGE.', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.1))), Text(kRushTiers[unlocked] + ' unlocked', style: const TextStyle(color: Colors.white60, fontSize: 11))]),
              const SizedBox(height: 12),
              Row(children: [Text('LEVEL ' + stats.level.toString(), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 22)), const Spacer(), Text(stats.xp.toString() + ' XP', style: TextStyle(color: glowOf(context), fontWeight: FontWeight.w800))]),
              const SizedBox(height: 7),
              LinearProgressIndicator(value: progress, minHeight: 8, borderRadius: BorderRadius.circular(8)),
              const SizedBox(height: 8),
              Text(stats.rushRuns.toString() + ' runs played · ' + stats.rushPerfect.toString() + ' perfect runs · next level at ' + stats.xpForNext.toString() + ' XP', style: const TextStyle(color: Colors.white60, fontSize: 12)),
            ])),
            const SizedBox(height: 20),
            const Text('CHOOSE YOUR LEVEL', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.7)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = 0; i < kRushTiers.length; i++)
                ChoiceChip(selected: tier == i, onSelected: i <= unlocked ? (_) => setState(() => tier = i) : null,
                  avatar: Icon(i <= unlocked ? Icons.bolt : Icons.lock, size: 16), label: Text(kRushTiers[i])),
            ]),
            const SizedBox(height: 8),
            Text(kRushTiers[tier] + ' · ' + _tierHints[tier] + ' · Tier ' + (tier + 1).toString() + ' of 7', style: const TextStyle(color: Colors.white60)),
            const SizedBox(height: 18),
            Row(children: [const Expanded(child: Text('SELECT A SONG', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.7))), Text(kRushSongs.length.toString() + ' original tracks', style: const TextStyle(color: Colors.white54, fontSize: 12))]),
            const SizedBox(height: 10),
            for (final song in kRushSongs)
              Padding(padding: const EdgeInsets.only(bottom: 10), child: GlassCard(onTap: () => _play(song), child: Row(children: [
                Container(width: 52, height: 52, decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), gradient: LinearGradient(colors: [accentOf(context), glowOf(context)])), child: const Icon(Icons.graphic_eq, color: Colors.white, size: 28)),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(song.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  Text(song.mood + ' · ' + _tierBpm(song.bpm, tier).toString() + ' BPM', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                  Text((stats.best[_bestKey(song, tier)] ?? 0) == 0 ? 'No best run yet' : 'Best run  ' + stats.best[_bestKey(song, tier)].toString(), style: TextStyle(color: glowOf(context), fontSize: 12, fontWeight: FontWeight.w700)),
                ])),
                const Icon(Icons.play_circle_fill, size: 34),
              ]))),
            const SizedBox(height: 10),
            const Text('All tracks are original melodies created for Melody Rush. Higher tiers add speed, tighter timing and extra notes.', style: TextStyle(color: Colors.white54, fontSize: 12)),
          ]),
        ));
      },
    ),
  );
}

class _RushLoveNotesDialog extends StatelessWidget {
  const _RushLoveNotesDialog();
  @override
  Widget build(BuildContext context) {
    final found = Store.I.stats.rushLoveNotes;
    return AlertDialog(
      title: const Row(children: [Icon(Icons.favorite, color: Colors.pinkAccent), SizedBox(width: 9), Expanded(child: Text('Little secrets for Avril'))]),
      content: SizedBox(width: 460, child: ListView(shrinkWrap: true, children: [
        const Text('A few messages are hidden inside the music. Finish each song with fewer than five misses to reveal its note.', style: TextStyle(color: Colors.white70)),
        const SizedBox(height: 12),
        for (final song in kRushSongs)
          Card(color: Colors.pink.withAlpha(18), child: ListTile(
            leading: Icon(found.contains(song.id) ? Icons.mark_email_read : Icons.lock_outline, color: found.contains(song.id) ? Colors.pinkAccent : Colors.white38),
            title: Text(song.title),
            subtitle: Text(found.contains(song.id) ? _rushLoveNotes[song.id]! : 'A secret is waiting here…'),
          )),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
    );
  }
}

class _RushAchievementsDialog extends StatelessWidget {
  const _RushAchievementsDialog();
  @override
  Widget build(BuildContext context) {
    final s = Store.I.stats;
    final items = kAchievements.where((a) => a.id.startsWith('rush_')).toList();
    return AlertDialog(title: const Text('Melody Rush achievements'), content: SizedBox(width: 420, child: ListView(shrinkWrap: true, children: [
      for (final a in items) ListTile(contentPadding: EdgeInsets.zero,
        leading: Icon(s.ach.contains(a.id) ? Icons.emoji_events : Icons.lock_outline, color: s.ach.contains(a.id) ? Colors.amber : Colors.white30),
        title: Text(a.title), subtitle: Text(a.desc),
        trailing: s.ach.contains(a.id) ? const Icon(Icons.check_circle, color: Colors.greenAccent) : null),
    ])), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))]);
  }
}

class _RushNote {
  final int lane, hitAt;
  bool judged = false, soundPlayed = false;
  _RushNote(this.lane, this.hitAt);
}

class MelodyRushPlayPage extends StatefulWidget {
  final RushSong song;
  final int tier;
  const MelodyRushPlayPage({super.key, required this.song, required this.tier});
  @override
  State<MelodyRushPlayPage> createState() => _MelodyRushPlayPageState();
}

class _MelodyRushPlayPageState extends State<MelodyRushPlayPage> {
  static const _laneKeys = ['A', 'S', 'K', 'L'];
  static const _laneNotes = [60, 64, 67, 72];
  static const _laneColors = [Color(0xFF59C6FF), Color(0xFFB18CFF), Color(0xFFFF77B7), Color(0xFFFFC45C)];
  static const _travelMs = [1700, 1550, 1450, 1300, 1150, 1000, 900];
  static const _windows = [190, 165, 140, 115, 95, 75, 58];
  final FocusNode _focus = FocusNode();
  final Set<LogicalKeyboardKey> _held = {};
  final List<_RushNote> _notes = [];
  Timer? _timer;
  final Stopwatch _clock = Stopwatch();
  late final int _bpm, _travel, _window;
  int _score = 0, _combo = 0, _bestCombo = 0, _perfect = 0, _great = 0, _good = 0, _miss = 0, _hits = 0;
  String _judgement = 'GET READY';
  bool _finished = false, _started = false;
  double get _accuracy => _notes.isEmpty ? 0 : (_hits / _notes.length * 100);

  @override
  void initState() {
    super.initState();
    _bpm = _tierBpm(widget.song.bpm, widget.tier);
    _travel = _travelMs[widget.tier];
    _window = _windows[widget.tier];
    _buildChart();
    Future<void>.delayed(const Duration(milliseconds: 700), () { if (mounted && !_started) _start(); });
  }

  void _buildChart() {
    final beat = (60000 / _bpm).round();
    final repeat = widget.tier >= 5 ? 2 : 1;
    final pattern = widget.song.pattern;
    for (var i = 0; i < pattern.length * repeat; i++) {
      final hitAt = 2300 + i * beat;
      _notes.add(_RushNote(pattern[i % pattern.length], hitAt));
      if (widget.tier >= 3 && i % (widget.tier >= 5 ? 5 : 7) == 3) {
        _notes.add(_RushNote((pattern[i % pattern.length] + 2 + (i % 2)) % 4, hitAt));
      }
      if (widget.tier == 6 && i % 4 == 1) {
        _notes.add(_RushNote((pattern[i % pattern.length] + 1) % 4, hitAt + (beat * .5).round()));
      }
    }
    _notes.sort((a, b) => a.hitAt.compareTo(b.hitAt));
  }

  void _start() {
    if (_started || !mounted) return;
    _started = true;
    _clock.start();
    _timer = Timer.periodic(const Duration(milliseconds: 16), (_) => _tick());
    setState(() => _judgement = 'PLAY!');
  }

  void _tick() {
    if (!mounted || _finished) return;
    final now = _clock.elapsedMilliseconds;
    var changed = false;
    for (final n in _notes) {
      if (!n.soundPlayed && now >= n.hitAt) {
        n.soundPlayed = true;
        final midi = _laneNotes[n.lane];
        LiveEngine.I.noteOn(instrumentById('grand_piano').patch!, midi, .34);
        Future<void>.delayed(const Duration(milliseconds: 150), () => LiveEngine.I.noteOff(midi));
      }
      if (!n.judged && now > n.hitAt + _window) {
        n.judged = true; _miss++; _combo = 0; _judgement = 'MISS'; changed = true;
        if (_miss >= 5) break;
      }
    }
    if (changed || now % 64 < 18) setState(() {});
    if (_miss >= 5) { _finish(); return; }
    if (_notes.every((n) => n.judged) && now > _notes.last.hitAt + _window + 250) _finish();
  }

  void _tap(int lane) {
    if (!_started || _finished) return;
    final now = _clock.elapsedMilliseconds;
    _RushNote? target;
    var bestDelta = 1 << 30;
    for (final n in _notes) {
      if (n.judged || n.lane != lane) continue;
      final delta = (now - n.hitAt).abs();
      if (delta < bestDelta) { bestDelta = delta; target = n; }
    }
    if (target == null || bestDelta > _window) { setState(() => _judgement = 'KEEP THE RHYTHM'); return; }
    target.judged = true; _hits++;
    if (bestDelta <= _window * .30) {
      _perfect++; _score += 1000 + (_combo ~/ 10) * 50; _combo++; _judgement = 'PERFECT';
    } else if (bestDelta <= _window * .65) {
      _great++; _score += 700 + (_combo ~/ 10) * 30; _combo++; _judgement = 'GREAT';
    } else {
      _good++; _score += 400; _combo = 0; _judgement = 'GOOD';
    }
    _bestCombo = math.max(_bestCombo, _combo);
    final midi = _laneNotes[lane];
    LiveEngine.I.noteOn(instrumentById('grand_piano').patch!, midi, .78);
    Future<void>.delayed(const Duration(milliseconds: 125), () => LiveEngine.I.noteOff(midi));
    setState(() {});
  }

  void _finish() {
    if (_finished || !mounted) return;
    _finished = true; _timer?.cancel(); _clock.stop();
    final accuracy = _accuracy;
    final fullCombo = _miss == 0;
    final newLoveNote = _miss < 5 ? Store.I.unlockRushLoveNote(widget.song.id) : false;
    final xp = 12 + widget.tier * 7 + (accuracy / 5).round() + (_perfect > 0 ? 5 : 0);
    final gained = Store.I.completeRushRun(songId: widget.song.id, tier: widget.tier, score: _score, xp: xp, accuracy: accuracy, fullCombo: fullCombo, perfect: fullCombo && _good == 0 && _great == 0);
    showGained(context, gained);
    showDialog<void>(context: context, barrierDismissible: false, builder: (dialogContext) => AlertDialog(
      title: Text(_miss >= 5 ? 'FIVE MISSES — RUN OVER' : fullCombo ? 'FULL COMBO!' : 'RUN COMPLETE'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.song.title, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 12),
        Text(_score.toString(), style: TextStyle(fontSize: 38, fontWeight: FontWeight.w900, color: glowOf(context))),
        Text(accuracy.toStringAsFixed(1) + '% accuracy · ' + _bestCombo.toString() + ' best combo'),
        const SizedBox(height: 8),
        Text('Perfect ' + _perfect.toString() + ' · Great ' + _great.toString() + ' · Good ' + _good.toString() + ' · Miss ' + _miss.toString()),
        const SizedBox(height: 8),
        Text('+' + xp.toString() + ' XP earned', style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.w800)),
        if (newLoveNote) ...[
          const SizedBox(height: 12),
          const Row(children: [Icon(Icons.favorite, color: Colors.pinkAccent, size: 18), SizedBox(width: 7), Text('A secret for Avril was found!', style: TextStyle(color: Colors.pinkAccent, fontWeight: FontWeight.w900))]),
          const SizedBox(height: 5),
          Text(_rushLoveNotes[widget.song.id] ?? '', style: const TextStyle(fontStyle: FontStyle.italic)),
        ],
        if (_miss >= 5) const Text('Five missed notes ended this run. Start again and give it another try.', style: TextStyle(color: Colors.white70)),
        if (widget.tier < 6 && accuracy >= 70) const Text('Next difficulty tier unlocked!', style: TextStyle(color: Colors.greenAccent)),
        if (gained.isNotEmpty) Text('Achievement unlocked: ' + gained.map((a) => a.title).join(', '), style: const TextStyle(color: Colors.amber)),
      ]),
      actions: [
        TextButton(onPressed: () { Navigator.pop(dialogContext); Navigator.pop(context); }, child: const Text('SONG SELECT')),
        FilledButton(onPressed: () { Navigator.pop(dialogContext); Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => MelodyRushPlayPage(song: widget.song, tier: widget.tier))); }, child: const Text('PLAY AGAIN')),
      ],
    ));
    setState(() {});
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    final lane = key == LogicalKeyboardKey.keyA ? 0 : key == LogicalKeyboardKey.keyS ? 1 : key == LogicalKeyboardKey.keyK ? 2 : key == LogicalKeyboardKey.keyL ? 3 : -1;
    if (lane < 0) return KeyEventResult.ignored;
    if (event is KeyDownEvent && _held.add(key)) _tap(lane);
    if (event is KeyUpEvent) _held.remove(key);
    return KeyEventResult.handled;
  }

  @override
  void dispose() { _timer?.cancel(); _clock.stop(); _focus.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.song.title), actions: [
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Center(child: Text(kRushTiers[widget.tier] + ' · ' + _bpm.toString() + ' BPM', style: const TextStyle(color: Colors.white60, fontSize: 12)))),
    ]),
    body: Focus(focusNode: _focus, autofocus: true, onKeyEvent: _onKey, child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 900),
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [_RushStat('SCORE', _score.toString()), _RushStat('COMBO', _combo.toString()), _RushStat('BEST', _bestCombo.toString()), _RushStat('ACCURACY', _accuracy.toStringAsFixed(0) + '%')]),
        const SizedBox(height: 12),
        Center(child: Text(_judgement, style: TextStyle(color: glowOf(context), fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 18))),
        const SizedBox(height: 8),
        ClipRRect(borderRadius: BorderRadius.circular(18), child: CustomPaint(
          painter: _RushLanePainter(notes: _notes, elapsed: _clock.elapsedMilliseconds, travel: _travel, colors: _laneColors),
          child: const SizedBox(height: 390, width: double.infinity),
        )),
        const SizedBox(height: 8),
        Row(children: [for (var lane = 0; lane < 4; lane++) Expanded(child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FilledButton(style: FilledButton.styleFrom(backgroundColor: _laneColors[lane], foregroundColor: const Color(0xFF160D20), padding: const EdgeInsets.symmetric(vertical: 16)),
            onPressed: () => _tap(lane), child: Text(_laneKeys[lane], style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18))),
        ))]),
        const SizedBox(height: 10),
        const Text('Tap the matching lane as each note reaches the line. On Windows use A · S · K · L. Keep your combo alive!', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, fontSize: 12)),
        if (!_started) const Padding(padding: EdgeInsets.only(top: 12), child: Center(child: Text('GET READY…', style: TextStyle(color: Colors.white54)))),
      ]),
    ))),
  );
}

class _RushStat extends StatelessWidget {
  final String label, value;
  const _RushStat(this.label, this.value);
  @override
  Widget build(BuildContext context) => Expanded(child: Column(children: [
    Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
    Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10, letterSpacing: 1)),
  ]));
}

class _RushLanePainter extends CustomPainter {
  final List<_RushNote> notes;
  final int elapsed, travel;
  final List<Color> colors;
  _RushLanePainter({required this.notes, required this.elapsed, required this.travel, required this.colors});
  @override
  void paint(Canvas canvas, Size size) {
    final laneW = size.width / 4;
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF0C0715));
    for (var i = 0; i < 4; i++) {
      canvas.drawRect(Rect.fromLTWH(i * laneW, 0, laneW, size.height), Paint()..color = colors[i].withAlpha(18));
      if (i > 0) canvas.drawLine(Offset(i * laneW, 0), Offset(i * laneW, size.height), Paint()..color = Colors.white.withAlpha(35)..strokeWidth = 1);
    }
    final targetY = size.height - 62.0;
    canvas.drawLine(Offset(0, targetY), Offset(size.width, targetY), Paint()..color = Colors.white.withAlpha(170)..strokeWidth = 3);
    for (final n in notes) {
      if (n.judged) continue;
      final progress = (elapsed - (n.hitAt - travel)) / travel;
      if (progress < 0 || progress > 1.12) continue;
      final y = progress * targetY;
      final rect = RRect.fromRectAndRadius(Rect.fromLTWH(n.lane * laneW + 9, y - 10, laneW - 18, 20), const Radius.circular(8));
      canvas.drawRRect(rect, Paint()..color = colors[n.lane]);
      canvas.drawRRect(rect, Paint()..color = Colors.white.withAlpha(100)..style = PaintingStyle.stroke..strokeWidth = 1.5);
    }
    for (var i = 0; i < 4; i++) {
      final rect = RRect.fromRectAndRadius(Rect.fromLTWH(i * laneW + 7, targetY - 16, laneW - 14, 32), const Radius.circular(9));
      canvas.drawRRect(rect, Paint()..color = colors[i].withAlpha(45));
      canvas.drawRRect(rect, Paint()..color = colors[i]..style = PaintingStyle.stroke..strokeWidth = 2);
    }
  }
  @override
  bool shouldRepaint(covariant _RushLanePainter old) => true;
}
