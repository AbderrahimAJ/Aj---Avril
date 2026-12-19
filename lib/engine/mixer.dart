import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'effects.dart';
import 'wav.dart';

/// Track description that can safely be sent to a background isolate.
/// Keys: path, offset, gain, pan, trimStart, trimEnd, fx
typedef TrackSpec = Map<String, dynamic>;

/// Mixes tracks to a stereo WAV file in a background isolate. Returns the path.
Future<String> renderMix(List<TrackSpec> specs, double master, String outPath) =>
    Isolate.run(() => _mixSync(specs, master, outPath));

String _mixSync(List<TrackSpec> specs, double master, String outPath) {
  final segs = <Float32List>[];
  final starts = <int>[];
  final pans = <double>[];
  final gains = <double>[];
  var total = 1;
  for (final s in specs) {
    var x = readWavMonoSync(s['path'] as String);
    final ts = ((s['trimStart'] as num) * kSampleRate).round().clamp(0, x.length).toInt();
    var te = ((s['trimEnd'] as num) * kSampleRate).round();
    if (te <= 0 || te > x.length) te = x.length;
    if (te > ts) {
      x = Float32List.sublistView(x, ts, te);
    } else {
      x = Float32List(0);
    }
    final fx = s['fx'] as String;
    if (fx != 'none') x = applyFx(Float32List.fromList(x), fx);
    final st = ((s['offset'] as num) * kSampleRate).round().clamp(0, 1 << 30).toInt();
    segs.add(x);
    starts.add(st);
    pans.add((s['pan'] as num).toDouble());
    gains.add((s['gain'] as num).toDouble());
    total = math.max(total, st + x.length);
  }
  final out = Float32List(total * 2);
  for (var k = 0; k < segs.length; k++) {
    final x = segs[k];
    final p = pans[k].clamp(-1.0, 1.0);
    final gl = gains[k] * math.cos((p + 1) * math.pi / 4);
    final gr = gains[k] * math.sin((p + 1) * math.pi / 4);
    final st = starts[k];
    for (var i = 0; i < x.length; i++) {
      out[(st + i) * 2] += x[i] * gl;
      out[(st + i) * 2 + 1] += x[i] * gr;
    }
  }
  double peak = 0;
  for (var i = 0; i < out.length; i++) {
    out[i] *= master;
    if (out[i].abs() > peak) peak = out[i].abs();
  }
  if (peak > 0.98) {
    final g = 0.98 / peak;
    for (var i = 0; i < out.length; i++) {
      out[i] *= g;
    }
  }
  File(outPath).writeAsBytesSync(encodeWav(out, channels: 2));
  return outPath;
}

/// Returns [rms, peak] of a WAV file (computed in the background).
Future<List<double>> levelsOf(String path) => Isolate.run(() {
      final x = readWavMonoSync(path);
      double e = 0, pk = 0;
      for (final v in x) {
        e += v * v;
        if (v.abs() > pk) pk = v.abs();
      }
      return [x.isEmpty ? 0.0 : math.sqrt(e / x.length), pk];
    });

/// Coarse waveform for drawing.
Future<List<double>> peaksOf(String path, int buckets) => Isolate.run(() {
      final x = readWavMonoSync(path);
      final o = List<double>.filled(buckets, 0);
      if (x.isEmpty) return o;
      final step = x.length / buckets;
      for (var b = 0; b < buckets; b++) {
        final a = (b * step).floor();
        final z = math.min(x.length, ((b + 1) * step).ceil());
        double pk = 0;
        for (var i = a; i < z; i++) {
          if (x[i].abs() > pk) pk = x[i].abs();
        }
        o[b] = pk;
      }
      return o;
    });

Future<Float32List> sliceAsync(String path, double from, double to) => Isolate.run(() {
      final x = readWavMonoSync(path);
      final a = (from * kSampleRate).round().clamp(0, x.length).toInt();
      final b = (to * kSampleRate).round().clamp(a, x.length).toInt();
      return Float32List.fromList(Float32List.sublistView(x, a, b));
    });

Future<Float32List> readAsync(String path) => Isolate.run(() => readWavMonoSync(path));
