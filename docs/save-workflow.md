# Save workflow

## Destinations and policy

- Repository: `timothynice/h3-local`, ordinary integration branch `main`.
- macOS arm64 app: `/Applications/Stud0Gen.app`, user library in Application Support
  unless the running process explicitly selects another library. Identify the
  actual `.library.lock` before replacement; back up after graceful shutdown.
- Public website: existing Vercel project `h3-local`, production alias
  `https://h3-local.vercel.app`, root `website`, static output `public`.
  This project has no linked Git auto-deployment as verified December 3, 2026.
- Website downloads: `Stud0Gen.dmg`, `Stud0Gen-Sources.zip`, `SHA256SUMS.txt`
  under ignored `website/public/downloads/`. Keep corresponding FFmpeg source
  in app/source artifacts. Public DMGs must be signed/notarized and stapled.
- No iOS target, TestFlight route or App Store review route exists in this repo.
- LinkedIn text is a draft. Updating it does not authorize posting to LinkedIn.
- Do not create a new GitHub release or hosting destination merely to save.

## Levels

| Level | Validation | Delivery |
| --- | --- | --- |
| Checkpoint | Inspect complete diff/untracked files and secrets | Commit/push main; no deployment |
| Fast | Focused tests, build, signing, isolated native smoke | Commit/push and safe local Applications install; marketing/site deployment deferred |
| Full | `swift test`; `python3 -m unittest discover -s Tests/MCP`; shell/Python syntax; `python3 scripts/check-site.py`; real agent-control generation when inference/control changes; native continuity; desktop/mobile site and trailer review; accumulated docs/changelog/marketing review | Commit/push main, signed local install, notarized DMG+source archive, manual production Vercel deployment and deployed smoke |

## Full release sequence

1. Read `AGENTS.md`, inspect branch/remotes/account, fetch and compare remote main.
   Inspect the entire batch. Keep private prompts/weights, credentials, runtime
   caches, backups and disposable render outputs out of git.
2. Run selected checks; record real reviewed evidence and remaining limitations
   in `docs/release-review.md`. A test launch uses a separate task-owned library.
3. Update marketing version/build in `scripts/build-app.sh` monotonically.
   Commit product source before final packaging; build embeds source revision.
4. Run `scripts/build-app.sh`. It signs app, CLI and nested runtime dependencies.
   Public packaging/notarization uses `scripts/package-release.sh`; credentials
   are supplied by environment or an existing local keychain profile, never
   stored in git. Keep notarization receipts under ignored `release/`.
5. Close only task-owned test app, preserve the user's actual live profile and
   preferences, install, then perform an ordinary icon launch without test env.
   Verify original profile identity and representative history/output counts.
6. Copy final DMG, source archive and checksums to website downloads. Publish
   through `vercel --prod --yes` from `website/` (established linked project).
   Verify Ready state, deployment alias, site/trailer, artifact sizes/checksums.
7. Push any verified review record, confirm local main equals origin/main and
   no unintended working changes remain. Report source SHA, build, installed
   app, production URL and trailer, along with any concrete incomplete checks.

The application code is MIT; separately installed Draw Things inference is
GPLv3 and model rights remain separate. Never bundle that external engine into
this app's distribution without revisiting its licensing guidance.
