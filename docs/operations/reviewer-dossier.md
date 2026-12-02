---
title: "Lexdar: Reviewer Dossier (product, technical and production-readiness)"
type: operation
created: 2026-12-02
updated: 2026-12-02
sources:
  - code: Lexdar/LexdarApp.swift
  - code: Lexdar/Models/ScanStore.swift
  - code: Lexdar/Models/RenovationPlan.swift
  - code: Lexdar/Models/FloorPlan.swift
  - code: Lexdar/Models/CostModel.swift
  - code: Lexdar/Models/CostService.swift
  - code: Lexdar/Scanning/RoomCaptureCoordinator.swift
  - code: Lexdar/Scanning/RoomSceneBuilder.swift
  - code: Lexdar/Scanning/RenovationSceneView.swift
  - code: Lexdar/Scanning/ItemModels.swift
  - code: Lexdar/Views/BlueprintEditorView.swift
  - code: Lexdar/Views/LANSyncView.swift
  - code: .github/workflows/build-ios.yml
verified_at: af2c058
---

# Lexdar: Reviewer Dossier

**Subject:** Lexdar, a native iPad and iPhone app for LiDAR room scanning, floor plans and renovation planning.
**Code reviewed against:** branch `claude/gracious-fermi-jvbckv`, code at commit `af2c058` (documentation commits since then do not change the app).
**Prepared:** 2 December 2026.
**Purpose:** give an outside reviewer everything needed to judge the app and its development state honestly, alongside the screenshots listed in Appendix A.

## 0. How to read this document

**Rule of this dossier:** successful compilation is not acceptance. Every capability carries one of the statuses below, and the evidence for it.

| Status | Meaning |
|---|---|
| IMPLEMENTED | Code exists and compiles in CI. Says nothing about whether it works. |
| PARTIAL | Some of the intended behavior exists; the gap is described. |
| DEVICE-TESTED: WORKS | Seen working on a real iPad. |
| DEVICE-TESTED: DEFECT | Seen on a real iPad with a defect. |
| UNTESTED | Compiles in CI; never seen running. |
| FAILING | Reported not working on a real iPad. |
| BLOCKED | Cannot proceed until something outside the code is resolved. |

**Evidence sources.** (a) Source code and git history. (b) CI results (GitHub Actions compile check). (c) Screenshots and written reports from the owner using the app on an iPad Pro. (d) Public data sources named in Appendix D. No automated tests exist. The author of the code is an AI coding assistant (Claude) working with the owner, so the code has had no independent human review before this one.

**What the author could not do.** The development environment is Linux. It cannot run iOS apps, the iOS Simulator, RoomPlan or LiDAR. Everything about runtime behavior therefore comes from the owner's device reports, not from the author's own testing.

## 1. Executive summary

**What it is.** A native Swift/SwiftUI app that scans a room with the iPad's LiDAR scanner (Apple RoomPlan), shows it in 3D, lets the owner remove or draw walls, change floor and wall finishes, place furniture, fixtures, stairs, roofs and landscaping from a built-in catalog, draw dimensioned blueprints by hand, estimate renovation cost by ZIP code, and export plans (PDF, PNG, DXF, IFC, OBJ, PLY, XYZ, CSV, JSON).

**Size and age.** 48 Swift files, 10,454 lines, 49 commits made between 2 November and 2 December 2026. No third-party packages. No backend, no accounts, no analytics.

**Where it really stands.**

1. **Breadth is real.** The subsystems named above all exist as source code and compile on every recent commit.
2. **Runtime proof is thin.** Only installation, the basic scan, scan list, floor-plan generation and Apple's built-in 3D preview have been seen on a device. Of those, the scan was incomplete for an open-plan space and the generated floor plan showed a room area of 0 sq ft.
3. **The core editing tools were reported not working** after earlier builds (finishes and furniture). Fixes and on-screen diagnostics were pushed in `af2c058`; the fix has not been confirmed on a device.
4. **Architecture has a known weakness.** The 3D renovation editor and the 2D blueprint use two separate data models. Edits in one do not appear in the other, in the cost estimate, or in the exports. A single canonical property model is the agreed fix.
5. **Quality assurance is minimal.** No automated tests, no crash reporting, no performance measurement, no accessibility audit.
6. **It is not production-ready.** It has not been run from Xcode with debugging, has no verified signing path, and its estimator uses unverified starter prices.

