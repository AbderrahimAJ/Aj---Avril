import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';
import '../data/store.dart';
import '../engine/effects.dart';
import '../engine/mixer.dart';
import '../engine/wav.dart';
import 'common.dart';

Future<RecordConfig> micConfig(AudioRecorder r) async {
  InputDevice? dev;
  final id = Store.I.settings.micId;
  if (id != null) {
    try {
      for (final d in await r.listInputDevices()) {
        if (d.id == id) dev = d;
      }
    } catch (_) {}
  }
  return RecordConfig(encoder: AudioEncoder.wav, sampleRate: kSampleRate, numChannels: 1, device: dev);
}

class EditorPage extends StatefulWidget {
  final Project project;
  const EditorPage(this.project, {super.key});
  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  Project get p => widget.project;
  final player = AudioPlayer();
  bool dirty = true, playing = false;
  String? mixPath;
  Duration pos = Duration.zero, dur = Duration.zero;
  final _peaks = <String, Future<List<double>>>{};
  String? undoSnap;
  final subs = <StreamSubscription>[];

  @override
  void initState() {
    super.initState();
    subs.add(player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => playing = false);
    }));
    subs.add(player.onPositionChanged.listen((d) {
      if (mounted) setState(() => pos = d);
    }));
    subs.add(player.onDurationChanged.listen((d) {
      if (mounted) setState(() => dur = d);
    }));
  }

  @override
  void dispose() {
    for (final s in subs) {
      s.cancel();
    }
    player.dispose();
    super.dispose();
  }

  void _changed() {
    dirty = true;
    Store.I.save();
    setState(() {});
  }

  List<TrackSpec> _specs() {
    final anySolo = p.tracks.any((t) => t.solo);
    final out = <TrackSpec>[];
    for (final t in p.tracks) {
      if (t.mute || (anySolo && !t.solo)) continue;
      final r = Store.I.recById(t.recId);
      if (r == null) continue;
      out.add({
        'path': Store.I.pathOf(r), 'offset': t.offset, 'gain': t.gain, 'pan': t.pan,
        'trimStart': t.trimStart, 'trimEnd': t.trimEnd, 'fx': t.fx,
      });
    }
    return out;
  }

  Future<void> _play() async {
    if (playing) {
      await player.stop();
      setState(() => playing = false);
      return;
    }
    if (dirty || mixPath == null) {
      final specs = _specs();
      if (specs.isEmpty) {
        snack(context, 'Nothing to play: add a track (and check mute/solo).');
        return;
      }
      final old = mixPath;
      final path = await withBusy(context, 'Mixing tracks…',
          () => renderMix(specs, 1.0, '${Store.I.dir.path}/mix_${DateTime.now().millisecondsSinceEpoch}.wav'));
      if (path == null) return;
      if (old != null) {
        try {
          File(old).deleteSync();
        } catch (_) {}
      }
      mixPath = path;
      dirty = false;
    }
    await player.setReleaseMode(p.loop ? ReleaseMode.loop : ReleaseMode.release);
    await player.setVolume(p.master.clamp(0.0, 1.0).toDouble());
    await player.play(DeviceFileSource(mixPath!));
    if (mounted) setState(() => playing = true);
  }

  Future<void> _export() async {
    final specs = _specs();
    if (specs.isEmpty) {
      snack(context, 'Nothing to export yet.');
      return;
    }
    final out = Store.I.newRecPath();
    final done = await withBusy(context, 'Exporting song…', () => renderMix(specs, p.master, out));
    if (done == null || !mounted) return;
    final secs = (File(done).lengthSync() - 44) / 4 / kSampleRate;
    final r = Store.I.registerFile(done, p.name, kind: 'song', dur: secs);
    showGained(context, Store.I.addXp(15));
    snack(context, 'Saved "${r.name}" to My Music > Songs');
    await Share.shareXFiles([XFile(done)], text: p.name);
  }

  Future<void> _addFromLibrary() async {
    final recs = Store.I.recs.where((r) => r.kind != 'song').toList();
    if (recs.isEmpty) {
      snack(context, 'Your library is empty. Record something first.');
      return;
    }
    final r = await showModalBottomSheet<Rec>(
      context: context,
      builder: (_) => ListView(children: [
        for (final r in recs)
          ListTile(
            leading: const Icon(Icons.music_note),
            title: Text(r.name),
            subtitle: Text('${r.kind} · ${fmtDur(r.dur)}'),
            onTap: () => Navigator.pop(context, r),
          ),
      ]),
    );
    if (r != null) {
      Store.I.addTrack(p, r);
      _changed();
    }
  }

  Future<void> _recordVocal() async {
    final rec = AudioRecorder();
    if (!await rec.hasPermission()) {
      if (mounted) snack(context, 'Microphone permission is needed to record.');
      return;
    }
    String? backing;
    final specs = _specs();
    if (specs.isNotEmpty && mounted) {
      backing = await withBusy(context, 'Preparing backing…',
          () => renderMix(specs, 1.0, '${Store.I.dir.path}/backing.wav'));
    }
    if (!mounted) return;
    final path = Store.I.newRecPath();
    final cfg = await micConfig(rec);
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _VocalDialog(rec: rec, cfg: cfg, path: path, backing: backing),
    );
    await rec.dispose();
    if (ok != true || !File(path).existsSync()) return;
    final r = Store.I.registerFile(path, Store.I.uniqueName('Vocal'), kind: 'vocal');
    final t = Store.I.addTrack(p, r);
    t.trimStart = Store.I.settings.latencyMs / 1000.0; // latency compensation
    _changed();
  }

  Future<void> _autoMix() async {
    final tracks = p.tracks.where((t) => Store.I.recById(t.recId) != null).toList();
    if (tracks.isEmpty) return;
    final res = await withBusy(context, 'Analysing levels…', () async {
      final out = <String, List<double>>{};
      for (final t in tracks) {
        out[t.id] = await levelsOf(Store.I.pathOf(Store.I.recById(t.recId)!));
      }
      return out;
    });
    if (res == null || !mounted) return;
    final plan = <String, List<double>>{}; // id -> [gain, pan]
    var side = 0;
    for (final t in tracks) {
      final lv = res[t.id]!;
      final r = lv[0] < 1e-5 ? 0.1 : lv[0];
      var g = (0.125 / r).clamp(0.2, 2.0).toDouble();
      if (lv[1] * g > 0.95) g = 0.95 / lv[1];
      final rec = Store.I.recById(t.recId)!;
      final vocal = rec.kind == 'vocal' || rec.kind == 'recording';
      double pan = 0;
      if (!vocal) {
        pan = (side++ % 2 == 0) ? -0.35 : 0.35;
      } else {
        g *= 1.15; // keep vocals slightly forward
      }
      plan[t.id] = [g, pan];
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Mixing suggestions'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Level-matches every track to a common loudness, centres vocals and spreads instruments. '
                'Your recordings are not changed; you can undo.\n'),
            for (final t in tracks)
              Text('• ${t.name}: volume ${(t.gain * 100).round()}% → ${(plan[t.id]![0] * 100).round()}%, '
                  'pan ${plan[t.id]![1] == 0 ? 'centre' : plan[t.id]![1] < 0 ? 'left' : 'right'}'),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Accept')),
        ],
      ),
    );
    if (ok == true) {
      undoSnap = jsonEncode(p.toJson());
      for (final t in tracks) {
        t.gain = plan[t.id]![0];
        t.pan = plan[t.id]![1];
      }
      _changed();
    }
  }

  void _undoMix() {
    if (undoSnap == null) return;
    final old = Project.fromJson(jsonDecode(undoSnap!) as Map<String, dynamic>);
    for (final t in p.tracks) {
      final o = old.tracks.where((x) => x.id == t.id);
      if (o.isNotEmpty) {
        t.gain = o.first.gain;
        t.pan = o.first.pan;
      }
    }
    undoSnap = null;
    _changed();
  }

  Widget _track(TrackModel t) {
    final rec = Store.I.recById(t.recId);
    final accent = accentOf(context);
    final total = rec?.dur ?? 0;
    final peaks = rec == null ? null : _peaks.putIfAbsent(rec.id, () => peaksOf(Store.I.pathOf(rec), 90));
    final end = (t.trimEnd <= 0 || t.trimEnd > total) ? total : t.trimEnd;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: InkWell(
                onTap: () async {
                  final n = await askText(context, 'Track name', initial: t.name);
                  if (n != null && n.isNotEmpty) {
                    t.name = n;
                    _changed();
                  }
                },
                child: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
              ),
            ),
            IconButton(
              tooltip: 'Mute',
              onPressed: () {
                t.mute = !t.mute;
                _changed();
              },
              icon: Icon(t.mute ? Icons.volume_off : Icons.volume_up, color: t.mute ? Colors.redAccent : null),
            ),
            IconButton(
              tooltip: 'Solo',
              onPressed: () {
                t.solo = !t.solo;
                _changed();
              },
              icon: Icon(Icons.headphones, color: t.solo ? Colors.amber : null),
            ),
            IconButton(
              tooltip: 'Remove track',
              onPressed: () async {
                if (await confirm(context, 'Remove track?', 'The recording stays in My Music.')) {
                  p.tracks.remove(t);
                  _changed();
                }
              },
              icon: const Icon(Icons.delete_outline),
            ),
          ]),
          if (peaks != null)
            SizedBox(
              height: 44,
              child: FutureBuilder<List<double>>(
                future: peaks,
                builder: (_, s) => s.hasData
                    ? CustomPaint(size: const Size(double.infinity, 44), painter: WavePainter(s.data!, accent.withAlpha(180)))
                    : const SizedBox(),
              ),
            ),
          _slider('Volume', t.gain, 0, 1.5, (v) => t.gain = v, '${(t.gain * 100).round()}%'),
          _slider('Pan', t.pan, -1, 1, (v) => t.pan = v, t.pan.abs() < .05 ? 'C' : (t.pan < 0 ? 'L${(-t.pan * 100).round()}' : 'R${(t.pan * 100).round()}')),
          _slider('Start', t.offset, 0, 60, (v) => t.offset = double.parse(v.toStringAsFixed(2)), '${t.offset.toStringAsFixed(1)}s'),
          if (total > 0.2)
            Row(children: [
              const SizedBox(width: 60, child: Text('Trim', style: TextStyle(fontSize: 12))),
              Expanded(
                child: RangeSlider(
                  values: RangeValues(t.trimStart.clamp(0, total).toDouble(), end.clamp(0, total).toDouble()),
                  min: 0,
                  max: total,
                  onChanged: (v) {
                    t.trimStart = v.start;
                    t.trimEnd = v.end >= total - 0.02 ? 0 : v.end;
                    setState(() => dirty = true);
                  },
                  onChangeEnd: (_) => _changed(),
                ),
              ),
              SizedBox(width: 70, child: Text('${t.trimStart.toStringAsFixed(1)}–${end.toStringAsFixed(1)}s', style: const TextStyle(fontSize: 11))),
            ]),
          Row(children: [
            const SizedBox(width: 60, child: Text('Effect', style: TextStyle(fontSize: 12))),
            DropdownButton<String>(
              value: t.fx,
              underline: const SizedBox(),
              items: [for (final e in kFxNames.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (v) {
                t.fx = v!;
                _changed();
              },
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _slider(String label, double v, double min, double max, void Function(double) set, String shown) {
    return Row(children: [
      SizedBox(width: 60, child: Text(label, style: const TextStyle(fontSize: 12))),
      Expanded(
        child: Slider(
          value: v.clamp(min, max).toDouble(),
          min: min,
          max: max,
          onChanged: (x) {
            set(x);
            setState(() => dirty = true);
          },
          onChangeEnd: (_) => _changed(),
        ),
      ),
      SizedBox(width: 48, child: Text(shown, style: const TextStyle(fontSize: 11))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final progress = dur.inMilliseconds > 0 ? pos.inMilliseconds / dur.inMilliseconds : 0.0;
    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: () async {
            final n = await askText(context, 'Project name', initial: p.name);
            if (n != null && n.isNotEmpty) {
              p.name = n;
              _changed();
            }
          },
          child: Text(p.name),
        ),
        actions: [
          IconButton(
              tooltip: 'Save project',
              onPressed: () {
                Store.I.save();
                snack(context, 'Project saved');
              },
              icon: const Icon(Icons.save_outlined)),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'auto') _autoMix();
              if (v == 'undo') _undoMix();
              if (v == 'export') _export();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'auto', child: Text('Auto-mix assistant')),
              if (undoSnap != null) const PopupMenuItem(value: 'undo', child: Text('Undo auto-mix')),
              const PopupMenuItem(value: 'export', child: Text('Export song (WAV)')),
            ],
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: GlassCard(
            child: Column(children: [
              Row(children: [
                IconButton.filled(onPressed: _play, iconSize: 32, icon: Icon(playing ? Icons.stop : Icons.play_arrow)),
                const SizedBox(width: 8),
                Expanded(child: LinearProgressIndicator(value: progress.clamp(0.0, 1.0).toDouble())),
                const SizedBox(width: 8),
                Text('${fmtDur(pos.inSeconds.toDouble())} / ${fmtDur(dur.inSeconds.toDouble())}', style: const TextStyle(fontSize: 12)),
                IconButton(
                  tooltip: 'Loop',
                  onPressed: () {
                    p.loop = !p.loop;
                    player.setReleaseMode(p.loop ? ReleaseMode.loop : ReleaseMode.release);
                    Store.I.save();
                    setState(() {});
                  },
                  icon: Icon(Icons.loop, color: p.loop ? glowOf(context) : null),
                ),
              ]),
              Row(children: [
                const Icon(Icons.volume_up, size: 18),
                Expanded(
                  child: Slider(
                    value: p.master.clamp(0.0, 1.0).toDouble(),
                    onChanged: (v) {
                      setState(() => p.master = v);
                      player.setVolume(v);
                    },
                    onChangeEnd: (_) => Store.I.save(),
                  ),
                ),
                const Text('Master', style: TextStyle(fontSize: 12)),
              ]),
            ]),
          ),
        ),
        Expanded(
          child: p.tracks.isEmpty
              ? const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('No tracks yet. Add a recording, or record a vocal over your backing.', textAlign: TextAlign.center)))
              : ListView(padding: const EdgeInsets.all(12), children: [for (final t in p.tracks) _track(t)]),
        ),
      ]),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Row(mainAxisSize: MainAxisSize.min, children: [
        FloatingActionButton.extended(
          heroTag: 'add',
          onPressed: _addFromLibrary,
          icon: const Icon(Icons.library_add),
          label: const Text('Add track'),
        ),
        const SizedBox(width: 10),
        FloatingActionButton.extended(
          heroTag: 'vox',
          onPressed: _recordVocal,
          icon: const Icon(Icons.mic),
          label: const Text('Record vocal'),
        ),
      ]),
    );
  }
}

