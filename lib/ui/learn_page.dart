import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/store.dart';
import '../engine/live.dart';
import '../engine/pitch.dart';
import '../engine/synth.dart';
import '../engine/theory.dart';
import 'common.dart';
import 'piano.dart';
import 'games_page.dart';

class Lesson {
  final String id, title, level, desc;
  final List<List<int>> steps;
  const Lesson(this.id, this.title, this.level, this.desc, this.steps);
}

List<List<int>> _seq(List<int> n) => [for (final x in n) [x]];
List<int> _up(int root, List<int> st) => scaleNotes(root, st);
List<int> _updown(List<int> s) => [...s, ...s.reversed.skip(1)];

final List<Lesson> kLessons = [
  Lesson('keys', 'Meet the keys', 'Beginner', 'White keys repeat in a pattern. Play C up to the next C, one key at a time.', _seq(_up(60, kMajorSteps))),
  Lesson('octaves', 'Octaves', 'Beginner', 'The same note name appears every 12 keys. Jump between C4 and C5.', _seq([60, 72, 60, 72, 64, 76 - 12, 67, 79 - 12])),
  Lesson('black', 'Black keys', 'Beginner', 'Black keys are sharps and flats. Play the five black keys of the octave.', _seq([61, 63, 66, 68, 70])),
  Lesson('twinkle', 'Twinkle, Twinkle', 'Beginner', 'Your first melody (traditional).', _seq([60, 60, 67, 67, 69, 69, 67, 65, 65, 64, 64, 62, 62, 60])),
  Lesson('ode', 'Ode to Joy', 'Beginner', 'Beethoven’s famous theme.', _seq([64, 64, 65, 67, 67, 65, 64, 62, 60, 60, 62, 64, 64, 62, 62])),
  Lesson('cmaj', 'C major chord', 'Beginner', 'Hold C, E and G together to make a chord.', [[60, 64, 67], [60, 64, 67], [60, 64, 67]]),
  Lesson('gmaj', 'G major scale', 'Intermediate', 'One sharp: F#.', _seq(_up(67, kMajorSteps))),
  Lesson('fmaj', 'F major scale', 'Intermediate', 'One flat: B♭.', _seq(_up(65, kMajorSteps))),
  Lesson('aminor', 'A natural minor scale', 'Intermediate', 'The relative minor of C major.', _seq(_up(69, kMinorSteps))),
  Lesson('mary', 'Mary Had a Little Lamb', 'Intermediate', 'A traditional tune with repeated notes.', _seq([64, 62, 60, 62, 64, 64, 64, 62, 62, 62, 64, 67, 67, 64, 62, 60, 62, 64, 64, 64, 64, 62, 62, 64, 62, 60])),
  Lesson('prog', 'C – F – G – C progression', 'Intermediate', 'Three chords that fit together in the key of C.', [[60, 64, 67], [60, 65, 69], [62, 67, 71], [60, 64, 67]]),
  Lesson('chromatic', 'Chromatic scale', 'Advanced', 'Every key, black and white, in order.', _seq([for (var i = 60; i <= 72; i++) i])),
  Lesson('twooct', 'Two-octave C major (up and down)', 'Advanced', 'Smooth fingering across two octaves.', _seq(_updown([..._up(60, kMajorSteps), ..._up(72, kMajorSteps).skip(1)]))),
  Lesson('harm', 'D harmonic minor', 'Advanced', 'Notice the big step between B♭ and C#.', _seq(_up(62, kHarmMinorSteps))),
  Lesson('invert', 'C chord inversions', 'Advanced', 'Same chord, three shapes: root, first and second inversion.', [[60, 64, 67], [64, 67, 72], [67, 72, 76]]),
  Lesson('am7', 'A minor 7 arpeggio', 'Advanced', 'Play the chord tones one at a time.', _seq([69, 72, 76, 79, 76, 72, 69])),
  Lesson('pentatonic', 'C major pentatonic', 'Beginner', 'A five-note scale used in countless melodies.', _seq([60, 62, 64, 67, 69, 72])),
  Lesson('blues', 'C blues scale', 'Intermediate', 'Hear the blues colour in the flattened fifth.', _seq([60, 63, 65, 66, 67, 70, 72])),
  Lesson('dminor', 'D natural minor', 'Intermediate', 'A minor-sounding scale starting on D.', _seq(_up(62, kMinorSteps))),
  Lesson('fur_elise', 'Für Elise opening', 'Advanced', 'Recognise and practise Beethoven’s famous opening motif.', _seq([76, 75, 76, 75, 76, 71, 74, 72, 69])),
  Lesson('g_arpeggio', 'G major arpeggio', 'Advanced', 'Play the root, third, fifth and octave smoothly.', _seq([67, 71, 74, 79, 74, 71, 67])),
  Lesson('interval_jumps', 'Interval jumps', 'Advanced', 'Listen to the distance between notes and play the matching jumps.', _seq([60, 67, 62, 69, 64, 71, 60, 72])),
];

