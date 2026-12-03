# Stud0Gen validation — December 2, 2026

Apple M4 Max, 64 GB unified memory, macOS 26. Existing checkpoints on
`/Volumes/Fast HD/AIModels`; official Draw Things CLI v26.1128.0 installed
separately in Application Support. No cloud generation or weight downloads.

## Application

- `swift test`: 18 tests passed (9 core, 9 app integration).
- Native UI: all six requested recipes show Installed; model selection resets
  appropriate settings; image/video controls switch; sticky Generate/Cancel
  controls remain visible while settings scroll. Overlay scroll indicators do
  not reserve content width.
- Existing three-item H3 library copied into Stud0Gen; original preserved.
  Native playback of copied H3 output passed.
- Model history retains model ID, prompt, negative prompt, dimensions, seed,
  steps, guidance, frames, fps and reference-image path. Reference images are
  copied into their generation folder. Legacy history decodes as H3.
- Image completion, thumbnail generation and persisted Completed state tested
  through a controlled subprocess. Existing failure/cancellation/recovery,
  library lock and resumed-download tests pass.
- Developer ID signed app built and installed at `/Applications/Stud0Gen.app`.
  Strict nested signature verification passed. This is a local development
  build, not a newly notarized public release.
- UI screenshot: `output/stud0gen-ui.png`.

## Real model checks

All six checkpoints resolve offline through the official engine. Real inference
checks are performed sequentially to avoid competing for unified memory. Logs,
outputs and detailed measurements are under `output/stud0gen-smoke/` (ignored
by git).

| Model | Check | Result |
| --- | --- | --- |
| FLUX.2 klein KV | 512², 4 steps | Clean red teapot image, 141 seconds |
| ERNIE Turbo | 512², 8 steps | Clean ceramic teapot image, 94 seconds |
| Wan 2.2 TI2V | 256², 9 frames, 4 steps | H.264 MP4, 24 fps, 0.375 seconds; low-step image quality remains unvalidated |
| LTX-2.3 distilled q8 | 256², 9 frames, 4 steps | Coherent teapot across all nine frames, 25 fps H.264 + stereo AAC, 393 seconds |
| LTX-2.3 distilled 8-bit S | 256², 9 frames, 4 steps | Coherent teapot across all nine frames, 25 fps H.264 + stereo AAC, 477 seconds |
| SDXL Base | 1024², 25 steps | Clean red teapot and cup on oak, 73 seconds; visually reviewed |

Short low-resolution video checks establish local inference, encoding and
playback. They do not establish quality at all resolutions, long clips or every
reference-image workflow. Larger jobs and cold model loading can take minutes.
The original H3 runtime evidence remains in `VALIDATION.md`.

## Agent workflow and trailer — December 3, 2026

- Current full suite:29 Swift tests and2 real-stdio MCP tests pass.
- MCP generated a768×448 FLUX.2 amber-glass image in126.99 seconds. CLI
  reused its exact saved input in LTX-2.3 8-bit S:384×256,49frames at25fps,
  completed in593.27 seconds. All49frames are coherent and unique; H.264
  and stereo48kHz AAC fully decode. Requested8steps led to3 effective
  sampling steps with fixed reference strength0.75; runtime logs are retained.
- A queued ERNIE job was cancelled through MCP without starting another GPU
  process. Replay, cancellation starvation and malformed requests have tests.
- Trailer uses these actual outputs and a native app screenshot, edited to
  exactly15 seconds at1920×1080/30fps with quiet LTX ambience. Full decode and
  scene contact sheet passed. This is an edited presentation, not live speed.
- Final signed/notarized release, client setup, ordinary-profile relaunch and
  production website evidence are retained in `docs/release-review.md`.
