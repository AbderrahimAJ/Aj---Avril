import 'dart:math' as math;
import 'dart:typed_data';
import 'wav.dart';

class NoteEvent {
  final double t;
  double dur;
  final int note; // midi note for pitched instruments, pad index for kits
  final double vel;
  NoteEvent(this.t, this.dur, this.note, this.vel);
  Map<String, dynamic> toJson() => {'t': t, 'd': dur, 'n': note, 'v': vel};
  factory NoteEvent.fromJson(Map<String, dynamic> j) => NoteEvent(
      (j['t'] as num).toDouble(), (j['d'] as num).toDouble(), j['n'] as int, (j['v'] as num).toDouble());
}

/// Additive timbre played from a wavetable with an ADSR envelope.
class Patch {
  final List<double> h; // harmonic amplitudes (index 0 = fundamental)
  final double a, d, s, r, vib, breath;
  final int octave;
  Patch(this.h, {this.a = .004, this.d = 1.0, this.s = 0, this.r = .25, this.vib = 0, this.breath = 0, this.octave = 0});
  Float32List? _table;
  static const int tableSize = 2048;
  Float32List get table => _table ??= _build();
  Float32List _build() {
    final t = Float32List(tableSize);
    double peak = 0;
    for (var i = 0; i < tableSize; i++) {
      double s = 0;
      for (var k = 0; k < h.length; k++) {
        s += h[k] * math.sin(2 * math.pi * (k + 1) * i / tableSize);
      }
      t[i] = s;
      if (s.abs() > peak) peak = s.abs();
    }
    if (peak == 0) peak = 1;
    for (var i = 0; i < tableSize; i++) {
      t[i] = t[i] / peak * 0.32;
    }
    return t;
  }
}

class Pad {
  final String label, sound;
  final double rate;
  final int gm;
  const Pad(this.label, this.sound, [this.rate = 1.0, this.gm = 36]);
}

class Instrument {
  final String id, name, emoji, category;
  final Patch? patch;
  final List<Pad>? pads;
  final int unlock;
  final bool arp;
  Instrument(this.id, this.name, this.emoji, this.category, {this.patch, this.pads, this.unlock = 1, this.arp = false});
  bool get isKit => pads != null;
}

final math.Random _rng = math.Random(11);

class Voice {
  final Patch p;
  final int midi;
  final double vel;
  late final double _inc, _attInc, _decCoef, _relCoef, _sus, _vibDepth, _vibInc;
  final Float32List _t;
  double _phase = 0, _vibPhase = 0, _level = 0;
  int _stage = 0; // 0 attack, 1 decay/sustain, 2 release
  bool done = false;

  Voice(this.p, this.midi, this.vel) : _t = p.table {
    final f = 440.0 * math.pow(2, (midi + 12 * p.octave - 69) / 12);
    _inc = f * Patch.tableSize / kSampleRate;
    _attInc = 1 / (math.max(p.a, 0.001) * kSampleRate);
    _decCoef = math.exp(-1 / (math.max(p.d, 0.01) * kSampleRate));
    _relCoef = math.exp(-1 / (math.max(p.r, 0.01) * kSampleRate));
    _sus = p.s;
    _vibDepth = p.vib * 0.000578;
    _vibInc = 2 * math.pi * 5.5 / kSampleRate;
  }

  bool get released => _stage >= 2;
  void release() {
    if (_stage < 2) _stage = 2;
  }

  double next() {
    if (done) return 0;
    switch (_stage) {
      case 0:
        _level += _attInc;
        if (_level >= 1) {
          _level = 1;
          _stage = 1;
        }
        break;
      case 1:
        _level = _sus + (_level - _sus) * _decCoef;
        if (_sus == 0 && _level < 0.0004) {
          done = true;
          return 0;
        }
        break;
      default:
        _level *= _relCoef;
        if (_level < 0.0004) {
          done = true;
          return 0;
        }
    }
    var inc = _inc;
    if (_vibDepth > 0) {
      _vibPhase += _vibInc;
      inc *= 1 + _vibDepth * math.sin(_vibPhase);
    }
    _phase += inc;
    while (_phase >= Patch.tableSize) {
      _phase -= Patch.tableSize;
    }
    final i0 = _phase.floor();
    final fr = _phase - i0;
    final i1 = (i0 + 1) & (Patch.tableSize - 1);
    var s = _t[i0] + (_t[i1] - _t[i0]) * fr;
    if (p.breath > 0) s += p.breath * (_rng.nextDouble() * 2 - 1) * 0.3;
    return s * _level * vel;
  }
}

