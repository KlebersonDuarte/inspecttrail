# InspectTrail

Equipment inspections that work without internet and show when evidence was changed.

A technician completes the inspection offline on an Android phone. The system synchronizes it later, opens a repair ticket for serious failures and lets a supervisor review it in a web panel.

All companies, people and equipment are fictitious.

## Status

Complete, built in parts.

| Part | Scope | State |
|---|---|---|
| 1 | Sign-in and roles in the app, the panel and the API | Ready |
| 2 | Sites, equipment, checklists and assignments | Ready |
| 3 | Offline inspection | Ready |
| 4 | Synchronization and conflicts | Ready |
| 5 | Photos, signature, seal and independent verifier in Rust | Ready |
| 6 | Review, correction and PDF report | Ready |
| 7 | SupportFlow tickets, notifications and sending with the app closed | Ready |
| 8 | Final review, retention, load and security tests, signed release | Ready |

## How it fits together

```mermaid
flowchart LR
    Phone[Technician app<br/>Flutter, Android] --> API
    Panel[Supervisor panel<br/>Flutter, web] --> API
    Phone & Panel --> SignIn[Firebase Authentication]
    Phone --> Local[(SQLite<br/>on the phone)]
    API[API<br/>C#, ASP.NET Core] --> DB[(PostgreSQL)]
    API --> Files[(Azure Blob Storage<br/>Azurite here)]
    API -- evidence package --> Verifier[Verifier<br/>Rust, terminal and browser]
    API -. checks tokens .-> SignIn
    API -. critical failures .-> SupportFlow[SupportFlow<br/>C#, SQL Server]
    API -. new assignments .-> Push[Firebase Cloud Messaging] -.-> Phone
```

Firebase proves who the person is. PostgreSQL decides the role and whether the access is active, at every request, so deactivating someone applies immediately.

## What a supervisor does

- Hangs inspections on a board by dragging a tag to a technician and a day. Every drag also has a button.
- Registers sites and equipment, and prints a label with a QR code for each one.
- Follows what arrives from the field, with a flag on anything unusual: done twice, moved to someone else, older checklist, wrong phone clock.
- Sees what is still arriving, and why it stopped: a photo that is missing or a phone that is blocked.
- Sees the photos, the signature and whether the seal is still whole.
- Approves each inspection, or returns it with a reason, a technician and a day. The decision is final, and the correction hangs on the board.
- Downloads a PDF report for reading and the proof for checking.
- Follows the repair ticket of each critical failure, and sees why one is still waiting.
- Blocks a lost phone, so that nothing it seals is accepted. The next phone of that person waits for the supervisor.
- Writes checklists in versions. A published version never changes: the API refuses it, and so does a PostgreSQL trigger.

## What a technician does

- Opens the app without internet and sees the inspections of the last download, the most urgent first.
- Points the camera at the QR code of the equipment, or types the number of a damaged label.
- Answers one question at a time. Every key is saved on the phone, so a dead battery loses nothing.
- Takes photos inside the app. A failure can require one, and the location and other hidden data never leave the phone.
- Hands the phone to someone from the site, who sees the result and signs. Changing an answer after that drops the signature.
- Finishes the inspection, which is sealed with a key that cannot leave the phone and sent as soon as a connection works. A refused one stays on the phone with the reason.
- Puts the phone away. Android sends the inspection when a connection returns, even with the app closed.
- Gets a notification for each new inspection or correction, if they turn it on.
- Sees what was approved. A returned one comes back with the reason clipped to it, and is answered with a new inspection.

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
| A returned inspection is answered by another one, linked to it | What was sealed never changes, and both versions stay visible | The technician answers the whole checklist again |
| An inspection whose evidence changed can be returned, but not approved | An approval would vouch for something the server can no longer prove | The equipment is inspected again |
| The phone signs the inspection with a P-256 key of the Android Keystore | The server, and whoever runs it, cannot write an inspection in the name of a technician | A lost phone loses what was not sent |
| Every receipt of the server includes the hash of the one before | Deleting or replacing an old inspection breaks the chain | Receipts are written one at a time |
| Photos wait in the phone database, not in files | An answer, its photo and the seal are saved together or not at all | A larger database, up to 40 photos for each inspection |
| The verifier is another program, in another language | It shares no code with the server it checks | The format is written twice, and one sealed package tests both |

