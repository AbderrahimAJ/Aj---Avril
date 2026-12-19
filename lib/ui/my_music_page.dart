import 'dart:io';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../data/store.dart';
import '../engine/effects.dart';
import '../engine/live.dart';
import '../engine/mixer.dart';
import '../engine/synth.dart';
import '../engine/wav.dart';
import 'common.dart';
import 'editor_page.dart';

class MyMusicPage extends StatelessWidget {
  const MyMusicPage({super.key});
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Music'),
          bottom: const TabBar(isScrollable: true, tabs: [
            Tab(text: 'Recordings'), Tab(text: 'Projects'), Tab(text: 'Songs'), Tab(text: 'Favorites'), Tab(text: 'Recent'),
          ]),
        ),
        body: ListenableBuilder(
          listenable: Store.I,
          builder: (context, _) {
            final s = Store.I;
            final recent = s.recs.where((r) => r.lastPlayed > 0).toList()..sort((a, b) => b.lastPlayed.compareTo(a.lastPlayed));
            return TabBarView(children: [
              _recList(context, s.recs.where((r) => r.kind != 'song').toList(), 'No recordings yet.\nRecord your voice in Studio or play an instrument.'),
              _projects(context),
              _recList(context, s.recs.where((r) => r.kind == 'song').toList(), 'No finished songs yet.\nExport a project from the editor.'),
              _recList(context, s.recs.where((r) => r.fav).toList(), 'Tap the heart on a track to keep it here.'),
              _recList(context, recent.take(30).toList(), 'Nothing played recently.'),
            ]);
          },
        ),
      ),
    );
  }

  Widget _recList(BuildContext c, List<Rec> l, String empty) {
    if (l.isEmpty) return Center(child: Text(empty, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60)));
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: l.length,
      itemBuilder: (_, i) => Padding(padding: const EdgeInsets.only(bottom: 10), child: RecTile(l[i])),
    );
  }

  Widget _projects(BuildContext c) {
    final l = Store.I.projects;
    return Stack(children: [
      l.isEmpty
          ? const Center(child: Text('No projects yet.\nTap + to start a multitrack project.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60)))
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
              itemCount: l.length,
              itemBuilder: (_, i) {
                final p = l[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => EditorPage(p))),
                    child: Row(children: [
                      const Icon(Icons.library_music, size: 32),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        Text('${p.tracks.length} tracks', style: const TextStyle(color: Colors.white60)),
                      ])),
                      PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'rename') {
                            final n = await askText(c, 'Rename project', initial: p.name);
                            if (n != null && n.isNotEmpty) {
                              p.name = n;
                              Store.I.save();
                            }
                          } else if (v == 'delete' && await confirm(c, 'Delete project?', 'Recordings stay in your library.')) {
                            Store.I.projects.remove(p);
                            Store.I.save();
                          }
                        },
                        itemBuilder: (_) => const [PopupMenuItem(value: 'rename', child: Text('Rename')), PopupMenuItem(value: 'delete', child: Text('Delete'))],
                      ),
                    ]),
                  ),
                );
              },
            ),
      Positioned(
        right: 16,
        bottom: 16,
        child: FloatingActionButton(
          onPressed: () {
            final p = Store.I.newProject('Project ${Store.I.projects.length + 1}');
            Navigator.push(c, MaterialPageRoute(builder: (_) => EditorPage(p)));
          },
          child: const Icon(Icons.add),
        ),
      ),
    ]);
  }
}

class RecTile extends StatelessWidget {
  final Rec r;
  const RecTile(this.r, {super.key});

  IconData get _icon => switch (r.kind) {
        'vocal' => Icons.mic,
        'instrument' => Icons.piano,
        'song' => Icons.album,
        'ai' => Icons.auto_awesome,
        _ => Icons.graphic_eq,
      };

