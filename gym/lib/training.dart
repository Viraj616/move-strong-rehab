import 'dart:math' as math;

typedef Row = Map<String, dynamic>;

bool loadsShoulder(String name) => !const {
  'Seated leg press',
  'Glute bridge',
  'Single-leg glute bridge',
  'Easy run',
}.contains(name);

bool hasWork(Row e) =>
    e['status'] != 'skipped' &&
    (e['sets'] as List? ?? []).any((v) => v is num && v > 0);

bool hasTraining(Row day) =>
    day['actual'] != 'Missed' &&
    (day['exercises'] as List? ?? []).cast<Row>().any(hasWork);

// The workout-level answer applies only to this exposure. Never populate
// historical pain scores from it or override an explicit adverse response.
Row? pendingShoulderCheck(List<Row> logs, String today) {
  final start = dayKey(
    DateTime.parse('${today}T00:00:00Z').subtract(const Duration(days: 7)),
  );
  final prior =
      logs
          .where(
            (d) =>
                d['date'].compareTo(today) < 0 &&
                d['date'].compareTo(start) >= 0 &&
                d['actual'] != 'Missed' &&
                (d['exercises'] as List).cast<Row>().any(
                  (e) => loadsShoulder(e['name']) && hasWork(e),
                ),
          )
          .toList()
        ..sort((a, b) => a['date'].compareTo(b['date']));
  final last = prior.lastOrNull;
  if (last == null || last['shoulderResponse'] != null) return null;
  return (last['exercises'] as List).cast<Row>().any(
        (e) => hasWork(e) && loadsShoulder(e['name']) && e['next'] == null,
      )
      ? last
      : null;
}

bool recovered(Row e) =>
    !['sore', 'worse'].contains(e['response']) &&
    (e['next'] == 0 || (e['next'] == null && e['response'] == 'settled'));

bool concern(Row e) =>
    (e['pain'] ?? 0) > 3 ||
    (e['next'] ?? 0) > 0 ||
    e['flag'] == true ||
    ['sore', 'worse'].contains(e['response']);

bool sameSlot(Row day, int index, String name) =>
    name != 'Cable row' ||
    day['actual'] == null ||
    day['actual'] == schedule[index];

Row exposure(Row day, Row e) {
  final reference = (day['plan']?['targets'] as List? ?? [])
      .where((t) => t['name'] == e['name'])
      .firstOrNull;
  return {
    ...e,
    'date': day['date'],
    'difficulty': day['difficulty'],
    'prescribedLoad': reference?['load'],
    if (loadsShoulder(e['name'])) 'response': day['shoulderResponse'],
  };
}

num? conservativeLoad(Row e) {
  final assisted = e['name'].toString().startsWith('Assisted');
  final weights = <num>[
    if (e['load'] is num) e['load'],
    for (final s in e['setDetails'] ?? [])
      if (s['kind'] == 'work' && s['load'] is num) s['load'],
    if (e['prescribedLoad'] is num) e['prescribedLoad'],
  ];
  return weights.isEmpty
      ? null
      : weights.reduce(assisted ? math.max : math.min);
}

bool comparableWorkLoads(Row exercise) {
  final details = exercise['setDetails'] as List?;
  if (details == null) return true;
  final loads = details
      .where((r) => r['kind'] == 'work')
      .map((r) => r['load'])
      .toSet();
  final equipment = catalogue[exercise['name']]?.$1;
  final weighted = {
    'dumbbells',
    'machines',
    'cable',
    'assisted pull-up',
    'assisted dip',
  }.contains(equipment);
  return loads.length == 1 && (!weighted || loads.first != null);
}

