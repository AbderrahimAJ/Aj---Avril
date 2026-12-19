import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'pitch.dart';
import 'synth.dart';
import 'wav.dart';

const Map<String, List<int>> kChordTypes = {
  'maj': [0, 4, 7],
  'min': [0, 3, 7],
  '7': [0, 4, 7, 10],
  'maj7': [0, 4, 7, 11],
  'm7': [0, 3, 7, 10],
  'dim': [0, 3, 6],
  'dim7': [0, 3, 6, 9],
  'm7b5': [0, 3, 6, 10],
  'aug': [0, 4, 8],
  'sus2': [0, 2, 7],
  'sus4': [0, 5, 7],
  '6': [0, 4, 7, 9],
  'add9': [0, 4, 7, 14],
  '9': [0, 4, 7, 10, 14],
  'm9': [0, 3, 7, 10, 14],
  '11': [0, 4, 7, 10, 14, 17],
  '13': [0, 4, 7, 10, 14, 21],
};

String chordName(int pc, String type) {
  final r = kNoteNames[pc % 12];
  switch (type) {
    case 'maj': return r;
    case 'min': return '${r}m';
    default: return '$r$type';
  }
}

/// Notes for a chord voiced around middle C.
List<int> chordNotes(int pc, String type) {
  final root = 60 + ((pc + 6) % 12) - 6;
  return [for (final i in kChordTypes[type]!) root + i];
}

class ChordStep {
  final int pc; // root pitch class relative to key root (0..11)
  final String type;
  const ChordStep(this.pc, this.type);
}

const Map<String, List<ChordStep>> kProgressions = {
  'I-V-vi-IV (pop)': [ChordStep(0, 'maj'), ChordStep(7, 'maj'), ChordStep(9, 'min'), ChordStep(5, 'maj')],
  'I-vi-IV-V (50s)': [ChordStep(0, 'maj'), ChordStep(9, 'min'), ChordStep(5, 'maj'), ChordStep(7, 'maj')],
  'ii-V-I-vi (jazz)': [ChordStep(2, 'm7'), ChordStep(7, '7'), ChordStep(0, 'maj7'), ChordStep(9, 'm7')],
  'I-IV-V-IV (rock)': [ChordStep(0, 'maj'), ChordStep(5, 'maj'), ChordStep(7, 'maj'), ChordStep(5, 'maj')],
  'i-VI-III-VII (minor)': [ChordStep(0, 'min'), ChordStep(8, 'maj'), ChordStep(3, 'maj'), ChordStep(10, 'maj')],
  'i-iv-v-i (minor)': [ChordStep(0, 'min'), ChordStep(5, 'min'), ChordStep(7, 'min'), ChordStep(0, 'min')],
  '12-bar blues (short)': [ChordStep(0, '7'), ChordStep(5, '7'), ChordStep(0, '7'), ChordStep(7, '7')],
};

List<ChordStep> randomProgression(int seed) {
  final r = math.Random(seed);
  const pool = [
    ChordStep(0, 'maj'), ChordStep(2, 'min'), ChordStep(4, 'min'), ChordStep(5, 'maj'), ChordStep(7, 'maj'), ChordStep(9, 'min'),
  ];
  final out = <ChordStep>[const ChordStep(0, 'maj')];
  while (out.length < 4) {
    final c = pool[r.nextInt(pool.length)];
    if (c.pc != out.last.pc) out.add(c);
  }
  return out;
}

const List<String> kGenres = ['Pop', 'Rock', 'Lo-fi', 'Ballad'];

class Backing {
  final Float32List chords, bass, drums;
  Backing(this.chords, this.bass, this.drums);
}

/// Rule-based backing band generator (not machine learning). Runs in an isolate.
Future<Backing> generateBacking({
  required int keyPc, required List<ChordStep> prog, required int bars, required int bpm,
  required String genre, required int seed, bool chordsOnly = false,
}) =>
    Isolate.run(() => _gen(keyPc, prog, bars, bpm, genre, seed, chordsOnly));

