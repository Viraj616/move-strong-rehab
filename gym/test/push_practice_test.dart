import 'dart:convert';
import 'package:flutter/material.dart' hide Row;
import 'package:flutter_test/flutter_test.dart';
import 'package:move_strong/demo.dart';
import 'package:move_strong/gym_app.dart';
import 'package:move_strong/training.dart';
import 'package:move_strong/weekly_review.dart';

void main() {
  final change = DateTime.utc(2026, 12, 14);
  final week = DateTime.utc(2027, 1, 11);
  Row entry(String name, int count, {int pain = 0}) => {
    'name': name,
    'target': count,
    'plannedSets': 2,
    'sets': [count, count],
    'status': 'completed',
    'controlled': true,
    'rir': 3,
    'pain': pain,
  };
  Row log(int offset, Row e, {String? response = 'settled'}) {
    final date = week.add(Duration(days: offset));
    return {
      'date': dayKey(date),
      'actual': schedule[date.weekday - 1],
      'exercises': [e],
      'shoulderResponse': response,
      'difficulty': 5,
    };
  }
  Row practice(List<Row> logs, int day, {DateTime? on}) =>
      (draft(on ?? week, logs)[day]['targets'] as List)
          .cast<Row>().singleWhere((t) => isPushPractice(t['name']));

  test('Two inclines and one floor slot replace old work without extra days', () {
    final plan = draft(change, []);
    expect(plan.map((d) => d['title']), schedule);
    final sessions = <int>[];
    for (var i = 0; i < 7; i++) {
      for (final t in plan[i]['targets']) {
        expect(['Wall push-up plus', 'Push-up'], isNot(contains(t['name'])));
        if (!isPushPractice(t['name'])) continue;
        sessions.add(i);
        expect(t['plannedSets'], 2);
        expect(t['name'], i == 3 ? floorPushUp : inclinePlus);
        expect(t['target'], i == 3 ? 3 : 6);
        expect(repLabel(t), i == 3 ? '3' : '6–8');
        expect(frames.containsKey(t['name']), isTrue);
      }
    }
    expect(sessions, [1, 3, 5]);
    expect(plan[3]['targets'].first['name'], floorPushUp);
    expect(plan[6]['targets'], isEmpty);
  });

  test('Legacy wall and generic push-up results cannot raise new targets', () {
    final rows = [
      log(-4, entry('Push-up', 11)),
      log(0, entry('Wall push-up plus', 14), response: null),
    ];
    final before = jsonEncode(rows);
    expect(practice(rows, 1)['target'], 6);
    expect(practice(rows, 3)['target'], 3);
    expect(bestFloorSet(rows), 0);
    expect(jsonEncode(rows), before);
    final previous = draft(change.subtract(const Duration(days: 7)), []);
    expect(previous[0]['targets'].last['name'], 'Wall push-up plus');
  });

  test('An already logged wall session stays intact when the new week opens', () {
    final before = [
      log(-4, entry('Assisted dip', 5, pain: 4), response: null),
      log(-3, entry('Wall push-up plus', 9)),
      log(0, entry('Wall push-up plus', 11), response: null),
    ];
    final original = jsonEncode(before);
    expect(practice(before,1)['plannedSets'],2);
    expect(practice(before,3)['target'],3);
    expect(practice(before,5)['target'],6);
    expect(jsonEncode(before),original);
    before.last['shoulderResponse']='sore';
    before.last['responseDate']=dayKey(week.add(const Duration(days:1)));
    expect(practice(before,1)['plannedSets'],0);
  });

  test('Each variation builds independently and stops at its cap', () {
    final a = log(-11, entry(floorPushUp, 3));
    final b = log(-4, entry(floorPushUp, 3));
    expect(practice([a,b], 3)['target'], 4);
    expect(practice([a,b], 1)['target'], 6);
    for (final n in [6, 7, 8]) {
      final rows = [log(-6, entry(inclinePlus,n)), log(-2,entry(inclinePlus,n))];
      expect(practice(rows, 1)['target'], n == 8 ? 8 : n+1);
      expect(practice(rows, 3)['target'], 3);
    }
    expect(practice([log(-11,entry(floorPushUp,10)),
      log(-4,entry(floorPushUp,10))],3)['target'],10);
  });

  test('Missing checks, poor control, incomplete sets and pain cannot earn more reps', () {
    final first = log(-11,entry(floorPushUp,3));
    final normal = entry(floorPushUp,3);
    for (final second in [
      log(-4,normal,response:null),
      log(-4,normal,response:'unknown'),
      log(-4,normal,response:'sore'),
      log(-4,{...normal,'controlled':false}),
      log(-4,{...normal,'pain':3}),
      log(-4,{...normal,'next':1}),
      log(-4,{...normal,'rir':2}),
      log(-4,{...normal,'sets':[3,2]}),
      log(-4,{...normal,'status':'modified'}),
    ]) {
      final t=practice([first,second],3);
      expect(t['target'],lessThanOrEqualTo(3));
      expect(t['state'],isNot('progress'));
    }
  });

  test('Same-week soreness, plate flags, recovery and swaps override the schedule', () {
    final sore = log(1,entry(inclinePlus,6,pain:3));
    expect(practice([sore],3)['plannedSets'],1);
    final worse = log(2,entry('Easy swim',10),response:'worse')
        ..['responseDate']=dayKey(week.add(const Duration(days:3)));
    expect(practice([worse],3)['plannedSets'],0);
    final flagged=log(0,{...entry('Cable row',8),'flag':true});
    for (final day in [1,3,5]) {
      expect(practice([flagged],day)['plannedSets'],0);
    }
    final swapped=log(4,entry('DB bench press',8))..['actual']=schedule[3];
    expect(practice([swapped],5)['plannedSets'],0);
    final reduced=practice([],3,on:change.add(const Duration(days:7)));
    expect(reduced['state'],'deload');
    expect(reduced['plannedSets'],1);
  });

  test('A confirmed pain-free floor set counts once, never the sum of sets', () {
    final history=[
      log(1,entry(inclinePlus,8)),
      log(3,entry(floorPushUp,5,pain:1)),
      log(-4,entry(floorPushUp,7),response:null),
      log(-11,entry(floorPushUp,4)),
    ];
    expect(bestFloorSet(history),4);
    final report=reviewSnapshot(week.add(const Duration(days:6)),history,{});
    expect(report['sessions'].last['exercises'].first['controlled'],true);
    expect(report['nextWeek'][3]['targets'].first['name'],floorPushUp);
  });

  testWidgets('Exercise card shows the range, two work sets and optional wall warm-up',
      (tester) async {
    final t=practice([],1);
    final day=<String,dynamic>{
      'date':dayKey(week.add(const Duration(days:1))),
      'title':schedule[1],
      'targets':[t],
    };
    await tester.pumpWidget(MaterialApp(home:Session(day:day)));
    await tester.pumpAndSettle();
    expect(find.textContaining('2 × 6–8 reps'),findsOneWidget);
    expect(find.textContaining('Optional warm-up'),findsOneWidget);
    expect(find.textContaining('exceeds 2/10'),findsOneWidget);
    expect(find.text('Set 2'),findsOneWidget);
    expect(find.text('Set 3'),findsNothing);
  });
}