Future<void> _result(BuildContext c, String title, String msg) => showDialog(
      context: c,
      builder: (_) => AlertDialog(title: Text(title), content: Text(msg), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))]),
    );

/// Awards XP (+ daily bonus) and returns a short text for result dialogs.
String _award(BuildContext c, int xp, {bool daily = false}) {
  final s = Store.I.stats;
  var total = xp;
  var extra = '';
  if (daily && s.dailyDone != dayKey()) {
    s.dailyDone = dayKey();
    total += 20;
    extra = ' (includes +20 daily challenge bonus)';
  }
  showGained(c, Store.I.addXp(total));
  return '+$total XP$extra';
}

class LearnPage extends StatelessWidget {
  const LearnPage({super.key});

  static const _dailyKinds = ['note', 'ear', 'chord', 'timing', 'interval'];
  static const _kindTitle = {'note': 'Note recognition', 'ear': 'Ear training', 'chord': 'Chord ear training', 'timing': 'Timing test', 'interval': 'Interval ear training'};

  void _open(BuildContext c, Widget w) => Navigator.push(c, MaterialPageRoute(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Learn & play')),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) {
          final s = Store.I.stats;
          final dailyKind = _dailyKinds[(DateTime.now().difference(DateTime(2024)).inDays) % _dailyKinds.length];
          final doneToday = s.dailyDone == dayKey();
          final frac = ((s.xp - s.xpForThis) / (s.xpForNext - s.xpForThis)).clamp(0.0, 1.0).toDouble();
          return ListView(padding: const EdgeInsets.all(16), children: [
            GlassCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text('Level ${s.level}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  Text('🔥 ${s.streak}-day streak'),
                ]),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: frac, minHeight: 8, borderRadius: BorderRadius.circular(8)),
                const SizedBox(height: 4),
                Text('${s.xp} XP · next level at ${s.xpForNext} XP', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                const SizedBox(height: 6),
                Text('${s.notes} notes played · ${s.quizRight} correct answers · ${s.lessons.length}/${kLessons.length} lessons',
                    style: const TextStyle(color: Colors.white60, fontSize: 12)),
              ]),
            ),
            const SizedBox(height: 12),
            GlassCard(
              tint: Colors.amber,
              onTap: () => _open(context, dailyKind == 'timing' ? const TimingPage(daily: true) : QuizPage(dailyKind, 1, daily: true)),
              child: Row(children: [
                const Text('⭐', style: TextStyle(fontSize: 32)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Daily challenge', style: TextStyle(fontWeight: FontWeight.w800)),
                  Text(doneToday ? 'Completed today — come back tomorrow!' : '${_kindTitle[dailyKind]} · +20 bonus XP', style: const TextStyle(color: Colors.white70)),
                ])),
                Icon(doneToday ? Icons.check_circle : Icons.chevron_right),
              ]),
            ),
            GlassCard(
              tint: Colors.deepPurple,
              onTap: () => _open(context, const LearningGamesPage()),
              child: Row(children: [
                const Icon(Icons.sports_esports_rounded, size: 34),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Music games', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                  const Text('Guided Piano · Rhythm Master · Melody Memory', style: TextStyle(color: Colors.white70, fontSize: 12)),
                ])),
                const Icon(Icons.arrow_forward),
              ]),
            ),
            const SizedBox(height: 8),
            for (final lvl in ['Beginner', 'Intermediate', 'Advanced']) ...[
              Heading('$lvl lessons'),
              for (final l in kLessons.where((l) => l.level == lvl))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassCard(
                    onTap: () => _open(context, PracticePage(l)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(children: [
                      Icon(s.lessons.contains(l.id) ? Icons.check_circle : Icons.piano, color: s.lessons.contains(l.id) ? Colors.greenAccent : null),
                      const SizedBox(width: 12),
                      Expanded(child: Text(l.title, style: const TextStyle(fontWeight: FontWeight.w600))),
                      const Icon(Icons.chevron_right),
                    ]),
                  ),
                ),
            ],
            const Heading('Challenges'),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final d in [(0, 'Easy'), (1, 'Medium'), (2, 'Hard')])
                ...[
                  ActionChip(avatar: const Icon(Icons.music_note, size: 18), label: Text('Note recognition · ${d.$2}'), onPressed: () => _open(context, QuizPage('note', d.$1))),
                  ActionChip(avatar: const Icon(Icons.hearing, size: 18), label: Text('Ear training · ${d.$2}'), onPressed: () => _open(context, QuizPage('ear', d.$1))),
                  ActionChip(avatar: const Icon(Icons.swap_horiz, size: 18), label: Text('Intervals · ${d.$2}'), onPressed: () => _open(context, QuizPage('interval', d.$1))),
                  ActionChip(avatar: const Icon(Icons.library_music, size: 18), label: Text('Chord ear · ${d.$2}'), onPressed: () => _open(context, QuizPage('chord', d.$1))),
                  ActionChip(avatar: const Icon(Icons.timer, size: 18), label: Text('Timing · ${d.$2}'), onPressed: () => _open(context, TimingPage(difficulty: d.$1))),
                  ActionChip(avatar: const Icon(Icons.piano, size: 18), label: Text('Follow the notes · ${d.$2}'), onPressed: () => _open(context, PracticePage(_followLesson(d.$1), random: true))),
                  ActionChip(avatar: const Icon(Icons.album, size: 18), label: Text('Drum challenge · ${d.$2}'), onPressed: () => _open(context, DrumChallengePage(d.$1))),
                ],
            ]),
            const Heading('Best scores'),
            if (s.best.isEmpty) const Text('Play a challenge to set your first score.', style: TextStyle(color: Colors.white60)),
            for (final e in s.best.entries) Text('• ${e.key}: ${e.value}'),
            const Heading('Achievements'),
            for (final a in kAchievements)
              ListTile(
                dense: true,
                leading: Icon(s.ach.contains(a.id) ? Icons.emoji_events : Icons.lock_outline, color: s.ach.contains(a.id) ? Colors.amber : Colors.white30),
                title: Text(a.title),
                subtitle: Text(a.desc),
              ),
          ]);
        },
      ),
    );
  }
}

