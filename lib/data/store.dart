import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../engine/synth.dart';
import '../engine/wav.dart';

class Rec {
  String id, name, file, kind; // kind: recording, vocal, instrument, song, ai
  double dur;
  int created, lastPlayed;
  bool fav;
  String? instrumentId;
  List<NoteEvent> notes;
  Rec({required this.id, required this.name, required this.file, this.kind = 'recording', this.dur = 0,
      int? created, this.fav = false, this.lastPlayed = 0, this.instrumentId, List<NoteEvent>? notes})
      : created = created ?? DateTime.now().millisecondsSinceEpoch,
        notes = notes ?? [];
  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'file': file, 'kind': kind, 'dur': dur, 'created': created, 'fav': fav,
        'last': lastPlayed, 'ins': instrumentId, 'notes': [for (final n in notes) n.toJson()],
      };
  factory Rec.fromJson(Map<String, dynamic> j) => Rec(
        id: j['id'], name: j['name'], file: j['file'], kind: j['kind'] ?? 'recording',
        dur: (j['dur'] as num?)?.toDouble() ?? 0, created: j['created'], fav: j['fav'] ?? false,
        lastPlayed: j['last'] ?? 0, instrumentId: j['ins'],
        notes: [for (final n in (j['notes'] as List? ?? [])) NoteEvent.fromJson(Map<String, dynamic>.from(n))],
      );
}

class TrackModel {
  String id, name, recId, fx;
  double offset, gain, pan, trimStart, trimEnd; // trimEnd 0 = until end
  bool mute, solo;
  TrackModel({required this.id, required this.name, required this.recId, this.fx = 'none', this.offset = 0,
      this.gain = 1, this.pan = 0, this.trimStart = 0, this.trimEnd = 0, this.mute = false, this.solo = false});
  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'rec': recId, 'fx': fx, 'offset': offset, 'gain': gain, 'pan': pan,
        'ts': trimStart, 'te': trimEnd, 'mute': mute, 'solo': solo,
      };
  factory TrackModel.fromJson(Map<String, dynamic> j) => TrackModel(
        id: j['id'], name: j['name'], recId: j['rec'], fx: j['fx'] ?? 'none',
        offset: (j['offset'] as num).toDouble(), gain: (j['gain'] as num).toDouble(), pan: (j['pan'] as num).toDouble(),
        trimStart: (j['ts'] as num).toDouble(), trimEnd: (j['te'] as num).toDouble(),
        mute: j['mute'] ?? false, solo: j['solo'] ?? false,
      );
}

class Project {
  String id, name;
  int created;
  double master;
  bool loop;
  List<TrackModel> tracks;
  Project({required this.id, required this.name, int? created, this.master = 1, this.loop = false, List<TrackModel>? tracks})
      : created = created ?? DateTime.now().millisecondsSinceEpoch,
        tracks = tracks ?? [];
  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'created': created, 'master': master, 'loop': loop,
        'tracks': [for (final t in tracks) t.toJson()],
      };
  factory Project.fromJson(Map<String, dynamic> j) => Project(
        id: j['id'], name: j['name'], created: j['created'], master: (j['master'] as num).toDouble(),
        loop: j['loop'] ?? false,
        tracks: [for (final t in (j['tracks'] as List)) TrackModel.fromJson(Map<String, dynamic>.from(t))],
      );
}

class Settings {
  int accent = 0;
  double volume = .8;
  int latencyMs = 0;
  String? micId, micLabel;
  bool lockInstruments = false;
  List<String> favChords = [];
  Map<String, dynamic> toJson() => {
        'accent': accent, 'volume': volume, 'latency': latencyMs, 'micId': micId, 'micLabel': micLabel,
        'lock': lockInstruments, 'fav': favChords,
      };
  void load(Map<String, dynamic> j) {
    accent = j['accent'] ?? 0;
    volume = (j['volume'] as num?)?.toDouble() ?? .8;
    latencyMs = j['latency'] ?? 0;
    micId = j['micId'];
    micLabel = j['micLabel'];
    lockInstruments = j['lock'] ?? false;
    favChords = List<String>.from(j['fav'] ?? []);
  }
}

class Achievement {
  final String id, title, desc;
  final bool Function(Stats) test;
  const Achievement(this.id, this.title, this.desc, this.test);
}

