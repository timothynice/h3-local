# H3 Local

A native SwiftUI Mac workspace for MiniMax H3, by **Timothy Nice**. Independent
of MiniMax and the upstream runtime authors.

## Requirements

- Apple silicon, **macOS 26 or later**. This release includes dependencies built
  for macOS 26 and deliberately does not claim compatibility with older systems.
- At least 48 GB unified memory; 64 GB or more recommended. Tested on an M4 Max
  with 64 GB. Larger presets are experimental and substantially slower.
- Approximately 128 GB of model storage, plus **45 GiB free scratch space** after
  installation. A fast external SSD can hold models and scratch files.
- Internet for initial downloads only. No Python, Homebrew, account, paid API,
  or hosted inference service required by the installed application.
- Model license eligibility. The **US, EU, UK and Republic of Korea require
  separate authorization from MiniMax**. See the full bundled model license.
  The application is MIT licensed; this does not grant rights to model weights.

## Install and use

1. Open the signed/notarized DMG and drag **H3 Local** to Applications.
2. Open Model setup. Select the parent folder containing `h3/` and `adapters/`.
   Existing model files can be reused. Select an empty folder to download them.
3. Download / repair models, or Verify existing files. Downloads resume after
   interruption; pinned upstream revisions and SHA-256 hashes validate weights.
4. Enter a prompt, select a resolution and clip length, and Generate video.
   Start with 384 × 256, 56 frames, Fast · 4 steps. Allow several minutes for
   initial text encoding and model loading. The app prevents idle system sleep
   during a generation; closing the lid or manually sleeping the Mac can still
   interrupt work.

Each generation saves its prompt, seed, settings, original WebM, MP4 preview,
poster and runtime log in `~/Library/Application Support/H3 Local/`. Search the
library, reuse settings, export videos or Show in Finder. Past MP4 files can be
imported; their unavailable generation parameters are not reconstructed. Deleting
a generation moves its folder to macOS Trash. Quitting during a task requires
confirmation; unfinished jobs are marked Interrupted next launch, never retried
automatically.

Base · 49 steps is experimental: it is the original 50-point schedule, far slower
than the four-step adapter, and has not been fully rerendered after the paging
fix. The default four-step route is the locally validated path.

## Privacy

No telemetry, accounts or upload service. Prompts and videos stay on the Mac.
Setup downloads directly from Hugging Face/CDN servers. Credit/license links
open your browser. The marketing site uses Vercel. See the site
privacy page for details.

## Build

Requires Xcode command-line tools and Swift 6. App code uses Swift 5 language mode
for compatibility with framework delegate APIs. `swift test` runs core tests.
`swift build -c release` builds the native app executable.

Build the patched runtime from the pinned source and patches under `patches/`
using `scripts/build-runtime.sh`. It checks out the upstream repo and recursively
fetches its pinned submodules. `scripts/build-app.sh` looks in
`vendor/h3-ncnn-vulkan` by default; set `H3LOCAL_RUNTIME_ROOT` to use a different
checkout.

`scripts/build-ffmpeg.sh` builds the unmodified FFmpeg 8.0.1 source archive with
only the codecs and muxers needed for preview conversion. GPL/nonfree components
and network access are disabled. The app invokes FFmpeg as a separate executable.
The exact source archive is included with the application and source release.

`scripts/build-app.sh` assembles the app, relocates OpenMP into the bundle and
signs nested executables and libraries before signing the app. Set your own
Developer ID identity in the script. Notarization requires your own Apple
credentials; no credentials are stored in this repository or release.

The ExFAT initialization patch is enabled with `NCNN_INITIALIZE_WEIGHT_FILE=1`.
The app uses 16 GiB process / 24 GiB Vulkan budgets, a scratch folder on the model
drive, and strips diagnostic/cache environment overrides. Model bytes are never
modified. Runtime comparison evidence is summarized in `VALIDATION.md`.

## Credits and licenses

See [THIRD-PARTY.md](Resources/THIRD-PARTY.md). MiniMax, nihui, Tencent/ncnn,
the pi-H3 authors, Khronos/MoltenVK, LLVM, FFmpeg and the codec/library contributors
made this possible. Complete third-party licenses are bundled in the app.

Report bugs or suspected misuse using the project's GitHub issue tracker. Include
the app version, Mac model, selected preset and relevant log excerpt, removing
private prompts and paths before posting.