const equipment = {
  'rack',
  'barbell',
  'plates',
  'cable',
  'assisted pull-up',
  'assisted dip',
  'dumbbells',
  'bench',
  'machines',
  'cardio',
  'rower',
  'pool',
  'sauna',
  'steam',
};
const schedule = [
  'Pull + core',
  'Lower body',
  'Easy swim + shoulder prehab',
  'Push + skills',
  'Full body · light legs',
  'Long easy run',
  'Rest',
];
final start = DateTime.utc(2026, 11, 23);
String dayKey(DateTime d) => d.toIso8601String().substring(0, 10);
DateTime monday(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day - d.weekday + 1);
// Name, required kit, work target, unit, technique cue.
const catalogue = <String, (String, int, String, String)>{
  'Assisted pull-up': (
    'assisted pull-up',
    6,
    'reps',
    'Use enough assistance to keep three clean reps in reserve.',
  ),
  'Cable row': ('cable', 10, 'reps', 'Draw elbows back without shrugging.'),
  'Tuck L-sit': (
    '',
    10,
    'seconds',
    'Press down and lift bent knees within comfortable range.',
  ),
  'Seated leg press': (
    'machines',
    8,
    'reps',
    'Use a seated leg press with a backrest and footplate, without shoulder pads. Skip if unavailable. Start with a fresh load.',
  ),
  'DB Romanian deadlift': (
    'dumbbells',
    8,
    'reps',
    'Hinge at the hips with the weights close.',
  ),
  'Single-leg glute bridge': (
    '',
    8,
    'reps/side',
    'Lie on your back, plant one foot and raise your hips with your pelvis level. Use bodyweight.',
  ),
  'Easy swim': (
    'pool',
    20,
    'minutes',
    'Warm up gradually. Use smooth strokes and an easy breathing rhythm.',
  ),
  'External rotation': (
    'cable',
    12,
    'reps',
    'Keep the elbow close to the ribs.',
  ),
  'Wall push-up plus': (
    '',
    10,
    'reps',
    'At the top gently push the wall away without shrugging.',
  ),
  inclinePlus: (
    '',
    6,
    'reps',
    'Use a sturdy high counter or fixed rail. Keep your body straight. '
        'After pressing up, gently push the support away with straight arms '
        'and let your shoulder blades spread without shrugging. Keep the same height.',
  ),
  floorPushUp: (
    '',
    3,
    'reps',
    'Practise before other presses. Keep a straight line from head to heels, '
        'lower only as far as comfortable and press up evenly. '
        'Leave three good reps in reserve. Skip dips if they hurt.',
  ),
  'DB bench press': (
    'dumbbells',
    8,
    'reps',
    'Use a comfortable grip and shallow pain-free depth.',
  ),
  'Assisted dip': (
    'assisted dip',
    6,
    'reps',
    'Use assistance and short depth. Stop for anterior shoulder pain.',
  ),
  'Pike hold': (
    '',
    15,
    'seconds',
    'Start with feet grounded and load the shoulders gradually.',
  ),
  'Push-up': ('', 8, 'reps', 'Use an incline if needed to keep control.'),
  'Glute bridge': (
    '',
    10,
    'reps',
    'Drive through the heels and keep Friday easy.',
  ),
  'Easy run': (
    '',
    5,
    'km',
    'Warm up gradually, keep conversational pace and follow your asthma action plan.',
  ),
};
const prehab = ['External rotation', 'Wall push-up plus'];
const split = [
  ['Assisted pull-up', 'Cable row', 'Tuck L-sit', ...prehab],
  ['Seated leg press', 'DB Romanian deadlift', 'Single-leg glute bridge'],
  ['Easy swim', ...prehab],
  ['DB bench press', 'Assisted dip', 'Pike hold', ...prehab],
  ['Cable row', 'Push-up', 'Glute bridge', ...prehab],
  ['Easy run'],
  <String>[],
];

const inclinePlus = 'Incline push-up plus';
const floorPushUp = 'Floor push-up';
const pushUpGoal = 10;
bool isPushPractice(String name) => name == inclinePlus || name == floorPushUp;

String repLabel(Row e) => e['name'] == inclinePlus &&
        e['state'] != 'regress' && e['state'] != 'deload' && e['target'] < 8
    ? "${e['target']}–8"
    : "${e['target']}";

// Keep past weeks and old exercise names available to history and imports.
// Never reuse a wall or unspecified push-up target as a floor prescription.
List<String> sessionExercises(DateTime date, int index) {
  if (dayKey(date).compareTo('2026-12-14') < 0) return split[index];
  return [
    if (index == 3) floorPushUp,
    for (final name in split[index])
      if (name != 'Wall push-up plus' && name != 'Push-up') name,
    if (index == 1 || index == 5) inclinePlus,
  ];
}

