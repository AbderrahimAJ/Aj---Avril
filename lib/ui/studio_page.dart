import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import '../data/store.dart';
import '../engine/effects.dart';
import '../engine/live.dart';
import '../engine/mixer.dart';
import '../engine/pitch.dart';
import '../engine/synth.dart';
import '../engine/wav.dart';
import 'common.dart';
import 'editor_page.dart';

class StudioPage extends StatelessWidget {
  const StudioPage({super.key});
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Studio'),
          bottom: const TabBar(tabs: [Tab(icon: Icon(Icons.mic), text: 'Voice recorder'), Tab(icon: Icon(Icons.graphic_eq), text: 'Pitch coach')]),
        ),
        body: const TabBarView(children: [VoiceRecorder(), PitchCoach()]),
      ),
    );
  }
}

enum _S { idle, rec, paused, done }

class VoiceRecorder extends StatefulWidget {
  const VoiceRecorder({super.key});
  @override
  State<VoiceRecorder> createState() => _VoiceRecorderState();
}

class _VoiceRecorderState extends State<VoiceRecorder> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final rec = AudioRecorder();
  _S st = _S.idle;
  String? path;
  final sw = Stopwatch();
  Timer? timer;
  StreamSubscription? ampSub;
  final levels = <double>[];
  List<InputDevice> devices = [];
  String fx = 'none';
  late final TextEditingController name = TextEditingController(text: Store.I.uniqueName('Recording'));

  @override
  void initState() {
    super.initState();
    rec.listInputDevices().then((d) {
      if (mounted) setState(() => devices = d);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    timer?.cancel();
    ampSub?.cancel();
    rec.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!await rec.hasPermission()) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Microphone permission needed'),
            content: const Text('Music World can only record when you allow microphone access. '
                'You can enable it in Android Settings > Apps > Music World > Permissions.'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
          ),
        );
      }
      return;
    }
    try {
      final cfg = await micConfig(rec);
      path = Store.I.newRecPath();
      await rec.start(cfg, path: path!);
    } catch (e) {
      if (mounted) snack(context, 'Could not start recording: $e');
      return;
    }
    levels.clear();
    sw
      ..reset()
      ..start();
    ampSub = rec.onAmplitudeChanged(const Duration(milliseconds: 80)).listen((a) {
      levels.add(((a.current + 55) / 55).clamp(0.0, 1.0).toDouble());
      if (levels.length > 110) levels.removeAt(0);
      if (mounted) setState(() {});
    });
    timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
    setState(() => st = _S.rec);
  }

  Future<void> _pause() async {
    try {
      await rec.pause();
      sw.stop();
      setState(() => st = _S.paused);
    } catch (e) {
      if (mounted) snack(context, 'Pause is not supported on this device: $e');
    }
  }

  Future<void> _resume() async {
    await rec.resume();
    sw.start();
    setState(() => st = _S.rec);
  }

  Future<void> _stop() async {
    final p = await rec.stop();
    sw.stop();
    timer?.cancel();
    ampSub?.cancel();
    if (p != null) path = p;
    name.text = Store.I.uniqueName('Recording');
    setState(() => st = _S.done);
  }

  Future<void> _discard() async {
    await FilePlayer.I.stop();
    try {
      if (path != null) File(path!).deleteSync();
    } catch (_) {}
    setState(() {
      st = _S.idle;
      fx = 'none';
    });
  }

  Future<void> _save() async {
    final src = path!;
    final nm = name.text.trim().isEmpty ? Store.I.uniqueName('Recording') : name.text.trim();
    await FilePlayer.I.stop();
    final r = await withBusy(context, 'Saving…', () async {
      if (fx == 'none') return Store.I.registerFile(src, nm, kind: 'vocal');
      var x = await readAsync(src);
      x = await fxAsync(x, fx);
      normalizeTo(x, .9);
      final rr = Store.I.addSamples(x, nm, kind: 'vocal');
      try {
        File(src).deleteSync();
      } catch (_) {}
      return rr;
    });
    if (r == null || !mounted) return;
    showGained(context, Store.I.addXp(5));
    snack(context, 'Saved "${r.name}" to My Music');
    setState(() {
      st = _S.idle;
      fx = 'none';
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final accent = accentOf(context);
    return ListView(padding: const EdgeInsets.all(16), children: [
      GlassCard(
        child: Column(children: [
          SizedBox(
            height: 110,
            width: double.infinity,
            child: CustomPaint(painter: WavePainter(levels.isEmpty ? List.filled(40, .03) : levels, accent)),
          ),
          Text(fmtDur(sw.elapsedMilliseconds / 1000.0),
              style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w300, letterSpacing: 2)),
          const SizedBox(height: 8),
          if (st == _S.idle) FilledButton.icon(onPressed: _start, icon: const Icon(Icons.fiber_manual_record), label: const Text('Record')),
          if (st == _S.rec || st == _S.paused)
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              FilledButton.tonalIcon(
                  onPressed: st == _S.rec ? _pause : _resume,
                  icon: Icon(st == _S.rec ? Icons.pause : Icons.play_arrow),
                  label: Text(st == _S.rec ? 'Pause' : 'Resume')),
              const SizedBox(width: 12),
              FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Colors.red),
                  onPressed: _stop,
                  icon: const Icon(Icons.stop),
                  label: const Text('Stop')),
            ]),
        ]),
      ),
      if (st == _S.idle) ...[
        const Heading('Input'),
        DropdownButtonFormField<String?>(
          initialValue: devices.any((d) => d.id == Store.I.settings.micId) ? Store.I.settings.micId : null,
          decoration: const InputDecoration(labelText: 'Microphone', border: OutlineInputBorder()),
          items: [
            const DropdownMenuItem(value: null, child: Text('Default microphone')),
            for (final d in devices) DropdownMenuItem(value: d.id, child: Text(d.label)),
          ],
          onChanged: (v) {
            Store.I.settings.micId = v;
            Store.I.settings.micLabel = v == null ? null : devices.firstWhere((d) => d.id == v).label;
            Store.I.save();
            setState(() {});
          },
        ),
        const SizedBox(height: 12),
        const Text('Tip: to sing over a backing track, use "Record vocal" inside a project in the multitrack editor.',
            style: TextStyle(color: Colors.white60)),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () {
            final p = Store.I.newProject('Project ${Store.I.projects.length + 1}');
            Navigator.push(context, MaterialPageRoute(builder: (_) => EditorPage(p)));
          },
          icon: const Icon(Icons.tune),
          label: const Text('New multitrack project'),
        ),
      ],
      if (st == _S.done) ...[
        const Heading('Review'),
        ValueListenableBuilder<String?>(
          valueListenable: FilePlayer.I.playing,
          builder: (_, cur, __) => FilledButton.tonalIcon(
            onPressed: () => FilePlayer.I.toggle(path!),
            icon: Icon(cur == path ? Icons.stop : Icons.play_arrow),
            label: Text(cur == path ? 'Stop' : 'Play back'),
          ),
        ),
        const SizedBox(height: 12),
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Name', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: fx,
          decoration: const InputDecoration(labelText: 'Voice effect (applied when saving)', border: OutlineInputBorder()),
          items: [for (final e in kFxNames.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => setState(() => fx = v!),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: _discard, child: const Text('Discard'))),
          const SizedBox(width: 12),
          Expanded(child: FilledButton(onPressed: _save, child: const Text('Save'))),
        ]),
        const SizedBox(height: 8),
        const Text('Trim, export and more are in My Music (⋮ menu).', style: TextStyle(color: Colors.white60)),
      ],
    ]);
  }
}

