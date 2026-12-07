# Developer Work Board — Script Reading

Last updated: 2026-12-07
Active branch: `integration/merge-readiness-fixes`
Integration HEAD checked: `e7c8757501de6e59a7cc25afc1bcdf4c1f6bb9dd`
Protected main: `773cd175b8aa70dd055c72556808c5de3c894eb7`

## Coordination rules
- Every task uses a unique Task ID and an explicit owner role.
- Each developer owns only the paths listed under that task. Do not edit another task's output file.
- Parallel developers must work on separate branches created from the latest Integration HEAD and submit a draft PR targeting `integration/merge-readiness-fixes`.
- Before committing, re-check the source branch HEAD and the target Integration HEAD. Do not overwrite or revert newer work.
- No UI changes are authorized in this work batch.
- Do not merge this integration branch or any task PR into `main`. The coordinator must review and explicitly approve.
- Update this board only through the Coordinator/Integrator after receiving a task result. Each developer should report commit SHA, files changed, test commands/results, and remaining risks in their own report.

## Task SR-2026-12-07-A — Exact-head CI verification
- **Owner:** Developer A — current ChatGPT session (Implementation Developer / CI maintainer).
- **Status:** IN PROGRESS.
- **Branch:** `integration/merge-readiness-fixes`.
- **Writable paths:** `.github/workflows/dart.yml`, `voice_reader_camera/tool/bootstrap_android.sh`, and this board / `PROJECT_MASTER.md` for progress records only.
- **Scope:** Monitor the exact-HEAD Android APK CI run; inspect real logs if a step fails; make a narrowly scoped CI/bootstrap correction only when supported by logs.
- **Do not touch:** Flutter UI, settings, navigation, reader behavior, camera/audio engines, manifest, recording logic, or another developer's report files.
- **Current evidence:** Push run [47731855985](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47731855985) is pending on current HEAD `e7c8757`. Earlier run [47731301256](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47731301256) on parent HEAD `6e97db4` passed Flutter bootstrap, Android generation, dependency install, Analyze, and Flutter tests; its native JVM step was still running at the latest check. APK build, merged-manifest audit, and artifact upload are not yet verified on the current HEAD.
- **Acceptance:** The exact HEAD must pass the four named Strict Live JVM tests, ARM64 release APK build, merged APK permission audit, and artifact upload. A previously successful parent checkpoint `90234738` is evidence only for that parent, not a substitute for the current exact-HEAD run.

## Task SR-2026-12-07-B — Strict Live native lifecycle test plan
- **Owner:** Developer B — parallel ChatGPT developer (handoff ready; awaiting acknowledgement/execution).
- **Status:** READY FOR PICKUP.
- **Branch created:** `audit/strict-live-native-test-plan-2026-12-07` (based on `e7c8757501de6e59a7cc25afc1bcdf4c1f6bb9dd`).
- **Only writable report:** `voice_reader_camera/docs/audits/strict_live_native_test_plan.md`.
- **Read-only source scope:** `tool/android/ConcurrentDualCameraRecordingEngine.kt`, `LiveCamera2SegmentEngine.kt`, `LiveMatchedAudioEngine.kt`, `MatchedRecordingProcessor.kt`, and their Dart call sites/tests.
- **Required output:** Method-level lifecycle map; deterministic test seams; test matrix for stop, timeout, disconnect, callback-after-stop, encoder/muxer failure, duplicate release, background/foreground, and partial output preservation; separate confirmed defects from unproven risks; cite exact file paths and line ranges.
- **Prohibited:** Do not modify native runtime/teardown source, camera/audio behavior, Gradle, UI, or this board. Do not infer a production bug from a bounded-join risk alone.
- **Acceptance:** Report-only PR to Integration with source-backed findings and reproducible test proposals. No runtime code change without a separate coordinator-approved task.

## Task SR-2026-12-07-C — Processing recovery inventory audit
- **Owner:** Developer C — parallel ChatGPT developer (handoff ready; awaiting acknowledgement/execution).
- **Status:** READY FOR PICKUP.
- **Branch created:** `audit/processing-recovery-test-plan-2026-12-07` (based on `e7c8757501de6e59a7cc25afc1bcdf4c1f6bb9dd`).
- **Only writable report:** `voice_reader_camera/docs/audits/processing_recovery_test_plan.md`.
- **Read-only source scope:** `lib/services/recording_library_service.dart`, `test/recording_library_service_test.dart`, and the processing-folder creation/finalization call sites.
- **Required output:** Explain inventory behavior and limits; verify symlink handling, bounded traversal, byte/count aggregation, partial-file detection, no-mutation guarantees, ordinary-delete guard, and identify untested boundaries. Provide a focused test matrix and safe cleanup/resume policy proposal.
- **Prohibited:** Do not move, delete, rename, or rewrite user media; do not change recovery service or tests; do not add UI. Automatic resume must not be claimed unless durable session/alignment state is proven.
- **Acceptance:** Report-only PR to Integration; no app code changes without a separate coordinator-approved task.

## Task SR-2026-12-07-D — Coordinator review and integration gate
- **Owner:** User — Coordinator / Auditor / Code Reviewer.
- **Status:** WAITING FOR B/C REPORTS.
- **Scope:** Review report-only PRs, resolve any task overlap, authorize any implementation follow-up, and decide merge readiness. The current unapproved UI diff remains a blocker for PR #17.
- **Acceptance:** Each report reviewed against current source; exact-head CI verified; physical POCO M6 5G acceptance remains separate and is not inferred from CI.

## Status vocabulary
- `READY FOR PICKUP`: handoff instructions are recorded; the parallel developer has not yet acknowledged or delivered work.
- `IN PROGRESS`: the named owner is actively working.
- `BLOCKED`: a concrete dependency prevents progress; record it.
- `REVIEW`: implementation/report is submitted for review.
- `DONE`: exact acceptance criteria are verified and evidence is recorded.

## Latest update
- Integration remains 777 commits ahead of main and zero commits behind; main remains unchanged.
- The latest Integration source changes since the previous checkpoint were three commits through `6e97db4`; task-board and Project Master tracking commits now bring the current HEAD to `e7c8757`.
- The current exact-head push run `47731855985` is pending; the preceding run on `6e97db4` passed through Flutter tests but had not completed the native JVM step at the latest check.
