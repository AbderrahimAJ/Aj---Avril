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
  String? error;
  double volume = .8;
  bool sustain = false;
  final List<Voice> _voices = [];
  final List<DrumVoice> _drums = [];
  final Set<int> _held = {};
  final Set<int> _sustained = {};

  Future<void> init() async {
    if (ready) return;
    try {
      await FlutterPcmSound.setup(sampleRate: kSampleRate, channelCount: 1);
      await FlutterPcmSound.setFeedThreshold(1536);
      FlutterPcmSound.setFeedCallback(_onFeed);
      FlutterPcmSound.start();
      ready = true;
    } catch (e) {
      error = '$e';
    }
  }

  void noteOn(Patch p, int midi, [double vel = .85]) {
    _held.add(midi);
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
    _drums.add(DrumVoice(drumSound(pad.sound), pad.rate, vel));
    if (_drums.length > 24) _drums.removeAt(0);
  }

  void hitSound(String sound, [double vel = .9, double rate = 1]) {
    _drums.add(DrumVoice(drumSound(sound), rate, vel));
    if (_drums.length > 24) _drums.removeAt(0);
  }

  void stopAll() {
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