class DrumVoice {
  final Float32List buf;
  final double rate, gain;
  double pos = 0;
  DrumVoice(this.buf, this.rate, this.gain);
  bool get done => pos >= buf.length - 1;
  double next() {
    if (done) return 0;
    final i = pos.floor();
    final f = pos - i;
    final v = buf[i] + (buf[i + 1] - buf[i]) * f;
    pos += rate;
    return v * gain;
  }
}

// ---------------------------------------------------------------- drums

final Map<String, Float32List> _drumCache = {};
Float32List drumSound(String id) => _drumCache.putIfAbsent(id, () => _genDrum(id));

Float32List _perc({
  double dur = .4, double f0 = 0, double f1 = 0, double fTau = .03, double tone = 1, double tTau = .12,
  double noise = 0, double nTau = .08, double hp = 0, double metal = 0, double mTau = .1, double drive = 1,
}) {
  final n = (dur * kSampleRate).round();
  final o = Float32List(n);
  final r = math.Random(7);
  double ph = 0, prev = 0, peak = 0;
  const mf = [263.0, 400.0, 421.0, 474.0, 587.0, 845.0];
  for (var i = 0; i < n; i++) {
    final t = i / kSampleRate;
    double s = 0;
    if (f0 > 0) {
      final f = f1 + (f0 - f1) * math.exp(-t / fTau);
      ph += 2 * math.pi * f / kSampleRate;
      s += tone * math.sin(ph) * math.exp(-t / tTau);
    }
    if (noise > 0) {
      var w = r.nextDouble() * 2 - 1;
      if (hp > 0) {
        final d = w - prev;
        prev = w;
        w = w * (1 - hp) + d * hp;
      }
      s += noise * w * math.exp(-t / nTau);
    }
    if (metal > 0) {
      double m = 0;
      for (final f in mf) {
        m += math.sin(2 * math.pi * f * 4 * t) >= 0 ? 1 : -1;
      }
      s += metal * 0.15 * m * math.exp(-t / mTau);
    }
    s *= drive;
    s = s / (1 + 0.5 * s.abs());
    o[i] = s;
    if (s.abs() > peak) peak = s.abs();
  }
  if (peak > 0) {
    for (var i = 0; i < n; i++) {
      o[i] = o[i] / peak * 0.9;
    }
  }
  return o;
}