Backing _gen(int key, List<ChordStep> prog, int bars, int bpm, String genre, int seed, bool chordsOnly) {
  final r = math.Random(seed);
  final spb = 60.0 / bpm; // seconds per beat
  final bar = spb * 4;
  final piano = instrumentById(genre == 'Lo-fi' ? 'electric_piano' : genre == 'Rock' ? 'electric_guitar' : 'grand_piano');
  final bassI = instrumentById(genre == 'Rock' ? 'bass' : 'bass_synth');
  final kit = instrumentById('drums');
  final ch = <NoteEvent>[], bs = <NoteEvent>[], dr = <NoteEvent>[];
  int pad(String sound) => kit.pads!.indexWhere((p) => p.sound == sound);
  for (var b = 0; b < bars; b++) {
    final c = prog[b % prog.length];
    final pc = (key + c.pc) % 12;
    final notes = chordNotes(pc, c.type);
    final t0 = b * bar;
    switch (genre) {
      case 'Ballad':
        for (var i = 0; i < notes.length; i++) {
          ch.add(NoteEvent(t0 + i * spb * .5, bar - i * spb * .5, notes[i], .6));
        }
        break;
      case 'Lo-fi':
        for (final n in notes) {
          ch.add(NoteEvent(t0, spb * 1.5, n, .55));
          ch.add(NoteEvent(t0 + spb * 2.5, spb * 1.2, n, .5));
        }
        break;
      case 'Rock':
        for (var q = 0; q < 8; q++) {
          for (final n in notes) {
            ch.add(NoteEvent(t0 + q * spb * .5, spb * .45, n, q.isEven ? .7 : .55));
          }
        }
        break;
      default:
        for (var q = 0; q < 4; q++) {
          for (final n in notes) {
            ch.add(NoteEvent(t0 + q * spb, spb * .9, n, q == 0 ? .7 : .55));
          }
        }
    }
    if (chordsOnly) continue;
    final root = 36 + pc;
    if (genre == 'Ballad') {
      bs.add(NoteEvent(t0, bar * .95, root, .8));
    } else if (genre == 'Lo-fi') {
      bs.add(NoteEvent(t0, spb * 1.4, root, .8));
      bs.add(NoteEvent(t0 + spb * 2.5, spb * 1.2, r.nextBool() ? root : root + 7, .7));
    } else {
      for (var q = 0; q < 8; q++) {
        bs.add(NoteEvent(t0 + q * spb * .5, spb * .45, (q == 5 && r.nextBool()) ? root + 7 : root, q.isEven ? .85 : .65));
      }
    }
    // drums: 16 steps per bar
    final step = bar / 16;
    for (var s = 0; s < 16; s++) {
      final t = t0 + s * step;
      switch (genre) {
        case 'Ballad':
          if (s == 0) dr.add(NoteEvent(t, .1, pad('kick'), .9));
          if (s == 8) dr.add(NoteEvent(t, .1, pad('rim'), .7));
          if (s % 4 == 0) dr.add(NoteEvent(t, .1, pad('hatC'), .35));
          break;
        case 'Lo-fi':
          final sw = (s.isOdd) ? step * .25 : 0.0;
          if (s == 0 || s == 10 || (s == 7 && r.nextBool())) dr.add(NoteEvent(t, .1, pad('kick'), .85));
          if (s == 4 || s == 12) dr.add(NoteEvent(t + sw, .1, pad('snare'), .6));
          if (s.isEven) dr.add(NoteEvent(t + sw, .1, pad('hatC'), .3 + r.nextDouble() * .15));
          break;
        case 'Rock':
          if (s == 0 || s == 8 || s == 10) dr.add(NoteEvent(t, .1, pad('kick'), .95));
          if (s == 4 || s == 12) dr.add(NoteEvent(t, .1, pad('snare'), .95));
          if (s.isEven) dr.add(NoteEvent(t, .1, pad('hatC'), s % 4 == 0 ? .7 : .5));
          break;
        default:
          if (s == 0 || s == 8) dr.add(NoteEvent(t, .1, pad('kick'), .9));
          if (s == 4 || s == 12) dr.add(NoteEvent(t, .1, pad('snare'), .85));
          if (s.isEven) dr.add(NoteEvent(t, .1, pad('hatC'), .5));
      }
    }
  }
  final len = bars * bar + 1.5;
  return Backing(
    renderEvents(piano, ch, length: len),
    chordsOnly ? Float32List(1) : renderEvents(bassI, bs, length: len),
    chordsOnly ? Float32List(1) : renderEvents(kit, dr, length: len),
  );
}

/// Scale helper for lessons.
List<int> scaleNotes(int root, List<int> steps) {
  final out = [root];
  for (final s in steps) {
    out.add(out.last + s);
  }
  return out;
}

const List<int> kMajorSteps = [2, 2, 1, 2, 2, 2, 1];
const List<int> kMinorSteps = [2, 1, 2, 2, 1, 2, 2];
const List<int> kHarmMinorSteps = [2, 1, 2, 2, 1, 3, 1];

Float32List silence(double sec) => Float32List((sec * kSampleRate).round());
