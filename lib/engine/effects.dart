import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'wav.dart';

const Map<String, String> kFxNames = {
  'none': 'None',
  'echo': 'Echo',
  'reverb': 'Reverb',
  'chorus': 'Chorus',
  'deep': 'Deep voice',
  'high': 'High voice',
  'robot': 'Robot voice',
  'radio': 'Radio',
  'distortion': 'Distortion',
};

Future<Float32List> fxAsync(Float32List x, String fx) => Isolate.run(() => applyFx(x, fx));

Float32List applyFx(Float32List x, String fx) {
  switch (fx) {
    case 'echo': return _echo(x);
    case 'reverb': return _reverb(x);
    case 'chorus': return _chorus(x);
    case 'deep': return pitchShift(x, -5);
    case 'high': return pitchShift(x, 5);
    case 'robot': return _robot(x);
    case 'radio': return _radio(x);
    case 'distortion': return _distortion(x);
    default: return x;
  }
}

Float32List _echo(Float32List x) {
  final d = (.34 * kSampleRate).round();
  final n = x.length + (2.2 * kSampleRate).round();
  final o = Float32List(n);
  for (var i = 0; i < n; i++) {
    final dry = i < x.length ? x[i] : 0.0;
    o[i] = dry + (i >= d ? o[i - d] * .45 : 0.0);
  }
  return o;
}

Float32List _reverb(Float32List x) {
  final n = x.length + (1.8 * kSampleRate).round();
  final out = Float32List(n);
  const delays = [1557, 1617, 1491, 1422, 1277, 1356];
  final bufs = [for (final d in delays) Float32List(d)];
  final idx = List<int>.filled(delays.length, 0);
  final damp = List<double>.filled(delays.length, 0);
  const fb = 0.84, d1 = 0.25;
  for (var i = 0; i < n; i++) {
    final s = (i < x.length ? x[i] : 0.0) * 0.03;
    double acc = 0;
    for (var c = 0; c < bufs.length; c++) {
      final b = bufs[c];
      final y = b[idx[c]];
      damp[c] = y * (1 - d1) + damp[c] * d1;
      b[idx[c]] = s + damp[c] * fb;
      idx[c] = (idx[c] + 1) % b.length;
      acc += y;
    }
    out[i] = acc;
  }
  for (final d in const [225, 556, 441]) {
    final b = Float32List(d);
    var k = 0;
    for (var i = 0; i < n; i++) {
      final bo = b[k];
      final v = out[i];
      out[i] = -v + bo;
      b[k] = v + bo * 0.5;
      k = (k + 1) % d;
    }
  }
  for (var i = 0; i < n; i++) {
    out[i] = out[i] * 3.0 + (i < x.length ? x[i] * 0.8 : 0.0);
  }
  return out;
}

double _readLin(Float32List x, double pos) {
  if (pos < 0) return 0;
  final i0 = pos.floor();
  if (i0 >= x.length) return 0;
  final f = pos - i0;
  final a = x[i0];
  final b = i0 + 1 < x.length ? x[i0 + 1] : a;
  return a + (b - a) * f;
}

Float32List _chorus(Float32List x) {
  final o = Float32List(x.length);
  const base = 0.020 * kSampleRate;
  for (var i = 0; i < x.length; i++) {
    final l1 = math.sin(2 * math.pi * .7 * i / kSampleRate);
    final l2 = math.sin(2 * math.pi * 1.1 * i / kSampleRate + 1);
    final t1 = _readLin(x, i - base * (1 + .3 * l1));
    final t2 = _readLin(x, i - base * 1.4 * (1 + .3 * l2));
    o[i] = x[i] * .6 + (t1 + t2) * .35;
  }
  return o;
}

/// Delay-line pitch shifter; keeps duration. Good for voice up to about +-7 semitones.
Float32List pitchShift(Float32List x, double semis) {
  final ratio = math.pow(2, semis / 12).toDouble();
  const w = 2048.0;
  final n = x.length;
  final o = Float32List(n);
  double ph = 0;
  final step = (1 - ratio) / w;
  double tap(int i, double p) {
    final pos = i - p * w;
    if (pos < 0) return 0;
    final g = .5 - .5 * math.cos(2 * math.pi * p);
    return _readLin(x, pos) * g;
  }

  for (var i = 0; i < n; i++) {
    ph += step;
    ph -= ph.floorToDouble();
    final ph2 = (ph + .5) % 1.0;
    o[i] = tap(i, ph) + tap(i, ph2);
  }
  return o;
}

Float32List _robot(Float32List x) {
  final o = Float32List(x.length);
  for (var i = 0; i < x.length; i++) {
    final m = math.sin(2 * math.pi * 70 * i / kSampleRate);
    o[i] = x[i] * m * 1.3 + x[i] * 0.2;
  }
  return o;
}

Float32List _radio(Float32List x) {
  var y = Float32List.fromList(x);
  final ah = math.exp(-2 * math.pi * 500 / kSampleRate);
  final al = math.exp(-2 * math.pi * 3200 / kSampleRate);
  for (var pass = 0; pass < 2; pass++) {
    double yp = 0, xp = 0;
    final h = Float32List(y.length);
    for (var i = 0; i < y.length; i++) {
      final v = ah * (yp + y[i] - xp);
      xp = y[i];
      yp = v;
      h[i] = v;
    }
    double l = 0;
    for (var i = 0; i < h.length; i++) {
      l += (1 - al) * (h[i] - l);
      h[i] = l;
    }
    y = h;
  }
  for (var i = 0; i < y.length; i++) {
    y[i] = _tanh(y[i] * 3) * .6;
  }
  return y;
}

Float32List _distortion(Float32List x) {
  final o = Float32List(x.length);
  for (var i = 0; i < x.length; i++) {
    o[i] = _tanh(x[i] * 8) * .5;
  }
  return o;
}

double _tanh(double v) {
  if (v > 20) return 1;
  if (v < -20) return -1;
  final e = math.exp(2 * v);
  return (e - 1) / (e + 1);
}