Float32List _genDrum(String id) {
  switch (id) {
    case 'kick': return _perc(dur: .5, f0: 160, f1: 45, fTau: .035, tTau: .22, noise: .15, nTau: .004);
    case 'kick808': return _perc(dur: 1.0, f0: 120, f1: 38, fTau: .06, tTau: .7, drive: 1.3);
    case 'kick909': return _perc(dur: .6, f0: 200, f1: 50, fTau: .03, tTau: .3, noise: .3, nTau: .006, drive: 1.5);
    case 'snare': return _perc(dur: .35, f0: 190, f1: 170, fTau: .05, tone: .6, tTau: .08, noise: .9, nTau: .13, hp: .4);
    case 'snare808': return _perc(dur: .35, f0: 240, f1: 180, fTau: .05, tone: .8, tTau: .07, noise: .7, nTau: .11, hp: .3);
    case 'snare909': return _perc(dur: .4, f0: 220, f1: 180, fTau: .04, tone: .5, tTau: .08, noise: 1, nTau: .17, hp: .5, drive: 1.4);
    case 'hatC': return _perc(dur: .15, noise: 1, nTau: .03, hp: .9, metal: .5, mTau: .03);
    case 'hatO': return _perc(dur: .5, noise: 1, nTau: .22, hp: .9, metal: .5, mTau: .2);
    case 'crash': return _perc(dur: 1.6, noise: 1, nTau: .7, hp: .85, metal: .4, mTau: .6);
    case 'ride': return _perc(dur: 1.2, noise: .3, nTau: .3, hp: .9, metal: 1, mTau: .5);
    case 'tomH': return _perc(dur: .5, f0: 220, f1: 150, fTau: .06, tTau: .22);
    case 'tomM': return _perc(dur: .55, f0: 160, f1: 110, fTau: .06, tTau: .25);
    case 'tomL': return _perc(dur: .6, f0: 110, f1: 75, fTau: .06, tTau: .3);
    case 'rim': return _perc(dur: .1, f0: 800, f1: 600, fTau: .01, tTau: .015, noise: .5, nTau: .01, hp: .5);
    case 'clap': return _perc(dur: .3, noise: 1, nTau: .06, hp: .6);
    case 'cowbell': return _perc(dur: .5, f0: 587, f1: 587, tTau: .2, drive: 1.6);
    case 'tambourine': return _perc(dur: .5, noise: 1, nTau: .12, hp: .95, metal: .6, mTau: .12);
    case 'triangle': return _perc(dur: 1.5, f0: 2700, f1: 2700, tone: .6, tTau: .9, metal: .1, mTau: .5);
    case 'bongoH': return _perc(dur: .35, f0: 420, f1: 330, fTau: .03, tTau: .1, noise: .2, nTau: .01);
    case 'bongoL': return _perc(dur: .4, f0: 300, f1: 240, fTau: .03, tTau: .12, noise: .2, nTau: .01);
    case 'congaH': return _perc(dur: .5, f0: 330, f1: 270, fTau: .03, tTau: .18, noise: .15, nTau: .01);
    case 'congaL': return _perc(dur: .6, f0: 230, f1: 190, fTau: .03, tTau: .22, noise: .15, nTau: .01);
    case 'slap': return _perc(dur: .25, f0: 400, f1: 300, fTau: .01, tone: .3, tTau: .04, noise: .8, nTau: .05, hp: .5);
    case 'djembeBass': return _perc(dur: .8, f0: 130, f1: 90, fTau: .05, tTau: .3, noise: .1, nTau: .01);
    case 'djembeTone': return _perc(dur: .5, f0: 260, f1: 220, fTau: .03, tTau: .15, noise: .15, nTau: .01);
    case 'tablaNa': return _perc(dur: .4, f0: 360, f1: 340, fTau: .05, tTau: .12);
    case 'tablaTin': return _perc(dur: .6, f0: 520, f1: 520, tTau: .3);
    case 'tablaDha': return _perc(dur: .8, f0: 90, f1: 140, fTau: .12, tTau: .4);
    case 'cajonBass': return _perc(dur: .5, f0: 110, f1: 70, fTau: .04, tTau: .25, noise: .3, nTau: .02);
    default: return _perc(dur: .3, f0: 300, f1: 200);
  }
}

