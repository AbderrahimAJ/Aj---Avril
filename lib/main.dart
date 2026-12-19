import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data/store.dart';
import 'engine/live.dart';
import 'ui/chords_page.dart';
import 'ui/common.dart';
import 'ui/editor_page.dart';
import 'ui/instruments_page.dart';
import 'ui/learn_page.dart';
import 'ui/melody_rush_page.dart';
import 'ui/my_music_page.dart';
import 'ui/play_page.dart';
import 'ui/secret_page.dart';
import 'ui/avril_room_page.dart';
import 'ui/secret_hunt.dart';
import 'ui/settings_page.dart';
import 'ui/studio_page.dart';
import 'engine/synth.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.I.init();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  runApp(const MusicWorldApp());
  LiveEngine.I.init();
}

class MusicWorldApp extends StatelessWidget {
  const MusicWorldApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Store.I.accentTick,
      builder: (_, __, ___) => MaterialApp(
        title: 'Melody of Us',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(kAccents[Store.I.settings.accent.clamp(0, kAccents.length - 1).toInt()]),
        home: const Shell(),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int idx = 0;
  void go(int i) => setState(() => idx = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(onGo: go),
      const InstrumentsPage(),
      const StudioPage(),
      const MyMusicPage(),
      const MorePage(),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth >= 900;
      const destinations = [
        NavigationRailDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: Text('Home')),
        NavigationRailDestination(icon: Icon(Icons.piano_outlined), selectedIcon: Icon(Icons.piano), label: Text('Instruments')),
        NavigationRailDestination(icon: Icon(Icons.mic_none), selectedIcon: Icon(Icons.mic), label: Text('Studio')),
        NavigationRailDestination(icon: Icon(Icons.library_music_outlined), selectedIcon: Icon(Icons.library_music), label: Text('My Music')),
        NavigationRailDestination(icon: Icon(Icons.apps), label: Text('More')),
      ];
      return Scaffold(
        body: SecretHuntOverlay(child: desktop
            ? Row(children: [
                NavigationRail(
                  selectedIndex: idx,
                  onDestinationSelected: go,
                  extended: constraints.maxWidth >= 1250,
                  minWidth: 82,
                  minExtendedWidth: 218,
                  labelType: constraints.maxWidth >= 1250 ? NavigationRailLabelType.none : NavigationRailLabelType.all,
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 22),
                    child: Icon(Icons.auto_awesome, color: glowOf(context), size: 28),
                  ),
                  destinations: destinations,
                ),
                const VerticalDivider(width: 1, thickness: 1),
                Expanded(child: IndexedStack(index: idx, children: pages)),
              ])
            : IndexedStack(index: idx, children: pages)),
        bottomNavigationBar: desktop ? null : NavigationBar(
          selectedIndex: idx,
          onDestinationSelected: go,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.piano_outlined), selectedIcon: Icon(Icons.piano), label: 'Instruments'),
            NavigationDestination(icon: Icon(Icons.mic_none), selectedIcon: Icon(Icons.mic), label: 'Studio'),
            NavigationDestination(icon: Icon(Icons.library_music_outlined), selectedIcon: Icon(Icons.library_music), label: 'My Music'),
            NavigationDestination(icon: Icon(Icons.apps), label: 'More'),
          ],
        ),
      );
    });
  }
}

class HomePage extends StatelessWidget {
  final void Function(int) onGo;
  const HomePage({super.key, required this.onGo});