bool _cleanPush(Row e) {
  final work = e['sets'] as List? ?? [];
  return e['status'] == 'completed' &&
      e['controlled'] == true &&
      e['flag'] != true &&
      (e['pain'] ?? 10) <= 2 &&
      recovered(e) &&
      (e['rir'] ?? 0) >= 3 &&
      (e['difficulty'] ?? 0) < 9 &&
      (e['load'] ?? 0) == 0 &&
      comparableWorkLoads(e) &&
      work.isNotEmpty &&
      work.length == e['plannedSets'] &&
      work.every((n) => n >= e['target']);
}

int bestFloorSet(List<Row> history) {
  var best = 0;
  for (final day in history) {
    if (day['actual'] == 'Missed') continue;
    for (final e in (day['exercises'] as List? ?? []).cast<Row>()) {
      if (e['name'] != floorPushUp || e['controlled'] != true ||
          e['pain'] != 0 || e['flag'] == true || !recovered(exposure(day, e)) ||
          e['status'] != 'completed' || (e['load'] ?? 0) != 0 ||
          !comparableWorkLoads(e)) continue;
      for (final value in (e['sets'] as List? ?? []).whereType<int>()) {
        best = math.max(best, value);
      }
    }
  }
  return best;
}

Row _pushPractice({
  required String name,
  required List<Row> before,
  required DateTime date,
  required bool suspended,
  required bool deload,
  required String? check,
}) {
  final incline = name == inclinePlus;
  final (_, base, unit, cue) = catalogue[name]!;
  final cap = incline ? 8 : pushUpGoal;
  final week = dayKey(monday(date));
  final priorWeek = dayKey(monday(date).subtract(const Duration(days: 7)));
  final all = [
    for (final d in before)
      if (d['actual'] != 'Missed')
        for (final e in (d['exercises'] as List? ?? []).cast<Row>())
          if (isPushPractice(e['name']) && (hasWork(e) || concern(e)))
            exposure(d, e),
  ];
  final same = all.where((e) => e['name'] == name).toList();
  final previous = same.where((e) => e['date'].compareTo(week) < 0).toList();
  final last = previous.lastOrNull;
  final thisWeek = same.where((e) => e['date'].compareTo(week) >= 0).toList();
  final latest = same.lastOrNull;
  var reps = (latest?['target'] as int? ?? base).clamp(1, cap).toInt();
  var sets = 2;
  var state = 'hold';
  var reason = incline
      ? 'Start at six reps. Build to eight with the same support height.'
      : 'Start with two sets of three. Build towards ten pain-free reps in one set.';
  final lastPractice = all.lastOrNull;
  final yesterday = dayKey(date.subtract(const Duration(days: 1)));
  final priorPress = before.any((d) => d['date'] == yesterday &&
      d['actual'] != 'Missed' && (d['exercises'] as List? ?? []).cast<Row>().any(
        (e) => hasWork(e) && (isPushPractice(e['name']) ||
            e['name'] == 'DB bench press' || e['name'] == 'Assisted dip')));
  final recentProblem = lastPractice != null &&
      lastPractice['date'].compareTo(priorWeek) >= 0 &&
      (concern(lastPractice) || (lastPractice['pain'] ?? 0) > 2);
  if (suspended || check == 'worse' || check == 'sore') {
    sets = 0;
    state = 'regress';
    reason = suspended
        ? 'Focal symptoms or surgery recorded. Seek clinical review before reloading.'
        : 'Shoulder symptoms worsened or persisted. Skip pressing and seek advice if symptoms continue.';
  } else if (priorPress || thisWeek.where(hasWork).length >= (incline ? 2 : 1)) {
    sets = 0;
    reason = 'Allow recovery after pressing. Do not make up missed sets.';
  } else if (recentProblem || (latest != null &&
      (concern(latest) || (latest['pain'] ?? 0) > 2))) {
    state = 'regress';
    sets = 1;
    reps = math.min(reps, base);
    reason = 'Previous push-up symptoms exceeded the limit. Only try a short set if settled. Stop if discomfort returns.';
  } else if (deload) {
    sets = 1;
    state = 'deload';
    reason = 'Reduced week. Keep one easy set and do not increase reps.';
  } else if (thisWeek.isNotEmpty) {
    final first = thisWeek.last;
    sets = math.min(2, first['plannedSets'] as int? ?? 2);
    reason = 'Repeat the earlier target. Review both incline sessions together next week.';
  } else if (last != null) {
    sets = (last['plannedSets'] as int? ?? 2).clamp(1, 2).toInt();
    final recent = last['date'].compareTo(priorWeek) >= 0;
    final stable = recent && _cleanPush(last) &&
        (lastPractice == null || recovered(lastPractice));
    final pair = previous.length >= 2 &&
        previous.reversed.take(2).every((e) =>
            _cleanPush(e) && e['target'] == reps && e['plannedSets'] == 2 &&
            e['date'].compareTo(dayKey(monday(date).subtract(const Duration(days: 14)))) >= 0);
    if (stable && sets == 1) {
      state = 'progress';
      sets = 2;
      reason = 'Recovery confirmed after one controlled set. Restore the second set only.';
    } else if (stable && pair && reps < cap) {
      state = 'progress';
      reps++;
      reason = 'Two controlled sessions at target with settled recovery. Add one rep per set.';
    } else {
      reason = reps == cap
          ? 'Keep this target. Aim for smooth, pain-free reps.'
          : 'Hold until two controlled sessions meet the target with at least three reps in reserve and settled recovery.';
    }
  }
  return {
    'name': name, 'variation': name, 'stage': 0, 'plannedSets': sets,
    if (suspended) 'suspended': true,
    'target': reps, 'unit': unit, 'load': null, 'state': state,
    'reason': reason, 'cue': cue, 'restSeconds': incline ? 90 : 150,
  };
}

