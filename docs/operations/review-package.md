---
title: Review package: screenshot shot list, feature status, and agreed roadmap
type: operation
created: 2026-12-02
updated: 2026-12-02
sources:
  - code: Lexdar/Views/ScanDetailView.swift
  - code: Lexdar/Views/RenovationEditorView.swift
  - code: Lexdar/Views/BlueprintEditorView.swift
  - code: Lexdar/Views/CostEstimateView.swift
  - code: Lexdar/Views/FloorPlanListView.swift
verified_at: af2c058
---

This page is for an outside reviewer. It says what each part of the app does, how to reach it
for a screenshot, and how far each part has actually been proven. Successful compilation in CI
does not count as acceptance of a feature.

Status words: **Implemented** (code exists), **Partially implemented**, **Physically tested**
(seen working or not working on a real iPad), **Untested** (compiles in CI, never seen running),
**Failing**, **Blocked**.

## Feature status

| Area | Status | Evidence |
|---|---|---|
| Install on iPad (unsigned IPA through Sideloadly) | Physically tested, works | Installed and launched on an iPad Pro; the profile-trust step was needed |
| LiDAR room scan (RoomPlan) | Physically tested, partially working | Produces a model. An open-plan area beyond an opening (kitchen past the dining room) was not captured |
| Multi-room scanning ("Scan Next Room", merge) | Implemented, untested | No device result reported. The merge relies on RoomPlan JSON key names that are not documented |
| Live 3D preview while scanning | Implemented, untested | |
| Furniture and fixtures switch | Implemented, untested | |
| Floor plan generated from a scan | Physically tested, partially working | Walls, a door arc, and window symbols drew. The room area showed 0 SF. Cause found (floor outline read in the wrong coordinate space) and fixed in `e139011`; the fix is not yet verified on the iPad |
| 3D model, Apple Quick Look version | Physically tested, works | Plain white; cannot show textures |
| 3D model, app viewer ("View in 3D") | Implemented, untested | Added in `e139011` |
| Renovation editor: floor finishes, wall finishes, placing furniture | Failing as reported | Reported "none of these work" after the earlier builds. Fixes and on-screen tap messages are in `af2c058`; not yet verified |
| Draw wall, remove wall, Before/After, levels | Implemented, untested | Earlier builds had draw and place problems that were fixed afterward; no confirmation |
| Catalog (about 450 items, built-up 3D shapes, procedural textures) | Implemented, untested | How the shapes and textures look has never been seen on a device |
| Cost estimate and shopping list | Implemented, untested | Starter prices are the app's own estimates, not verified quotes. Location and trend adjustments use public BEA and BLS/FRED data fetched at run time |
| Blueprint editor (walls, doors, windows, openings, stairs, rooms, notes, Pencil markup) | Implemented, untested | |
| Wall types, electrical and plumbing symbols, plan checks | Implemented, untested | Load-bearing marker is the user's note, not a finding |
| Exports: PDF, PNG, DXF, IFC, OBJ, PLY, XYZ, CSV, JSON | Implemented, untested | IFC structure was checked offline in a prototype; the app's own exports have not been validated in outside software |
| AR tape measure | Implemented, untested | |
| LAN sync to a desktop receiver | Implemented, untested | Uses plain HTTP with a token on the local network; to be secured or disabled |
| Property summary (several floors) | Implemented, untested | |
| Automated tests | Not present | No test target exists |
| Signing and TestFlight | Blocked | Signing job exists in CI but is not configured |
| Run from Xcode with logs | Blocked | Waiting on the owner finishing signing in Xcode |

## Screenshot shot list

Take these on the iPad, in this order, and name each file with the number.

1. **Scans tab:** the list of saved scans.
2. **Scan screen, scanning:** tap the scan button; capture the camera view with the live 3D preview and the Finish Room button.
3. **Scan screen, after Finish Room:** the Scan Next Room and Save buttons.
4. **Scan detail:** open a saved scan; capture the top ("Start Here" with Design & Renovate), then scroll and capture the summary and objects lists.
5. **3D model:** "View in 3D", and separately "AR Preview".
6. **Renovation editor, whole room:** tap Design & Renovate.
7. **Floor Material:** tap Floor Material, pick a floor, and capture the result with the message at the top.
8. **Wall Finish:** same, on a wall.
9. **Place Item:** the catalog sheet, then the item placed in the room.
10. **Draw Wall** in progress, and the **level** menu open.
11. **Before and After:** one shot of each.
12. **Cost Estimate:** with a ZIP entered and a few lines priced.
13. **Floor Plans tab:** the list.
14. **Blueprint editor:** the toolbar, then with a few walls, a door, and a window drawn.
15. **Symbols tool and Plan Checks** results.
16. **Exports:** the share menu, plus a sample exported PDF and a DXF file.
17. **Property Summary, Measure, Sync to Desktop** screens.

Also useful: any Xcode error text or console output once Xcode runs the app.

## Agreed roadmap (from the outside review)

Order matters. Reliability comes before new features, and no existing feature is removed.

1. **Runtime stabilization on device.** Run from Xcode, read the logs, fix what fails.
2. **Canonical property model.** One source of truth for scans, drafted geometry, renovation
   changes, components, furnishings, materials, measurements, costs and exports. Original scan
   data stays separate from proposed changes. Each room capture is kept on its own, with its
   position in the property stored, instead of merging through undocumented RoomPlan JSON.
3. **Propagation.** Any change (for example removing a wall) updates the 3D view, blueprint,
   editor, demolition schedule, quantities, cost estimate, and exports.
4. **Automated tests** for geometry, saving and loading, estimating, and exports.
5. **Label every value** as measured, user-entered, assumed, or estimated, and keep modeled,
   government-adjusted, and contractor-verified prices distinct.
6. **Undo and redo, autosave, recovery.**
7. **Secure or disable LAN sync.**
8. **Rendering abstraction** over SceneKit so a later move to RealityKit is possible; no
   migration yet.
9. **Documentation matches the code;** stable `main` branch, repeatable build, verified signing.
10. **Visual identity:** keep the existing icon; extend its navy, cyan and white look across
    the app.
11. **Later:** budget-driven AI redesign stays on the roadmap but is not started.
