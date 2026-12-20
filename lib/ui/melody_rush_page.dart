import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/store.dart';
import '../engine/live.dart';
import '../engine/minigame_music.dart';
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

String _rushMusicStyle(String id) {
  if (id == 'velvet' || id == 'crystal') return 'practice';
  if (id == 'paper') return 'groove';
  return 'cyber';
}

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
    backgroundColor: const Color(0xFF080914),
    appBar: AppBar(
      backgroundColor: const Color(0xFF080914),
      elevation: 0,
      title: const Row(children: [
        Icon(Icons.graphic_eq_rounded, color: Color(0xFF5EF5FF)),
        SizedBox(width: 9),
        Text('NEXT MUSIC', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2.2)),
      ]),
      actions: [
        IconButton(tooltip: 'Secret love notes', onPressed: () => showDialog(context: context, builder: (_) => const _RushLoveNotesDialog()), icon: const Icon(Icons.favorite_border, color: Color(0xFFFF70C8))),
        IconButton(tooltip: 'Achievements', onPressed: () => showDialog(context: context, builder: (_) => const _RushAchievementsDialog()), icon: const Icon(Icons.emoji_events_outlined, color: Color(0xFFFFD36E))),
        const SizedBox(width: 8),
      ],
    ),
    body: ListenableBuilder(
      listenable: Store.I,
      builder: (context, _) {
        final stats = Store.I.stats;
        final unlocked = stats.rushTierUnlocked.clamp(0, kRushTiers.length - 1);
        if (tier > unlocked) tier = unlocked;
        final progress = ((stats.xp - stats.xpForThis) / (stats.xpForNext - stats.xpForThis)).clamp(0.0, 1.0).toDouble();
        return Stack(children: [
          const Positioned.fill(child: _CyberBackdrop()),
          Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: ListView(padding: const EdgeInsets.fromLTRB(22, 12, 22, 32), children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF20234B), Color(0xFF111329), Color(0xFF21132F)]),
                  border: Border.all(color: const Color(0xFF6CEFFF).withAlpha(75)),
                  boxShadow: [BoxShadow(color: const Color(0xFF4DEBFF).withAlpha(28), blurRadius: 34, spreadRadius: 1)],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(width: 48, height: 48, decoration: BoxDecoration(color: const Color(0xFF5EF5FF).withAlpha(25), borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFF5EF5FF).withAlpha(100))), child: const Icon(Icons.bolt_rounded, color: Color(0xFF5EF5FF), size: 30)),
                    const SizedBox(width: 13),
                    const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('BEAT NOTES', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900, letterSpacing: 2.4)),
                      SizedBox(height: 3),
                      Text('CYBER MUSIC GAME', style: TextStyle(color: Color(0xFF74EFFF), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 3)),
                    ])),
                    Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: const Color(0xFF5EF5FF).withAlpha(18), borderRadius: BorderRadius.circular(30), border: Border.all(color: const Color(0xFF5EF5FF).withAlpha(75))), child: Text(kRushTiers[unlocked].toUpperCase() + ' UNLOCKED', style: const TextStyle(color: Color(0xFF8AF7FF), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1))),
                  ]),
                  const SizedBox(height: 24),
                  const Text('FEEL THE MUSIC.', style: TextStyle(fontSize: 30, height: 1.05, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
                  const SizedBox(height: 5),
                  const Text('Hit every note. Build your streak. Own the rhythm.', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 22),
                  Row(children: [
                    _CyberMetric(value: stats.level.toString(), label: 'PLAYER LEVEL', icon: Icons.bolt, color: const Color(0xFF5EF5FF)),
                    const SizedBox(width: 10),
                    _CyberMetric(value: stats.rushRuns.toString(), label: 'RUNS PLAYED', icon: Icons.sports_esports, color: const Color(0xFFB99AFF)),
                    const SizedBox(width: 10),
                    _CyberMetric(value: stats.rushPerfect.toString(), label: 'PERFECT RUNS', icon: Icons.auto_awesome, color: const Color(0xFFFFD36E)),
                  ]),
                  const SizedBox(height: 18),
                  Row(children: [Text(stats.xp.toString() + ' XP', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF8AF7FF))), const Spacer(), Text('NEXT LEVEL  ' + stats.xpForNext.toString() + ' XP', style: const TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1))]),
                  const SizedBox(height: 8),
                  ClipRRect(borderRadius: BorderRadius.circular(20), child: LinearProgressIndicator(value: progress, minHeight: 8, backgroundColor: Colors.white10, color: const Color(0xFF5EF5FF))),
                ]),
              ),
              const SizedBox(height: 28),
              Row(children: [
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('SELECT YOUR DIFFICULTY', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.8, fontSize: 14)),
                  SizedBox(height: 4),
                  Text('Earn your way to the Ultimate tier.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                ])),
                Text((unlocked + 1).toString() + ' / 7', style: const TextStyle(color: Color(0xFF78F2FF), fontWeight: FontWeight.w900)),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 9, runSpacing: 9, children: [
                for (var i = 0; i < kRushTiers.length; i++)
                  ChoiceChip(
                    selected: tier == i,
                    onSelected: i <= unlocked ? (_) => setState(() => tier = i) : null,
                    avatar: Icon(i <= unlocked ? Icons.bolt_rounded : Icons.lock_rounded, size: 15, color: i <= unlocked ? const Color(0xFF74F4FF) : Colors.white30),
                    label: Text(kRushTiers[i].toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: .7)),
                    selectedColor: const Color(0xFF17414D),
                    backgroundColor: const Color(0xFF17192B),
                    side: BorderSide(color: tier == i ? const Color(0xFF5EF5FF) : Colors.white12),
                    labelStyle: TextStyle(color: i <= unlocked ? Colors.white : Colors.white30),
                  ),
              ]),
              const SizedBox(height: 9),
              Text(kRushTiers[tier] + '  •  ' + _tierHints[tier] + '  •  ' + _tierBpm(120, tier).toString() + ' BPM sample pace', style: const TextStyle(color: Colors.white54, fontSize: 11)),
              const SizedBox(height: 28),
              Row(children: [
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('CHOOSE YOUR TRACK', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.8, fontSize: 14)),
                  SizedBox(height: 4),
                  Text('Eight original tracks. One rhythm to master.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                ])),
                const Icon(Icons.headphones_rounded, color: Color(0xFF72F1FF), size: 18),
                const SizedBox(width: 6),
                Text(kRushSongs.length.toString() + ' TRACKS', style: const TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)),
              ]),
              const SizedBox(height: 13),
              LayoutBuilder(builder: (context, constraints) {
                final columns = constraints.maxWidth > 760 ? 2 : 1;
                final cardWidth = columns == 2 ? (constraints.maxWidth - 12) / 2 : constraints.maxWidth;
                return Wrap(spacing: 12, runSpacing: 12, children: [
                  for (var i = 0; i < kRushSongs.length; i++)
                    SizedBox(width: cardWidth, child: _CyberSongCard(
                      song: kRushSongs[i],
                      index: i,
                      bpm: _tierBpm(kRushSongs[i].bpm, tier),
                      best: stats.best[_bestKey(kRushSongs[i], tier)] ?? 0,
                      onTap: () => _play(kRushSongs[i]),
                    )),
                ]);
              }),
              const SizedBox(height: 20),
              Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFFF70C8).withAlpha(10), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFFF70C8).withAlpha(40))), child: const Row(children: [
                Icon(Icons.favorite, color: Color(0xFFFF70C8), size: 19),
                SizedBox(width: 10),
                Expanded(child: Text('There are little love notes hidden in the music. Find them for Avril as you play.', style: TextStyle(color: Colors.white70, fontSize: 12))),
              ])),
            ]),
          )),
        ]);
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
  final MiniGameMusic _music = MiniGameMusic();
  final Set<LogicalKeyboardKey> _held = {};
  final List<_RushNote> _notes = [];
  Timer? _timer;
  final Stopwatch _clock = Stopwatch();
  late final int _bpm, _travel, _window;
  int _score = 0, _combo = 0, _bestCombo = 0, _perfect = 0, _great = 0, _good = 0, _miss = 0, _hits = 0;
  String _judgement = 'GET READY';
  bool _finished = false, _started = false, _paused = false;
  double get _accuracy => _notes.isEmpty ? 0 : (_hits / _notes.length * 100);

  @override
  void initState() {
    super.initState();
    _bpm = _tierBpm(widget.song.bpm, widget.tier);
    _travel = _travelMs[widget.tier];
    _window = _windows[widget.tier];
    _buildChart();
    _music.start(_rushMusicStyle(widget.song.id), bpm: _bpm);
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
    if (!mounted || _finished || _paused) return;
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

  void _togglePause() {
    if (!_started || _finished) return;
    if (_paused) {
      _paused = false;
      _music.resume();
      _clock.start();
      _timer = Timer.periodic(const Duration(milliseconds: 16), (_) => _tick());
    } else {
      _paused = true;
      _music.pause();
      _timer?.cancel();
      _timer = null;
      _clock.stop();
    }
    setState(() {});
  }

  void _finish() {
    if (_finished || !mounted) return;
    _finished = true; _timer?.cancel(); _clock.stop(); _music.stop();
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
  void dispose() { _timer?.cancel(); _clock.stop(); _music.dispose(); _focus.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF070812),
    appBar: AppBar(
      backgroundColor: const Color(0xFF090B18),
      elevation: 0,
      title: Row(children: [
        const Icon(Icons.graphic_eq_rounded, color: Color(0xFF5EF5FF)),
        const SizedBox(width: 9),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(widget.song.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
          Text(kRushTiers[widget.tier].toUpperCase() + '  •  ' + _bpm.toString() + ' BPM', style: const TextStyle(fontSize: 9, color: Color(0xFF72EFFF), letterSpacing: 1.3, fontWeight: FontWeight.w800)),
        ])),
      ]),
      actions: [
        IconButton(tooltip: _paused ? 'Resume' : 'Pause', onPressed: _started && !_finished ? _togglePause : null, icon: Icon(_paused ? Icons.play_arrow_rounded : Icons.pause_rounded, color: const Color(0xFF8AF7FF))),
        const SizedBox(width: 8),
      ],
    ),
    body: Focus(focusNode: _focus, autofocus: true, onKeyEvent: _onKey, child: Stack(children: [
      const Positioned.fill(child: _CyberBackdrop()),
      Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: LayoutBuilder(builder: (context, constraints) {
          final compact = constraints.maxWidth < 620;
          return ListView(padding: EdgeInsets.fromLTRB(compact ? 10 : 22, 12, compact ? 10 : 22, 22), children: [
            Row(children: [
              _RushStat('SCORE', _score.toString()),
              _RushStat('COMBO', _combo.toString()),
              _RushStat('BEST', _bestCombo.toString()),
              _RushStat('ACCURACY', _accuracy.toStringAsFixed(0) + '%'),
            ]),
            const SizedBox(height: 13),
            Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_judgement.toUpperCase(), style: const TextStyle(color: Color(0xFF75F4FF), fontWeight: FontWeight.w900, letterSpacing: 2.4, fontSize: 17)),
                const SizedBox(height: 3),
                Text('KEEP YOUR EYES ON THE DROP LINE', style: TextStyle(color: Colors.white.withAlpha(100), fontSize: 9, letterSpacing: 1.5, fontWeight: FontWeight.w800)),
              ])),
              Row(children: [for (var i = 0; i < 5; i++) Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Icons.favorite_rounded, size: 17, color: i < 5 - _miss ? const Color(0xFFFF6DAF) : Colors.white12))]),
            ]),
            const SizedBox(height: 12),
            ClipRRect(borderRadius: BorderRadius.circular(20), child: LinearProgressIndicator(
              value: (_clock.elapsedMilliseconds / (_notes.isEmpty ? 1 : (_notes.last.hitAt + _travel))).clamp(0.0, 1.0),
              minHeight: 4,
              backgroundColor: Colors.white10,
              color: const Color(0xFF5EF5FF),
            )),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF22234A), Color(0xFF101222), Color(0xFF24152F)]),
                border: Border.all(color: const Color(0xFF5EF5FF).withAlpha(90)),
                boxShadow: [BoxShadow(color: const Color(0xFF55EFFF).withAlpha(25), blurRadius: 30, spreadRadius: 1)],
              ),
              child: ClipRRect(borderRadius: BorderRadius.circular(18), child: CustomPaint(
                painter: _RushLanePainter(notes: _notes, elapsed: _clock.elapsedMilliseconds, travel: _travel, colors: _laneColors, paused: _paused),
                child: SizedBox(height: compact ? 390 : 500, width: double.infinity),
              )),
            ),
            const SizedBox(height: 12),
            Row(children: [for (var lane = 0; lane < 4; lane++) Expanded(child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _CyberLaneButton(
                label: _laneKeys[lane],
                color: _laneColors[lane],
                onPressed: _paused ? null : () => _tap(lane),
              ),
            ))]),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _LegendDot(color: _laneColors[0], label: 'A'),
              _LegendDot(color: _laneColors[1], label: 'S'),
              _LegendDot(color: _laneColors[2], label: 'K'),
              _LegendDot(color: _laneColors[3], label: 'L'),
            ]),
            const SizedBox(height: 8),
            Text(compact ? 'TAP THE MATCHING LANE WHEN THE NOTE REACHES THE LINE.' : 'WINDOWS: A  •  S  •  K  •  L     |     MOBILE: TAP THE MATCHING LANE', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1)),
          ]);
        }),
      )),
      if (_paused)
        Positioned.fill(child: Container(color: const Color(0xE6070812), child: Center(child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 28),
          decoration: BoxDecoration(color: const Color(0xFF171A31), borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0xFF5EF5FF).withAlpha(100)), boxShadow: [BoxShadow(color: const Color(0xFF5EF5FF).withAlpha(30), blurRadius: 30)]),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.pause_circle_filled_rounded, size: 48, color: Color(0xFF5EF5FF)),
            const SizedBox(height: 10),
            const Text('GAME PAUSED', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 2)),
            const SizedBox(height: 6),
            const Text('Take a breath. Your run is safe.', style: TextStyle(color: Colors.white60, fontSize: 12)),
            const SizedBox(height: 18),
            FilledButton.icon(onPressed: _togglePause, icon: const Icon(Icons.play_arrow_rounded), label: const Text('RESUME')),
          ]),
        )))),
    ])),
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
  final bool paused;
  _RushLanePainter({required this.notes, required this.elapsed, required this.travel, required this.colors, this.paused = false});

  @override
  void paint(Canvas canvas, Size size) {
    final laneW = size.width / 4;
    final bounds = Offset.zero & size;
    canvas.drawRect(bounds, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF10142A), Color(0xFF090B17), Color(0xFF171126)]).createShader(bounds));

    final gridPaint = Paint()..color = Colors.white.withAlpha(10)..strokeWidth = 1;
    for (var y = 24.0; y < size.height; y += 42) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    for (var i = 0; i < 4; i++) {
      final laneRect = Rect.fromLTWH(i * laneW, 0, laneW, size.height);
      canvas.drawRect(laneRect, Paint()..color = colors[i].withAlpha(10));
      if (i > 0) {
        canvas.drawLine(Offset(i * laneW, 0), Offset(i * laneW, size.height), Paint()..color = Colors.white.withAlpha(24)..strokeWidth = 1);
      }
      final glowRect = Rect.fromLTWH(i * laneW + 2, 0, laneW - 4, size.height);
      canvas.drawRect(glowRect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [colors[i].withAlpha(0), colors[i].withAlpha(9), colors[i].withAlpha(0)]).createShader(glowRect));
    }

    final targetY = size.height - 76.0;
    final lineGlow = Paint()..color = const Color(0xFF65F2FF).withAlpha(35)..strokeWidth = 13..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(8, targetY), Offset(size.width - 8, targetY), lineGlow);
    canvas.drawLine(Offset(8, targetY), Offset(size.width - 8, targetY), Paint()..color = const Color(0xFF8AF7FF)..strokeWidth = 2.5..strokeCap = StrokeCap.round);

    for (final n in notes) {
      if (n.judged) continue;
      final progress = (elapsed - (n.hitAt - travel)) / travel;
      if (progress < 0 || progress > 1.12) continue;
      final y = progress * targetY;
      final w = laneW * .66;
      final rect = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(n.lane * laneW + laneW / 2, y), width: w, height: 23), const Radius.circular(9));
      final glowRect = rect.outerRect.inflate(5);
      canvas.drawRRect(rect, Paint()..color = colors[n.lane].withAlpha(55)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
      canvas.drawRRect(rect, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Colors.white, colors[n.lane], colors[n.lane].withAlpha(180)]).createShader(rect.outerRect));
      canvas.drawRRect(rect, Paint()..color = Colors.white.withAlpha(180)..style = PaintingStyle.stroke..strokeWidth = 1.2);
      final centerLine = Paint()..color = Colors.white.withAlpha(115)..strokeWidth = 1.2;
      canvas.drawLine(Offset(glowRect.left + 8, y), Offset(glowRect.right - 8, y), centerLine);
    }

    for (var i = 0; i < 4; i++) {
      final center = Offset(i * laneW + laneW / 2, targetY);
      final radius = laneW * .28;
      canvas.drawCircle(center, radius + 8, Paint()..color = colors[i].withAlpha(20)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
      canvas.drawCircle(center, radius, Paint()..color = colors[i].withAlpha(20)..style = PaintingStyle.fill);
      canvas.drawCircle(center, radius, Paint()..color = colors[i].withAlpha(210)..style = PaintingStyle.stroke..strokeWidth = 2);
    }

    if (paused) {
      canvas.drawRect(bounds, Paint()..color = const Color(0xAA070812));
    }
  }

  @override
  bool shouldRepaint(covariant _RushLanePainter old) => old.elapsed != elapsed || old.notes != notes || old.paused != paused;
}

