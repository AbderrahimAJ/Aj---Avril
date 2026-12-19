import 'package:flutter/material.dart';
import '../data/store.dart';
import '../engine/synth.dart';
import 'common.dart';
import 'play_page.dart';

class InstrumentsPage extends StatefulWidget {
  const InstrumentsPage({super.key});
  @override
  State<InstrumentsPage> createState() => _InstrumentsPageState();
}

class _InstrumentsPageState extends State<InstrumentsPage> {
  String cat = kCategories.first;
  @override
  Widget build(BuildContext context) {
    final list = kInstruments.where((i) => i.category == cat).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Instruments')),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) => Column(children: [
          SizedBox(
            height: 52,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
              for (final c in kCategories)
                Padding(
                  padding: const EdgeInsets.only(right: 8, top: 6, bottom: 6),
                  child: ChoiceChip(label: Text(c), selected: c == cat, onSelected: (_) => setState(() => cat = c)),
                ),
            ]),
          ),
          Expanded(
            child: GridView.builder(
              padding: EdgeInsets.all(MediaQuery.of(context).size.width >= 900 ? 24 : 12),
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: MediaQuery.of(context).size.width >= 900 ? 270 : 190,
                mainAxisSpacing: 16, crossAxisSpacing: 16,
                childAspectRatio: MediaQuery.of(context).size.width >= 900 ? 1.35 : 1.05,
              ),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final ins = list[i];
                final open = Store.I.unlocked(ins);
                return GlassCard(
                  onTap: open
                      ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlayPage(ins)))
                      : () => snack(context, 'Reach level ${ins.unlock} to unlock ${ins.name} (or turn off locking in Settings).'),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(open ? ins.emoji : '🔒', style: const TextStyle(fontSize: 44)),
                    const SizedBox(height: 8),
                    Text(ins.name, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(ins.isKit ? 'Drum pads' : 'Keys', style: const TextStyle(fontSize: 11, color: Colors.white54)),
                  ]),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}