const _kitAcoustic = [
  Pad('Kick', 'kick', 1, 36), Pad('Snare', 'snare', 1, 38), Pad('Hi-hat', 'hatC', 1, 42), Pad('Open hat', 'hatO', 1, 46),
  Pad('Tom 1', 'tomH', 1, 50), Pad('Tom 2', 'tomM', 1, 47), Pad('Tom 3', 'tomL', 1, 45), Pad('Crash', 'crash', 1, 49),
  Pad('Ride', 'ride', 1, 51), Pad('Rim', 'rim', 1, 37), Pad('Clap', 'clap', 1, 39), Pad('Cowbell', 'cowbell', 1, 56),
];
const _kitE = [
  Pad('Kick', 'kick909', 1, 36), Pad('Snare', 'snare909', 1, 38), Pad('Hi-hat', 'hatC', 1.2, 42), Pad('Open hat', 'hatO', 1.2, 46),
  Pad('Clap', 'clap', 1, 39), Pad('Tom 1', 'tomH', 1.1, 50), Pad('Tom 2', 'tomM', 1.1, 47), Pad('Tom 3', 'tomL', 1.1, 45),
  Pad('Rim', 'rim', 1, 37), Pad('Cowbell', 'cowbell', 1, 56), Pad('Crash', 'crash', 1, 49), Pad('Kick 808', 'kick808', 1, 35),
];
const _kit808 = [
  Pad('Kick', 'kick808', 1, 36), Pad('Snare', 'snare808', 1, 38), Pad('Hi-hat', 'hatC', 1, 42), Pad('Open hat', 'hatO', 1, 46),
  Pad('Clap', 'clap', 1, 39), Pad('Tom H', 'tomH', 1, 50), Pad('Tom M', 'tomM', 1, 47), Pad('Tom L', 'tomL', 1, 45),
  Pad('Rim', 'rim', 1, 37), Pad('Cowbell', 'cowbell', 1, 56), Pad('Long kick', 'kick808', .7, 35), Pad('Sub kick', 'kick808', .5, 35),
];
const _kit909 = [
  Pad('Kick', 'kick909', 1, 36), Pad('Snare', 'snare909', 1, 38), Pad('Hi-hat', 'hatC', 1.3, 42), Pad('Open hat', 'hatO', 1.3, 46),
  Pad('Clap', 'clap', 1.1, 39), Pad('Tom H', 'tomH', 1.2, 50), Pad('Tom M', 'tomM', 1.2, 47), Pad('Tom L', 'tomL', 1.2, 45),
  Pad('Rim', 'rim', 1.2, 37), Pad('Crash', 'crash', 1, 49), Pad('Ride', 'ride', 1, 51), Pad('Punch', 'kick909', .8, 35),
];
const _kitBongo = [
  Pad('High', 'bongoH', 1, 60), Pad('Low', 'bongoL', 1, 61), Pad('High 2', 'bongoH', 1.15, 60), Pad('Low 2', 'bongoL', 1.15, 61),
  Pad('Slap H', 'slap', 1.2, 60), Pad('Slap L', 'slap', 1, 61),
];
const _kitConga = [
  Pad('High', 'congaH', 1, 62), Pad('Low', 'congaL', 1, 63), Pad('Mid', 'congaH', .85, 64), Pad('Open', 'congaL', 1.2, 63),
  Pad('Slap', 'slap', 1, 62), Pad('Bass', 'congaL', .7, 64),
];
const _kitDjembe = [
  Pad('Bass', 'djembeBass', 1, 36), Pad('Tone', 'djembeTone', 1, 62), Pad('Tone 2', 'djembeTone', 1.2, 63), Pad('Slap', 'slap', 1, 38),
  Pad('Bass 2', 'djembeBass', .8, 35), Pad('Slap 2', 'slap', 1.3, 37),
];
const _kitTabla = [
  Pad('Na', 'tablaNa', 1, 60), Pad('Tin', 'tablaTin', 1, 61), Pad('Dha (bayan)', 'tablaDha', 1, 62), Pad('Te', 'tablaNa', 1.4, 63),
  Pad('Ge', 'tablaDha', .8, 64), Pad('Tun', 'tablaTin', .75, 65),
];
const _kitCajon = [
  Pad('Bass', 'cajonBass', 1, 36), Pad('Slap', 'slap', 1, 38), Pad('Bass 2', 'cajonBass', .85, 35), Pad('Edge', 'rim', 1, 37),
  Pad('Slap 2', 'slap', 1.3, 39), Pad('Tap', 'tomH', 1.3, 50),
];
const _kitTambo = [
  Pad('Shake', 'tambourine', 1, 54), Pad('Hit', 'tambourine', 1.25, 54), Pad('Soft', 'tambourine', .8, 54), Pad('Jingle', 'tambourine', 1.5, 54),
];
const _kitTri = [
  Pad('Ring', 'triangle', 1, 81), Pad('High', 'triangle', 1.3, 81), Pad('Low', 'triangle', .8, 81), Pad('Mute', 'rim', 2, 80),
];

