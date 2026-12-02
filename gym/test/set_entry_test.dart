import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:move_strong/set_entry.dart';
import 'package:move_strong/training.dart' show comparableWorkLoads;

void main() {
  testWidgets('older shared weights reopen on the original numbered sets', (
    t,
  ) async {
    final e = <String, dynamic>{
      'name': 'Cable row',
      'unit': 'reps',
      'plannedSets': 3,
      'sets': [8, 7],
      'setNumbers': [1, 3],
      'load': 25,
    };
    final form = GlobalKey<FormState>();
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(key: form, child: SetEntry(e)),
        ),
      ),
    );
    final inputs = t.widgetList<EditableText>(find.byType(EditableText));
    expect(inputs.map((w) => w.controller.text), [
      '25',
      '8',
      '',
      '',
      '25',
      '7',
    ]);
    form.currentState!.save();
    expect(e['setNumbers'], [1, 3]);
    expect(e['load'], 25);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SetHistory(e))));
    expect(find.text('25 kg'), findsNWidgets(2));
    expect(find.text('Set 3'), findsOneWidget);
  });

  test('warm-ups are excluded and mixed work weights hold progression', () {
    final rows = [
      {'kind': 'warmup', 'load': 10},
      {'kind': 'work', 'load': 25},
      {'kind': 'work', 'load': 25},
    ];
    final e = {'name': 'Cable row', 'setDetails': rows};
    expect(comparableWorkLoads(e), isTrue);
    rows.last['load'] = 20;
    expect(comparableWorkLoads(e), isFalse);
  });
}
