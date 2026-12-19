import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/store.dart';
import '../engine/live.dart';
import '../engine/pitch.dart';
import '../engine/synth.dart';
import '../engine/theory.dart';
import 'common.dart';
import 'editor_page.dart';

class ChordsPage extends StatefulWidget {
  const ChordsPage({super.key});
  @override
  State<ChordsPage> createState() => _ChordsPageState();
}

class _ChordsPageState extends State<ChordsPage> {
  int key = 0, bpm = 100, bars = 8, seed = 1;
  String type = 'maj', progName = kProgressions.keys.first, genre = 'Pop';
  bool randomProg = false;
  List<ChordStep> get prog => randomProg ? randomProgression(seed) : kProgressions[progName]!;

  @override
  void initState() {
    super.initState();
    LiveEngine.I.init();
  }

  void _play(List<int> notes) {
    final patch = instrumentById('grand_piano').patch!;
    for (final n in notes) {
      LiveEngine.I.noteOn(patch, n, .7);
    }
    Future.delayed(const Duration(milliseconds: 1400), () {
      for (final n in notes) {
        LiveEngine.I.noteOff(n);
      }
    });
  }

  Future<void> _playProgression() async {
    for (final s in prog) {
      if (!mounted) return;
      _play(chordNotes((key + s.pc) % 12, s.type));
      await Future.delayed(Duration(milliseconds: (60000 / bpm * 4).round().clamp(800, 3000).toInt()));
    }
  }

  Future<void> _send({required bool band}) async {
    final b = await withBusy(context, band ? 'Generating backing band…' : 'Rendering chords…', () async {
      final out = await generateBacking(
          keyPc: key, prog: prog, bars: bars, bpm: bpm, genre: genre, seed: seed, chordsOnly: !band);
      final base = '${kNoteNames[key]} ${band ? genre : 'chords'}';
      final proj = Store.I.newProject('$base ${Store.I.projects.length + 1}');
      Store.I.addTrack(proj, Store.I.addSamples(out.chords, '$base – chords', kind: 'ai'));
      if (band) {
        Store.I.addTrack(proj, Store.I.addSamples(out.bass, '$base – bass', kind: 'ai'));
        Store.I.addTrack(proj, Store.I.addSamples(out.drums, '$base – drums', kind: 'ai'));
      }
      return proj;
    });
    if (b == null || !mounted) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => EditorPage(b)));
  }

  @override
  Widget build(BuildContext context) {
    final name = chordName(key, type);
    final notes = chordNotes(key, type);
    final fav = Store.I.settings.favChords.contains(name);
    return Scaffold(
      appBar: AppBar(title: const Text('Chords & backing')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<int>(
              initialValue: key,
              decoration: const InputDecoration(labelText: 'Key / root', border: OutlineInputBorder()),
              items: [for (var i = 0; i < 12; i++) DropdownMenuItem(value: i, child: Text(kNoteNames[i]))],
              onChanged: (v) => setState(() => key = v!),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonFormField<String>(
              initialValue: type,
              decoration: const InputDecoration(labelText: 'Chord type', border: OutlineInputBorder()),
              items: [for (final t in kChordTypes.keys) DropdownMenuItem(value: t, child: Text(t))],
              onChanged: (v) => setState(() => type = v!),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        GlassCard(
          child: Column(children: [
            Text(name, style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800)),
            Text(notes.map((n) => noteName(n, octave: false)).join('  '), style: const TextStyle(fontSize: 18, color: Colors.white70)),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              FilledButton.icon(onPressed: () => _play(notes), icon: const Icon(Icons.play_arrow), label: const Text('Listen')),
              const SizedBox(width: 10),
              IconButton(
                onPressed: () {
                  final f = Store.I.settings.favChords;
                  fav ? f.remove(name) : f.add(name);
                  Store.I.save();
                  setState(() {});
                },
                icon: Icon(fav ? Icons.favorite : Icons.favorite_border, color: fav ? Colors.pinkAccent : null),
              ),
            ]),
          ]),
        ),
        if (Store.I.settings.favChords.isNotEmpty) ...[
          const Heading('Favorite chords'),
          Wrap(spacing: 8, children: [
            for (final f in Store.I.settings.favChords)
              ActionChip(
                label: Text(f),
                onPressed: () {
                  // find the chord by name to listen
                  for (var pc = 0; pc < 12; pc++) {
                    for (final t in kChordTypes.keys) {
                      if (chordName(pc, t) == f) {
                        _play(chordNotes(pc, t));
                        return;
                      }
                    }
                  }
                },
              ),
          ]),
        ],
        const Heading('Progression & backing band'),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Random progression'), value: randomProg, onChanged: (v) => setState(() => randomProg = v)),
        if (!randomProg)
          DropdownButtonFormField<String>(
            initialValue: progName,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Progression', border: OutlineInputBorder()),
            items: [for (final k in kProgressions.keys) DropdownMenuItem(value: k, child: Text(k))],
            onChanged: (v) => setState(() => progName = v!),
          ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, children: [for (final s in prog) Chip(label: Text(chordName((key + s.pc) % 12, s.type)))]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              initialValue: genre,
              decoration: const InputDecoration(labelText: 'Style', border: OutlineInputBorder()),
              items: [for (final g in kGenres) DropdownMenuItem(value: g, child: Text(g))],
              onChanged: (v) => setState(() => genre = v!),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonFormField<int>(
              initialValue: bars,
              decoration: const InputDecoration(labelText: 'Bars', border: OutlineInputBorder()),
              items: [for (final b in [4, 8, 16]) DropdownMenuItem(value: b, child: Text('$b'))],
              onChanged: (v) => setState(() => bars = v!),
            ),
          ),
        ]),
        Row(children: [
          const Text('Tempo'),
          Expanded(child: Slider(value: bpm.toDouble(), min: 60, max: 180, divisions: 120, label: '$bpm', onChanged: (v) => setState(() => bpm = v.round()))),
          Text('$bpm BPM'),
        ]),
        Wrap(spacing: 10, runSpacing: 8, children: [
          OutlinedButton.icon(onPressed: _playProgression, icon: const Icon(Icons.hearing), label: const Text('Listen to progression')),
          FilledButton.icon(onPressed: () => _send(band: false), icon: const Icon(Icons.send), label: const Text('Chords → editor')),
          FilledButton.icon(onPressed: () => _send(band: true), icon: const Icon(Icons.auto_awesome), label: const Text('Generate backing band')),
          OutlinedButton.icon(onPressed: () => setState(() => seed = math.Random().nextInt(100000)), icon: const Icon(Icons.casino), label: const Text('New variation')),
        ]),
        const SizedBox(height: 8),
        const Text('The backing band is built from music-theory rules (chords, bass, drums on separate tracks you can edit, replace or delete). It is not a neural "AI" model.',
            style: TextStyle(color: Colors.white54, fontSize: 12)),
      ]),
    );
  }
}