const pathways = {
  'Assisted pull-up': [
    'Assisted pull-up',
    'Controlled negative',
    'Strict pull-up',
    'Strict volume',
    'Chest-to-bar',
    'Explosive pull',
    'Muscle-up prerequisites',
  ],
  'Tuck L-sit': [
    'Tuck L-sit',
    'Single-leg L-sit',
    'Full L-sit',
    'Extended full hold',
  ],
  'Pike hold': [
    'Wrist preparation + pike hold',
    'Wall handstand',
    'Freestanding practice',
    'Press preparation',
  ],
};
List<Row> draft(DateTime week, List<Row> history, {Row baseline = const {}}) {
  final number = monday(week).difference(start).inDays ~/ 7 + 1;
  final cutoff = dayKey(monday(week));
  final prior = history.where((r) => r['date'].compareTo(cutoff) < 0).toList()
    ..sort((a, b) => a['date'].compareTo(b['date']));
  final recent = prior
      .where(
        (r) =>
            r['date'].compareTo(
              dayKey(monday(week).subtract(const Duration(days: 7))),
            ) >=
            0,
      )
      .toList();
  final tired = recent.where((r) => (r['fatigue'] ?? 0) >= 8).length >= 2;
  final soreDays = recent
      .where(
        (r) =>
            (r['exercises'] as List? ?? []).any((e) => concern(exposure(r, e))),
      )
      .length;
  return List.generate(7, (i) {
    final date = monday(week).add(Duration(days: i));
    final before =
        history.where((r) => r['date'].compareTo(dayKey(date)) < 0).toList()
          ..sort((a, b) => a['date'].compareTo(b['date']));
    final targets = <Row>[];
    final check = before
        .where((d) => d['responseDate'] == dayKey(date))
        .lastOrNull?['shoulderResponse'];
    for (final name in sessionExercises(date, i)) {
      final (kit, base, unit, cue) = catalogue[name]!;
      if (kit.isNotEmpty && !equipment.contains(kit)) continue;
      final exposures = [
        for (final r in prior)
          for (final e in (r['exercises'] as List? ?? []))
            if (e['name'] == name &&
                r['actual'] != 'Missed' &&
                sameSlot(r, i, name) &&
                (hasWork(e) || concern(e)))
              exposure(r, e),
      ];
      final shoulderHistory = [
        for (final r in before)
          for (final e in (r['exercises'] as List? ?? []))
            if (e['flag'] == true || e['cleared'] == true) e,
      ];
      final suspended =
          shoulderHistory.isNotEmpty && shoulderHistory.last['flag'] == true;
      if (isPushPractice(name)) {
        targets.add(_pushPractice(
          name: name, before: before, date: date, suspended: suspended,
          deload: tired || soreDays >= 2 || number % 5 == 0, check: check,
        ));
        continue;
      }
      final last = exposures.lastOrNull;
      final withinWeek = [
        for (final row in before)
          if (row['date'].compareTo(cutoff) >= 0 && row['actual'] != 'Missed')
            for (final entry in row['exercises'] ?? [])
              if (entry['name'] == name && (hasWork(entry) || concern(entry)))
                exposure(row, entry),
      ].lastOrNull;
      final cardio = unit == 'km' || unit == 'minutes';
      var sets = cardio
          ? 1
          : (prehab.contains(name) || i == 4
                ? 2
                : number == 1
                ? 3
                : 4);
      num reps = (last?['target'] as num?) ?? base;
      final observed = last?['load'] as num?;
      num? load = observed;
      bool supported = last?['supported'] == true;
      final normalSets = sets;
      final shoulder = loadsShoulder(name);
      var state = 'hold',
          reason = 'Initial target. Log each work set and how it felt.';
      if (last != null) {
        final pain = last['pain'] as num?, next = last['next'] as num?;
        final actual = last['sets'] as List? ?? [];
        final previousSets = last['plannedSets'] as int? ?? sets;
        if (previousSets > 0) sets = math.min(sets, previousSets);
        if (actual.isNotEmpty) sets = math.min(sets, actual.length);
        final knownRecovery = !shoulder || recovered(last);
        final recentWork = recent.any((r) => r['date'] == last['date']);
        final met =
            comparableWorkLoads(last) &&
            last['status'] == 'completed' &&
            actual.isNotEmpty &&
            actual.length == previousSets &&
            actual.every((v) => v >= reps);
        bool stalledWeek(List<Row> rows) => rows.any(
          (r) =>
              r['actual'] != 'Missed' &&
              sameSlot(r, i, name) &&
              (r['exercises'] as List? ?? []).any(
                (e) =>
                    e['name'] == name &&
                    (e['status'] != 'completed' ||
                        (e['sets'] as List? ?? []).any((v) => v < e['target'])),
              ),
        );
        final stalled =
            stalledWeek(recent) &&
            stalledWeek(
              prior
                  .where(
                    (r) =>
                        r['date'].compareTo(
                              dayKey(
                                monday(week).subtract(const Duration(days: 14)),
                              ),
                            ) >=
                            0 &&
                        !recent.contains(r),
                  )
                  .toList(),
            );
        if (cardio && ['symptoms', 'stopped'].contains(last['breathing'])) {
          state = 'regress';
          reps = unit == 'km'
              ? math.min(reps, math.max(.1, (reps * 7.5).floor() / 10))
              : (reps * .75).floor().clamp(1, reps);
          reason =
              'Follow your asthma action plan. Only resume when recovered. Discuss repeated exercise symptoms with your asthma team.';
        } else if (concern(last)) {
          state = 'regress';
          reason = ['worse', 'sore'].contains(last['response'])
              ? 'Shoulder symptoms continued after training. Reduce work and avoid painful movements.'
              : 'Shoulder during: ${pain ?? "unknown"}/10. Recovery: ${next ?? "unknown"}. Stop if pain returns. Review recurring symptoms with your physio.';
          if (last['flag'] == true) {
            sets = 0;
          } else {
            sets = 1;
            reps = math.min(reps, (reps * .8).ceil());
          }
        } else if (tired || soreDays >= 2 || number % 5 == 0) {
          state = 'deload';
          sets = math.min(sets, (normalSets * .6).ceil());
          if (cardio)
            reps = unit == 'km'
                ? math.min(reps, math.max(.1, (reps * 7.5).floor() / 10))
                : (reps * .75).floor().clamp(1, reps);
          reason = tired
              ? 'Two high-fatigue sessions recorded.'
              : soreDays >= 2
              ? 'Repeated shoulder symptoms this week.'
              : 'Scheduled fifth-week deload.';
        } else if (cardio) {
          if (last['breathing'] == 'easy' &&
              met &&
              recentWork &&
              knownRecovery &&
              (last['difficulty'] ?? 10) <= 5 &&
              (!shoulder || pain != null && pain <= 2) &&
              number >= 3) {
            final step = unit == 'km'
                ? math.min(0.5, (reps + 1e-8).floor() / 10)
                : math.min(2, (reps * .1).floor());
            if (step > 0 && reps < base) {
              reps = math.min(base, ((reps + step) * 10).round() / 10);
              if (unit == 'minutes') reps = reps.toInt();
              state = 'progress';
              reason =
                  'Easy breathing and completed target. Build gradually at conversational effort.';
            } else {
              reason = 'Maintain conversational aerobic work.';
            }
          } else {
            reason =
                'Keep cardio conversational. Log breathing and effort to build back gradually.';
          }
        } else if (stalled) {
          reason =
              'Two unsuccessful exposures. Review fatigue, technique and recovery.';
        } else if (number >= 3 &&
            met &&
            pain != null &&
            knownRecovery &&
            (last['difficulty'] ?? 0) < 9 &&
            (last['rir'] ?? -1) >= 3 &&
            (last['rir'] ?? 5) <= 4 &&
            recentWork) {
          state = 'progress';
          reason =
              'Logged ${actual.join(" / ")} at ${last["rir"]} RIR.${shoulder ? " Shoulder recovery confirmed." : ""}';
          if (sets < normalSets && last['state'] != null) {
            sets++;
            reason += ' Restore one set at the same target.';
          } else if (name.startsWith('Assisted') &&
              observed != null &&
              observed > 0) {
            load = observed * .95;
            reason +=
                ' Use the closest available assistance at or above this target.';
          } else if ([
                'Seated leg press',
                'DB Romanian deadlift',
                'DB bench press',
                'Cable row',
              ].contains(name) &&
              observed != null &&
              observed > 0 &&
              reps >= 12) {
            load = observed * 1.025;
            reason += ' Choose an available weight within the 2.5% increase.';
          } else {
            reps += 1;
          }
        } else {
          reason =
              'Hold until recent completed sets, RIR and recovery meet the progression criteria.';
        }
        if (state == 'hold' && !cardio) {
          if (!knownRecovery) {
            reason = 'Shoulder recovery unconfirmed. No increase.';
          } else if (!comparableWorkLoads(last)) {
            reason =
                'Working weights varied or were missing. Keep the easier load.';
          } else if (!met && !stalled) {
            reason = 'Last session did not match the full target.';
          } else if (last['rir'] != null &&
              (last['rir'] < 3 || last['rir'] > 4)) {
            reason =
                'Last effort was ${last["rir"]} RIR. Aim for 3–4 before progressing.';
          }
        }
        if (name == 'Tuck L-sit' &&
            last['stage'] == 0 &&
            actual.isNotEmpty &&
            actual.any((v) => v < last['target'])) {
          supported = true;
          state = 'regress';
          reps = math.min(
            reps,
            actual.cast<num>().reduce(math.min).floor().clamp(1, base),
          );
          reason =
              'Short of the hold target. Keep one foot supported and stop before shoulder discomfort.';
        }
        if (cardio &&
            sets > 0 &&
            actual.isNotEmpty &&
            actual.first > 0 &&
            actual.first < last['target'] &&
            actual.first < reps) {
          reps = unit == 'km'
              ? (actual.first * 10).floor().clamp(1, 100000) / 10
              : (actual.first as num).floor().clamp(1, base);
          state = 'regress';
          reason =
              'Use the last distance or time completed as a ceiling. Warm up and keep the pace conversational.';
        }
      }
      if (name == 'Assisted dip' &&
          last != null &&
          state == 'progress' &&
          exposures.reversed
                  .takeWhile(
                    (e) =>
                        e['status'] == 'completed' &&
                        e['pain'] == 0 &&
                        recovered(e),
                  )
                  .length <
              2) {
        state = 'hold';
        sets = math.min(sets, last['plannedSets'] as int);
        load = observed;
        reps = last['target'];
        reason =
            'Dips require two symptom-free completed exposures before increasing difficulty.';
      }
      final stages = pathways[name];
      var stage = (last?['stage'] as int?) ?? 0;
      final previousStage = stage;
      if (stages != null &&
          state == 'progress' &&
          stage < stages.length - 1 &&
          last?['skillReady'] == true &&
          exposures.reversed
                  .takeWhile(
                    (e) =>
                        e['stage'] == stage &&
                        (e['supported'] == true) == supported &&
                        comparableWorkLoads(e) &&
                        e['status'] == 'completed' &&
                        recovered(e) &&
                        (e['difficulty'] ?? 0) < 9 &&
                        (e['pain'] ?? 10) <= 3 &&
                        (e['rir'] ?? 0) >= 3 &&
                        (e['rir'] ?? 10) <= 4 &&
                        e['flag'] != true &&
                        (e['sets'] as List).length == e['plannedSets'] &&
                        (e['sets'] as List).every((v) => v >= e['target']),
                  )
                  .length >=
              2 &&
          (name != 'Assisted pull-up' ||
              (last?['load'] ?? 100) == 0 &&
                  (baseline['Max strict pull-ups'] ?? 0) >= 3)) {
        if (supported) {
          supported = false;
          reps = math.min(reps, last!['target'] as num);
        } else {
          stage++;
          reps = stage == 1 && name == 'Assisted pull-up' ? 2 : base;
        }
        load = null;
        sets = math.min(2, last!['plannedSets'] as int);
        reason =
            'Two successful exposures and readiness confirmed. Begin the next variation at reduced volume.';
      }
      if (name == 'Tuck L-sit' &&
          stage == 0 &&
          baseline['Max tuck L-sit (s)'] is num) {
        reps = reps
            .clamp(
              1,
              ((baseline['Max tuck L-sit (s)'] as num) * .75).floor().clamp(
                1,
                10000,
              ),
            )
            .toInt();
      }
      if (previousStage == stage && state == 'regress' && stage > 0) stage--;
      if (last != null && state != 'progress') {
        load = conservativeLoad(last);
      }
      if (withinWeek != null && concern(withinWeek)) {
        sets = 1;
        state = 'regress';
        reason =
            'This week’s latest exposure exceeded the shoulder limit. Reduce the next exposure.';
        reps = math.min(reps, (withinWeek['target'] * .8).ceil() as int);
        load = conservativeLoad(withinWeek);
      }
      if (shoulder && ['sore', 'worse'].contains(check)) {
        state = 'regress';
        stage = math.min(stage, previousStage);
        if (last != null) {
          reps = math.min(reps, last['target'] as num);
          load = conservativeLoad(last);
          supported = last['supported'] == true || supported;
        }
        sets = check == 'worse' ? 0 : math.min(1, sets);
        reason = check == 'worse'
            ? 'Shoulder symptoms worsened. Skip shoulder loading and seek clinical advice.'
            : 'Still sore. Avoid any painful loading and stop if symptoms increase.';
      }
      if (suspended &&
          ![
            'Easy run',
            'Glute bridge',
            'Single-leg glute bridge',
          ].contains(name)) {
        sets = 0;
        state = 'regress';
        reason =
            'Focal symptoms or surgery recorded. Seek physio or surgeon review before reloading.';
      }
      targets.add({
        'name': name,
        'stage': stage,
        'variation': supported
            ? 'Foot-supported tuck L-sit'
            : stages?[stage] ?? name,
        if (supported) 'supported': true,
        'plannedSets': sets,
        'target': reps,
        'unit': unit,
        'load': load,
        'state': state,
        'reason': reason,
        'cue': supported
            ? 'Keep one foot down to unload the shoulders. Stop if uncomfortable.'
            : cue,
        'restSeconds': prehab.contains(name) ? 75 : 150,
      });
    }
    final yesterday = history
        .where(
          (r) => r['date'] == dayKey(date.subtract(const Duration(days: 1))),
        )
        .lastOrNull;
    final actual = yesterday?['actual'];
    if (i == 4 && actual == schedule[3])
      targets.removeWhere((e) => e['name'] == 'Push-up');
    if (i == 4 && actual == schedule[0])
      targets.removeWhere((e) => e['name'] == 'Cable row');
    if (i == 4 && actual == schedule[1])
      targets.removeWhere((e) => e['name'] == 'Glute bridge');
    final missed = before
        .where(
          (r) => r['date'].compareTo(cutoff) >= 0 && r['actual'] == 'Missed',
        )
        .toList();
    if (i == 4 &&
        missed.any((r) => r['plan']?['title'] == schedule[0]) &&
        actual != schedule[0]) {
      for (final e in targets.where((e) => e['name'] == 'Cable row')) {
        e['reason'] =
            'Monday pull was missed. Keep this pulling slot without adding sets before the run.';
      }
    }
    final overlap = actual == schedule[i];
    if (overlap && i < 5)
      return {
        'date': dayKey(date),
        'title': 'Recovery after swapped session',
        'targets': <Row>[],
      };
    return {'date': dayKey(date), 'title': schedule[i], 'targets': targets};
  });
}

