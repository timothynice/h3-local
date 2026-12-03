# Full review — Stud0Gen 2.1.0 (build 4)

Review date: December 3, 2026. Scope covers the entire batch since the last
committed H3 Local 1.0.0 review: the Stud0Gen rename, six-model image/video
integration, local automation, media trailer, website and marketing refresh.

## Shipping matrix

| Platform | Validation | Artifact | Destination |
| --- | --- | --- | --- |
| macOS arm64 / macOS 26+ | Full Swift suite, MCP protocol, native UI/library continuity, real local agent workflow | Developer ID signed/notarized app + DMG + corresponding source | `/Applications/Stud0Gen.app`; existing website downloads |
| Static website | Source/public parity, links/media, desktop/mobile browser review | `website/public` | Existing Vercel `h3-local` production project |

No phone target/TestFlight destination exists. No new GitHub release or LinkedIn
publication is part of this delivery; the LinkedIn launch text remains a draft.
The Vercel project has no Git auto-deploy linkage; deployment is manual.

## Reviewed source and maintenance

- Reviewed app model/history/control schema, engine launch, local/offline flags,
  literal subprocess arguments, private request/status files, queue cancellation
  and UUID replay handling. The external engine stays separately installed.
- Updated README, agent-control guide, project AGENTS guidance, changelog,
  third-party/engine notes, static website/privacy and LinkedIn draft.
- Native screenshots and generated model examples are actual local outputs.
  Trailer titles/editing are separate from model inference; the trailer does
  not imply real-time generation. No narration or hosted generation was used.
- H3 native helper and FFmpeg distribution/patches remain the established route.
  The exact FFmpeg source archive is included with shipped app/source downloads.
- Task-only render libraries, model symlinks, checkpoints, credentials, caches,
  configuration backups and disposable previews remain outside git.

## Verified checks

- 29 Swift tests pass, including existing H3/history tests and new queue,
  replay, heartbeat, input validation, model defaults and image completion tests.
- 2 Python MCP tests pass, using real stdio JSON-RPC, initialization, discovery,
  literal prompts, strict arguments, status, failure and bounded waits.
- Real MCP FLUX request created a 768×448 amber-glass image in about127 seconds.
  Native job ID `72BB1D4A-E1F8-4B8E-85D6-9CBD861F42CE`.
- Real MCP queued ERNIE cancellation completed without starting a second GPU
  process. Request ID `46906CAE-C745-424B-B8DD-296DC1F67349`.
- LTX reference-image job `5950907F-E42B-4C43-B36E-169A8D82F146` uses the exact
  copied FLUX input (SHA-256 verified), requested384×256/49frames/8steps/seed214.
  Completed in 593.27 seconds: 49 unique, coherent frames at25 fps, H.264
  384×256 plus stereo48kHz AAC. Full video/audio decode passed; all49frames
  were visually reviewed. Actual sampling used3 effective steps. Input strength0.75 and
  center crop are currently fixed by the engine adapter; requested/effective
  sampling counts can differ and the runtime log is retained.
- Final trailer is exactly15 seconds,450frames,1920×1080 at30 fps, H.264/AAC.
  Full decode and a15-frame scene contact sheet passed; source footage is
  slowed from1.96 seconds to3 seconds and its quiet ambience is mixed underneath.
- Website desktop1440/mobile390 checks passed during editing; final trailer,
  downloads and deployed checks are recorded in delivery evidence below.

## User state and delivery evidence

Actual pre-install profile was identified from the running `.library.lock` at
`~/Library/Application Support/Stud0Gen`;3 history items,1 output file. The app
was gracefully closed and the library/preferences backed up to
`~/Library/Application Support/Stud0Gen Backups/20261203-004031-pre-agent-controls`.
Real trailer validation runs in a separate durable task library under `output/`.
The user's unrelated H3 Local app is left alone.

Final artifact revision, notarization IDs, ordinary-profile relaunch, MCP client
registration, deployed revision and production smoke are added after delivery.

## Limits retained

Prior six-model integration checks are in `STUD0GEN-VALIDATION.md`. They include
small/low-step video checks, with reduced Wan quality. This release does not
claim validation of every model's reference-image workflow or large/high-res
video presets. Model performance and rights remain model-specific. Clients may
need a normal restart or project MCP approval to load a newly registered server.
