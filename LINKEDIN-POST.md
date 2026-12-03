# LinkedIn launch post — draft

I wanted to try local AI video on my Mac. Getting a useful result took a little more than downloading a model.

After tracing a green-noise failure to temporary weight paging on an external ExFAT drive, I patched the runtime and built H3 Local: a lightweight, native Mac workspace for MiniMax H3.

Write a prompt. Pick a resolution, clip length and seed. Generate video with stereo audio, replay it in the app, and keep the settings with every result.

It includes a patched runtime, resumable model setup, generation history, cancellation and MP4 export. No hosted generation service or generation-credit subscription.

An early local test on my M4 Max produced a 2.33-second clip in 11m 21s using the four-step pi-H3 adapter and cached prompt conditioning. Fresh prompts and larger clips take longer. This is a tool for exploring local generation, not a claim of instant video.

Huge credit to MiniMax, nihui and the ncnn contributors, Hansheng Chen and the pi-H3 collaborators, and the MoltenVK, LLVM, FFmpeg and supporting library teams. Their work powers the generation; I built the Mac interface and integration.

Download, requirements, demo and source: https://h3-local.vercel.app/

This release requires Apple silicon, macOS 26+, 48 GB+ unified memory, about 128 GB of models and additional scratch space.

#LocalAI #macOS #SwiftUI #AIVideo

---
Suggested attachment: the real H3 Local app screenshot and the short teapot demo.
This is a prepared draft; it has not been posted to LinkedIn.