Lesson _followLesson(int diff) {
  final r = math.Random();
  final pool = diff == 0 ? _up(60, kMajorSteps) : diff == 1 ? [for (var i = 60; i <= 72; i++) i] : [for (var i = 60; i <= 84; i++) i];
  final len = 8 + diff * 4;
  final out = <int>[pool[r.nextInt(pool.length)]];
  while (out.length < len) {
    final i = pool.indexOf(out.last);
    final j = (i + r.nextInt(5) - 2).clamp(0, pool.length - 1).toInt();
    out.add(pool[j]);
  }
  return Lesson('follow$diff', 'Follow the notes', 'Challenge', 'Play each highlighted key as it appears.', _seq(out));
}

// -------------------------------------------------------------- practice

class PracticePage extends StatefulWidget {
  final Lesson lesson;
  final bool random;
  const PracticePage(this.lesson, {super.key, this.random = false});
  @override
  State<PracticePage> createState() => _PracticePageState();
}

class _PracticePageState extends State<PracticePage> {
  int step = 0, mistakes = 0;
  final pressed = <int>{};
  final sw = Stopwatch()..start();
  late final Patch piano = instrumentById('grand_piano').patch!;
  List<List<int>> get steps => widget.lesson.steps;

  @override
  void initState() {
    super.initState();
    LiveEngine.I.init();
    LiveEngine.I.volume = Store.I.settings.volume;
  }