class _CyberBackdrop extends StatelessWidget {
  const _CyberBackdrop();
  @override
  Widget build(BuildContext context) => IgnorePointer(child: CustomPaint(painter: _CyberBackdropPainter()));
}

class _CyberBackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF090B18), Color(0xFF101126), Color(0xFF100B1C)]).createShader(rect));
    canvas.drawCircle(Offset(size.width * .92, size.height * .12), size.width * .24, Paint()..color = const Color(0xFF5A4BFF).withAlpha(14)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 70));
    canvas.drawCircle(Offset(size.width * .05, size.height * .62), size.width * .20, Paint()..color = const Color(0xFF25DFF3).withAlpha(12)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 70));
  }
  @override
  bool shouldRepaint(covariant _CyberBackdropPainter old) => false;
}

class _CyberMetric extends StatelessWidget {
  final String value, label;
  final IconData icon;
  final Color color;
  const _CyberMetric({required this.value, required this.label, required this.icon, required this.color});
  @override
  Widget build(BuildContext context) => Expanded(child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
    decoration: BoxDecoration(color: Colors.white.withAlpha(8), borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withAlpha(55))),
    child: Row(children: [
      Icon(icon, color: color, size: 17),
      const SizedBox(width: 8),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontSize: 8, letterSpacing: .7, fontWeight: FontWeight.w800)),
      ])),
    ]),
  ));
}

