# Move Strong gym app

From this directory run `flutter pub get`, then `flutter run` on Android or `flutter run -d edge` on Windows. Run `flutter test` for the progression and session tests. Build the static release with `flutter build web --no-tree-shake-icons --base-href /move-strong-rehab/`. Build an Android package with a configured Android SDK using `flutter build apk`.

The original web client lives one directory above. On its original web origin, the new client reads the existing Move Strong storage key on first launch. For a native installation, export the old app's JSON backup, open Progress, and paste it into Import existing history. Imports preserve the historical fields and original IDs. Only dated exercises with compatible identities and recorded targets contribute to progression.

The Week tab opens sessions and copies the week's JSON to the clipboard. Opening today's next unlogged session prompts for one shoulder response covering the last shoulder-loading session within seven days. An unknown response holds increases on the affected exercises. Earlier per-exercise scores remain in history. Progress holds the editable starting weight, baseline retests, historical results and the Android reminder setting. Each heat round has its own type, duration and skin/chest note.

## Automatic reviews

After a save, open Week → Weekly review for the updated draft. The planner runs on the device even when offline. Saved workouts retain their targets. It separates heavy and light cable rows and limits increases after a reduced session. A supported tuck is available when the hold was too difficult. Cardio uses recorded work, breathing and session effort.

## Push-up practice

From the week of 14 December, Tuesday and Saturday include two sets of 6–8 incline push-up plus reps. Thursday starts with two sets of three floor push-ups. The wall version is available as an optional warm-up. Older wall or unspecified push-up results stay separate. A scheduled lighter week, a recent pressing session or shoulder symptoms can reduce these targets.

Log your reps and select **Completed · controlled reps** only if you kept good form. Use **modified** if you changed the movement. After two qualifying sessions of the same exercise at the current target, the planner can add one rep per set. This requires at least three reps in reserve, pain at most 2/10 and confirmed recovery. Progress shows your best controlled, pain-free floor set after recovery is confirmed.

## Sunday review

For optional external reviews on Android, open Progress → Sunday review → Connect Google Drive. In the system picker choose a private folder in My Drive in the Google account that ChatGPT can read. Save the suggested file, Move Strong weekly review.txt. The app has write access to just that document. After setup, each local save updates the same file. If the provider cannot write, retry from Progress or reconnect. Confirm the file appears in Google Drive after the first save.

The report contains this week and the previous week's training metrics, exercise symptoms, recovery answers and next week's draft. Free-text notes and full backups are excluded. Disconnect stops new writes. Manage or delete the existing file in Drive. A separate ChatGPT task reads this file for a report. It does not modify the device plan.

The pure Dart training engine lives in `lib/training.dart`. Its inputs are the calendar week, recorded history and baseline. See the repository's `REHAB_EVIDENCE.md` and the planned server review contract in `AI_REVIEW.md`.