  @override
  void dispose() {
    LiveEngine.I.stopAll();
    super.dispose();
  }

  void _down(int m) {
    LiveEngine.I.noteOn(piano, m, .85);
    Store.I.stats.notes++;
    pressed.add(m);
    if (step >= steps.length) return;
    final cur = steps[step];
    if (cur.every(pressed.contains)) {
      step++;
      if (step >= steps.length) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
      }
    } else if (!cur.contains(m)) {
      mistakes++;
    }
    setState(() {});
  }

  void _upKey(int m) {
    LiveEngine.I.noteOff(m);
    pressed.remove(m);
  }

  Future<void> _finish() async {
    final score = (100 - mistakes * 6).clamp(30, 100).toInt();
    final s = Store.I.stats;
    final first = !s.lessons.contains(widget.lesson.id) && !widget.random;
    var xp = widget.random ? 4 + score ~/ 10 * (1 + (widget.lesson.steps.length ~/ 8)) : (first ? 20 + score ~/ 10 : 3);
    if (!widget.random) s.lessons.add(widget.lesson.id);
    final key = 'follow_${widget.lesson.id}';
    if (widget.random) s.best[key] = math.max(s.best[key] ?? 0, score);
    final t = _award(context, xp);
    await _result(context, score >= 90 ? 'Perfect!' : 'Well done!',
        'Score $score/100 · $mistakes wrong notes · ${(sw.elapsedMilliseconds / 1000).round()}s\n$t');
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final guide = step < steps.length ? steps[step].toSet() : <int>{};
    return Scaffold(
      appBar: AppBar(title: Text(widget.lesson.title)),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Text(widget.lesson.desc, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 12),
              LinearProgressIndicator(value: steps.isEmpty ? 0 : step / steps.length, minHeight: 8, borderRadius: BorderRadius.circular(8)),
              const SizedBox(height: 16),
              Text(step < steps.length ? 'Play: ${steps[step].map(noteName).join(' + ')}' : 'Done!', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              Text('Step ${math.min(step + 1, steps.length)} of ${steps.length} · mistakes $mistakes', style: const TextStyle(color: Colors.white60)),
            ]),
          ),
          const Spacer(),
          SizedBox(
            height: 200,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: PianoKeyboard(firstMidi: 60, octaves: 2, onDown: _down, onUp: _upKey, guide: guide),
            ),
          ),
          const SizedBox(height: 24),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ quiz

class QuizPage extends StatefulWidget {
  final String mode; // note, ear, chord
  final int diff;
  final bool daily;
  const QuizPage(this.mode, this.diff, {super.key, this.daily = false});
  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  final r = math.Random();
  int q = 0, right = 0;
  static const total = 10;
  late int target;
  late int interval;
  late String chordType;
  late List<String> options;
  String? picked;
  late String answer;
  late final Patch piano = instrumentById('grand_piano').patch!;
  static const _intervalLabels = {
    1: 'Minor 2nd', 2: 'Major 2nd', 3: 'Minor 3rd', 4: 'Major 3rd',
    5: 'Perfect 4th', 6: 'Tritone', 7: 'Perfect 5th', 8: 'Minor 6th',
    9: 'Major 6th', 10: 'Minor 7th', 12: 'Octave',
  };
  static const _chordLabels = {
    'maj': 'Major', 'min': 'Minor', 'dim': 'Diminished', 'aug': 'Augmented', 'maj7': 'Major 7th', 'm7': 'Minor 7th', '7': 'Dominant 7th',
  };