**Headline risks.** Unproven runtime behavior; disconnected editing pipelines; a fragile multi-room merge; deprecated SceneKit; unverified cost data; LAN sync over plain HTTP with a token stored unencrypted; no tests.

## 2. Product definition

**Problem.** Homeowners and small contractors plan renovations with tape measures, sketches and guesses. Scanning apps capture a room but stop there; design apps ignore the real building; estimating happens elsewhere.

**Intended workflow (single app, no extra hardware):**

1. Scan an existing room, or several rooms, with LiDAR.
2. Reconstruct a dimensioned 2D plan and a 3D model.
3. Redesign: remove or add walls, change finishes, place objects, add stairs, roofs, landscaping.
4. Keep several renovation scenarios per scan without changing the original scan.
5. Estimate a preliminary cost and a shopping list for the plan.
6. Produce documents: blueprints, schedules, interchange files.

**Intended users.** Homeowners planning their own renovation; secondarily, small contractors and designers. The owner's stated mission is to give homeowners the tools to plan and save money.

**Explicit non-claims.**

- Not structural, electrical or plumbing engineering. The app never states that a wall is safe to remove. Load-bearing markings are the user's own notes.
- Cost output is a planning estimate, not a quote.
- Code checks are general guidance from common US model codes, not a code-compliance determination.
- No claim of photorealistic capture or textured scanning. RoomPlan produces parametric geometry, not photographs.

## 3. System specification

| Item | Value |
|---|---|
| Platforms | iPadOS and iOS 17.0 and later (device families iPhone and iPad; tested only on iPad) |
| Hardware needed to scan | Device with LiDAR scanner (iPad Pro 2020 or later, iPhone Pro models). Browsing and editing saved scans does not need LiDAR |
| Languages and UI | Swift (language mode 5), SwiftUI, with UIKit bridges for SceneKit and gestures |
| Apple frameworks | RoomPlan, ARKit, SceneKit, QuickLook, PDFKit, PencilKit, PhotosUI, Foundation, simd |
| Third-party dependencies | None |
| Bundle identifier / version | `com.lexdar.app`, version 1.0 (build 1) |
| Permissions requested | Camera (scanning); Local Network (only when "Sync to Desktop" is used) |
| Network access | HTTPS to `api.zippopotam.us` (ZIP lookup) and `fred.stlouisfed.org` (two public data files); optional plain-HTTP calls to an address the user types, on their own network |
| Storage | Local files and UserDefaults on the device. No cloud, no account |
| Languages supported | English only. US units and US-centric cost and code data |
| Build system | Xcode project generated by a script (`project.pbxproj` is not hand-edited in Xcode); CI builds with Xcode 16.4 on GitHub's macos-15 runner |
| Owner's current toolchain | Xcode 27 beta, iOS 27.3 SDK, targeting an iPad Pro 13-inch (M5) on iPadOS 27 developer beta. Compatibility with this newer toolchain is **untested** |
| Distribution so far | Unsigned `.ipa` from CI, installed with Sideloadly using a free Apple ID (7-day expiry) |

## 4. Architecture

### 4.1 Layers

| Layer | Folder | Responsibility |
|---|---|---|
| App shell | `Lexdar/LexdarApp.swift` | Tab navigation (Scans, Floor Plans), shared stores |
| Models | `Lexdar/Models` | Codable data, catalog, pricing, persistence |
| Scanning and 3D | `Lexdar/Scanning` | RoomPlan capture, scene building, 3D editor, item models, textures |
| Views | `Lexdar/Views` | Lists, detail screens, blueprint editor and renderers, exports, estimate, measure, sync |

### 4.2 Core data models

| Model | Holds | Origin |
|---|---|---|
| `ScanProject` | Name, date, floor area, flag for showing detected objects | Saved when a scan is finished |
| `CapturedRoom` (Apple) | Walls, doors, windows, openings, objects, floors from RoomPlan | Stored as `room.json` (Codable) |
| `RenovationPlan` | Removed wall IDs, surface material overrides, placed items, hidden objects, added walls | Layered on one scan; many plans per scan |
| `PlacedItem` | Catalog item ID, 3D position, scale, rotation | Part of a renovation plan |
| `FloorPlan` | Walls, openings (door, window, opening, with styles), rooms, annotations, stairs, symbols, notes, floor level | Generated from a scan or drawn by hand |
| `CatalogItem` | ID, name, category, dimensions, color, shape | Static data bundled in code |
| `CostSummary` and `Pricing` | Estimate lines and the price factors that scale them | Computed on demand; local price edits saved per ZIP |

