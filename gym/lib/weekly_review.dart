import 'dart:convert';
import 'package:flutter/material.dart' hide Row;
import 'package:flutter/services.dart';
import 'training.dart';
import 'appearance.dart';

// Opt in to a small, replaceable snapshot. Never copy notes, old archives,
// heat notes, reminders, personal identifiers or entire session objects.
Map<String, dynamic> reviewSnapshot(
  DateTime now,
  List<Row> history,
  Row baseline,
) {
  final week = monday(now);
  final from = dayKey(week.subtract(const Duration(days: 7)));
  final through = dayKey(now);
  final recent =
      history
          .where(
            (d) =>
                d['date'].compareTo(from) >= 0 &&
                d['date'].compareTo(through) <= 0,
          )
          .toList()
        ..sort((a, b) => a['date'].compareTo(b['date']));
  Row pick(Row row, List<String> keys) => {
    for (final k in keys)
      if (row[k] != null &&
          (row[k] is num || row[k] is String || row[k] is bool))
        k: row[k],
  };
  const targetFields = [
    'name',
    'variation',
    'target',
    'unit',
    'plannedSets',
    'load',
    'state',
  ];
  Row work(Row e) => {
    ...pick(e, [
      ...targetFields,
      'status',
      'rir',
      'pain',
      'next',
      'flag',
      'cleared',
      'skillReady',
      'controlled',
      'breathing',
    ]),
    'sets': [
      for (final n in e['sets'] ?? [])
        if (n is num) n,
    ],
    if (e['setDetails'] != null)
      'workLoads': [
        for (final s in e['setDetails'])
          if (s['kind'] == 'work') s['load'] is num ? s['load'] : null,
      ],
  };
  return {
    'format': 'move-strong.review.v1',
    'exportedAt': now.toUtc().toIso8601String(),
    'week': dayKey(week),
    'sessions': [
      for (final d in recent)
        {
          ...pick(d, [
            'date',
            'actual',
            'duration',
            'difficulty',
            'fatigue',
            'shoulderResponse',
            'responseDate',
          ]),
          'exercises': [for (final e in d['exercises'] ?? []) work(e)],
          'prescribed': [
            for (final t in d['plan']?['targets'] ?? []) pick(t, targetFields),
          ],
        },
    ],
    'nextWeek': [
      for (final d in draft(
        week.add(const Duration(days: 7)),
        history,
        baseline: baseline,
      ))
        {
          ...pick(d, ['date', 'title']),
          'targets': [
            for (final t in d['targets']) pick(t, [...targetFields, 'reason']),
          ],
        },
    ],
  };
}

class ReviewSync extends ChangeNotifier {
  static const channel = MethodChannel('move_strong/review');
  bool connected = false, pending = false, choosing = false;
  DateTime? written;
  String? error;
  bool _disposed = false, _writing = false, _again = false;
  final Row Function() snapshot;
  ReviewSync(this.snapshot);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> _call(String method) async {
    try {
      final status = await channel.invokeMapMethod<String, dynamic>(
        method,
        method == 'sync' ? jsonEncode(snapshot()) : null,
      );
      if (status == null || _disposed) return;
      connected = status['connected'] == true;
      pending = status['pending'] == true;
      final stamp = status['lastWrite'] as int? ?? 0;
      written = stamp == 0 ? null : DateTime.fromMillisecondsSinceEpoch(stamp);
      error = null;
    } on MissingPluginException {
      return;
    } on PlatformException catch (e) {
      error = e.message ?? 'Review file unavailable.';
    } catch (_) {
      error = 'Could not update the review file. Your local log is separate.';
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> resume() async {
    if (choosing || _writing || _disposed) return;
    await _call('status');
    if (connected &&
        (pending ||
            written == null ||
            monday(written!) != monday(DateTime.now()))) {
      await sync();
    }
  }

  Future<void> sync() async {
    if (!connected || _disposed) return;
    if (_writing) {
      _again = true;
      return;
    }
    _writing = true;
    do {
      _again = false;
      await _call('sync');
    } while (_again && connected && !_disposed);
    _writing = false;
  }

  Future<void> connect() async {
    if (choosing) return;
    choosing = true;
    await _call('connect');
    choosing = false;
    if (connected) await sync();
  }

  Future<void> disconnect() async {
    _again = false;
    await _call('disconnect');
  }
}

class ReviewDestination extends StatelessWidget {
  const ReviewDestination(this.service, {super.key});
  final ReviewSync service;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, child) {
      final last = service.written;
      final message =
          service.error ??
          (!service.connected
              ? 'Connect a private Google Drive file'
              : service.pending
              ? 'Update pending. Retry or reconnect.'
              : last == null
              ? 'Waiting for first save'
              : 'File written ${last.day} ${months[last.month - 1]} at ${TimeOfDay.fromDateTime(last).format(context)}');
      return ExpansionTile(
        leading: const Icon(Icons.event_repeat_outlined),
        title: const Text('Sunday review'),
        subtitle: Text(message),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          const Text(
            'Use a private folder in My Drive on the Google account connected to ChatGPT. Keep the suggested filename. Each save replaces the review with this week and last week’s exercises, loads, effort, shoulder and breathing responses, and next week’s plan. Notes stay on your phone.',
          ),
          const SizedBox(height: 10),
          if (!service.connected)
            FilledButton(
              onPressed: service.connect,
              child: const Text('Connect Google Drive'),
            )
          else ...[
            const Text(
              'Google Drive handles uploads. Disconnecting stops future writes and leaves the existing file in Drive.',
            ),
            Wrap(
              children: [
                TextButton(
                  onPressed: service.sync,
                  child: const Text('Update now'),
                ),
                TextButton(
                  onPressed: service.disconnect,
                  child: const Text('Disconnect'),
                ),
              ],
            ),
          ],
        ],
      );
    },
  );
}

class WeeklyReview extends StatelessWidget {
  const WeeklyReview(this.week, this.history, this.baseline, {super.key});
  final DateTime week;
  final List<Row> history;
  final Row baseline;
  @override
  Widget build(BuildContext context) {
    final dates = List.generate(7, (i) => dayKey(week.add(Duration(days: i))));
    final sessions = history
        .where((d) => dates.contains(d['date']) && hasTraining(d))
        .toList();
    if (sessions.isEmpty) return const SizedBox.shrink();
    final weekdays = sessions.where((s) => dates.indexOf(s['date']) < 5).length;
    final next = draft(
      week.add(const Duration(days: 7)),
      history,
      baseline: baseline,
    );
    final targets = next.expand((day) => (day['targets'] as List).cast<Row>());
    final down = targets
        .where((e) => ['regress', 'deload'].contains(e['state']))
        .length;
    final up = targets.where((e) => e['state'] == 'progress').length;
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.insights),
        title: const Text('Weekly review'),
        subtitle: Text(
          '$weekdays/5 weekdays · $up progress · $down reduced · ${targets.length - up - down} held',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Next week',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const Text(
            'Updated on this device after every save. Saved workouts keep their original targets.',
          ),
          for (final day in next)
            if (day['targets'].isNotEmpty)
              ExpansionTile(
                title: Text(day['title']),
                children: [
                  for (final t in day['targets'])
                    ListTile(
                      title: Text("${t['variation']} · ${t['state']}"),
                      subtitle: Text(
                        "${t['plannedSets']} × ${repLabel(t)} ${t['unit']}${(t['load'] ?? 0) > 0 ? ' · ${t['load']} kg${t['name'].startsWith('Assisted') ? ' assist' : ''}' : ''}\n${t['reason']}",
                      ),
                    ),
                ],
              ),
        ],
      ),
    );
  }
}
