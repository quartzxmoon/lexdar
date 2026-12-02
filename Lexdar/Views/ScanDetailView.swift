import SwiftUI

#if canImport(RoomPlan)
import RoomPlan

/// One scan's home base: the 3D model preview (AR Quick Look), the 2D floor
/// plan, and the list of renovation plans built from this scan.
struct ScanDetailView: View {
    let project: ScanProject
    @EnvironmentObject private var store: ScanStore

    @State private var room: CapturedRoom?
    @State private var showNewPlanPrompt = false
    @State private var newPlanName = "Renovation Idea"
    @State private var openPlan: RenovationPlan?

    /// The saved copy of this scan, which reflects switches flipped here.
    private var current: ScanProject {
        store.projects.first(where: { $0.id == project.id }) ?? project
    }

    var body: some View {
        Group {
            if let room {
                content(room: room)
            } else {
                ContentUnavailableFallback()
            }
        }
        .navigationTitle(project.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { room = store.loadRoom(for: project) }
        .alert("Name this renovation plan", isPresented: $showNewPlanPrompt) {
            TextField("Plan name", text: $newPlanName)
            Button("Create") {
                let plan = store.createPlan(scanID: project.id, name: newPlanName)
                openPlan = plan
            }
            Button("Cancel", role: .cancel) {}
        }
        .fullScreenCover(item: $openPlan) { plan in
            if let room {
                RenovationEditorView(room: room, plan: plan, showDetectedObjects: current.showsDetectedObjects)
            }
        }
    }

    @ViewBuilder
    private func content(room: CapturedRoom) -> some View {
        List {
            Section {
                Button {
                    startDesigning()
                } label: {
                    Label("Design & Renovate", systemImage: "paintbrush.pointed.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                Text("Opens the editor on this scan. The toolbar along the bottom has Select, Remove Walls, Draw Wall, Floor (flooring), Wall Finish (paint, tile, siding), and Place (furniture, fixtures, appliances, lighting, outdoor). Doors and windows are edited in the Blueprint below.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Start Here")
            }

            Section("3D Model") {
                NavigationLink {
                    Room3DViewer(room: room, showObjects: current.showsDetectedObjects)
                        .ignoresSafeArea(edges: .bottom)
                        .navigationTitle("3D Model")
                        .navigationBarTitleDisplayMode(.inline)
                } label: {
                    Label("View in 3D", systemImage: "cube.transparent")
                }
                NavigationLink {
                    USDZPreviewView(url: store.modelURL(for: project))
                        .navigationTitle("AR Preview")
                        .navigationBarTitleDisplayMode(.inline)
                } label: {
                    Label("AR Preview (Apple Quick Look)", systemImage: "arkit")
                }
            }

            Section("Floor Plan") {
                FloorPlanView(room: room)
                    .frame(height: 320)
                    .listRowInsets(EdgeInsets())

                let generated = store.floorPlans(for: project.id)
                if let plan = generated.first {
                    NavigationLink {
                        FloorPlanDetailView(floorPlan: plan)
                    } label: {
                        Label("Blueprint: \(plan.name)", systemImage: "pencil.and.ruler")
                    }
                } else {
                    Button {
                        _ = store.generateFloorPlan(from: project)
                    } label: {
                        Label("Generate Contractor-Grade Floor Plan", systemImage: "pencil.and.ruler")
                    }
                }
            }

            Section("Scan Summary") {
                scanSummaryRows(room: room)
            }

            Section("Scan Options") {
                Toggle(isOn: Binding(
                    get: { current.showsDetectedObjects },
                    set: { store.setIncludeObjects($0, for: project) }
                )) {
                    Label("Include furniture & fixtures", systemImage: "sofa")
                }
                Text("Cabinets, tables, sofas, beds, toilets, and other items recognized during the scan. Turning this off hides them in this list, in the renovation editor, and in the 3D model. The full scan is kept, so you can turn it back on.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if current.showsDetectedObjects, !room.objects.isEmpty {
                Section("Detected Fixtures & Furniture") {
                    ForEach(detectedObjectCounts(room: room), id: \.category) { entry in
                        HStack {
                            Image(systemName: entry.symbolName)
                                .foregroundStyle(.secondary)
                                .frame(width: 24)
                            Text(entry.displayName)
                            Spacer()
                            Text("\(entry.count)")
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text("Automatically recognized during the scan by RoomPlan — review before relying on it; low-confidence items may be mislabeled or missed.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Renovation Plans") {
                let plans = store.plans(for: project.id)
                if plans.isEmpty {
                    Text("No renovation plans yet. Create one to try removing walls, swapping flooring, or furnishing the space.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ForEach(plans) { plan in
                    Button {
                        openPlan = plan
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(plan.name).font(.headline).foregroundStyle(.primary)
                            Text(planSummary(plan))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { indices in
                    for index in indices { store.deletePlan(plans[index]) }
                }

                Button {
                    newPlanName = "Renovation Idea \(store.plans(for: project.id).count + 1)"
                    showNewPlanPrompt = true
                } label: {
                    Label("New Renovation Plan", systemImage: "plus.circle.fill")
                }
            }
        }
    }

    /// Opens the most recent renovation plan for this scan, or makes one first,
    /// so furnishing and finishing is one tap away.
    private func startDesigning() {
        if let existing = store.plans(for: project.id).first {
            openPlan = existing
        } else {
            openPlan = store.createPlan(scanID: project.id, name: "My Design")
        }
    }

    // MARK: - Scan summary (contractor-oriented stats, matching what
    // LiDAR floor-plan apps typically surface: wall area, ceiling
    // height, per-room breakdown)

    @ViewBuilder
    private func scanSummaryRows(room: CapturedRoom) -> some View {
        let totalWallAreaSqFt = room.walls.reduce(0.0) { partial, wall in
            partial + Double(wall.dimensions.x * wall.dimensions.y) * 10.7639
        }
        let ceilingHeights = room.walls.map { Double($0.dimensions.y) * 3.28084 }
        let minHeight = ceilingHeights.min() ?? 0
        let maxHeight = ceilingHeights.max() ?? 0

        LabeledContent("Walls") { Text("\(room.walls.count)") }
        LabeledContent("Total wall area") { Text("\(Int(totalWallAreaSqFt.rounded())) sq ft") }
        if !ceilingHeights.isEmpty {
            if abs(maxHeight - minHeight) < 0.3 {
                LabeledContent("Ceiling height") { Text(Self.feetInches(maxHeight)) }
            } else {
                LabeledContent("Ceiling height range") {
                    Text("\(Self.feetInches(minHeight)) – \(Self.feetInches(maxHeight))")
                }
            }
        }
        LabeledContent("Doors") { Text("\(room.doors.count)") }
        LabeledContent("Windows") { Text("\(room.windows.count)") }
        LabeledContent("Rooms") { Text("\(room.floors.count)") }
    }

    private struct DetectedObjectEntry {
        let category: String
        let displayName: String
        let symbolName: String
        let count: Int
    }

    private func detectedObjectCounts(room: CapturedRoom) -> [DetectedObjectEntry] {
        var counts: [CapturedRoom.Object.Category: Int] = [:]
        for object in room.objects {
            counts[object.category, default: 0] += 1
        }
        return counts.sorted { $0.key.displayName < $1.key.displayName }.map { category, count in
            DetectedObjectEntry(category: category.displayName, displayName: category.displayName,
                                 symbolName: category.symbolName, count: count)
        }
    }

    private static func feetInches(_ totalFeet: Double) -> String {
        let feet = Int(totalFeet)
        let inches = Int((totalFeet - Double(feet)) * 12)
        return "\(feet)'\(inches)\""
    }

    private func planSummary(_ plan: RenovationPlan) -> String {
        var parts: [String] = []
        if !plan.removedWallIDs.isEmpty { parts.append("\(plan.removedWallIDs.count) wall(s) removed") }
        if !plan.placedItems.isEmpty { parts.append("\(plan.placedItems.count) item(s) placed") }
        if !plan.surfaceMaterials.isEmpty { parts.append("\(plan.surfaceMaterials.count) material swap(s)") }
        return parts.isEmpty ? "Updated \(plan.updatedAt.formatted(date: .abbreviated, time: .shortened))" : parts.joined(separator: " · ")
    }
}

private struct ContentUnavailableFallback: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundStyle(.orange)
            Text("Couldn't load this scan's room data.")
                .foregroundStyle(.secondary)
        }
    }
}
#endif