  void _push(BuildContext c, Widget w) => Navigator.push(c, MaterialPageRoute(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final glow = glowOf(context);
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Store.I,
          builder: (context, _) {
            final s = Store.I.stats;
            final recent = Store.I.recs.take(3).toList();
            return Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1450), child: ListView(padding: const EdgeInsets.all(28), children: [
              Text('MELODY OF US',
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 3, color: glow, shadows: [Shadow(color: accentOf(context), blurRadius: 24)])),
              const SizedBox(height: 6),
              Text('A little universe made of music, memories & us.', style: TextStyle(color: Colors.white.withAlpha(175), fontSize: 13, letterSpacing: .3)),
              const SizedBox(height: 14),
              Wrap(spacing: 8, children: [
                _pill(context, Icons.stars_rounded, 'LEVEL ${s.level}'),
                _pill(context, Icons.bolt_rounded, '${s.xp} XP'),
                _pill(context, Icons.local_fire_department_rounded, '${s.streak} day streak'),
              ]),
              const SizedBox(height: 12),
              GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Text('LEVEL ${s.level}', style: const TextStyle(fontWeight: FontWeight.w900)), const Spacer(), Text('${s.xp} / ${s.xpForNext} XP', style: TextStyle(color: glowOf(context), fontWeight: FontWeight.w700))]),
                const SizedBox(height: 7),
                LinearProgressIndicator(value: ((s.xp - s.xpForThis) / (s.xpForNext - s.xpForThis)).clamp(0.0, 1.0).toDouble(), minHeight: 7, borderRadius: BorderRadius.circular(8)),
                const SizedBox(height: 5),
                Text('Earn XP from lessons, challenges and Beat Notes.', style: TextStyle(color: Colors.white.withAlpha(150), fontSize: 11)),
              ])),
              const SizedBox(height: 16),
              GlassCard(
                onTap: () => _push(context, PlayPage(instrumentById('grand_piano'))),
                child: Row(children: [
                  Icon(Icons.piano_rounded, size: 48, color: glowOf(context)),
                  SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Make something beautiful', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                    Text('Play, record, learn — let a melody become a memory.', style: TextStyle(color: Colors.white60)),
                  ])),
                ]),
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: MediaQuery.of(context).size.width >= 1450 ? 4 : MediaQuery.of(context).size.width >= 1000 ? 3 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: MediaQuery.of(context).size.width >= 900 ? 2.0 : 1.5,
                children: [
                  _tile(context, Icons.mic_none_rounded, 'Record voice', () => onGo(2)),
                  _tile(context, Icons.multitrack_audio_rounded, 'New project', () {
                    final p = Store.I.newProject('Project ${Store.I.projects.length + 1}');
                    _push(context, EditorPage(p));
                  }),
                  _tile(context, Icons.queue_music_rounded, 'Chords & backing', () => _push(context, const ChordsPage())),
                  _tile(context, Icons.school_outlined, 'Learn', () => _push(context, const LearnPage())),
                  _tile(context, Icons.graphic_eq_rounded, 'Beat Notes', () => _push(context, const MelodyRushPage())),
                  _tile(context, Icons.album_outlined, 'Drums', () => _push(context, PlayPage(instrumentById('drums')))),
                  _tile(context, Icons.nightlight_round, 'Our Little Secret ♡', () => _push(context, const SecretGate())),
                  _tile(context, Icons.lock_heart_rounded, 'A Room for Avril', () => _push(context, const AvrilRoomGate())),
                ],
              ),
              if (recent.isNotEmpty) ...[
                const Heading('Latest in My Music'),
                for (final r in recent) Padding(padding: const EdgeInsets.only(bottom: 8), child: RecTile(r)),
              ],
            ])));
          },
        ),
      ),
    );
  }

  Widget _pill(BuildContext c, IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: accentOf(c).withAlpha(24),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: accentOf(c).withAlpha(65)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: glowOf(c)),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _tile(BuildContext c, IconData icon, String label, VoidCallback onTap) => GlassCard(
        onTap: onTap,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 30, color: glowOf(c)),
          const SizedBox(height: 6),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      );
}

class MorePage extends StatelessWidget {
  const MorePage({super.key});
  @override
  Widget build(BuildContext context) {
    void push(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    Widget item(IconData i, String t, String sub, Widget page) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard(
            onTap: () => push(page),
            child: Row(children: [
              Icon(i, size: 30),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text(sub, style: const TextStyle(color: Colors.white60, fontSize: 12)),
              ])),
              const Icon(Icons.chevron_right),
            ]),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        item(Icons.school, 'Learn', 'Lessons, ear training, challenges, achievements', const LearnPage()),
        item(Icons.queue_music, 'Chords & backing band', 'Chord library, progressions, generated backing tracks', const ChordsPage()),
        item(Icons.favorite, 'Our Little Secret ♡', 'Private letters, surprises and love notes', const SecretGate()),
        item(Icons.settings, 'Settings', 'Theme, sound, microphone, storage, privacy', const SettingsPage()),
      ]),
    );
  }
}
