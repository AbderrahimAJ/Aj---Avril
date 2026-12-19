import 'dart:async';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';
import 'synth.dart';
import 'wav.dart';

/// Real-time polyphonic output: voices are mixed in Dart and streamed to a
/// native low-latency PCM output (flutter_pcm_sound).
class LiveEngine {
  LiveEngine._();
  static final LiveEngine I = LiveEngine._();

  bool ready = false;
  bool fallback = false; // true on platforms without the PCM streaming plugin (e.g. Windows)
  String? error;
  double volume = .8;
  bool sustain = false;
  final List<Voice> _voices = [];
  final List<DrumVoice> _drums = [];
  final Set<int> _held = {};
  final Set<int> _sustained = {};
  final Map<int, AudioPlayer> _fbPlayers = {};
  final Map<int, Timer> _fbReleaseTimers = {};
  final Map<int, double> _fbGains = {};
  final Map<String, Uint8List> _fbCache = {};
  final List<AudioPlayer> _fbDrums = [];
  int _fbIdx = 0;

  Future<void> init() async {
    if (ready) return;
    try {
      await FlutterPcmSound.setup(sampleRate: kSampleRate, channelCount: 1);
      await FlutterPcmSound.setFeedThreshold(1536);
      FlutterPcmSound.setFeedCallback(_onFeed);
      FlutterPcmSound.start();
      ready = true;
    } catch (e) {
      // No native PCM stream here: fall back to playing pre-rendered notes (a bit more latency).
      fallback = true;
      ready = true;
      error = null;
    }
  }

  Uint8List _renderNote(Patch p, int midi) {
    final v = Voice(p, midi, 0.9);
    // Keep the note alive long enough for real-time key holds; key-up applies
    // the short release fade in the Windows AudioPlayers fallback.
    final n = (8.0 * kSampleRate).round();
    final off = (7.5 * kSampleRate).round();
    final out = Float32List(n);
    for (var i = 0; i < n && !v.done; i++) {
      if (i == off) v.release();
      out[i] = v.next();
    }
    return encodeWav(out);
  }

  Uint8List _renderDrum(String sound, double rate) {
    final d = DrumVoice(drumSound(sound), rate, 1.0);
    final out = <double>[];
    while (!d.done) {
      out.add(d.next());
    }
    return encodeWav(Float32List.fromList(out));
  }

  Future<void> _fbNoteOn(Patch p, int midi, double vel) async {
    final bytes = _fbCache.putIfAbsent('${identityHashCode(p)}_$midi', () => _renderNote(p, midi));
    final ap = _fbPlayers.putIfAbsent(midi, () => AudioPlayer());
    _fbReleaseTimers.remove(midi)?.cancel();
    final gain = (volume * vel * 1.2).clamp(0.0, 1.0).toDouble();
    _fbGains[midi] = gain;
    await ap.setVolume(gain);
    await ap.play(BytesSource(bytes));
  }

  void _fbDrum(String sound, double rate, double vel) {
    final bytes = _fbCache.putIfAbsent('d_${sound}_$rate', () => _renderDrum(sound, rate));
    if (_fbDrums.length < 8) _fbDrums.add(AudioPlayer());
    final ap = _fbDrums[_fbIdx++ % _fbDrums.length];
    ap.setVolume((volume * vel).clamp(0.0, 1.0).toDouble());
    ap.play(BytesSource(bytes));
  }

  void noteOn(Patch p, int midi, [double vel = .85]) {
    _held.add(midi);
    if (fallback) {
      unawaited(_fbNoteOn(p, midi, vel));
      return;
    }
    _sustained.remove(midi);
    for (final v in _voices) {
      if (v.midi == midi && !v.released) v.release();
    }
    _voices.add(Voice(p, midi, vel));
    if (_voices.length > 40) _voices.removeAt(0);
  }

  void noteOff(int midi) {
    _held.remove(midi);
    if (sustain) {
      _sustained.add(midi);
      return;
    }
    _releaseNote(midi);
  }

  void _releaseNote(int midi) {
    if (fallback) {
      final ap = _fbPlayers[midi];
      if (ap == null) return;
      _fbReleaseTimers.remove(midi)?.cancel();
      final startGain = _fbGains[midi] ?? (volume * .85).clamp(0.0, 1.0).toDouble();
      var step = 0;
      // AudioPlayers has no live per-voice ADSR on Windows. Fade the voice
      // smoothly instead of stopping the WAV abruptly on key-up.
      _fbReleaseTimers[midi] = Timer.periodic(const Duration(milliseconds: 20), (timer) async {
        step++;
        final gain = (startGain * (1 - step / 18).clamp(0.0, 1.0)).toDouble();
        _fbGains[midi] = gain;
        await ap.setVolume(gain);
        if (step >= 18) {
          timer.cancel();
          _fbReleaseTimers.remove(midi);
          _fbGains.remove(midi);
          await ap.stop();
        }
      });
      return;
    }
    for (final v in _voices) {
      if (v.midi == midi) v.release();
    }
  }

  void setSustain(bool on) {
    sustain = on;
    if (!on) {
      for (final m in _sustained.toList()) {
        if (!_held.contains(m)) _releaseNote(m);
      }
      _sustained.clear();
    }
  }

  void hit(Instrument ins, int padIndex, [double vel = .9]) {
    final pad = ins.pads![padIndex];
    if (fallback) {
      _fbDrum(pad.sound, pad.rate, vel);
      return;
    }
    _drums.add(DrumVoice(drumSound(pad.sound), pad.rate, vel));
    if (_drums.length > 24) _drums.removeAt(0);
  }

  void hitSound(String sound, [double vel = .9, double rate = 1]) {
    if (fallback) {
      _fbDrum(sound, rate, vel);
      return;
    }
    _drums.add(DrumVoice(drumSound(sound), rate, vel));
    if (_drums.length > 24) _drums.removeAt(0);
  }

  void stopAll() {
    for (final timer in _fbReleaseTimers.values) {
      timer.cancel();
    }
    _fbReleaseTimers.clear();
    _fbGains.clear();
    for (final p in _fbPlayers.values) {
      p.stop();
    }
    _voices.clear();
    _drums.clear();
    _held.clear();
    _sustained.clear();
  }

  void _onFeed(int remaining) {
    const n = 1024;
    final out = Int16List(n);
    for (var i = 0; i < n; i++) {
      double m = 0;
      for (final v in _voices) {
        m += v.next();
      }
      for (final d in _drums) {
        m += d.next();
      }
      m *= volume;
      m = m / (1 + 0.6 * m.abs());
      out[i] = (m * 30000).round().clamp(-32768, 32767).toInt();
    }
    _voices.removeWhere((v) => v.done);
    _drums.removeWhere((d) => d.done);
    FlutterPcmSound.feed(PcmArrayInt16.fromList(out));
  }
}

/// Plays library files (one at a time) for My Music / Studio previews.
class FilePlayer {
  FilePlayer._() {
    ap.onPlayerComplete.listen((_) => playing.value = null);
  }
  static final FilePlayer I = FilePlayer._();
  final AudioPlayer ap = AudioPlayer();
  final ValueNotifier<String?> playing = ValueNotifier(null);

  Future<void> toggle(String path) async {
    if (playing.value == path) {
      await stop();
      return;
    }
    await ap.setReleaseMode(ReleaseMode.release);
    await ap.play(DeviceFileSource(path));
    playing.value = path;
  }

  Future<void> stop() async {
    await ap.stop();
    playing.value = null;
  }
}