String? rejectSuggestion(Row suggestion, List<Row> targets) {
  if (!catalogue.containsKey(suggestion['name']))
    return 'Exercise outside the current gym programme.';
  final allowed = targets
      .where((t) => t['name'] == suggestion['name'])
      .firstOrNull;
  if (allowed == null)
    return 'Exercise outside the approved programme or equipment list.';
  if (suggestion['reason'] is! String || suggestion['reason'].trim().isEmpty)
    return 'Missing review reason.';
  for (final key in suggestion.keys) {
    if (!{'name', 'reason', 'plannedSets', 'target', 'load'}.contains(key))
      return 'Unsupported change.';
  }
  for (final key in ['plannedSets', 'target']) {
    final n = suggestion[key];
    if (n is! int || n < 0 || n > allowed[key])
      return 'Outside approved rehab or volume limit.';
  }
  if (suggestion['load'] != allowed['load'])
    return 'Outside approved resistance or assistance.';
  return null;
}

Map<String, dynamic> migrate(Row backup) {
  if (backup['format'] == 'move-strong.history.v1') {
    final history = backup['history'];
    if (history is! Row ||
        history.keys.any(
          (k) =>
              !k.startsWith('legacy/') &&
              !k.startsWith('dated/') &&
              !k.startsWith('snapshot/'),
        ))
      throw const FormatException('Invalid history archive');
    return Map.of(history);
  }
  final state = backup['state'] ?? backup;
  if (state['logs'] is! Map && state['healthOS']?['days'] is! Map)
    throw const FormatException('Expected Move Strong backup');
  return {
    for (final e in (state['logs'] as Map? ?? {}).entries)
      'legacy/${e.key}': e.value,
    for (final e in (state['healthOS']?['days'] as Map? ?? {}).entries)
      'dated/${e.key}': e.value,
  };
}