class _CyberSongCard extends StatelessWidget {
  final RushSong song;
  final int index, bpm, best;
  final VoidCallback onTap;
  const _CyberSongCard({required this.song, required this.index, required this.bpm, required this.best, required this.onTap});

  static const _colors = [Color(0xFF56E8FF), Color(0xFFB18CFF), Color(0xFFFF76C5), Color(0xFFFFC66D), Color(0xFF7DF0B4), Color(0xFFFF8D75), Color(0xFF7CA8FF), Color(0xFFE78BFF)];

  @override
  Widget build(BuildContext context) {
    final color = _colors[index % _colors.length];
    return Material(
      color: const Color(0xFF17192B),
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(19),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(19), border: Border.all(color: color.withAlpha(65))),
          child: Row(children: [
            Container(width: 58, height: 58, decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color.withAlpha(220), color.withAlpha(75)]), boxShadow: [BoxShadow(color: color.withAlpha(35), blurRadius: 18)]), child: Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 31)),
            const SizedBox(width: 13),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              const SizedBox(height: 4),
              Text(song.mood, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 11)),
              const SizedBox(height: 8),
              Row(children: [
                _SongTag(icon: Icons.speed_rounded, text: bpm.toString() + ' BPM', color: color),
                const SizedBox(width: 6),
                _SongTag(icon: Icons.emoji_events_outlined, text: best == 0 ? 'NEW' : best.toString(), color: const Color(0xFFFFD36E)),
              ]),
            ])),
            const SizedBox(width: 8),
            Icon(Icons.play_circle_fill_rounded, color: color, size: 34),
          ]),
        ),
      ),
    );
  }
}

class _SongTag extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _SongTag({required this.icon, required this.text, required this.color});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4), decoration: BoxDecoration(color: color.withAlpha(16), borderRadius: BorderRadius.circular(20)), child: Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 11, color: color),
    const SizedBox(width: 4),
    Text(text, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w900)),
  ]));
}

class _CyberLaneButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback? onPressed;
  const _CyberLaneButton({required this.label, required this.color, required this.onPressed});
  @override
  Widget build(BuildContext context) => SizedBox(height: 58, child: FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: color.withAlpha(32),
      foregroundColor: color,
      disabledBackgroundColor: color.withAlpha(15),
      disabledForegroundColor: color.withAlpha(100),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: color.withAlpha(190), width: 1.4)),
      elevation: 0,
    ),
    child: Text(label, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 21, letterSpacing: 2)),
  ));
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(horizontal: 9), child: Row(children: [
    Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle, boxShadow: [BoxShadow(color: color.withAlpha(100), blurRadius: 6)])),
    const SizedBox(width: 5),
    Text(label, style: const TextStyle(color: Colors.white60, fontSize: 10, fontWeight: FontWeight.w900)),
  ]));
}