### 4.3 Storage layout (on device)

```
Documents/Scans/<scanID>/metadata.json     scan record
Documents/Scans/<scanID>/room.json          full CapturedRoom
Documents/Scans/<scanID>/model.usdz         Apple's parametric 3D export
Documents/Scans/<scanID>/Plans/<id>.json    renovation plans
Documents/FloorPlans/<id>.json              floor plans
UserDefaults                                settings, ZIP, state, price edits, LAN sync address and token
```

All records are JSON written with Codable. New fields are optional so older files still decode. There is no schema version number and no migration code. Saving happens at specific actions, not continuously.

### 4.4 Known structural issue: two geometry pipelines

The 3D editor works on `CapturedRoom` plus a `RenovationPlan`. The blueprint, PDF, DXF, IFC and mesh exports work on `FloorPlan`. A floor plan is a one-time conversion of a scan (`RoomPlanImporter`). Walls drawn or removed in the 3D editor are not in the blueprint, schedule or exports. This is the highest architectural priority after runtime stabilization (see Section 13).

### 4.5 Rendering

SceneKit (deprecated by Apple in favor of RealityKit, still functional). The 3D editor rebuilds the whole scene on every plan change. A shared scene builder produces room geometry (walls with baseboards, doors and windows with trim, polygon floors, placed items). 70 or so procedural item models are composed from primitives (`ItemModels`). Surface textures are drawn procedurally and cached (`MaterialTextures`). No external 3D or image assets are used.

## 5. Capability inventory and status

| # | Capability | What it does | Status | Evidence and notes |
|---|---|---|---|---|
| 1 | Install on iPad | Unsigned IPA signed by Sideloadly with a free Apple ID | DEVICE-TESTED: WORKS | Owner ran the app. Profile trust and Developer Mode were required |
| 2 | LiDAR room scan | RoomPlan capture, Finish, Save | DEVICE-TESTED: DEFECT | Produced models. An open-plan area past an opening (kitchen beyond dining room) was not captured. Walls on three of four sides in one scan |
| 3 | Multi-room scanning | "Finish Room", "Scan Next Room", merge into one scan | UNTESTED (buttons seen on device, 2 Dec) | The Finish Room, Scan Next Room and Save Scan buttons appeared after a capture. A merged two-room save has not been observed. Merge uses RoomPlan JSON key names that are not documented |
| 4 | Live 3D preview while scanning | Small rotating model during capture | DEVICE-TESTED: appears (2 Dec) | A shape was visible during scanning. How it grows as walls are found has not been checked |
| 5 | Furniture and fixtures switch | Hide or keep detected objects in saved scan | UNTESTED | |
| 6 | Scan list and detail | Browse scans, summary, object counts | DEVICE-TESTED: WORKS | Seen in screenshots |
| 7 | 3D model, Apple Quick Look | Apple's built-in viewer of the exported model | DEVICE-TESTED: WORKS | Plain white geometry; cannot show textures |
| 8 | 3D model, app viewer | Orbit view with shading, baseboards, door and window trim | UNTESTED | Added `e139011` |
| 9 | Floor plan from scan | Convert scan to editable plan with dimensions, door arcs, window symbols | DEVICE-TESTED: DEFECT | Walls, door arc and window symbols drew. Room area showed 0 SF. Cause identified (floor outline read in wrong coordinate space) and fixed `e139011`; fix unverified |
| 10 | Renovation editor: floor finish, wall finish, placing items | Tap a surface to apply a finish; drop and drag catalog items | FAILING | Owner reported none worked. Fixes and on-screen tap messages in `af2c058`; unverified |
| 11 | Draw wall, remove wall, Before/After, level menu | Add walls by dragging, toggle existing walls, view original, choose story | UNTESTED | Earlier builds had placement problems that were fixed; no confirmation. Levels only move placement height; no floor slab or stairwell opening |
| 12 | Catalog | 384 items, 16 categories, procedural shapes and textures | UNTESTED | Appearance never seen on a device. Count verified from source |
| 13 | Cost estimate and shopping list | ZIP lookup, state price-level scaling, live trend indexes, per-line local price edits, text and CSV share | UNTESTED | Starter prices (147 keyword rules) are the app's own estimates, unverified |
| 14 | Blueprint editor | Draw walls with snapping and exact length, doors, windows, openings with styles, stairs, rooms, notes with photos, Pencil markup, undo and redo | UNTESTED | |
| 15 | Wall types, symbols, plan checks | Load-bearing note, 22 electrical, plumbing, data and safety symbols, rule-based checks | UNTESTED | Symbols not in 3D view or IFC/mesh exports |
| 16 | Exports | PDF, PNG, DXF (12 layers), IFC4, OBJ, PLY, XYZ, CSV, JSON, AR view | UNTESTED | An IFC prototype was validated offline in separate Python code. The app's own exports have not been opened in outside software |
| 17 | AR tape measure | Camera plus LiDAR point-to-point measure | UNTESTED | |
| 18 | Property summary | Group plans by property and floor | UNTESTED | |
| 19 | LAN sync | Send plans as JSON to a desktop receiver | DISABLED | Switched off in code on 2 Dec (`LANSyncView.isEnabled = false`) until the transfer is encrypted and the token is kept in the Keychain. See Section 10 |
| 20 | Renovation summary PDF | Wall removals, materials, item list | UNTESTED | |
| 21 | Automated tests | Geometry, persistence, estimating, exports | NOT PRESENT | No test target |
| 22 | Signed builds and TestFlight | Archive job in CI | BLOCKED | Job exists but signing is not configured |
| 23 | Run from Xcode with debugging | Real logs and breakpoints on the iPad | DEVICE-TESTED: works for the scan screen (2 Dec) | The app ran from Xcode 27 beta on an iPad Pro (M5, iOS 27.3). The Design & Renovate flow has not yet been run from Xcode |