// ------------------------------------------------------------- catalog

const List<String> kCategories = ['Keyboards', 'Strings', 'Percussion', 'Wind', 'Brass', 'Electronic'];
final List<Instrument> kInstruments = _buildCatalog();
Instrument instrumentById(String id) =>
    kInstruments.firstWhere((i) => i.id == id, orElse: () => kInstruments.first);

List<Instrument> _buildCatalog() {
  final l = <Instrument>[];
  void t(String id, String name, String emoji, String cat, List<double> h,
      {double a = .004, double d = 1.0, double s = 0, double r = .25, double vib = 0, double breath = 0, int oct = 0, int unlock = 1, bool arp = false}) {
    l.add(Instrument(id, name, emoji, cat,
        patch: Patch(h, a: a, d: d, s: s, r: r, vib: vib, breath: breath, octave: oct), unlock: unlock, arp: arp));
  }

  void k(String id, String name, String emoji, String cat, List<Pad> pads, {int unlock = 1}) {
    l.add(Instrument(id, name, emoji, cat, pads: pads, unlock: unlock));
  }

  const K = 'Keyboards', S = 'Strings', P = 'Percussion', W = 'Wind', B = 'Brass', E = 'Electronic';
  // Keyboards
  t('grand_piano', 'Grand piano', '🎹', K, [1, .55, .35, .22, .14, .09, .06, .04], d: 1.8, r: .3);
  t('upright_piano', 'Upright piano', '🎹', K, [1, .7, .45, .3, .2, .12, .08], d: 1.1, r: .2);
  t('electric_piano', 'Electric piano', '🎹', K, [1, .1, .4, 0, .12, 0, .05], d: 1.5, r: .3);
  t('organ', 'Organ', '🎹', K, [1, .9, .7, .55, .4, .3, .2], a: .01, d: .1, s: 1, r: .06);
  t('synthesizer', 'Synthesizer', '🎛️', K, [1, .5, .33, .25, .2, .16, .14, .12], a: .01, d: .2, s: .7, r: .2);
  t('harpsichord', 'Harpsichord', '🎹', K, [1, .9, .8, .6, .5, .4, .3, .2, .15], a: .001, d: .6, r: .05);
  t('accordion', 'Accordion', '🪗', K, [1, .6, .8, .5, .6, .3, .3, .2], a: .03, d: .1, s: 1, r: .08, vib: 6);
  t('celesta', 'Celesta', '🔔', K, [1, .1, 0, .3, 0, 0, .15], d: 1.5, r: .3, oct: 1);
  // Strings
  t('acoustic_guitar', 'Acoustic guitar', '🎸', S, [1, .7, .5, .35, .25, .15, .1, .06], a: .002, d: .9);
  t('classical_guitar', 'Classical guitar', '🎸', S, [1, .5, .3, .15, .08], a: .002, d: 1.1);
  t('electric_guitar', 'Electric guitar', '🎸', S, [1, .8, .7, .6, .45, .3, .2, .1], a: .002, d: 1.6, s: .05);
  t('bass', 'Bass guitar', '🎸', S, [1, .5, .2, .1], d: .9, oct: -1);
  t('violin', 'Violin', '🎻', S, [1, .8, .6, .5, .45, .35, .3, .2, .15, .1], a: .08, d: .1, s: .85, r: .15, vib: 18);
  t('viola', 'Viola', '🎻', S, [1, .85, .6, .45, .35, .25, .2, .1], a: .09, d: .1, s: .85, r: .15, vib: 16, oct: -1);
  t('cello', 'Cello', '🎻', S, [1, .8, .55, .4, .3, .2, .12], a: .1, d: .1, s: .85, r: .2, vib: 14, oct: -1);
  t('double_bass', 'Double bass', '🎻', S, [1, .6, .3, .15, .08], a: .05, d: .8, s: .1, r: .2, oct: -2);
  t('harp', 'Harp', '🪉', S, [1, .4, .2, .1], d: 1.8, r: .3);
  t('banjo', 'Banjo', '🪕', S, [1, .6, .8, .5, .4, .3], d: .35);
  t('mandolin', 'Mandolin', '🪕', S, [1, .7, .5, .4, .3], d: .45, oct: 1);
  t('ukulele', 'Ukulele', '🎸', S, [1, .5, .2, .1], d: .5, oct: 1);
  t('oud', 'Oud', '🪕', S, [1, .7, .4, .3, .2, .1], d: .9, unlock: 2);
  t('sitar', 'Sitar', '🪕', S, [1, .9, .85, .8, .7, .6, .5, .4, .3], d: 1.4, unlock: 2);
  t('koto', 'Koto', '🪕', S, [1, .5, .35, .2, .1], d: 1.0, unlock: 2);
  t('shamisen', 'Shamisen', '🪕', S, [1, .8, .6, .5, .4, .3], d: .5, unlock: 2);
  t('erhu', 'Erhu', '🎻', S, [1, .7, .5, .4, .3, .2], a: .06, d: .1, s: .8, r: .15, vib: 25, unlock: 2);
  t('qanun', 'Qanun', '🪕', S, [1, .6, .4, .3, .2, .1], d: .8, unlock: 2);
  t('saz', 'Saz', '🪕', S, [1, .7, .5, .4, .3, .2], d: .7, unlock: 2);
  // Percussion (pitched)
  t('timpani', 'Timpani', '🥁', P, [1, .6, .3], d: 1.2, oct: -1, unlock: 2);
  t('xylophone', 'Xylophone', '🎼', P, [1, 0, .4, 0, 0, .15], d: .35, oct: 1);
  t('marimba', 'Marimba', '🎼', P, [1, 0, 0, .35], d: .7);
  t('vibraphone', 'Vibraphone', '🎼', P, [1, 0, 0, 0, .3], d: 2.2, r: .5, unlock: 2);
  t('glockenspiel', 'Glockenspiel', '🔔', P, [1, 0, 0, 0, 0, 0, .3], d: 1.2, oct: 2);
  t('steel_drum', 'Steel drum', '🥁', P, [1, .5, .1, .3], d: .9, unlock: 2);
  // Percussion (pads)
  k('drums', 'Acoustic drums', '🥁', P, _kitAcoustic);
  k('edrums', 'Electronic drums', '🥁', P, _kitE);
  k('bongo', 'Bongo', '🥁', P, _kitBongo);
  k('conga', 'Conga', '🥁', P, _kitConga);
  k('djembe', 'Djembe', '🥁', P, _kitDjembe);
  k('tabla', 'Tabla', '🥁', P, _kitTabla, unlock: 2);
  k('cajon', 'Cajón', '🥁', P, _kitCajon);
  k('tambourine', 'Tambourine', '🪘', P, _kitTambo);
  k('triangle', 'Triangle', '🔺', P, _kitTri);
  // Wind
  t('flute', 'Flute', '🎶', W, [1, .15, .05], a: .06, d: .1, s: .9, r: .1, breath: .06, vib: 10);
  t('piccolo', 'Piccolo', '🎶', W, [1, .15, .05], a: .04, d: .1, s: .9, r: .08, breath: .06, vib: 8, oct: 1);
  t('recorder', 'Recorder', '🎶', W, [1, .05, .2], a: .05, d: .1, s: .9, r: .08, breath: .05);
  t('clarinet', 'Clarinet', '🎶', W, [1, 0, .5, 0, .3, 0, .2, 0, .1], a: .05, d: .1, s: .9, r: .1, breath: .02);
  t('oboe', 'Oboe', '🎶', W, [1, .9, .7, .8, .5, .4, .3, .2, .15], a: .05, d: .1, s: .9, r: .1, vib: 8, unlock: 2);
  t('bassoon', 'Bassoon', '🎶', W, [1, .8, .6, .4, .3, .2], a: .07, d: .1, s: .9, r: .12, oct: -1, unlock: 2);
  t('saxophone', 'Saxophone', '🎷', W, [1, .8, .9, .6, .5, .4, .3, .2, .1], a: .04, d: .1, s: .9, r: .1, vib: 10, breath: .02);
  t('harmonica', 'Harmonica', '🎶', W, [1, .4, .6, .3, .4, .2, .2], a: .04, d: .1, s: 1, r: .08, unlock: 2);
  t('ney', 'Ney', '🎶', W, [1, .2, .1], a: .08, d: .1, s: .9, r: .12, breath: .12, vib: 14, unlock: 2);
  // Brass
  t('trumpet', 'Trumpet', '🎺', B, [1, .9, .8, .7, .55, .4, .3, .2, .1], a: .04, d: .1, s: .9, r: .1);
  t('trombone', 'Trombone', '🎺', B, [1, .8, .6, .45, .3, .2, .1], a: .06, d: .1, s: .9, r: .12, oct: -1);
  t('french_horn', 'French horn', '📯', B, [1, .6, .4, .3, .2], a: .07, d: .1, s: .9, r: .15);
  t('tuba', 'Tuba', '📯', B, [1, .5, .3, .15], a: .06, d: .1, s: .9, r: .12, oct: -2);
  t('flugelhorn', 'Flugelhorn', '🎺', B, [1, .7, .5, .3, .2, .1], a: .05, d: .1, s: .9, r: .12);
  // Electronic
  t('analog_synth', 'Analog synth', '🎛️', E, [1, .5, .33, .25, .2, .16, .14, .12, .1], a: .01, d: .3, s: .7, r: .2);
  t('digital_synth', 'Digital synth', '🎛️', E, [1, 0, .33, 0, .2, 0, .14, 0, .11], a: .005, d: .3, s: .75, r: .15);
  t('bass_synth', 'Bass synth', '🎛️', E, [1, .6, .4, .3, .2, .1], a: .005, d: .3, s: .8, r: .1, oct: -1);
  t('lead_synth', 'Lead synth', '🎛️', E, [1, .5, .33, .25, .2], a: .01, d: .2, s: .8, r: .2, vib: 8);
  t('ambient_pad', 'Ambient pad', '🌌', E, [1, .4, .2, .1], a: .6, d: .1, s: 1, r: 1.2, vib: 6);
  t('arpeggiator', 'Arpeggiator', '🎛️', E, [1, .5, .33, .25, .2], a: .004, d: .25, s: 0, r: .1, arp: true, unlock: 2);
  k('kit_808', '808 drums', '🎛️', E, _kit808, unlock: 2);
  k('kit_909', '909 drums', '🎛️', E, _kit909, unlock: 2);
  l.add(Instrument('kit_e', 'Drum machine', '🎛️', E, pads: _kitE));
  return l;
}

