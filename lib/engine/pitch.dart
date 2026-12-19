import 'dart:math' as math;
import 'dart:typed_data';
import 'wav.dart';

const List<String> kNoteNames = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];

String noteName(int midi, {bool octave = true}) =>
    kNoteNames[midi % 12] + (octave ? '${midi ~/ 12 - 1}' : '');

double midiOf(double hz) => 69 + 12 * (math.log(hz / 440) / math.ln2);
double hzOf(num midi) => 440.0 * math.pow(2, (midi - 69) / 12);

/// YIN-style pitch detector. Returns null for silence / no clear pitch.
double? detectPitch(Float32List x, {int sr = kSampleRate, double minHz = 70, double maxHz = 1000}) {
  double e = 0;
  for (final v in x) {
    e += v * v;
  }
  if (math.sqrt(e / x.length) < 0.01) return null;
  final tauMin = (sr / maxHz).floor();
  final tauMax = math.min((sr / minHz).ceil(), x.length ~/ 2);
  final n = x.length - tauMax;
  final c = Float32List(tauMax + 1);
  c[0] = 1;
  double run = 0;
  for (var tau = 1; tau <= tauMax; tau++) {
    double sum = 0;
    for (var j = 0; j < n; j++) {
      final d = x[j] - x[j + tau];
      sum += d * d;
    }
    run += sum;
    c[tau] = run == 0 ? 1 : sum * tau / run;
  }
  var found = -1;
  for (var t = math.max(tauMin, 2); t < tauMax; t++) {
    if (c[t] < 0.15) {
      while (t + 1 < tauMax && c[t + 1] < c[t]) {
        t++;
      }
      found = t;
      break;
    }
  }
  if (found < 0) return null;
  double better = found.toDouble();
  if (found > 1 && found < tauMax) {
    final s0 = c[found - 1], s1 = c[found], s2 = c[found + 1];
    final den = 2 * (2 * s1 - s2 - s0);
    if (den != 0) better = found + (s2 - s0) / den;
  }
  return sr / better;
}

/// Converts little-endian PCM16 bytes into floats (safe for odd offsets).
Float32List pcm16ToFloat(Uint8List b) {
  final n = b.length ~/ 2;
  final bd = ByteData.sublistView(b);
  final o = Float32List(n);
  for (var i = 0; i < n; i++) {
    o[i] = bd.getInt16(i * 2, Endian.little) / 32768.0;
  }
  return o;
}