// ------------------------------------------------------------ pitch coach

class PitchCoach extends StatefulWidget {
  const PitchCoach({super.key});
  @override
  State<PitchCoach> createState() => _PitchCoachState();
}

class _PitchCoachState extends State<PitchCoach> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final rec = AudioRecorder();
  StreamSubscription<Uint8List>? sub;
  bool on = false, practice = false;
  final buf = Float32List(3072);
  final sw = Stopwatch();
  int lastMs = 0;
  double? midi;
  final hist = <double?>[];
  int target = 60, frames = 0, good = 0;

  @override
  void dispose() {
    sub?.cancel();
    rec.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (on) {
      await sub?.cancel();
      await rec.stop();
      if (practice && frames > 30) {
        final acc = good / frames;
        showGained(context, Store.I.addXp((acc * 10).round()));
        Store.I.stats.best['pitch'] = math.max(Store.I.stats.best['pitch'] ?? 0, (acc * 100).round());
        Store.I.save();
      }
      setState(() {
        on = false;
        midi = null;
      });
      return;
    }
    if (!await rec.hasPermission()) {
      if (mounted) snack(context, 'Microphone permission is needed.');
      return;
    }
    try {
      final stream = await rec.startStream(const RecordConfig(encoder: AudioEncoder.pcm16bits, sampleRate: kSampleRate, numChannels: 1));
      frames = 0;
      good = 0;
      hist.clear();
      sw.start();
      sub = stream.listen(_onData);
      setState(() => on = true);
    } catch (e) {
      if (mounted) snack(context, 'Could not open the microphone: $e');
    }
  }

  void _onData(Uint8List bytes) {
    final f = pcm16ToFloat(bytes);
    final n = f.length;
    if (n == 0) return;
    if (n >= buf.length) {
      buf.setRange(0, buf.length, f, n - buf.length);
    } else {
      buf.setRange(0, buf.length - n, buf, n);
      buf.setRange(buf.length - n, buf.length, f);
    }
    final now = sw.elapsedMilliseconds;
    if (now - lastMs < 70) return;
    lastMs = now;
    final hz = detectPitch(buf);
    midi = hz == null ? null : midiOf(hz);
    hist.add(midi);
    if (hist.length > 140) hist.removeAt(0);
    if (practice && midi != null) {
      frames++;
      if ((midi! - target).abs() <= .25) good++;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final m = midi;
    final nearest = m?.round();
    final cents = m == null ? 0.0 : (m - m.round()) * 100;
    final dev = practice && m != null ? (m - target) * 100 : cents;
    String verdict = '—';
    Color vc = Colors.white54;
    if (m != null) {
      if (dev.abs() <= 25) {
        verdict = 'In tune';
        vc = Colors.greenAccent;
      } else if (dev > 0) {
        verdict = practice ? 'Too high (${dev.round()}¢)' : 'Sharp (+${dev.round()}¢)';
        vc = Colors.orangeAccent;
      } else {
        verdict = practice ? 'Too low (${dev.round()}¢)' : 'Flat (${dev.round()}¢)';
        vc = Colors.lightBlueAccent;
      }
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      GlassCard(
        child: Column(children: [
          Text(nearest == null ? '—' : noteName(nearest), style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w800)),
          Text(m == null ? 'Sing or hum a note' : '${hzOf(m).toStringAsFixed(1)} Hz', style: const TextStyle(color: Colors.white70)),
          Text(verdict, style: TextStyle(fontSize: 20, color: vc, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          SizedBox(
            height: 180,
            width: double.infinity,
            child: CustomPaint(painter: _PitchGraph(hist, practice ? target : null, accentOf(context))),
          ),
          if (practice && frames > 0) Text('Accuracy: ${(100 * good / frames).round()}%', style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 8),
          FilledButton.icon(
              onPressed: _toggle,
              icon: Icon(on ? Icons.stop : Icons.mic),
              label: Text(on ? 'Stop listening' : 'Start listening')),
        ]),
      ),
      SwitchListTile(
        title: const Text('Practice mode'),
        subtitle: const Text('Pick a target note and try to hold it within ±25 cents'),
        value: practice,
        onChanged: (v) => setState(() {
          practice = v;
          frames = 0;
          good = 0;
        }),
      ),
      if (practice)
        DropdownButtonFormField<int>(
          initialValue: target,
          decoration: const InputDecoration(labelText: 'Target note', border: OutlineInputBorder()),
          items: [for (var n = 48; n <= 84; n++) DropdownMenuItem(value: n, child: Text(noteName(n)))],
          onChanged: (v) => setState(() {
            target = v!;
            frames = 0;
            good = 0;
          }),
        ),
      if (practice)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: OutlinedButton.icon(
            onPressed: () {
              LiveEngine.I.init();
              // play a reference tone using a bright electric piano voice
              LiveEngine.I.noteOn(instrumentById('electric_piano').patch!, target, .8);
              Future.delayed(const Duration(seconds: 2), () => LiveEngine.I.noteOff(target));
            },
            icon: const Icon(Icons.volume_up),
            label: const Text('Play target note'),
          ),
        ),
      const SizedBox(height: 8),
      const Text('Automatic pitch correction (auto-tune) is not included; this tool detects and visualises your pitch. '
          'Use headphones when a reference tone is playing.', style: TextStyle(color: Colors.white54, fontSize: 12)),
    ]);
  }
}

