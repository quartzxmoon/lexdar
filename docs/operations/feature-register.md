---
title: Feature register and acceptance criteria
type: operation
created: 2026-12-02
updated: 2026-12-02
sources:
  - code: Lexdar/Scanning/RoomCaptureCoordinator.swift
  - code: Lexdar/Scanning/RenovationSceneView.swift
  - code: Lexdar/Models/FloorPlan.swift
  - code: Lexdar/Models/CostModel.swift
  - code: Lexdar/Views/BlueprintEditorView.swift
  - code: Lexdar/Views/LANSyncView.swift
verified_at: af2c058
---

This register is the single list of what Lexdar claims to do, how far each claim has been proven, and
what evidence would prove it. It follows the outside reviewer's instruction that **a feature is not
complete because it compiles, renders a control, or works in an isolated demonstration.** A feature is
accepted only when its workflow works on a device, **persists** its changes, **recovers** after
interruption, and **propagates** its changes to every dependent view, calculation and export.

Companion pages: [[reviewer-dossier]] (full state), [[review-package]] (screenshot shot list).

## How entries are scored

Each entry has: a source reference, an implementation status, a test status, known defects, dependencies,
acceptance criteria written so someone else can check them, and acceptance evidence (blank until it
exists).

Implementation status: IMPLEMENTED, PARTIAL, DISABLED, NOT STARTED.
Test status: DEVICE-TESTED (works / defect), REPORTED FAILING, UNTESTED, NO AUTOMATED TEST.
"Automated test" lines name a test to write; none exists yet.

## Acceptance rule for every feature (the four checks)

1. **Works:** the steps succeed on a physical LiDAR iPad, from a clean install.
2. **Persists:** quit the app and reopen it; the result is still there.
3. **Recovers:** force-quit in the middle of the action; reopening loses no earlier work and does not crash.
4. **Propagates:** every screen, calculation and export that depends on the data shows the change.

Evidence format: build commit, date, device and OS, steps, and a screenshot or exported file.

## Register

### F01 Install on a device
- Source: `.github/workflows/build-ios.yml`, `Lexdar.xcodeproj`
- Implementation: IMPLEMENTED. Test: DEVICE-TESTED, works (Sideloadly, 26 Nov; Xcode run, 2 Dec).
- Known defects: free Apple ID builds expire after 7 days; changing the bundle identifier starts a separate install with no earlier scans.
- Dependencies: Apple ID, Developer Mode, trusting the developer profile.
- Acceptance: a clean install opens to the My Scans screen on a LiDAR iPad.
- Evidence: Xcode run screenshots, 2 Dec 2026.

### F02 LiDAR room scan
- Source: `Scanning/RoomCaptureCoordinator.swift`, `ScanCaptureView.swift`, `RoomCaptureRepresentable.swift`
- Implementation: PARTIAL. Test: DEVICE-TESTED, defect.
- Known defects: RoomPlan drops open-plan areas past an opening; the screen can go dark after Finish Room on a very short scan; an incomplete boundary is not flagged.
- Dependencies: LiDAR hardware, camera permission, RoomPlan.
- Acceptance: scan a closed rectangular room. Four walls are found, door and window counts match the room, and wall lengths are within 2 percent of tape measurements. Save writes `metadata.json`, `room.json` and `model.usdz`, and the scan appears in the list after relaunch.
- Evidence: scan screen running on device, 2 Dec; completed scans 26 and 27 Nov showed the defects above.

### F03 Multi-room scanning
- Source: `RoomCaptureCoordinator.swift` (`finishRoom`, `scanNextRoom`, `mergedRoom`, `merge`)
- Implementation: IMPLEMENTED. Test: UNTESTED beyond the buttons appearing on device (2 Dec). No automated test.
- Known defects: depends on undocumented RoomPlan JSON keys; no alignment check; backgrounding the app breaks alignment.
- Acceptance: scan two adjoining rooms and save. Both appear in one scan, the shared doorway lines up within 5 cm, no wall is doubled, and the original room captures are still available separately.
- Automated test: merge keeps every wall, door and opening count (needs a device-captured fixture).

### F04 Live 3D preview while scanning
- Source: `Scanning/LiveRoomPreview.swift`
- Implementation: IMPLEMENTED. Test: DEVICE-TESTED, appears (shape visible during scanning, 2 Dec); behavior while walls are found not yet checked.
- Acceptance: as walls are found the preview adds them within 1 second without stuttering the camera at 60 frames per second.