  @override
  void initState() {
    super.initState();
    LiveEngine.I.init();
    LiveEngine.I.volume = Store.I.settings.volume;
    _next();
  }

  @override
  void dispose() {
    LiveEngine.I.stopAll();
    super.dispose();
  }

  List<int> get _pool {
    if (widget.mode == 'note') {
      if (widget.diff == 0) return [60, 62, 64, 65, 67, 69, 71];
      if (widget.diff == 1) return [for (var i = 60; i < 72; i++) i];
      return [for (var i = 60; i < 84; i++) i];
    }
    if (widget.diff == 0) return [60, 62, 64, 65, 67, 69, 71];
    return [for (var i = 55; i < 80; i++) i];
  }

  void _next() {
    picked = null;
    if (widget.mode == 'chord') {
      final types = widget.diff == 0 ? ['maj', 'min'] : widget.diff == 1 ? ['maj', 'min', 'dim', 'aug'] : ['maj', 'min', 'dim', 'aug', 'maj7', 'm7', '7'];
      chordType = types[r.nextInt(types.length)];
      target = 60 + r.nextInt(12);
      answer = _chordLabels[chordType]!;
      options = [for (final t in types) _chordLabels[t]!];
    } else if (widget.mode == 'interval') {
      final semitones = widget.diff == 0 ? [2, 4, 5, 7] : widget.diff == 1 ? [1, 2, 3, 4, 5, 7, 9] : [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12];
      target = 60 + r.nextInt(5);
      interval = semitones[r.nextInt(semitones.length)];
      answer = _intervalLabels[interval]!;
      options = semitones.map((v) => _intervalLabels[v]!).toSet().toList()..shuffle(r);
    } else {
      final pool = _pool;
      target = pool[r.nextInt(pool.length)];
      answer = noteName(target, octave: false);
      final names = <String>{answer};
      final want = widget.diff == 0 ? 4 : widget.diff == 1 ? 6 : 8;
      final namePool = pool.map((m) => noteName(m, octave: false)).toSet().toList();
      while (names.length < math.min(want, namePool.length)) {
        names.add(namePool[r.nextInt(namePool.length)]);
      }
      options = names.toList()..shuffle(r);
    }
    if (widget.mode != 'note') Future.delayed(const Duration(milliseconds: 300), _play);
    if (mounted) setState(() {});
  }

  void _play() {
    if (widget.mode == 'interval') {
      LiveEngine.I.noteOn(piano, target, .8);
      Future.delayed(const Duration(milliseconds: 450), () {
        LiveEngine.I.noteOff(target);
        LiveEngine.I.noteOn(piano, target + interval, .8);
        Future.delayed(const Duration(milliseconds: 900), () => LiveEngine.I.noteOff(target + interval));
      });
      return;
    }
    final notes = widget.mode == 'chord' ? chordNotes(target % 12, chordType) : [target];
    for (final n in notes) {
      LiveEngine.I.noteOn(piano, n, .8);
    }
    Future.delayed(const Duration(milliseconds: 1200), () {
      for (final n in notes) {
        LiveEngine.I.noteOff(n);
      }
    });
  }