// ------------------------------------------------------------ rendering

void normalizeTo(Float32List x, double target) {
  double peak = 0;
  for (final v in x) {
    if (v.abs() > peak) peak = v.abs();
  }
  if (peak < 1e-6) return;
  final g = target / peak;
  for (var i = 0; i < x.length; i++) {
    x[i] *= g;
  }
}

/// Renders recorded/generated note events to mono audio.
Float32List renderEvents(Instrument ins, List<NoteEvent> events, {double tail = 2.0, double? length}) {
  double end = 0;
  for (final e in events) {
    end = math.max(end, e.t + e.dur);
  }
  final total = ((length ?? (end + tail)) * kSampleRate).ceil();
  final out = Float32List(math.max(total, 1));
  for (final e in events) {
    final start = (e.t * kSampleRate).round();
    if (start >= out.length) continue;
    if (ins.isKit) {
      final pad = ins.pads![e.note.clamp(0, ins.pads!.length - 1).toInt()];
      final dv = DrumVoice(drumSound(pad.sound), pad.rate, e.vel);
      var i = start;
      while (!dv.done && i < out.length) {
        out[i++] += dv.next();
      }
    } else {
      final v = Voice(ins.patch!, e.note, e.vel);
      final off = start + (e.dur * kSampleRate).round();
      var i = start;
      while (i < out.length && !v.done) {
        if (i == off) v.release();
        out[i++] += v.next();
      }
    }
  }
  normalizeTo(out, 0.85);
  return out;
}