## 6. Subsystem notes

### 6.1 Scanning (`Scanning/RoomCapture*`, `RoomPlanImporter`)

- Wraps Apple's `RoomCaptureView` and `RoomCaptureSession`. RoomPlan expects closed rooms with fairly straight walls; open-plan spaces, curved soffits and ceiling fans reduce or truncate its result.
- Multi-room flow keeps one AR session running (`stop(pauseARSession: false)`), stores each processed room, then calls `StructureBuilder`. If that fails the code falls back to concatenating the rooms' JSON. The JSON key names (`walls`, `doors`, `windows`, `openings`, `objects`, `floors`) are an assumption, not documented behavior. **Planned fix:** keep each room capture separate and store its placement in the property model.
- A defect found by device screenshot: floor `polygonCorners` are in the surface's own coordinates and must be transformed to world space. The fix uses the surface transform and falls back to an outline built from wall ends.

### 6.2 Renovation editor (`RenovationSceneView`, `RenovationEditorView`, `RoomSceneBuilder`)

- Tools: Select, Remove Walls, Draw Wall, Floor Material, Wall Finish, Place Item. Plus a level menu and a Before/After switch.
- Interaction is by hit-testing named scene nodes (`wall:`, `floor:`, `placed:`, `newwall:`). Multi-part items resolve to the nearest named ancestor.
- Every tap now shows a short on-screen message of what happened or why nothing did.
- Walls the user draws are stored in the plan, not in the blueprint model. No undo stack in this editor beyond the draw-wall Undo and Clear buttons.

### 6.3 Catalog and rendering (`Catalog*`, `ItemModels`, `MaterialTextures`)

- 384 items. Families by id prefix: landscaping 42, furniture 41, wall finishes 37, flooring 33, kitchen 31, bath 31, appliances 23, exterior finishes 23, roofs 18, lighting 15, stairs 13, doors 12, outdoor and pools 22, decor 11, structures 10, storage 9, windows 7, foundations 6.
- The shape and the texture for an item are chosen by keywords in its id. Order of checks matters; an item with an unlucky id silently falls back to a plain box or flat color.
- Roofs, foundations, stairs, pools and garages are placed shapes with fixed proportions. They are not parametric building components (no pitch, overhang or span controls).

### 6.4 Blueprint and drafting (`FloorPlan`, `BlueprintLayout`, `BlueprintEditorView`, renderers)

- Shared layout code produces lines for dimensions, door and window symbols, stairs, electrical and plumbing symbols, load-bearing ticks. The screen, PDF and DXF renderers draw from the same layout.
- Snapping to wall ends and 15 degree angles; exact length confirmation; undo and redo.
- The IFC and mesh exports use the floor plan only. Symbols and load-bearing marks are not carried into them.

### 6.5 Cost estimation (`CostModel`, `CostService`, `CostData`, `CostEstimateView`)