class _PitchGraph extends CustomPainter {
  final List<double?> hist;
  final int? target;
  final Color color;
  _PitchGraph(this.hist, this.target, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    double center = target?.toDouble() ?? 60;
    if (target == null) {
      final v = hist.whereType<double>().toList();
      if (v.isNotEmpty) center = v.last;
    }
    const span = 8.0;
    double y(double m) => size.height / 2 - (m - center) / span * size.height / 2;
    final grid = Paint()..color = Colors.white12;
    for (var s = (center - span).ceil(); s <= (center + span).floor(); s++) {
      canvas.drawLine(Offset(0, y(s.toDouble())), Offset(size.width, y(s.toDouble())), grid);
      if (s % 12 == 0 || target != null && s == target) {
        final tp = TextPainter(text: TextSpan(text: noteName(s), style: const TextStyle(fontSize: 10, color: Colors.white38)), textDirection: TextDirection.ltr)..layout();
        tp.paint(canvas, Offset(2, y(s.toDouble()) - 12));
      }
    }
    if (target != null) {
      canvas.drawRect(Rect.fromLTRB(0, y(target! + .25), size.width, y(target! - .25)), Paint()..color = Colors.greenAccent.withAlpha(50));
      canvas.drawLine(Offset(0, y(target!.toDouble())), Offset(size.width, y(target!.toDouble())), Paint()..color = Colors.greenAccent..strokeWidth = 1.5);
    }
    final p = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    Path? path;
    for (var i = 0; i < hist.length; i++) {
      final m = hist[i];
      final x = i / 140 * size.width;
      if (m == null) {
        if (path != null) canvas.drawPath(path, p);
        path = null;
        continue;
      }
      if (path == null) {
        path = Path()..moveTo(x, y(m));
      } else {
        path.lineTo(x, y(m));
      }
    }
    if (path != null) canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant _PitchGraph old) => true;
}