## Check the evidence

The panel downloads a proof for each inspection: the sealed document, the photos, both signatures and the receipt. The verifier says what matches and exits with an error when something does not.

- In a browser, open <http://127.0.0.1:5080/verify>. The file is read inside the browser and is not sent.
- In a terminal:

```powershell
docker build --target verify -t inspecttrail-verify .
curl.exe -o server.pem http://127.0.0.1:5080/.well-known/inspecttrail-key.pem
docker run --rm -v "${PWD}:/work:ro" inspecttrail-verify --server-key /work/server.pem /work/evidence.zip
```

Keep `server.pem` from a moment you trusted. A server that replaces its key and its receipts cannot be caught by a key it hands out later.

To check everything the server stores, including photos that disappeared:

```powershell
docker compose exec api dotnet InspectTrail.Api.dll verify-store
```

The seal proves that nothing changed after the inspection was finished. It does not prove that the photo shows the right equipment, nor who held the finger that signed.

## Run it

Docker is the only requirement. No Google account is needed: sign-in uses the Firebase emulator.

```powershell
docker compose up -d --build --wait
```

Open <http://127.0.0.1:5080>. The first build downloads Flutter and takes several minutes.

If Docker says that the port is not available, choose another one. Windows sometimes reserves ports when it starts.

```powershell
$env:INSPECTTRAIL_PORT = 5180; docker compose up -d --wait
```

| Account | Password | Access |
|---|---|---|
| `carla@demo.test` | `inspect-demo` | Supervisor panel |
| `ana@demo.test`, `bruno@demo.test`, `davi@demo.test` | `inspect-demo` | Technician app |
| `guest@demo.test` | `inspect-demo` | None: the account exists in Firebase but is not registered |

These accounts exist only in the local emulator. The API refuses to start if the emulator is configured outside development, because the emulator issues unsigned tokens.

Stop it with `docker compose down`. Add `-v` to delete the local database too.

## Accounts

Outside the demonstration, the account and its password are created in Firebase. These commands give it a role, or take the access away at once:

```powershell
docker compose exec api dotnet InspectTrail.Api.dll add-user <firebase-uid> technician "Name on the reports"
docker compose exec api dotnet InspectTrail.Api.dll deactivate-user <firebase-uid>
docker compose exec api dotnet InspectTrail.Api.dll activate-user <firebase-uid>
```

## Encrypted connection

```powershell
docker compose -f compose.yaml -f compose.https.yaml up -d --build --wait
```

Everything answers at <https://localhost:5443>, and the port without encryption closes. [Caddy](https://caddyserver.com) issues the certificate with its own authority, so the browser warns once. A public server uses the same file with its domain in `https/Caddyfile` and without `tls internal`: Caddy then gets a certificate that phones already trust.

## Delete expired inspections

Answers, photos, names and signatures should not stay forever. The period is a decision of whoever uses the system, so there is no default. This command shows what is older than five years:

```powershell
$env:RETENTION_DAYS = 1825; docker compose run --rm retention
```

Nothing is deleted until you add `delete-expired --confirm` at the end. An inspection leaves together with its corrections, assignment, photos and tickets. It stays when it still waits for a review, a correction or a ticket. The receipt also stays, without names or answers, so the chain can still be checked. Backups, downloaded reports and tickets in SupportFlow are outside its reach.

## Technician app