- Method: starter price (national average, set against October 2026) multiplied by a blend of local materials and labor factors, then by trend factors. Local factors come from the US Bureau of Economic Analysis state price levels (2024): "Goods" for materials, "Services: Other" as a stand-in for labor. Trend factors come from two public series refreshed about weekly: construction materials producer price index and construction average hourly earnings.
- Limits: state-level only (every ZIP in a state gets the same factor); labor proxy is indirect; starter prices are the app's own estimates and not tied to any published price list; no supplier prices. The user can replace any line with a real local price, saved per ZIP.
- Priced: finishes by area, removed walls (demolition and patching only), new walls, placed items by count, roofs, foundations, contingency of 10 percent and a range of -15 to +25 percent.
- Not priced: structural beams, rewiring, plumbing, permits, disposal, design fees.

### 6.6 Exports

DXF is version R12 (AC1009) with 12 layers. IFC is hand-written STEP text (IFC4), not produced by an IFC library. PDF is vector. OBJ, PLY and XYZ are meshes or point sets derived from the floor plan, not sampled scan data.

## 7. Evidence log

| Date | Source | Observation |
|---|---|---|
| 26 Nov 2026 | Owner screenshots | First on-device scan: a box covering only the dining area; kitchen beyond the arch missing; walls untextured in Apple's viewer |
| 26 Nov 2026 | CI | Multi-room scanning, textures, shaped furniture, catalog, levels, cost estimate, wall types and symbols compiled. One compile error (a number type mismatch) found by CI and fixed |
| 29 Nov 2026 | Owner screenshots | Floor plan generated from the 27 Nov scan: three wall sides, door arc, window symbols, room label "0 SF"; Apple 3D model plain white with floor extending past the missing wall |
| 29 to 30 Nov 2026 | Owner report | Finishes and furniture "do not work". Triggered the floor fix (`e139011`) and tap feedback (`af2c058`) |
| 2 Dec 2026 | Owner screenshots | Xcode 27 beta installed on a new Mac; iOS 27.3 platform support selected; project opened; "Update to recommended settings" prompt declined |
| 2 Dec 2026 | Owner screenshots, Xcode run | First run from Xcode on an iPad Pro (M5, iOS 27.3): empty My Scans screen (fresh install, new bundle id); scan screen with live guidance ("Move device to start", "Move farther away") and live preview; after Finish Room, the Scan Next Room and Save Scan buttons and the multi-room message appear; about 1 GB app memory at 60 frames per second. Apple's Graphics HUD and a Game Mode warning were visible (debug only; warning key added in `bfc86a5`) |
| Throughout | CI | More than 30 compile runs on the branch. Early failures were project-file paths, a masked failure fixed with `pipefail`, and a simulator SDK mismatch on the runner. The latest commit compiles |

## 8. Quality assurance state

| Practice | State |
|---|---|
| Automated unit or UI tests | None |
| CI | Compile only, unsigned, on one Xcode version |
| Static analysis, linting | Not run |
| Crash and error reporting | None |
| Performance measurement | None. The 3D editor rebuilds the whole scene on each change; behavior on large scans is unknown |
| Accessibility (VoiceOver, Dynamic Type, contrast) | Not assessed |
| Device matrix | One iPad Pro (M5, iPadOS 27 beta) now; an iPad Pro M2 previously. No iPhone, no older OS |
| Export validation in outside tools | Not done |
| Data migration and recovery tests | None |

## 9. Known defects, risks and technical debt

