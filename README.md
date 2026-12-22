# InspectTrail

Equipment inspections that work without internet and show when evidence was changed.

A technician completes the inspection offline on an Android phone. The system synchronizes it later, opens a repair ticket for serious failures and lets a supervisor review it in a web panel.

All companies, people and equipment are fictitious.

## Status

Under construction, in parts.

| Part | Scope | State |
|---|---|---|
| 1 | Sign-in and roles in the app, the panel and the API | Ready |
| 2 | Sites, equipment, checklists and assignments | Ready |
| 3 | Offline inspection | Ready |
| 4 | Synchronization and conflicts | Ready |
| 5 | Photos, signature, seal and independent verifier in Rust | Next |
| 6 | Review and PDF report | Planned |
| 7 | SupportFlow tickets and notifications | Planned |
| 8 | Final tests and release | Planned |

## How it fits together

```mermaid
flowchart LR
    Phone[Technician app<br/>Flutter, Android] --> API
    Panel[Supervisor panel<br/>Flutter, web] --> API
    Phone & Panel --> SignIn[Firebase Authentication]
    Phone --> Local[(SQLite<br/>on the phone)]
    API[API<br/>C#, ASP.NET Core] --> DB[(PostgreSQL)]
    API -. checks tokens .-> SignIn
```

Firebase proves who the person is. PostgreSQL decides the role and whether the access is active, at every request, so deactivating someone applies immediately.

## What a supervisor does

- Hangs inspections on a board by dragging a tag to a technician and a day. Every drag also has a button.
- Registers sites and equipment, and prints a label with a QR code for each one.
- Follows what arrives from the field, with a flag on anything unusual: done twice, moved to someone else, older checklist, wrong phone clock.
- Writes checklists in versions. A published version never changes: the API refuses it, and so does a PostgreSQL trigger.

## What a technician does

- Opens the app without internet and sees the inspections of the last download, the most urgent first.
- Points the camera at the QR code of the equipment, or types the number of a damaged label.
- Answers one question at a time. Every key is saved on the phone, so a dead battery loses nothing.
- Finishes the inspection, which is sent as soon as a connection works. A refused one stays on the phone with the reason.

The interface comes from the inspection tags that hang on real equipment: the tag is an equipment, the rail holds the work of one technician, and the colored tape marks the site.

## Decisions

| Decision | Reason | Cost |
|---|---|---|
| One request downloads everything for the phone, and answers 304 when nothing changed | The local copy is replaced in one transaction and repairs itself. No change can be skipped | Everything is sent again after any change |
| The document is written once, when the inspection is finished | Every attempt sends the same bytes, so the server can tell a repetition from a change | A mistake found later needs a new inspection |
| No inspection wins over another | Two technicians can finish the same work without a connection. Both are stored, the first completes the assignment and the other is flagged | The supervisor decides |
| Only a refusal with a known code is final | Hotel networks and proxies also answer 200, 401 and 404 | The phone may repeat a request that will never work |
| A finished inspection keeps the checklist version it started with | A new version cannot change the meaning of answers already given | Old versions stay on the phone while an inspection uses them |
| The rules that approve an answer live in one Dart file without interface | The same rule decides the color, the button and the result | The API repeats them when it receives the inspection |

## Run it

Docker is the only requirement. No Google account is needed: sign-in uses the Firebase emulator.

```powershell
docker compose up -d --build --wait
```

Open <http://127.0.0.1:5080>. The first build downloads Flutter and takes several minutes.

| Account | Password | Access |
|---|---|---|
| `carla@demo.test` | `inspect-demo` | Supervisor panel |
| `ana@demo.test`, `bruno@demo.test`, `davi@demo.test` | `inspect-demo` | Technician app |
| `guest@demo.test` | `inspect-demo` | None: the account exists in Firebase but is not registered |

These accounts exist only in the local emulator. The API refuses to start if the emulator is configured outside development, because the emulator issues unsigned tokens.

Stop it with `docker compose down`. Add `-v` to delete the local database too.

## Technician app

Each pull request builds a debug APK, available as the `inspecttrail-debug-apk` artifact of its CI run. With a phone or an emulator connected:

```powershell
adb reverse tcp:5080 tcp:5080
adb reverse tcp:9099 tcp:9099
adb install app-debug.apk
```

`adb reverse` lets the phone reach the services of the computer without opening them to the network.

## Tests

| Command | Where | What it proves |
|---|---|---|
| `dotnet test --solution InspectTrail.slnx` | `api` | Roles, versions, simultaneous requests and database permissions, on a real PostgreSQL |
| `flutter test` | `app` | Sign-in, board, forms, checklist versions, lost connection, a complete offline inspection, repeated and interrupted sending, update from an older phone database, small and large screens, large text |
| `docker build --target app-check .` | root | The same app checks, without installing Flutter |
| `flutter test test_system` | `app` | The code of the phone against the running API: 20 offline inspections arrive exactly once while requests are lost and the API restarts |
| `./scripts/smoke.sh` | root | The running environment, with real tokens of the emulator |

The last two leave records named "Smoke" and "Unstable network" in the local database. `docker compose down -v` followed by a new start brings back the original demonstration data.

If Smart App Control blocks Flutter's shader compiler on Windows, use `flutter test --no-test-assets` or the Docker command.