final List<Achievement> kAchievements = [
  Achievement('first_notes', 'First notes', 'Play 20 notes', (s) => s.notes >= 20),
  Achievement('hundred', 'Busy fingers', 'Play 500 notes', (s) => s.notes >= 500),
  Achievement('first_rec', 'On the record', 'Save your first recording', (s) => s.recordings >= 1),
  Achievement('first_song', 'Songwriter', 'Export a finished song', (s) => s.songs >= 1),
  Achievement('lvl3', 'Rising star', 'Reach level 3', (s) => s.level >= 3),
  Achievement('lvl5', 'Virtuoso', 'Reach level 5', (s) => s.level >= 5),
  Achievement('streak3', 'On a roll', 'Practice 3 days in a row', (s) => s.streak >= 3),
  Achievement('streak7', 'Dedicated', 'Practice 7 days in a row', (s) => s.streak >= 7),
  Achievement('quiz25', 'Sharp ears', 'Answer 25 quiz questions correctly', (s) => s.quizRight >= 25),
  Achievement('lessons5', 'Student', 'Finish 5 lessons', (s) => s.lessons.length >= 5),
  Achievement('rush_first', 'First Rush', 'Complete your first Melody Rush song', (s) => s.rushRuns >= 1),
  Achievement('rush_ten', 'Rhythm regular', 'Complete 10 Melody Rush runs', (s) => s.rushRuns >= 10),
  Achievement('rush_combo', 'Unbroken rhythm', 'Earn a full combo in Melody Rush', (s) => s.rushFullCombos >= 1),
  Achievement('rush_perfect', 'Perfect performance', 'Finish a run with only Perfect hits', (s) => s.rushPerfect >= 1),
  Achievement('rush_master', 'Master player', 'Complete a song on Master difficulty', (s) => s.rushMaster >= 1),
  Achievement('rush_ultimate', 'Ultimate legend', 'Complete a song on Ultimate difficulty', (s) => s.rushUltimate >= 1),
];

class Stats {
  int xp = 0, streak = 0, notes = 0, quizRight = 0, recordings = 0, songs = 0;
  int rushRuns = 0, rushPerfect = 0, rushFullCombos = 0, rushMaster = 0, rushUltimate = 0, rushTierUnlocked = 0;
  Set<String> rushLoveNotes = {};
  Set<String> foundAppSecrets = {};
  String lastDay = '', dailyDone = '';
  Map<String, int> best = {};
  Set<String> lessons = {}, ach = {};
  int get level => 1 + math.sqrt(xp / 40).floor();
  int get xpForNext => 40 * level * level;
  int get xpForThis => 40 * (level - 1) * (level - 1);
  Map<String, dynamic> toJson() => {
        'xp': xp, 'streak': streak, 'notes': notes, 'quiz': quizRight, 'rec': recordings, 'songs': songs,
        'last': lastDay, 'daily': dailyDone, 'best': best, 'lessons': lessons.toList(), 'ach': ach.toList(),
        'rushRuns': rushRuns, 'rushPerfect': rushPerfect, 'rushFullCombos': rushFullCombos,
        'rushMaster': rushMaster, 'rushUltimate': rushUltimate, 'rushTierUnlocked': rushTierUnlocked,
        'rushLoveNotes': rushLoveNotes.toList(), 'foundAppSecrets': foundAppSecrets.toList(),
      };
  void load(Map<String, dynamic> j) {
    xp = j['xp'] ?? 0;
    streak = j['streak'] ?? 0;
    notes = j['notes'] ?? 0;
    quizRight = j['quiz'] ?? 0;
    recordings = j['rec'] ?? 0;
    songs = j['songs'] ?? 0;
    lastDay = j['last'] ?? '';
    dailyDone = j['daily'] ?? '';
    best = Map<String, int>.from(j['best'] ?? {});
    lessons = Set<String>.from(j['lessons'] ?? []);
    ach = Set<String>.from(j['ach'] ?? []);
    rushRuns = j['rushRuns'] ?? 0;
    rushPerfect = j['rushPerfect'] ?? 0;
    rushFullCombos = j['rushFullCombos'] ?? 0;
    rushMaster = j['rushMaster'] ?? 0;
    rushUltimate = j['rushUltimate'] ?? 0;
    rushTierUnlocked = j['rushTierUnlocked'] ?? 0;
    rushLoveNotes = Set<String>.from(j['rushLoveNotes'] ?? []);
    foundAppSecrets = Set<String>.from(j['foundAppSecrets'] ?? []);
  }
}

String dayKey([DateTime? d]) {
  final t = d ?? DateTime.now();
  return '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
}

class Store extends ChangeNotifier {
  Store._();
  static final Store I = Store._();

  late Directory dir;
  final List<Rec> recs = [];
  final List<Project> projects = [];
  final Settings settings = Settings();
  final Stats stats = Stats();
  final ValueNotifier<int> accentTick = ValueNotifier(0);
  final math.Random _r = math.Random();

  File get _data => File('${dir.path}/data.json');
  String get recDir => '${dir.path}/rec';