| ID | Severity | Finding | Evidence | Planned response |
|---|---|---|---|---|
| R1 | High | Core editing tools reported failing | Owner report | Run from Xcode, read logs, confirm `af2c058` fix |
| R2 | High | Two separate geometry models; edits do not propagate | Source | Canonical property model, then propagation to all outputs |
| R3 | High | Multi-room merge depends on undocumented serialization keys | Source | Store room captures separately with placement in the model |
| R4 | High | No automated tests | Repository | Geometry, persistence, estimating, export regression tests |
| R5 | High | Open-plan scans truncated by RoomPlan | Device screenshots | Per-room capture, manual wall completion, guidance in the scan screen |
| R6 | Medium | LAN sync used plain HTTP; its shared token was stored unencrypted in UserDefaults | Source | Disabled in code on 2 Dec. Re-enable only after TLS, Keychain storage and receiver authentication are verified |
| R7 | Medium | SceneKit deprecated | Apple documentation | Add a rendering abstraction; defer migration |
| R8 | Medium | Starter prices unverified | Source | Label as modeled; allow contractor-verified prices; compare with real quotes |
| R9 | Medium | No schema versions, no migrations, saving only at actions, no recovery | Source | Add versioned schema, autosave, recovery |
| R10 | Medium | Roofs and foundations are placed shapes, not building components | Source | Parametric components after the property model exists |
| R11 | Medium | Levels move placement only | Source | Floor slabs, stair openings and level-aware model |
| R12 | Medium | Untested on the owner's Xcode 27 toolchain and iPadOS 27 beta | Environment | Build and run; record warnings and errors |
| R13 | Low | Symbols and load-bearing marks absent from 3D and IFC or mesh exports | Source | Carry through the canonical model |
| R14 | Low | Project file generated by script, not authored in Xcode | Repository history | Adopt Xcode-managed project once running locally |
| R15 | Low | No localization, US-centric units and codes | Source | Later |
| R16 | Low | An earlier status message said "about 450" catalog items; the audited count is 384 | Source count | Corrected here |

## 10. Security, privacy and data handling

- **Data collected:** none sent to the developer. The app has no accounts, backend or analytics. Scans, plans, notes and photos stay on the device.
- **Network calls:** a ZIP code is sent to `api.zippopotam.us`; requests for two public data files go to `fred.stlouisfed.org`. Both use HTTPS. Neither request carries scan data.
- **LAN sync:** **disabled in code since 2 Dec 2026.** When enabled it sent all floor plans as JSON to an address the user types, over plain HTTP, with a shared token header saved in UserDefaults (not Keychain). On an untrusted network the plans and token could be read or altered. It stays off until TLS, Keychain storage and receiver authentication are in place and tested.
- **Camera:** used only for scanning and AR measure. The app itself does not store camera images; RoomPlan and ARKit process them. What Apple's frameworks retain was not audited.
- **Photos on annotations:** chosen by the user through the system picker and stored beside the plan.
- **App Store readiness:** no privacy policy, no privacy manifest, no review of required-reason API use. Not assessed.
- **Secrets:** none in the repository. CI signing secrets are not configured.

## 11. Legal, intellectual property and compliance notes

- **Structural and code safety:** wall removal and building-code checks are advisory. The app says so wherever they appear. A reviewer should confirm the wording is adequate for a consumer product.
- **Third-party data:** BEA price parities (US government, public). FRED series published by the US Bureau of Labor Statistics (public domain, citation requested). Zippopotam.us is a free public service; its terms for commercial or high-volume use were not reviewed.
- **Assets:** all 3D shapes and textures are generated in code; the app icon is original. No third-party models, images or fonts are bundled.
- **Names:** "Lexdar" has not been checked for trademark or name availability. Competitor names appear only in internal planning documents.
- **Apple terms:** RoomPlan and ARKit use is within Apple's public APIs. Distribution beyond sideloading requires an Apple Developer Program membership.

## 12. Production-readiness gates

| Gate | Result |
|---|---|
| Builds reproducibly in CI | Pass (compile only) |
| Builds and runs from Xcode on the owner's toolchain | Not yet attempted successfully |
| Signed, installable build without Sideloadly | Fail (signing not configured) |
| Core flow works on device: scan, save, view, edit, estimate, export | Fail or unproven |
| Automated tests pass | Fail (none exist) |
| No data loss on interruption, crash or upgrade | Not assessed |
| Export files open correctly in third-party software | Not assessed |
| Accessibility and localization reviewed | Not assessed |
| Privacy policy and App Store requirements | Not started |
| Security review (LAN sync and token handling) | Open findings |
| Documentation matches code | Partial: wiki pages exist and track commits; the README is out of date |

**Verdict.** Not production-ready. A reasonable current label is "feature-rich prototype, runtime-unverified".

## 13. Agreed roadmap (revised after the reviewer's response of 2 December)

Reliability comes before features. No existing feature is removed and the product scope is kept. A feature counts as done only when it works on a device, persists, recovers, and propagates to every dependent output (see [[feature-register]]).

