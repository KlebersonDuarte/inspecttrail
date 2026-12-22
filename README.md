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
| 3 | Offline inspection | Next |
| 4 | Synchronization and conflicts | Planned |
| 5 | Photos, signature, seal and independent verifier in Rust | Planned |
| 6 | Review and PDF report | Planned |
| 7 | SupportFlow tickets and notifications | Planned |
| 8 | Final tests and release | Planned |

## How it fits together

```mermaid
flowchart LR
    Phone[Technician app<br/>Flutter, Android] --> API
    Panel[Supervisor panel<br/>Flutter, web] --> API
    Phone & Panel --> SignIn[Firebase Authentication]
    API[API<br/>C#, ASP.NET Core] --> DB[(PostgreSQL)]
    API -. checks tokens .-> SignIn
```

Firebase proves who the person is. PostgreSQL decides the role and whether the access is active, at every request, so deactivating someone applies immediately.

## What a supervisor does

- Hangs inspections on a board by dragging a tag to a technician and a day. Every drag also has a button.
- Registers sites and equipment, and prints a label with a QR code for each one.
- Writes checklists in versions. A published version never changes: the API refuses it, and so does a PostgreSQL trigger.

The interface comes from the inspection tags that hang on real equipment: the tag is an equipment, the rail holds the work of one technician, and the colored tape marks the site.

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
| `flutter test` | `app` | Sign-in, board, forms, checklist versions, lost connection, large text |
| `docker build --target app-check .` | root | The same app checks, without installing Flutter |
| `./scripts/smoke.sh` | root | The running environment, with real tokens of the emulator |

The smoke test leaves records named "Smoke" in the local database. `docker compose down -v` followed by a new start brings back the original demonstration data.

If Smart App Control blocks Flutter's shader compiler on Windows, use `flutter test --no-test-assets` or the Docker command.
