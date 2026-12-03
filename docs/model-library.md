# Model library and settings

The model picker shows strengths, hover help, and expandable tradeoffs/limits.
Model setup shows required filenames, missing-file status and actual weight sizes.
Sizes include shared encoders/VAEs, so adding per-model totals overcounts shared
storage. Original Hugging Face source downloads are listed separately. Partial
installations show bytes present, not a full download estimate. Disk size does
not estimate generation memory use.

## Add a new model from Hugging Face

1. Open **Model setup → Add from Hugging Face**. Enter a public repository ID
   (`owner/model`) or its Hugging Face repository URL and choose **Look up**.
2. Choose a top-level, single-file `.safetensors` checkpoint from the dropdown.
   Each file shows its published source size. Read the linked model card/license.
3. Choose **Download & add model**. The app pins the repository commit, downloads
   resumably over HTTPS, and verifies the source size and LFS SHA-256. Allow at
   least four times the source size on the library drive for source, converted
   checkpoint, temporary data and companions. This is a conservative preflight,
   not a guarantee that every set of companion files fits.
4. The separately installed Draw Things CLI inspects the architecture before
   conversion. Standard **Stable Diffusion 1.x** and **SDXL Base** are supported.
   Other architectures and specialized Turbo, Lightning, LCM, Hyper, inpainting,
   refiner, ControlNet, LoRA and instruction-editing recipes are rejected. A
   repository listing is not itself a compatibility guarantee. The engine must
   successfully inspect and convert the selected checkpoint.
5. Required existing companion weights are copied individually when available;
   the originals stay unchanged and inference does not depend on their drive.
   Missing companions are downloaded by the engine's explicit `models ensure`
   command. The recipe is added only after its required files are present. The
   original checkpoint and existing Draw Things files are not overwritten.
6. The new model is selected automatically. SD 1.x starts at 512 × 512; SDXL at
   1024 × 1024. Both start at 25 steps/guidance 7 and expose their family canvas,
   step and guidance dropdowns, negative prompts and reference images. These are
   family starting points, not checkpoint-specific quality claims.

Only public, ungated repositories are supported; no Hugging Face tokens are
stored. Sharded Diffusers repositories, subdirectory artifacts and pickle model
formats are not accepted. Model installation uses the network; inference stays
local/offline. Stop install terminates the active install process or cancels hash
verification; the source cache remains for a later resume. Failed/cancelled
conversions may leave an unregistered folder under `Models/` with install logs.
Choosing the same complete installed source again selects its existing recipe.

## Guidance and persistent recipes

Imported models have their own stable IDs, pinned source URLs, checksum, file
list and engine specification. Recipes are written atomically to the library's
`imported-models.json` by the native app. The CLI/MCP read the same library's
recipes, so `models`, `schema`, validation, queued jobs, reuse and relaunch all
resolve imported IDs. Generations retain the model ID and explicit settings.
Keep recipe metadata when archiving/moving the library.

Model setup → **Checkpoint notes & recommended defaults** lets you select this
checkpoint's default steps/guidance and save strengths, weaknesses, limitations
or prompt tips from its author. Notes appear in the selected-model guide and
hover help. A pinned model-card link remains available; a best-effort local text
snapshot of the card is saved during import and can be expanded offline. The app
distinguishes family guidance from checkpoint-specific notes; it does not invent
model-specific strengths from a filename. Saving defaults for the selected model
resets the composer to the updated recipe.

Imported inference uses its saved engine specification and own model directory,
without consulting another app's custom model definitions or cache. Existing
built-in community recipes retain their previous metadata lookup behavior.

## Manage models

Adding/removing models from the picker is persistent and keeps weights on disk;
at least one model must remain. “Add model folder” changes the active built-in
Draw Things folder and restores complete built-in recipes found there. Imported
models keep their individual library directories and remain available when that
folder changes.

“Trash checkpoint” requires confirmation and removes only the primary checkpoint;
shared companions, original source downloads and recipe metadata remain. Restore
it from macOS Trash to undo. Models shared with other apps can affect those apps
when trashed. H3 retains its existing download/repair workflow.

Canvas, duration, steps and guidance update when selecting a model. Switching
clears reference/negative prompts; H3 returns to its fast adapter. Images omit
duration. Distilled built-in recipes recommend guidance 1. Reused settings outside
presets remain visible as “reused” selections. Reference images retain the bridge's
fixed 0.75 strength/center crop behavior.

## Validation — December 3, 2026

- 35 Swift tests and both MCP stdio tests passed. Coverage includes repository and
  pinned-artifact validation, architecture/mode rejection, registry persistence,
  custom CLI defaults, checkpoint-specific notes/settings, and saved engine-spec
  staging independent of another app's container.
- Native UI imported `Lykon/DreamShaper`'s `DreamShaper_8_pruned.safetensors` from
  revision `228d79cb20811466f5c5710aa91f05dabd0b8a14`. Source: 2,132,625,894 bytes,
  SHA-256 `879db523c30d3b9017143d56705015e15a2cb5628762c11d086fed9538abd7fd`.
  Engine inspection detected `v1` / modifier `none`. Offline conversion succeeded;
  the existing CLIP encoder was reused and the missing VAE was downloaded.
- A real CLI-submitted job ran through the native app with the imported ID:
  512 × 512, 25 steps, guidance 7, seed 42. The PNG/thumbnail/history completed in
  10.70 seconds; the engine reported 7.38 seconds including loading. The resulting
  ceramic teapot image was visually checked. This is one functional checkpoint
  test, not a quality or performance benchmark for every compatible model.
- An initial external-encoder render was explicitly cancelled after an I/O stall.
  The successful render used a local copy of the same installed encoder. Imported
  installation now copies reused companion files locally instead of linking them
  to the external source drive. The source checkpoint/encoder were unchanged.
- Native UI saved 30 default steps plus checkpoint notes, verified updated hover
  help/composer controls, then quit and relaunched to verify persistence. CLI
  `models` also returned the updated defaults/notes.
- All work used an isolated library and review app; the installed app and user's
  original library were left unchanged. Small receipts, install logs and the
  reviewed output are retained under ignored `output/hf-import-evidence/`.