  Future<void> _answer(String a) async {
    if (picked != null) return;
    setState(() => picked = a);
    if (a == answer) {
      right++;
      Store.I.stats.quizRight++;
    }
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    q++;
    if (q >= total) {
      final score = right * 10;
      final key = 'quiz_${widget.mode}_${widget.diff}';
      Store.I.stats.best[key] = math.max(Store.I.stats.best[key] ?? 0, score);
      final t = _award(context, right * 3, daily: widget.daily);
      await _result(context, 'Finished', 'You got $right of $total right.\n$t');
      if (mounted) Navigator.pop(context);
    } else {
      _next();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = {'note': 'Note recognition', 'ear': 'Ear training', 'chord': 'Chord ear training', 'interval': 'Interval ear training'}[widget.mode]!;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            LinearProgressIndicator(value: q / total, minHeight: 8, borderRadius: BorderRadius.circular(8)),
            const SizedBox(height: 8),
            Text('Question ${q + 1} of $total · $right correct'),
            const SizedBox(height: 16),
            if (widget.mode == 'note') ...[
              const Text('Which note is highlighted?', style: TextStyle(fontSize: 20)),
              const SizedBox(height: 12),
              SizedBox(
                height: 150,
                child: IgnorePointer(
                  child: PianoKeyboard(
                    firstMidi: 60,
                    octaves: widget.diff == 2 ? 2 : 1,
                    onDown: (_) {},
                    onUp: (_) {},
                    lit: {target},
                  ),
                ),
              ),
            ] else ...[
              Text(widget.mode == 'ear' ? 'Which note did you hear?' : widget.mode == 'interval' ? 'Which interval did you hear?' : 'What kind of chord is this?', style: const TextStyle(fontSize: 20)),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(onPressed: _play, icon: const Icon(Icons.replay), label: const Text('Play again')),
            ],
            const SizedBox(height: 24),
            Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
              for (final o in options)
                SizedBox(
                  width: 130,
                  height: 56,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: picked == null
                          ? null
                          : o == answer
                              ? Colors.green
                              : o == picked
                                  ? Colors.red
                                  : Colors.white12,
                    ),
                    onPressed: () => _answer(o),
                    child: Text(o, style: const TextStyle(fontSize: 18)),
                  ),
                ),
            ]),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- timing

class TimingPage extends StatefulWidget {
  final int difficulty;
  final bool daily;
  const TimingPage({super.key, this.difficulty = 1, this.daily = false});
  @override
  State<TimingPage> createState() => _TimingPageState();
}

class _TimingPageState extends State<TimingPage> {
  static const countIn = 4, beats = 16, outLatencyMs = 40;
  final sw = Stopwatch();
  Timer? timer;
  final beatAt = <int>[];
  final taps = <int>[];
  int beat = 0;
  bool running = false;

  int get bpm => const [70, 100, 130][widget.difficulty];