| Phase | Work | Exit criteria |
|---|---|---|
| 0. Runtime stabilization | Run from Xcode, read logs, fix the reported editing failures, confirm the `e139011` and `af2c058` fixes | Scan, save, view, finish, place, estimate and export each shown working on a device with screenshots |
| 1. Protect the existing app | Disable insecure LAN transfer (done 2 Dec); keep sample scans and plans as fixtures; start automated regression tests | Fixtures committed; first tests run in CI |
| 2. Canonical property architecture | Versioned model with persistent element ids, geometry, dimensions, level, provenance (measured, inferred, user-entered), materials, revision history; room captures stored separately with placement; scenarios resolve on top of untouched scan data; scan-quality review and manual boundary correction | One edit appears in 3D, blueprint, schedule, estimate and exports from the same revision |
| 3. Unified renovation workflows | 2D, 3D, quantities, costs, documents and exports all derive from the resolved revision | A wall removal updates all of them |
| 4. Reliability and validation | Undo and redo everywhere, autosave, recovery, exports opened in outside software, performance checks, three price classes, structural warnings carried through | Kill-and-relaunch loses nothing; every export validated |
| 5. Architectural components | Parametric roofs, foundations, floor slabs, stairs, building-system layers | Pitch, span, overhang and level edit and change quantities |
| 6. Product refinement | Navy, cyan and white identity extended; accessibility; onboarding; catalog quality | Design and accessibility pass |
| 7. Release preparation | Signing, privacy policy, security review, README matching code, stable `main`, controlled beta | A signed build installs without Sideloadly |
| 8. Advanced intelligence | Budget-driven redesign proposals | Not started; on the roadmap |

Rendering: keep SceneKit through stabilization, add renderer-independent interfaces in phase 2, build a RealityKit renderer alongside later and retire SceneKit only after rendering parity passes the regression suite.

## 14. Questions for the reviewer

1. Is a single property model the right foundation, and what minimum schema would you require before more features?
2. For the open-plan problem, is per-room capture plus manual wall completion enough, or should photogrammetry or another capture path be evaluated?
3. Would you ship a cost estimator whose base prices are modeled estimates with a clear label, or require verified prices first?
4. Is the wording of the structural and code-check disclaimers adequate for a consumer app?
5. What is the minimum test suite you would require before a TestFlight beta?
6. How would you stage a SceneKit to RealityKit move given the current editor design?
7. Which two or three screens would you fix first for usability, once you have seen the screenshots?

## Appendix A: Screenshot shot list

Take on the iPad and number the files.

1. Scans tab list.
2. Scan screen while scanning (live 3D preview, Finish Room).
3. After Finish Room (Scan Next Room, Save).
4. Scan detail: the top, then the summary and objects lists.
5. "View in 3D" and "AR Preview".
6. Renovation editor whole room (Design & Renovate).
7. Floor Material applied, with the top message visible.
8. Wall Finish applied.
9. Place Item: catalog sheet, then the item in the room.
10. Draw Wall in progress; level menu open.
11. Before and After.
12. Cost Estimate with a ZIP entered.
13. Floor Plans tab list.
14. Blueprint editor toolbar, then with walls, a door and a window.
15. Symbols tool and Plan Checks.
16. Export share menu; a sample PDF and DXF.
17. Property Summary, Measure, Sync to Desktop.

Also useful: Xcode error text or console output once the app runs from Xcode.

## Appendix B: Source inventory (48 Swift files, 10,454 lines)

| Area | Files (lines) |
|---|---|
| Models | `ScanStore` (315), `FloorPlan` (420), `RenovationPlan`, `ScanProject`, `CatalogItem`, `Catalog` (209), `CatalogExtra` (415), `CostModel` (392), `CostService`, `CostData` |
| Scanning and 3D | `ItemModels` (959), `RenovationSceneView` (553), `RoomSceneBuilder` (337), `MaterialTextures` (262), `RoomPlanImporter` (194), `RoomCaptureCoordinator` (190), `ScanCaptureView` (188), `FloorPlanSceneBuilder`, `LiveRoomPreview`, `Room3DViewer`, `RoomCaptureRepresentable` |
| Blueprint and drafting | `BlueprintEditorView` (859), `BlueprintLayout` (329), `BlueprintView` (255), `BlueprintPDFExportView` (307), `BlueprintDXFExportView` (240), `BlueprintPNGExportView`, `BlueprintAnnotationView`, `PlanChecksView` (184) |
| Screens | `RenovationEditorView` (267), `ScanDetailView` (259), `CostEstimateView` (245), `FloorPlanListView` (220), `FloorPlanView` (214), `RenovationSummaryView` (194), `MeasureView` (206), `CatalogBrowserView`, `ScanListView`, `PropertySummaryView`, `USDZPreviewView`, `FloorPlan3DPreviewView`, `FloorPlanARView` |
| Exports and sync | `FloorPlanIFCExport`, `FloorPlanMeshExport`, `ModelExportView`, `PlanScheduleExport`, `LANSyncView`; desktop receiver `tools/lexdar_receiver.py` |

