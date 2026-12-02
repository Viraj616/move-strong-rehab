import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

typedef SetData = Map<String, dynamic>;

List<SetData> recordedSets(SetData exercise) {
  final details = exercise['setDetails'] as List?;
  if (details != null) return details.cast<SetData>();
  final values = exercise['sets'] as List? ?? [];
  final positions = exercise['setNumbers'] as List? ?? [];
  return [
    for (var i = 0; i < values.length; i++)
      {
        'kind': 'work',
        'number':
            i < positions.length && positions[i] is int && positions[i] > 0
            ? positions[i]
            : i + 1,
        'value': values[i],
        'load': exercise['load'],
      },
  ];
}

class SetHistory extends StatelessWidget {
  const SetHistory(this.exercise, {super.key});
  final SetData exercise;

  @override
  Widget build(BuildContext context) {
    final rows = recordedSets(exercise);
    final assisted = exercise['name'].toString().startsWith('Assisted');
    return Column(
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    "${row['kind'] == 'warmup' ? 'Warm-up' : 'Set'} ${row['number']}",
                  ),
                ),
                Expanded(
                  child: Text(
                    row['load'] == null
                        ? '—'
                        : "${row['load']} kg${assisted ? ' assist' : ''}",
                    textAlign: TextAlign.end,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "${row['value']} ${exercise['unit'] ?? 'reps'}",
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DraftSet {
  _DraftSet(this.warmup, this.number);
  final bool warmup;
  final int number;
  String value = '', load = '';
}

class SetEntry extends StatefulWidget {
  const SetEntry(this.exercise, {super.key});
  final SetData exercise;
  @override
  State<SetEntry> createState() => _SetEntryState();
}

class _SetEntryState extends State<SetEntry> {
  final warmups = <_DraftSet>[], work = <_DraftSet>[];
  @override
  void initState() {
    super.initState();
    for (var i = 0; i < widget.exercise['plannedSets']; i++) {
      work.add(_DraftSet(false, i + 1));
    }
    for (final saved in recordedSets(widget.exercise)) {
      final warm = saved['kind'] == 'warmup';
      final rows = warm ? warmups : work;
      final number = saved['number'] as int;
      while (rows.length < number) {
        rows.add(_DraftSet(warm, rows.length + 1));
      }
      rows[number - 1]
        ..value = saved['value'].toString()
        ..load = saved['load']?.toString() ?? '';
    }
  }

  void save() {
    final rows = [
      for (final r in [...warmups, ...work])
        if (r.value.isNotEmpty)
          {
            'kind': r.warmup ? 'warmup' : 'work',
            'number': r.number,
            'value': num.parse(r.value),
            'load': num.tryParse(r.load),
          },
    ];
    final working = rows.where((r) => r['kind'] == 'work');
    final loads = working.map((r) => r['load']).toSet();
    widget.exercise
      ..['setDetails'] = rows
      ..['sets'] = working.map((r) => r['value']).toList()
      ..['setNumbers'] = working.map((r) => r['number']).toList()
      ..['load'] = loads.length == 1 ? loads.first : null;
  }

  Widget input(_DraftSet row, {required bool weight}) {
    final unit = widget.exercise['unit'] as String;
    final decimal = weight || !unit.startsWith('reps');
    final assisted = widget.exercise['name'].toString().startsWith('Assisted');
    return TextFormField(
      initialValue: weight ? row.load : row.value,
      decoration: InputDecoration(
        labelText: weight
            ? (assisted ? 'Assist kg' : 'Weight kg')
            : unit[0].toUpperCase() + unit.substring(1),
      ),
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      textInputAction: TextInputAction.next,
      inputFormatters: decimal
          ? null
          : [FilteringTextInputFormatter.digitsOnly],
      validator: (s) {
        if (s == null || s.isEmpty) {
          return !weight && row.load.isNotEmpty ? 'Enter $unit' : null;
        }
        final n = num.tryParse(s);
        return n == null || !n.isFinite || n < 0 ? 'Check value' : null;
      },
      onChanged: (v) {
        if (weight) {
          row.load = v;
        } else {
          row.value = v;
        }
      },
      onSaved: (_) => save(),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (work.isEmpty && warmups.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text('Set log', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        for (final r in [...warmups, ...work])
          Padding(
            key: ObjectKey(r),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 64,
                  child: Text(
                    r.warmup ? 'Warm-up ${r.number}' : 'Set ${r.number}',
                  ),
                ),
                Expanded(child: input(r, weight: true)),
                const SizedBox(width: 8),
                Expanded(child: input(r, weight: false)),
              ],
            ),
          ),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Warm-up'),
              onPressed: () => setState(
                () => warmups.add(_DraftSet(true, warmups.length + 1)),
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Add set'),
              onPressed: () =>
                  setState(() => work.add(_DraftSet(false, work.length + 1))),
            ),
          ],
        ),
      ],
    );
  }
}