  @override
  void initState() {
    super.initState();
    LiveEngine.I.init();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void _start() {
    beatAt.clear();
    taps.clear();
    beat = 0;
    sw
      ..reset()
      ..start();
    running = true;
    final period = Duration(microseconds: (60000000 / bpm).round());
    void tick() {
      final k = beatAt.length;
      LiveEngine.I.hitSound(k % 4 == 0 ? 'rim' : 'hatC', .9, k % 4 == 0 ? 1.4 : 1.0);
      beatAt.add(sw.elapsedMilliseconds);
      setState(() => beat = k + 1);
    }

    tick();
    timer = Timer.periodic(period, (t) {
      if (beatAt.length >= countIn + beats) {
        t.cancel();
        Future.delayed(period, _finish);
        return;
      }
      tick();
    });
    setState(() {});
  }

  void _tap() {
    if (!running) return;
    LiveEngine.I.hitSound('tomH', .7, 1.0);
    taps.add(sw.elapsedMilliseconds);
  }

  Future<void> _finish() async {
    running = false;
    if (!mounted) return;
    final real = beatAt.skip(countIn).toList();
    final errs = <int>[];
    for (final t in taps) {
      int? best;
      for (final b in real) {
        final e = t - (b + outLatencyMs);
        if (best == null || e.abs() < best.abs()) best = e;
      }
      if (best != null && best.abs() < 300) errs.add(best);
    }
    if (errs.isEmpty) {
      await _result(context, 'No taps', 'Tap the pad on every beat after the 4 count-in clicks.');
      setState(() {});
      return;
    }
    final avg = errs.map((e) => e.abs()).reduce((a, b) => a + b) / errs.length;
    final bias = errs.reduce((a, b) => a + b) / errs.length;
    final coverage = math.min(1.0, errs.length / beats);
    final score = (math.max(0, 100 - avg / 1.5) * coverage).round();
    final key = 'timing_${widget.difficulty}';
    Store.I.stats.best[key] = math.max(Store.I.stats.best[key] ?? 0, score);
    final t = _award(context, score ~/ 8, daily: widget.daily);
    await _result(context, 'Score $score / 100',
        'Average error ${avg.round()} ms, you tend to be ${bias.abs() < 10 ? 'right on time' : bias > 0 ? 'late' : 'early'}.\nHit ${errs.length} of $beats beats.\n$t\n\nResults include your phone’s audio latency.');
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final inCount = running && beat <= countIn;
    return Scaffold(
      appBar: AppBar(title: Text('Timing test · $bpm BPM')),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              !running ? 'Listen to the click, then tap the pad on every beat after the 4 count-in clicks.' : inCount ? 'Count-in… $beat' : 'Beat ${beat - countIn} of $beats',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Listener(
                onPointerDown: (_) => _tap(),
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(32),
                    gradient: RadialGradient(colors: [accentOf(context), accentOf(context).withAlpha(60)]),
                  ),
                  alignment: Alignment.center,
                  child: const Text('TAP', style: TextStyle(fontSize: 48, fontWeight: FontWeight.w900)),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: FilledButton(onPressed: running ? null : _start, child: Text(running ? 'Listening…' : 'Start')),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ drums

class DrumChallengePage extends StatefulWidget {
  final int diff;
  const DrumChallengePage(this.diff, {super.key});
  @override
  State<DrumChallengePage> createState() => _DrumChallengePageState();
}

class _DrumChallengePageState extends State<DrumChallengePage> {
  late final Instrument kit = instrumentById('drums');
  final r = math.Random();
  late final List<int> pads = const [0, 1, 2, 3].sublist(0, 2 + widget.diff.clamp(0, 2).toInt());
  late final List<int> seq = [for (var i = 0; i < 8 + widget.diff * 4; i++) pads[r.nextInt(pads.length)]];
  int step = 0, mistakes = 0;
  final sw = Stopwatch()..start();

  @override
  void initState() {
    super.initState();
    LiveEngine.I.init();
  }

  void _hit(int p) {
    LiveEngine.I.hit(kit, p);
    if (p == seq[step]) {
      step++;
      if (step >= seq.length) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          final secs = sw.elapsedMilliseconds / 1000;
          final score = (100 - mistakes * 8 - math.max(0, secs - seq.length * 0.9)).clamp(20, 100).round();
          final key = 'drums_${widget.diff}';
          Store.I.stats.best[key] = math.max(Store.I.stats.best[key] ?? 0, score);
          final t = _award(context, 5 + score ~/ 10);
          await _result(context, 'Score $score', '$mistakes wrong hits in ${secs.round()}s\n$t');
          if (mounted) Navigator.pop(context);
        });
      }
    } else {
      mistakes++;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cur = step < seq.length ? seq[step] : -1;
    return Scaffold(
      appBar: AppBar(title: const Text('Drum challenge')),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              const Text('Hit the glowing pad, then the next one.'),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: step / seq.length, minHeight: 8, borderRadius: BorderRadius.circular(8)),
              Text('Mistakes: $mistakes'),
              const SizedBox(height: 10),
              Wrap(spacing: 4, children: [
                for (var i = step; i < math.min(seq.length, step + 6); i++) Chip(label: Text(kit.pads![seq[i]].label)),
              ]),
            ]),
          ),
          Expanded(
            child: GridView.count(
              padding: const EdgeInsets.all(16),
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              children: [
                for (final p in pads)
                  Listener(
                    onPointerDown: (_) => _hit(p),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: cur == p ? glowOf(context) : accentOf(context).withAlpha(50),
                        border: Border.all(color: accentOf(context), width: 2),
                      ),
                      alignment: Alignment.center,
                      child: Text(kit.pads![p].label, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: cur == p ? Colors.black : Colors.white)),
                    ),
                  ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