class _VocalDialog extends StatefulWidget {
  final AudioRecorder rec;
  final RecordConfig cfg;
  final String path;
  final String? backing;
  const _VocalDialog({required this.rec, required this.cfg, required this.path, this.backing});
  @override
  State<_VocalDialog> createState() => _VocalDialogState();
}

class _VocalDialogState extends State<_VocalDialog> {
  bool recording = false;
  final sw = Stopwatch();
  Timer? t;
  final back = AudioPlayer();

  Future<void> _start() async {
    try {
      await widget.rec.start(widget.cfg, path: widget.path);
      if (widget.backing != null) await back.play(DeviceFileSource(widget.backing!));
      sw.start();
      t = Timer.periodic(const Duration(milliseconds: 250), (_) => setState(() {}));
      setState(() => recording = true);
    } catch (e) {
      if (mounted) snack(context, 'Could not start recording: $e');
    }
  }

  Future<void> _stop() async {
    t?.cancel();
    await back.stop();
    await widget.rec.stop();
    if (mounted) Navigator.pop(context, true);
  }

  @override
  void dispose() {
    t?.cancel();
    back.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Record vocal'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(widget.backing != null ? 'Your project plays while you record. Use headphones to avoid feedback.' : 'No backing tracks: recording only.'),
        const SizedBox(height: 16),
        Text(fmtDur(sw.elapsedMilliseconds / 1000.0), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
      ]),
      actions: [
        if (!recording) TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: recording ? Colors.red : null),
          onPressed: recording ? _stop : _start,
          icon: Icon(recording ? Icons.stop : Icons.fiber_manual_record),
          label: Text(recording ? 'Stop & add track' : 'Start'),
        ),
      ],
    );
  }
}