### F05 Furniture and fixtures switch
- Source: `ScanCaptureView.swift`, `ScanStore.swift` (`withoutObjects`), `ScanDetailView.swift`
- Implementation: IMPLEMENTED. Test: UNTESTED; the switch is visible on device.
- Acceptance: turning it off hides detected objects in the list, 3D views and exported model; turning it on restores them; the full scan data is never lost.

### F06 Scan list and scan detail
- Source: `Views/ScanListView.swift`, `ScanDetailView.swift`
- Implementation: IMPLEMENTED. Test: DEVICE-TESTED, works (26 and 29 Nov); the empty state shown 2 Dec.
- Acceptance: scans list by date; detail shows wall count, total wall area, ceiling height, doors, windows, rooms.

### F07 Apple Quick Look 3D model
- Source: `Views/USDZPreviewView.swift`
- Implementation: IMPLEMENTED. Test: DEVICE-TESTED, works (plain white geometry).

### F08 App 3D viewer ("View in 3D")
- Source: `Scanning/Room3DViewer.swift`, `RoomSceneBuilder.swift`
- Implementation: IMPLEMENTED. Test: UNTESTED.
- Known defects: floor outline fix (`e139011`) unverified.
- Acceptance: the room shows shaded walls, baseboards, door and window trim and a floor of the correct footprint; orbit and zoom work.

### F09 Floor plan from a scan
- Source: `Scanning/RoomPlanImporter.swift`, `Models/FloorPlan.swift`
- Implementation: IMPLEMENTED. Test: DEVICE-TESTED, defect (29 Nov: room area 0 SF).
- Known defects: fix in `e139011` unverified; open fourth side not closed.
- Acceptance: the generated plan shows every scanned wall, each door with a swing arc, each window, and a room area within 3 percent of the measured area.
- Automated test: polygon area, convex outline, world-space corner transform.

### F10 Renovation editor: floor finish, wall finish, placing items
- Source: `Scanning/RenovationSceneView.swift`, `Views/RenovationEditorView.swift`, `RoomSceneBuilder.swift`
- Implementation: IMPLEMENTED. Test: REPORTED FAILING (29 to 30 Nov); fixes in `af2c058` unverified.
- Acceptance: tapping a floor with a flooring chosen changes that floor and shows a confirmation; same for a wall; placing an item drops it in the room and it can be dragged, resized and rotated. After quitting and reopening the plan, every change is still there and the cost estimate lists it.
- Automated test: `setMaterial` and `addItem` change the plan and bump `updatedAt`; plan JSON round trip.

### F11 Draw wall, remove wall, Before/After, levels
- Source: `RenovationSceneView.swift`, `RenovationEditorView.swift`, `Models/RenovationPlan.swift`
- Implementation: IMPLEMENTED. Test: UNTESTED.
- Known defects: drawn walls are not in the blueprint, schedule or exports; levels move placement only.
- Acceptance: a drawn wall snaps to wall ends and 15 degree angles, appears in the plan after reopening, and (once the property model exists) appears in the blueprint and estimate.

### F12 Catalog
- Source: `Models/Catalog*.swift`, `Scanning/ItemModels.swift`, `MaterialTextures.swift`
- Implementation: IMPLEMENTED (384 items). Test: UNTESTED visually; no automated test.
- Acceptance: every catalog item places without error and renders inside its dimensions; no two items share an id.
- Automated test: ids unique; every item resolves to a shape or a fallback; every surface item resolves to a texture or flat color.

### F13 Cost estimate and shopping list
- Source: `Models/CostModel.swift`, `CostService.swift`, `CostData.swift`, `Views/CostEstimateView.swift`
- Implementation: IMPLEMENTED. Test: UNTESTED. No automated test.
- Known defects: starter prices are unverified; the range is not statistically validated; exclusions not listed per line.
- Acceptance: entering a ZIP fills the state; each line shows its quantity and unit; a local price edit changes that line and persists per ZIP; totals equal the sum of lines plus 10 percent; the screen shows the data date and what is excluded.
- Automated test: unit conversions, area and length math, override precedence, rounding, totals.

### F14 Blueprint editor
- Source: `Views/BlueprintEditorView.swift`, `BlueprintLayout.swift`, `BlueprintView.swift`
- Implementation: IMPLEMENTED. Test: UNTESTED.
- Acceptance: draw a rectangle of four walls with typed lengths; add a door, a window and a room; dimensions read correctly; undo and redo restore each step; the plan survives relaunch.
- Automated test: wall length, snapping, opening placement, undo stack.

### F15 Wall types, symbols and plan checks
- Source: `Models/FloorPlan.swift`, `BlueprintLayout.swift`, `Views/PlanChecksView.swift`
- Implementation: IMPLEMENTED. Test: UNTESTED.
- Acceptance: marking a wall load-bearing shows ticks in the blueprint and exports and keeps the "marked by you, not verified" wording; each plan check fires on a plan built to trigger it and stays quiet on one that passes.
- Automated test: one fixture per check rule.