The signed APK is in the [releases](https://github.com/KlebersonDuarte/inspecttrail/releases). CI also builds one for each pull request, as the `inspecttrail-apk` artifact. With a phone or an emulator connected:

```powershell
adb reverse tcp:5080 tcp:5080
adb install -r app-release.apk
```

`adb reverse` lets the phone reach the server of the computer without opening it to the network. With another port on the computer, change only the second number. This APK talks only to that address. For a real server, build it with a file like `app/config/local.json` whose `API_URL` uses HTTPS: any other address is refused.

Every release is signed with the same key, so an update keeps the drafts on the phone. The key is not in Git. CI reads it from the `RELEASE_KEY` and `RELEASE_KEY_PASSWORD` secrets, and a fork without them signs with the debug key of its own machine.

## Repair tickets

A critical failure opens a ticket in [SupportFlow](https://github.com/KlebersonDuarte/SupportFlow), with up to three photos. SupportFlow never holds an inspection: when it is stopped, the ticket waits and is tried again. Each ticket has its own key, so a repeated request returns the same ticket. The same failure joins a ticket that is still open.

With SupportFlow in the folder next to this one:

```powershell
docker compose -f compose.yaml -f compose.supportflow.yaml up -d --build --wait
```

SupportFlow answers at <http://127.0.0.1:5090>. Its SQL Server needs about 2 GB of memory. Without this second file everything else works and no ticket is sent. To stop everything, repeat both files: `docker compose -f compose.yaml -f compose.supportflow.yaml down`.

## Notifications

They need a Firebase project, on the free plan. Without one, the app and the server work the same and nobody is asked for permission.

| File, never in Git | Used by |
|---|---|
| `app/android/app/google-services.json` | The APK. In CI it comes from the `GOOGLE_SERVICES` secret |
| `secrets/notifications.json` | The server: a service account that can only send messages |

```powershell
docker compose -f compose.yaml -f compose.notifications.yaml up -d --build --wait
```

To have tickets and notifications together, name the three files in the same command. On Linux, the container reads the key as another user: `chmod 644 secrets/notifications.json`.

A notification carries the equipment code, the date, how many inspections are open and two identifiers. It has no names of people and no answers. An app that was force-stopped in the Android settings gets nothing until it is opened again.

## Tests

| Command | Where | What it proves |
|---|---|---|
| `dotnet test --solution InspectTrail.slnx` | `api` | Roles, versions, simultaneous requests and database permissions, on a real PostgreSQL |
| `cargo test` | `verifier` | Packages from the real server, and every way of changing one: answer, photo, signature, receipt, key and archive |
| `flutter test` | `app` | Photos, signature and seal, sign-in, board, forms, checklist versions, lost connection, a complete offline inspection, repeated and interrupted sending, update from an older phone database, small and large screens, large text |
| `docker build --target app-check .` | root | The same app checks, without installing Flutter |
| `flutter test test_system` | `app` | The code of the phone against the running API: 20 sealed offline inspections, with photos, arrive exactly once while requests are lost and the API restarts |
| `./scripts/smoke.sh` | root | The running environment, with real tokens of the emulator |
| `./scripts/tickets.sh` | root | With the real SupportFlow: it stops, an answer is lost, and exactly one ticket exists |
| `./scripts/load.sh` | root | 20 phones send sealed inspections at the same time, and the memory of each container |
| `./scripts/scan.sh` | root | OWASP ZAP attacks every request that the system uses: nothing breaks and there is no high finding |
| `./scripts/capture.sh` | root | With the encrypted connection: no answer or token can be read between the phone and the server |

The last six leave records named "Smoke", "Load" and "Unstable network" in the local database. `docker compose down -v` followed by a new start brings back the original demonstration data.

Measured on 2026-12-24, on one Windows computer with Docker Desktop:

| Check | Result |
|---|---|
| 20 phones sending for 40 seconds | 7,109 inspections, each with its receipt. 95% took at most 144 ms, and the goal was 500 ms |
| Memory of the whole environment, without SupportFlow | About 0.6 GB, and the goal was 2 GB |
| OWASP ZAP, 21,283 requests | No high finding, and no request broke the server |

What the scan still reports, and why it stays:

- **Inline styles allowed (medium).** Flutter for the web creates its styles while it runs. Inline scripts are refused.
- **Text returned as it was typed (low).** The API answers JSON that no browser opens as a page, the panel draws text instead of HTML, and the printed label escapes it.
- **`X-Powered-By` header (low).** It comes from the sign-in emulator, which exists only in the demonstration.
- **Timestamps (low).** They are the numbers that the test puts in the names it creates.

The PDF is written with [QuestPDF](https://www.questpdf.com/license/), whose community license is free for individuals and for organizations below its revenue limit. A larger company or a public agency needs its own license.

If Smart App Control blocks Flutter's shader compiler on Windows, use `flutter test --no-test-assets` or the Docker command.

## License

The code is available under the [Apache License 2.0](LICENSE). You may use, change and share it, as long as you keep the license and the [credit to the author](NOTICE). The fonts Archivo, Noto Sans and Noto Emoji keep the SIL Open Font License, with its text next to the files. QuestPDF is a dependency with [its own license](https://www.questpdf.com/license/), free for individuals and smaller organizations.
