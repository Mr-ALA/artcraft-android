# Testing checklists

Manual, on-device testing by human testers now lives in its own repo so this
repo stays lean (the checklists' sample files alone would otherwise bloat it):

**[artcraft-android-testing](https://github.com/Afnankabiro/artcraft-android-testing)**

## What's there

- **[Tester handbook](https://github.com/Afnankabiro/artcraft-android-testing/blob/main/tester-handbook.md)** — how testing works end to end: you need a free GitHub account to download the CI builds we give you (the handbook walks through finding the **Artifacts** section on the Actions page, with screenshots), how to edit and tick the checklists in a Markdown editor, what counts as a serious problem, and how to send a finished checklist back (completed checklist alone if no problems; checklist plus screenshots/files in one zip only if you found issues).
- **One checklist per app** — each starts with a test-record table, then a ~20-minute Quick check (every new version), a Full check, Extra checks, a “Things that have broken before” regression list distilled from real bug reports, and an advanced ADB debugging section at the bottom:

  | App | Checklist |
  |---|---|
  | WordCraft | [wordcraft-checklist.md](https://github.com/Afnankabiro/artcraft-android-testing/blob/main/wordcraft-checklist.md) |
  | PhotoCraft | [photocraft-checklist.md](https://github.com/Afnankabiro/artcraft-android-testing/blob/main/photocraft-checklist.md) |
  | FilmCraft | [filmcraft-checklist.md](https://github.com/Afnankabiro/artcraft-android-testing/blob/main/filmcraft-checklist.md) |
  | VectorCraft | [vectorcraft-checklist.md](https://github.com/Afnankabiro/artcraft-android-testing/blob/main/vectorcraft-checklist.md) |
  | GridCraft | [gridcraft-checklist.md](https://github.com/Afnankabiro/artcraft-android-testing/blob/main/gridcraft-checklist.md) |
  | EffectCraft | [effectcraft-checklist.md](https://github.com/Afnankabiro/artcraft-android-testing/blob/main/effectcraft-checklist.md) |
  | ArtCraft Launcher | [launcher-checklist.md](https://github.com/Afnankabiro/artcraft-android-testing/blob/main/launcher-checklist.md) |

- **Sample files** per app under `samples/` in that repo, also distributed as one zip per app from the [samples-v1 release](https://github.com/Afnankabiro/artcraft-android-testing/releases/tag/samples-v1): PhotoCraft photos/layered files/camera RAW, FilmCraft test clips in several codecs plus audio/captions, VectorCraft example drawings (native/SVG/PDF/EPS), GridCraft generated workbooks (XLSX/XLS/ODS/CSV) including a big-workbook performance sample, EffectCraft transparent/Lottie samples (reusing the FilmCraft media), and Launcher device-state recipes with the app catalog pulled directly from this repo's `launcher/apps/artcraft-launcher-android/app-catalog.json`. Each samples folder has a guide saying what each file is for and where it came from.

More app checklists will be added to that repo in the same style as coverage grows.

## Device Coverage & Status Matrix (This Fork)

Target baseline for `Mr-ALA/artcraft-android`: **Android 12 (API 31+) / HarmonyOS 4.3**, `arm64-v8a`, high-DPI 120Hz tablet display.

> **Honesty note:** A green CI build only verifies compilation, APK size (`>= 1 MB`), ZIP integrity (`unzip -tq`), and APK signature (`apksigner verify`). It does **not** certify runtime behavior across all 47 catalog apps.

| App Family | Representative Apps | External Checklist | Core Checks | Device Status |
| --- | --- | --- | --- | --- |
| **Launcher & Updates** | ArtCraft Launcher | Yes (`launcher-checklist.md`) | Install, Obtainium filter, self-update button, app install/update version compare | **Verified on tablet** (API 31 / HarmonyOS 4.3) |
| **Video (`AMediaCodec`)** | FilmCraft, PicassoSuite | FilmCraft only | Launch, `File ▸ Import` SAF picker, local storage access, playback, timeline | **FilmCraft SAF verified on tablet**; PicassoSuite CI-built only |
| **Raster / Photo** | PhotoCraft, LightCraft, PaintCraft, PixelCraft | PhotoCraft only | Launch, SAF open/save, stylus pressure/hover, canvas pan/zoom | **CI-built only** (pending full checklist) |
| **Vector / Layout / Motion** | VectorCraft, DesignCraft, EffectCraft, AniCraft, FigCraft, DiagramCraft, TraceDraw | VectorCraft & EffectCraft only | Launch, font discovery, SAF import/export, rotate/lifecycle | **CI-built only** (pending full checklist) |
| **Office & PDF** | WordCraft, GridCraft, DeckCraft, PdfCraft, NoteCraft, CapsuleCraft, Ferrite | WordCraft & GridCraft only | Launch, IME soft keyboard, SAF open/save, printing | **CI-built only** (pending full checklist) |
| **Audio (`AAudio`)** | SoundCraft, ProWave, Transit | None yet | Launch, `RECORD_AUDIO` permission, playback latency | **CI-built only** (untested on device) |
| **3D / CAD / Engineering** | CadCraft, MaterialCraft, TextureCraft, SubCraft, SolidCraft, BIMCraft, PCBCraft, FieldCraft, EarthCraft, MapCraft, HumanMotionCraft, ClothCraft, RustGIS, PaperCraft | None yet | Launch, Vulkan/GLES 3.2 viewport, memory stability, SAF open/save | **CI-built only** (untested on device) |
| **IDE / Termux Bridge** | Coiman IDE Tablet, Coiman IDE Mobile, RSCode | None yet | Launch, Termux shim, LSP/Git, external keyboard | **CI-built only** (untested on device) |
| **External Pre-built APKs (7)** | Keydeck, Values, Letters, ProCraft, CapCraft, Concat, ShapeCraft | None in this repo | Installed directly from authors' GitHub Releases via `app-catalog.json` | **Maintained externally** |

## How this fits with testing in this repo

This repo keeps the **automated** side of testing: the unit test suite in `test/`,
the quality-gate runner (`scripts/test_all.sh`), release-tag auditing, and the CI
build gates — see the [Tooling & Testing Guide](tooling-and-testing.md) and the
[CI/CD Workflow](ci-workflow.md).

The testing repo holds the **manual** side: human testers running real devices
against CI builds before a release. Found a bug while manual testing? Describe it
beside the line in the checklist as the handbook says, and file it at
[Mr-ALA/artcraft-android/issues](https://github.com/Mr-ALA/artcraft-android/issues).
When a manual-testing bug is fixed, add one plain line to that app's “Things that
have broken before” list in its checklist there, so it gets re-checked on every
future release.