  Future<void> init() async {
    final base = await getApplicationDocumentsDirectory();
    dir = Directory('${base.path}/musicworld');
    await Directory('${dir.path}/rec').create(recursive: true);
    try {
      if (_data.existsSync()) {
        final j = jsonDecode(_data.readAsStringSync()) as Map<String, dynamic>;
        recs.addAll([for (final r in (j['recs'] as List? ?? [])) Rec.fromJson(Map<String, dynamic>.from(r))]);
        projects.addAll([for (final p in (j['projects'] as List? ?? [])) Project.fromJson(Map<String, dynamic>.from(p))]);
        settings.load(Map<String, dynamic>.from(j['settings'] ?? {}));
        stats.load(Map<String, dynamic>.from(j['stats'] ?? {}));
      }
    } catch (e) {
      debugPrint('Could not read data.json: $e');
    }
    // drop entries whose audio file vanished
    recs.removeWhere((r) => !File(pathOf(r)).existsSync());
  }

  String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36) + _r.nextInt(1 << 20).toRadixString(36);
  String pathOf(Rec r) => '$recDir/${r.file}';
  Rec? recById(String id) {
    for (final r in recs) {
      if (r.id == id) return r;
    }
    return null;
  }

  void save() {
    try {
      _data.writeAsStringSync(jsonEncode({
        'recs': [for (final r in recs) r.toJson()],
        'projects': [for (final p in projects) p.toJson()],
        'settings': settings.toJson(),
        'stats': stats.toJson(),
      }));
    } catch (e) {
      debugPrint('save failed: $e');
    }
    notifyListeners();
  }

  String uniqueName(String base) {
    var n = 1;
    while (recs.any((r) => r.name == '$base $n')) {
      n++;
    }
    return '$base $n';
  }

  /// Creates a new file path inside the recordings folder (for recorders to write to).
  String newRecPath() => '$recDir/${newId()}.wav';

  Rec registerFile(String path, String name, {String kind = 'recording', String? instrumentId, List<NoteEvent>? notes, double? dur}) {
    final file = path.split('/').last;
    final r = Rec(id: newId(), name: name, file: file, kind: kind, instrumentId: instrumentId, notes: notes,
        dur: dur ?? wavDurationSync(path));
    recs.insert(0, r);
    if (kind == 'recording' || kind == 'vocal' || kind == 'instrument') stats.recordings++;
    if (kind == 'song') stats.songs++;
    save();
    return r;
  }

  Rec addSamples(Float32List mono, String name, {String kind = 'recording', String? instrumentId, List<NoteEvent>? notes}) {
    final p = newRecPath();
    File(p).writeAsBytesSync(encodeWav(mono));
    return registerFile(p, name, kind: kind, instrumentId: instrumentId, notes: notes, dur: mono.length / kSampleRate);
  }

  void deleteRec(Rec r) {
    try {
      File(pathOf(r)).deleteSync();
    } catch (_) {}
    recs.remove(r);
    for (final p in projects) {
      p.tracks.removeWhere((t) => t.recId == r.id);
    }
    save();
  }

  Project newProject(String name) {
    final p = Project(id: newId(), name: name);
    projects.insert(0, p);
    save();
    return p;
  }

  TrackModel addTrack(Project p, Rec r) {
    final t = TrackModel(id: newId(), name: r.name, recId: r.id);
    p.tracks.add(t);
    save();
    return t;
  }

  void setAccent(int i) {
    settings.accent = i;
    accentTick.value++;
    save();
  }

  List<Achievement> addXp(int n) {
    stats.xp += n;
    final today = dayKey();
    if (stats.lastDay != today) {
      final y = dayKey(DateTime.now().subtract(const Duration(days: 1)));
      stats.streak = stats.lastDay == y ? stats.streak + 1 : 1;
      stats.lastDay = today;
    }
    final gained = <Achievement>[];
    for (final a in kAchievements) {
      if (!stats.ach.contains(a.id) && a.test(stats)) {
        stats.ach.add(a.id);
        gained.add(a);
      }
    }
    save();
    return gained;
  }

  List<Achievement> completeRushRun({required String songId, required int tier, required int score, required int xp, required double accuracy, required bool fullCombo, required bool perfect}) {
    stats.rushRuns++;
    if (fullCombo) stats.rushFullCombos++;
    if (perfect) stats.rushPerfect++;
    if (tier >= 5) stats.rushMaster++;
    if (tier >= 6) stats.rushUltimate++;
    final key = 'rush_' + songId + '_' + tier.toString();
    if (score > (stats.best[key] ?? 0)) stats.best[key] = score;
    if (accuracy >= 70 && tier >= stats.rushTierUnlocked && tier < 6) stats.rushTierUnlocked = tier + 1;
    return addXp(xp);
  }

  bool unlockRushLoveNote(String songId) {
    if (!stats.rushLoveNotes.add(songId)) return false;
    save();
    return true;
  }

  int dirSize(Directory d) {
    var s = 0;
    if (!d.existsSync()) return 0;
    for (final f in d.listSync(recursive: true)) {
      if (f is File) s += f.lengthSync();
    }
    return s;
  }

  bool unlocked(Instrument i) => !settings.lockInstruments || stats.level >= i.unlock;
}
