import 'package:flutter/material.dart';
import 'package:record/record.dart';
import '../data/store.dart';
import '../engine/live.dart';
import 'common.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  List<InputDevice> devices = [];

  @override
  void initState() {
    super.initState();
    final r = AudioRecorder();
    r.listInputDevices().then((d) {
      if (mounted) setState(() => devices = d);
      r.dispose();
    }).catchError((_) {
      r.dispose();
    });
  }

  String _mb(int b) => '${(b / 1048576).toStringAsFixed(1)} MB';

  @override
  Widget build(BuildContext context) {
    final s = Store.I.settings;
    final size = Store.I.dirSize(Store.I.dir);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Heading('Theme'),
        Wrap(spacing: 8, children: [
          for (var i = 0; i < kAccents.length; i++)
            ChoiceChip(
              avatar: CircleAvatar(backgroundColor: kAccents[i].main),
              label: Text(kAccents[i].name),
              selected: s.accent == i,
              onSelected: (_) {
                Store.I.setAccent(i);
                setState(() {});
              },
            ),
        ]),
        const Heading('Sound'),
        Row(children: [
          const Text('Master volume'),
          Expanded(
            child: Slider(
              value: s.volume,
              onChanged: (v) {
                s.volume = v;
                LiveEngine.I.volume = v;
                setState(() {});
              },
              onChangeEnd: (_) => Store.I.save(),
            ),
          ),
        ]),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Instrument audio engine'),
          subtitle: Text(LiveEngine.I.ready ? 'Running (44.1 kHz, mono, streamed PCM)' : 'Not running${LiveEngine.I.error != null ? ': ${LiveEngine.I.error}' : ''}'),
          trailing: TextButton(onPressed: () async { await LiveEngine.I.init(); setState(() {}); }, child: const Text('Retry')),
        ),
        const Heading('Recording'),
        DropdownButtonFormField<String?>(
          initialValue: devices.any((d) => d.id == s.micId) ? s.micId : null,
          decoration: const InputDecoration(labelText: 'Microphone / audio input', border: OutlineInputBorder()),
          items: [
            const DropdownMenuItem(value: null, child: Text('Default')),
            for (final d in devices) DropdownMenuItem(value: d.id, child: Text(d.label)),
          ],
          onChanged: (v) {
            s.micId = v;
            s.micLabel = v == null ? null : devices.firstWhere((d) => d.id == v).label;
            Store.I.save();
            setState(() {});
          },
        ),
        const SizedBox(height: 12),
        Text('Vocal latency compensation: ${s.latencyMs} ms'),
        Slider(
          value: s.latencyMs.toDouble(),
          min: 0,
          max: 400,
          divisions: 40,
          label: '${s.latencyMs} ms',
          onChanged: (v) => setState(() => s.latencyMs = v.round()),
          onChangeEnd: (_) => Store.I.save(),
        ),
        const Text('If vocals recorded over a backing track sound late, raise this. Recording format: 16-bit WAV, 44.1 kHz, mono. '
            'Audio output follows Android’s current device (speaker, wired or Bluetooth headphones).',
            style: TextStyle(color: Colors.white54, fontSize: 12)),
        const Heading('Game'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Lock instruments until you level up'),
          subtitle: const Text('Off by default: every instrument is playable.'),
          value: s.lockInstruments,
          onChanged: (v) {
            s.lockInstruments = v;
            Store.I.save();
            setState(() {});
          },
        ),
        const Heading('Language'),
        const ListTile(contentPadding: EdgeInsets.zero, title: Text('English'), subtitle: Text('Only English is available in this version.')),
        const Heading('MIDI'),
        const Text('External MIDI keyboards are not supported yet in this version. MIDI files can be exported from recorded instrument takes (My Music ⋮ menu).',
            style: TextStyle(color: Colors.white70)),
        const Heading('Storage'),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Used by Music World: ${_mb(size)}'),
          subtitle: Text('${Store.I.recs.length} audio files · ${Store.I.projects.length} projects'),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            if (await confirm(context, 'Delete all recordings and projects?', 'This removes everything in My Music. The Our Little Secret space is not touched.')) {
              for (final r in List.of(Store.I.recs)) {
                Store.I.deleteRec(r);
              }
              Store.I.projects.clear();
              Store.I.save();
              if (mounted) setState(() {});
            }
          },
          icon: const Icon(Icons.delete_sweep),
          label: const Text('Clear My Music'),
        ),
        const Heading('Privacy'),
        const Text('Music World works offline. It has no account, no analytics and no network access: recordings, projects and progress stay on this phone. '
            'The microphone is used only while you record or use the pitch coach.',
            style: TextStyle(color: Colors.white70)),
        const SizedBox(height: 40),
      ]),
    );
  }
}