### F16 Exports (PDF, PNG, DXF, IFC, OBJ, PLY, XYZ, CSV, JSON, AR view)
- Source: `Views/BlueprintPDFExportView.swift`, `BlueprintDXFExportView.swift`, `BlueprintPNGExportView.swift`, `FloorPlanIFCExport.swift`, `FloorPlanMeshExport.swift`, `ModelExportView.swift`, `PlanScheduleExport.swift`
- Implementation: IMPLEMENTED. Test: UNTESTED; no outside validation.
- Acceptance: each file opens in suitable third-party software (PDF viewer, a CAD program for DXF, an IFC viewer, a mesh viewer) with correct scale and dimensions, and represents the saved plan revision.
- Automated test: DXF and IFC structure checks; dimensions in exports equal plan dimensions.

### F17 AR tape measure
- Source: `Views/MeasureView.swift`. Implementation: IMPLEMENTED. Test: UNTESTED.
- Acceptance: a measured wall edge is within 1 percent of a tape measure over 2 m.

### F18 Property summary (several floors)
- Source: `Views/PropertySummaryView.swift`. Implementation: IMPLEMENTED. Test: UNTESTED.
- Acceptance: plans with different levels group by level and the totals equal the sum of the plans.

### F19 LAN sync to a desktop
- Source: `Views/LANSyncView.swift`, `tools/lexdar_receiver.py`
- Implementation: DISABLED (`LANSyncView.isEnabled = false`) since this update. Test: UNTESTED.
- Known defects: plain HTTP; shared token stored unencrypted in UserDefaults.
- Re-enable only when: transfer uses TLS, the token is kept in the Keychain, the receiver is authenticated, and a test shows an unauthorized transfer is refused.

### F20 Renovation summary PDF
- Source: `Views/RenovationSummaryView.swift`. Implementation: IMPLEMENTED. Test: UNTESTED.
- Acceptance: lists removed walls, material changes and placed items matching the plan.

### F21 Automated tests
- Implementation: NOT STARTED. See "Test plan" below.

### F22 Signed builds and TestFlight
- Source: `.github/workflows/build-ios.yml` (archive job). Implementation: PARTIAL. Test: BLOCKED (signing not configured).

### F23 Run from Xcode with debugging
- Implementation: IMPLEMENTED. Test: DEVICE-TESTED, works for the scan screen (2 Dec). The Design & Renovate flow has not yet been run from Xcode.

## Requirements added by the outside review (all NOT STARTED)

| ID | Requirement | Acceptance |
|---|---|---|
| N1 | Scan-quality review stage: detect an incomplete boundary and say what is missing, for example "adjacent kitchen needs capture" | An open fourth wall is flagged before saving; the model is labeled incomplete until fixed |
| N2 | Mark every piece of geometry as measured, inferred, or user-entered | A wall drawn by hand is labeled user-entered everywhere it appears |
| N3 | Three price classes: modeled estimate, regionally adjusted estimate, verified price with source and date | Each estimate line shows its class; the -15 to +25 percent range is not shown as validated accuracy |
| N4 | Structural uncertainty travels with a proposed wall removal: load-bearing status, concealed utilities, permit needs | The warning appears in the editor, the estimate and the exports for any removed wall |
| N5 | Canonical property model: every element has a persistent id, geometry, dimensions, level, provenance, material assignments and revision history; original scans are never overwritten; scenarios resolve on top | One edit appears in 3D, blueprint, schedule, estimate and exports from the same revision |
| N6 | Versioned persistence, migration safeguards, sample scans kept as regression fixtures | An old file opens after a model change |
| N7 | Renderer-independent interfaces (geometry, materials, camera, selection, editing commands) | No scene-engine types outside the adapter |
| N8 | Parametric roofs, foundations, floor slabs and stairs | Pitch, overhang, span and level are editable and change the quantities |
| N9 | Export validation in outside software | Each format opens and matches |
| N10 | Accessibility pass | VoiceOver, contrast, touch targets, Dynamic Type |

## Test plan (to be built alongside each change, not after)

Order of first tests: polygon and floor geometry; plan JSON round trips; catalog id uniqueness and shape lookup; cost math and overrides; blueprint layout counts; DXF structure; plan checks. Each architectural change adds its own regression tests. Tests that need real scan data wait for a fixture captured on a device. Running them in CI depends on resolving simulator availability on the build runner (see [[ios-signing-and-sideloading]]).