  @override
  Widget build(BuildContext c) {
    final path = Store.I.pathOf(r);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
      child: Row(children: [
        ValueListenableBuilder<String?>(
          valueListenable: FilePlayer.I.playing,
          builder: (_, cur, __) => IconButton.filledTonal(
            onPressed: () {
              r.lastPlayed = DateTime.now().millisecondsSinceEpoch;
              FilePlayer.I.toggle(path);
              Store.I.save();
            },
            icon: Icon(cur == path ? Icons.stop : Icons.play_arrow),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(r.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
          Row(children: [Icon(_icon, size: 13, color: Colors.white54), const SizedBox(width: 4), Text('${r.kind} · ${fmtDur(r.dur)}', style: const TextStyle(color: Colors.white60, fontSize: 12))]),
        ])),
        IconButton(
          onPressed: () {
            r.fav = !r.fav;
            Store.I.save();
          },
          icon: Icon(r.fav ? Icons.favorite : Icons.favorite_border, color: r.fav ? Colors.pinkAccent : null),
        ),
        PopupMenuButton<String>(
          onSelected: (v) => _act(c, v),
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'rename', child: Text('Rename')),
            const PopupMenuItem(value: 'trim', child: Text('Trim (save as copy)')),
            const PopupMenuItem(value: 'fx', child: Text('Apply effect (save as copy)')),
            const PopupMenuItem(value: 'proj', child: Text('Add to project')),
            const PopupMenuItem(value: 'share', child: Text('Export / share WAV')),
            if (r.notes.isNotEmpty) const PopupMenuItem(value: 'midi', child: Text('Export MIDI')),
            const PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
        ),
      ]),
    );
  }

  Future<void> _act(BuildContext c, String v) async {
    final path = Store.I.pathOf(r);
    switch (v) {
      case 'rename':
        final n = await askText(c, 'Rename', initial: r.name);
        if (n != null && n.isNotEmpty) {
          r.name = n;
          Store.I.save();
        }
        break;
      case 'delete':
        if (await confirm(c, 'Delete "${r.name}"?', 'This removes the audio file and any project tracks using it.')) {
          await FilePlayer.I.stop();
          Store.I.deleteRec(r);
        }
        break;
      case 'share':
        await Share.shareXFiles([XFile(path)], text: r.name);
        break;
      case 'midi':
        final ins = instrumentById(r.instrumentId ?? 'grand_piano');
        final notes = [
          for (final n in r.notes)
            MidiNote(n.t, n.dur, ins.isKit ? ins.pads![n.note.clamp(0, ins.pads!.length - 1).toInt()].gm : n.note, (n.vel * 127).round().clamp(1, 127).toInt())
        ];
        final f = File('${Store.I.dir.path}/${r.name.replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '_')}.mid');
        f.writeAsBytesSync(encodeMidi(notes, channel: ins.isKit ? 9 : 0));
        await Share.shareXFiles([XFile(f.path)], text: '${r.name} (MIDI)');
        break;
      case 'fx':
        final fx = await showDialog<String>(
          context: c,
          builder: (_) => SimpleDialog(title: const Text('Apply effect'), children: [
            for (final e in kFxNames.entries.where((e) => e.key != 'none')) SimpleDialogOption(onPressed: () => Navigator.pop(c, e.key), child: Text(e.value)),
          ]),
        );
        if (fx == null || !c.mounted) return;
        final out = await withBusy(c, 'Applying ${kFxNames[fx]}…', () async {
          var x = await readAsync(path);
          x = await fxAsync(x, fx);
          normalizeTo(x, .9);
          return Store.I.addSamples(x, '${r.name} (${kFxNames[fx]})', kind: r.kind == 'song' ? 'recording' : r.kind);
        });
        if (out != null && c.mounted) snack(c, 'Saved "${out.name}"');
        break;
      case 'trim':
        if (r.dur < 0.3) return;
        var range = RangeValues(0, r.dur);
        final ok = await showDialog<bool>(
          context: c,
          builder: (_) => StatefulBuilder(
            builder: (ctx, set) => AlertDialog(
              title: const Text('Trim'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                RangeSlider(values: range, min: 0, max: r.dur, onChanged: (x) => set(() => range = x)),
                Text('${range.start.toStringAsFixed(2)}s – ${range.end.toStringAsFixed(2)}s'),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save copy')),
              ],
            ),
          ),
        );
        if (ok != true || !c.mounted) return;
        final out = await withBusy(c, 'Trimming…', () async {
          final x = await sliceAsync(path, range.start, range.end);
          return Store.I.addSamples(x, '${r.name} (trim)', kind: r.kind == 'song' ? 'recording' : r.kind);
        });
        if (out != null && c.mounted) snack(c, 'Saved "${out.name}"');
        break;
      case 'proj':
        final choice = await showModalBottomSheet<Object>(
          context: c,
          builder: (_) => ListView(children: [
            ListTile(leading: const Icon(Icons.add), title: const Text('New project'), onTap: () => Navigator.pop(c, 'new')),
            for (final p in Store.I.projects) ListTile(leading: const Icon(Icons.library_music), title: Text(p.name), onTap: () => Navigator.pop(c, p)),
          ]),
        );
        if (choice == null || !c.mounted) return;
        final p = choice is Project ? choice : Store.I.newProject('Project ${Store.I.projects.length + 1}');
        Store.I.addTrack(p, r);
        if (choice is! Project) {
          Navigator.push(c, MaterialPageRoute(builder: (_) => EditorPage(p)));
        } else {
          snack(c, 'Added to ${p.name}');
        }
        break;
    }
  }
}
