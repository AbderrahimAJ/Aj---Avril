import 'dart:io';
import 'dart:typed_data';

const int kSampleRate = 44100;

/// Decodes a 16-bit PCM or 32-bit float WAV into mono samples at 44.1 kHz.
Float32List decodeWavMono(Uint8List b) {
  if (b.length < 44 || String.fromCharCodes(b.sublist(0, 4)) != 'RIFF') {
    throw const FormatException('Not a WAV file');
  }
  final bd = ByteData.sublistView(b);
  var pos = 12;
  var channels = 1, rate = kSampleRate, bits = 16, tag = 1;
  var dataStart = -1, dataLen = 0;
  while (pos + 8 <= b.length) {
    final id = String.fromCharCodes(b.sublist(pos, pos + 4));
    var size = bd.getUint32(pos + 4, Endian.little);
    final body = pos + 8;
    if (id == 'fmt ') {
      tag = bd.getUint16(body, Endian.little);
      channels = bd.getUint16(body + 2, Endian.little);
      rate = bd.getUint32(body + 4, Endian.little);
      bits = bd.getUint16(body + 14, Endian.little);
    } else if (id == 'data') {
      if (size == 0 || size > b.length - body) size = b.length - body;
      dataStart = body;
      dataLen = size;
      break;
    }
    pos = body + size + (size & 1);
  }
  if (dataStart < 0) throw const FormatException('WAV has no audio data');
  if (!((bits == 16) || (bits == 32 && tag == 3))) {
    throw const FormatException('Unsupported WAV format');
  }
  final bytesPer = bits ~/ 8;
  final frames = dataLen ~/ (bytesPer * channels);
  final out = Float32List(frames);
  for (var i = 0; i < frames; i++) {
    double acc = 0;
    for (var c = 0; c < channels; c++) {
      final o = dataStart + (i * channels + c) * bytesPer;
      acc += bits == 16
          ? bd.getInt16(o, Endian.little) / 32768.0
          : bd.getFloat32(o, Endian.little);
    }
    out[i] = acc / channels;
  }
  return rate == kSampleRate ? out : _resample(out, rate);
}

Float32List _resample(Float32List x, int from) {
  final ratio = from / kSampleRate;
  final n = (x.length / ratio).floor();
  final o = Float32List(n);
  for (var i = 0; i < n; i++) {
    final p = i * ratio;
    final i0 = p.floor();
    final f = p - i0;
    final a = x[i0];
    final b = i0 + 1 < x.length ? x[i0 + 1] : a;
    o[i] = a + (b - a) * f;
  }
  return o;
}

Float32List readWavMonoSync(String path) =>
    decodeWavMono(File(path).readAsBytesSync());

/// Duration in seconds of a mono 44.1 kHz 16-bit WAV written by this app.
double wavDurationSync(String path) {
  final len = File(path).lengthSync();
  return ((len - 44) / 2 / kSampleRate).clamp(0, 1e9).toDouble();
}

Uint8List encodeWav(Float32List s, {int channels = 1, int rate = kSampleRate}) {
  final n = s.length;
  final data = Uint8List(44 + n * 2);
  final bd = ByteData.sublistView(data);
  void tag(int o, String t) {
    for (var i = 0; i < 4; i++) {
      data[o + i] = t.codeUnitAt(i);
    }
  }

  tag(0, 'RIFF');
  bd.setUint32(4, 36 + n * 2, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  bd.setUint32(16, 16, Endian.little);
  bd.setUint16(20, 1, Endian.little);
  bd.setUint16(22, channels, Endian.little);
  bd.setUint32(24, rate, Endian.little);
  bd.setUint32(28, rate * channels * 2, Endian.little);
  bd.setUint16(32, channels * 2, Endian.little);
  bd.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  bd.setUint32(40, n * 2, Endian.little);
  for (var i = 0; i < n; i++) {
    final v = (s[i].clamp(-1.0, 1.0) * 32767).round();
    bd.setInt16(44 + i * 2, v, Endian.little);
  }
  return data;
}

class MidiNote {
  final double t, dur;
  final int note, vel;
  MidiNote(this.t, this.dur, this.note, this.vel);
}

/// Standard MIDI file (format 0).
Uint8List encodeMidi(List<MidiNote> notes, {int bpm = 120, int channel = 0}) {
  const tpq = 480;
  final tps = tpq * bpm / 60.0;
  final ev = <List<int>>[];
  for (final n in notes) {
    final on = (n.t * tps).round();
    final off = on + ((n.dur * tps).round() < 1 ? 1 : (n.dur * tps).round());
    ev.add([on, 1, n.note, n.vel]);
    ev.add([off, 0, n.note, 0]);
  }
  ev.sort((a, b) {
    final c = a[0].compareTo(b[0]);
    return c != 0 ? c : a[1].compareTo(b[1]);
  });
  final t = BytesBuilder();
  void vlq(int v) {
    final bytes = <int>[v & 0x7f];
    v >>= 7;
    while (v > 0) {
      bytes.add((v & 0x7f) | 0x80);
      v >>= 7;
    }
    t.add(bytes.reversed.toList());
  }

  vlq(0);
  t.add([0xFF, 0x51, 0x03]);
  final mpq = (60000000 / bpm).round();
  t.add([(mpq >> 16) & 255, (mpq >> 8) & 255, mpq & 255]);
  var last = 0;
  for (final e in ev) {
    vlq(e[0] - last);
    last = e[0];
    t.add([(e[1] == 1 ? 0x90 : 0x80) | channel, e[2] & 127, e[3] & 127]);
  }
  vlq(0);
  t.add([0xFF, 0x2F, 0x00]);
  final body = t.toBytes();
  final out = BytesBuilder();
  out.add([0x4D, 0x54, 0x68, 0x64, 0, 0, 0, 6, 0, 0, 0, 1, tpq >> 8, tpq & 255]);
  final len = body.length;
  out.add([0x4D, 0x54, 0x72, 0x6B, (len >> 24) & 255, (len >> 16) & 255, (len >> 8) & 255, len & 255]);
  out.add(body);
  return out.toBytes();
}