List<Row> historyEvidence(Row history) {
  const names = {
    're-mon-cablerow': 'Cable row',
    're-tue-rdl': 'DB Romanian deadlift',
    're-tue-bss': 'Split squat',
    're-wed-swim': 'Easy swim',
    're-wed-er': 'External rotation',
    're-thu-bench': 'DB bench press',
    're-thu-dip': 'Assisted dip',
    're-thu-lsit': 'Tuck L-sit',
    're-fri-pushup': 'Push-up',
    're-sat-run': 'Easy run',
  };
  final result = <Row>[];
  for (final item in history.entries) {
    if (!item.key.startsWith('dated/') || item.value is! Map) continue;
    final day = item.value as Map, work = day['workout'];
    if (work is! Map || work['exercises'] is! Map) continue;
    final entries = <Row>[];
    for (final pair in (work['exercises'] as Map).entries) {
      final name = names[pair.key], record = pair.value;
      if (name == null || record is! Map) continue;
      final target = day['plan']?['exerciseOverrides']?[pair.key];
      if (target is! Map ||
          target['targetSets'] is! int ||
          target['targetReps'] is! int)
        continue;
      num? number(dynamic value) => num.tryParse(value?.toString() ?? '');
      entries.add({
        'name': name,
        'target': target['targetReps'],
        'plannedSets': target['targetSets'],
        'sets': [
          for (final v in record['sets'] ?? [])
            if (number(v) != null) number(v),
        ],
        'rir': number(record['rir']),
        'pain': number(work['painDuring']),
        'next': number(work['painNext']),
        'status': work['complete'] == true && record['done'] == true
            ? 'completed'
            : 'modified',
        'load': number(record['load']),
      });
    }
    if (entries.isNotEmpty)
      result.add({
        'date': item.key.substring(6),
        'actual': day['plan']?['title'],
        'exercises': entries,
        'source': 'imported',
      });
  }
  return result;
}