## Appendix C: Catalog composition

384 items in 16 categories: flooring, wall finishes, exterior finishes, roofs, stairs, doors and windows, structures and foundations, landscaping, kitchen, bathroom, appliances, furniture, lighting, decor, storage, outdoor and pools. Flooring, wall finishes and exterior finishes are surface materials applied to scanned or drawn surfaces; the rest are placed items. About 70 item types have multi-part procedural models; the remainder use a single shape.

## Appendix D: External services and data sources

| Source | Used for | Access | Notes |
|---|---|---|---|
| US Bureau of Economic Analysis, Regional Price Parities (SARPP, 2024) | State price levels for materials and services | Bundled table in code | Next BEA release listed for December 2026 |
| FRED series WPUSI012011 (PPI, construction materials) | Materials price trend | HTTPS CSV, no key, about weekly | Baseline reading 381.552 (October 2026) |
| FRED series CES2000000003 (average hourly earnings, construction) | Labor price trend | HTTPS CSV, no key, about weekly | Baseline 42.03 dollars (October 2026) |
| Zippopotam.us | ZIP to state and place | HTTPS, no key | Terms not reviewed for commercial use |
| User-entered LAN address | Optional plan sync | Plain HTTP | See Section 10 |

## Appendix E: Timeline

49 commits in total. By date: 2 Nov 2026 (3, initial app), 3 Nov (33), 4 Nov (1), 9 Nov (1), 25 Nov (2), 26 Nov (6), 29 Nov (2), 2 Dec (1). In order, the work added: the scanning and renovation core; the blueprint editor and exports; AR measure and live preview; wall drawing and placement fixes; textured 3D and catalog expansion; multi-room scanning; cost estimate; wall types, symbols and checks; the floor-outline fix and tap feedback; the reviewer package and this dossier.

## Appendix F: Glossary

**RoomPlan:** Apple framework that turns a LiDAR scan into walls, doors, windows and objects. **CapturedRoom:** its result type. **SceneKit:** Apple's older 3D framework. **RealityKit:** Apple's newer 3D framework. **DXF, IFC:** CAD and building-information interchange formats. **BEA RPP:** Bureau of Economic Analysis Regional Price Parities. **FRED:** Federal Reserve Bank of St. Louis economic data service. **Canonical property model:** the planned single data model every screen and export reads from.

## Appendix G: Reviewer responses recorded (2 December 2026)

The outside reviewer answered the seven questions. Their positions, as decisions for the project:

1. **Canonical property model:** required, not optional. Each element has a persistent id, geometry, dimensions, level, provenance, materials and revision history. The original capture is never overwritten by a proposed renovation.
2. **Open-plan capture:** per-room capture plus manual wall completion is enough for the first release; no photogrammetry yet. Add a scan-quality review stage. Distinguish verified geometry from inferred geometry; an incomplete scan must not look like a complete model.
3. **Cost estimates:** ship with three classes: modeled estimate, regionally adjusted estimate, verified price (user-supplied with source and date). Do not present the -15 to +25 percent range as statistically validated. Show exclusions, assumptions, method and data date.
4. **Disclaimers:** cannot be judged from a summary; the exact in-app wording must be reviewed. Disclaimers alone are not enough: a proposed wall removal should carry load-bearing status, concealed-utility status and permit status as "unknown or unverified" through the editor, estimates and exports.
5. **Tests before TestFlight:** geometry, multi-room capture, renovation editing, state propagation, persistence and migration, cost math, exports, security, UI interactions, physical devices, accessibility. Tests accompany each change instead of waiting for the refactor.
6. **SceneKit:** keep it, stabilize it, add renderer-independent interfaces, then a RealityKit renderer alongside, then retire SceneKit after parity.
7. **Usability priority:** (1) LiDAR capture and scan review, (2) Design and Renovate, (3) the blueprint editor. Visual review waits for real screenshots.

Reviewer's further requirement: do not commission another large feature expansion until a real room can be scanned, modified, saved, reopened, and turned into consistent documents.

