import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Row;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:move_strong/gym_app.dart';
import 'package:move_strong/training.dart';
import 'package:move_strong/weekly_review.dart';

void main() {
  final monday3 = start.add(const Duration(days: 14));
  final monday4 = monday3.add(const Duration(days: 7));
  Row exercise(
    String name, {
    int count = 2,
    int reps = 6,
    num kg = 10,
    int pain = 0,
  }) => {
    'name': name,
    'status': 'completed',
    'sets': List.filled(count, reps),
    'load': kg,
    'target': reps,
    'plannedSets': count,
    'state': 'hold',
    'pain': pain,
    'next': null,
    'rir': 3,
    'stage': 0,
    'unit': catalogue[name]!.$3,
  };
  Row session(int i, Row e, {String? response}) => {
    'date': dayKey(monday3.add(Duration(days: i))),
    'actual': schedule[i],
    'exercises': [e],
    'shoulderResponse': response,
    'difficulty': 4,
    'notes': 'DO NOT SEND',
    'heat': [
      {'note': 'DO NOT SEND'},
    ],
  };
  Row target(List<Row> days, int day, String name, {DateTime? week}) =>
      (draft(week ?? monday4, days)[day]['targets'] as List).firstWhere(
        (t) => t['name'] == name,
      );

  test('A hold or scheduled reduction never inflates a short session', () {
    const n = 'Pike hold';
    final l = session(3, exercise(n, count: 1, reps: 9, kg: 0));
    final held = target([l], 3, n);
    expect(
      [held['state'], held['plannedSets'], held['target']],
      ['hold', 1, 9],
    );
    final reduced = target(
      [l],
      3,
      n,
      week: monday4.add(const Duration(days: 7)),
    );
    expect(reduced['plannedSets'], 1);
    expect(reduced['state'], 'deload');
  });
  test('Missed holds use a supported variation and actual seconds', () {
    const name = 'Tuck L-sit';
    final l = session(0, {
      ...exercise(name, count: 1, reps: 9, kg: 0),
      'sets': [3],
    });
    final t = target([l], 0, name);
    expect(
      [t['state'], t['target'], t['plannedSets'], t['supported']],
      ['regress', 3, 1, true],
    );
  });
  test('Independent cable row sessions, mixed work loads and warm-ups', () {
    const name = 'Cable row';
    final a = session(0, {
      ...exercise(name),
      'load': null,
      'setDetails': [
        {'kind': 'warmup', 'load': 5},
        {'kind': 'work', 'load': 22},
        {'kind': 'work', 'load': 24},
      ],
    }, response: 'settled');
    final b = session(4, exercise(name, kg: 12));
    expect(target([a, b], 0, name)['load'], 22);
    expect(target([a, b], 4, name)['load'], 12);
    expect(target([a, b], 0, name)['state'], 'hold');
  });
  test(
    'Recovery belongs to the latest eligible day only and never clears a previous concern',
    () {
      const n = 'DB bench press';
      final prior = session(3, exercise(n));
      final older = session(0, exercise('Assisted pull-up'));
      final missed = session(4, exercise('Cable row'))..['actual'] = 'Missed';
      expect(
        pendingShoulderCheck([prior, older, missed], dayKey(monday4)),
        same(prior),
      );
      expect(target([prior], 3, n)['state'], 'hold');
      prior['shoulderResponse'] = 'settled';
      expect(
        pendingShoulderCheck([prior, older, missed], dayKey(monday4)),
        isNull,
      );
      expect(target([prior], 3, n)['state'], 'progress');
      expect(target([prior], 3, n)['plannedSets'], 3);
      expect(prior['exercises'][0]['next'], isNull);
      prior['exercises'][0]['next'] = 2;
      expect(target([prior], 3, n)['state'], 'regress');
      prior['exercises'][0]['next'] = null;
      prior['shoulderResponse'] = 'sore';
      prior['responseDate'] = dayKey(monday4);
      expect(target([prior], 0, 'Assisted pull-up')['plannedSets'], 1);
      prior['shoulderResponse'] = 'worse';
      expect(target([prior], 0, 'Assisted pull-up')['plannedSets'], 0);
    },
  );
  test(
    'Pain and effort take priority, shoulder-independent work needs no recovery entry',
    () {
      const n = 'Seated leg press';
      final leg = session(1, exercise(n));
      expect(target([leg], 1, n)['state'], 'progress');
      leg['difficulty'] = 9;
      expect(target([leg], 1, n)['state'], 'hold');
      final dip = session(
        3,
        exercise('Assisted dip', pain: 4),
        response: 'settled',
      );
      expect(target([dip], 3, 'Assisted dip')['state'], 'regress');
    },
  );
  test(
    'Run distance can decrease to actual work and recover by at most ten percent',
    () {
      const n = 'Easy run';
      final e = {
        ...exercise(n, count: 1, reps: 5),
        'sets': [3.26],
        'status': 'modified',
      };
      final l = session(5, e);
      final t = target([l], 5, n);
      expect(t['target'], 3.2);
      e.addAll({
        'target': 3.2,
        'sets': [3.2],
        'status': 'completed',
        'breathing': 'easy',
      });
      final a = target([l], 5, n);
      expect(a['target'], greaterThan(3.2));
      expect(a['target'], lessThanOrEqualTo(3.52));
      e['breathing'] = 'symptoms';
      expect(target([l], 5, n)['state'], 'regress');
    },
  );
  test(
    'Weekly review only includes two weeks and omits notes, old history and warm-ups',
    () {
      final e = exercise('Cable row')
        ..['setDetails'] = [
          {'kind': 'warmup', 'load': 111},
          {'kind': 'work', 'load': 10},
        ];
      final days = [
        session(0, e),
        {...session(0, e), 'date': dayKey(start)},
        {...session(0, e), 'date': dayKey(monday4)},
      ];
      final export = reviewSnapshot(monday4, days, {});
      expect(export['sessions'].length, 2);
      expect(export['sessions'].first['exercises'].first['workLoads'], [10]);
      expect(jsonEncode(export), isNot(contains('DO NOT SEND')));
      expect(export['nextWeek'].length, 7);
      expect(export['format'], 'move-strong.review.v1');
    },
  );
  testWidgets(
    'Opt-in, retry after failure, disconnect and never publish when off',
    (t) async {
      final messenger = t.binding.defaultBinaryMessenger;
      final service = ReviewSync(() => {'revision': 1});
      addTearDown(service.dispose);
      int writes = 0;
      bool enabled = false, pending = false;
      messenger.setMockMethodCallHandler(ReviewSync.channel, (call) async {
        if (call.method == 'connect') enabled = true;
        if (call.method == 'disconnect') enabled = false;
        if (call.method == 'sync') {
          expect(enabled, true);
          expect(jsonDecode(call.arguments), {'revision': 1});
          writes++;
          pending = writes == 1;
        }
        return {
          'connected': enabled,
          'pending': pending,
          'lastWrite': DateTime.now().millisecondsSinceEpoch,
        };
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(ReviewSync.channel, null),
      );
      await service.resume();
      await service.sync();
      expect(writes, 0);
      await service.connect();
      expect(service.pending, true);
      await service.resume();
      expect(writes, 2);
      expect(service.pending, false);
      await service.disconnect();
      await service.sync();
      expect(writes, 2);
    },
  );
  testWidgets(
    'Next workout saves one shoulder response, refreshes today and writes a limited review',
    (t) async {
      final now = DateTime.now();
      // A rest day has no workout to open.
      if (now.weekday == DateTime.sunday) return;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final messenger = t.binding.defaultBinaryMessenger;
      String? snapshot;
      messenger.setMockMethodCallHandler(ReviewSync.channel, (call) async {
        if (call.method == 'sync') snapshot = call.arguments;
        return {
          'connected': true,
          'pending': false,
          'lastWrite': DateTime.now().millisecondsSinceEpoch,
        };
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(ReviewSync.channel, null);
        debugDefaultTargetPlatformOverride = null;
      });
      final log = session(3, exercise('DB bench press'))
        ..['actual'] = 'Previous upper-body workout'
        ..['date'] = dayKey(now.subtract(const Duration(days: 1)));
      SharedPreferences.setMockInitialValues({
        'gym.v1': jsonEncode({
          'logs': [log],
        }),
      });
      await t.binding.setSurfaceSize(const Size(420, 1300));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(const MaterialApp(home: GymApp()));
      await t.pumpAndSettle();
      final today = find.text(schedule[now.weekday - 1]).first;
      await t.ensureVisible(today);
      await t.tap(today);
      await t.pumpAndSettle();
      expect(find.text('Got worse'), findsOneWidget);
      await t.tap(find.text('Got worse'));
      await t.pumpAndSettle();
      expect(find.textContaining('Shoulder next morning'), findsNothing);
      final saved = jsonDecode(
        (await SharedPreferences.getInstance()).getString('gym.v1')!,
      )['logs'].single;
      expect(saved['shoulderResponse'], 'worse');
      expect(saved['exercises'].single['next'], isNull);
      expect(
        jsonDecode(snapshot!)['sessions'].single['shoulderResponse'],
        'worse',
      );
      expect(snapshot, isNot(contains('DO NOT SEND')));
      if (now.weekday <= 5)
        expect(find.textContaining('Shoulder symptoms worsened'), findsWidgets);
    },
  );
}
