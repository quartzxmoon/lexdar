import Foundation
import simd

#if canImport(RoomPlan)
import RoomPlan

/// Converts a processed `CapturedRoom` into this app's own `FloorPlan`
/// model (see `Models/FloorPlan.swift` for why that model exists). This is
/// a one-time, one-directional conversion done when the user asks to
/// generate a floor plan from a scan — the resulting `FloorPlan` is then
/// editable independently (e.g. hand-correcting a wall RoomPlan
/// misjudged), same as a fully hand-drawn plan.
enum RoomPlanImporter {
    static func makeFloorPlan(from room: CapturedRoom, scanID: UUID, name: String) -> FloorPlan {
        let walls = room.walls.map { surface -> FloorPlanWall in
            let (start, end) = topDownEndpoints(of: surface)
            return FloorPlanWall(id: surface.identifier, start: start, end: end,
                                  height: surface.dimensions.y,
                                  thickness: max(surface.dimensions.z, 0.05))
        }

        var openings: [FloorPlanOpening] = []
        openings += room.doors.map { makeOpening($0, kind: .door, walls: room.walls) }
        openings += room.windows.map { makeOpening($0, kind: .window, walls: room.walls) }
        openings += room.openings.map { makeOpening($0, kind: .opening, walls: room.walls) }

        var rooms: [FloorPlanRoom] = []
        for floor in room.floors {
            let polygon = worldCorners(of: floor)
            if area(of: polygon) > 0.5 {
                rooms.append(FloorPlanRoom(id: floor.identifier, name: "Room \(rooms.count + 1)", polygon: polygon))
            }
        }
        if rooms.isEmpty {
            // No usable floor surface: outline the room from the wall ends.
            let outline = hull(of: walls.flatMap { [$0.start, $0.end] })
            if area(of: outline) > 0.5 {
                rooms.append(FloorPlanRoom(name: "Room 1", polygon: outline))
            }
        }

        return FloorPlan(name: name, source: .lidarScan(scanID: scanID),
                          walls: walls, openings: openings, rooms: rooms)
    }

    // MARK: - Floor geometry

    /// A floor's outline in world space, top-down. RoomPlan gives
    /// `polygonCorners` in the surface's own coordinates, so they have to go
    /// through the surface's transform; using them as-is flattens every floor
    /// to a line (which is how rooms ended up as 0 sq ft).
    static func worldCorners(of floor: CapturedRoom.Surface) -> [SIMD2<Float>] {
        let t = floor.transform
        return floor.polygonCorners.map { corner in
            let world = t * SIMD4<Float>(corner.x, corner.y, corner.z, 1)
            return SIMD2<Float>(world.x, world.z)
        }
    }

    static func area(of polygon: [SIMD2<Float>]) -> Float {
        guard polygon.count >= 3 else { return 0 }
        var sum: Float = 0
        for i in 0..<polygon.count {
            let a = polygon[i], b = polygon[(i + 1) % polygon.count]
            sum += a.x * b.y - b.x * a.y
        }
        return abs(sum) / 2
    }

    /// Floor area in square meters, from the outline when it is usable and
    /// from the surface's two largest dimensions otherwise.
    static func area(of floor: CapturedRoom.Surface) -> Float {
        let fromOutline = area(of: worldCorners(of: floor))
        if fromOutline > 0.5 { return fromOutline }
        let d = [floor.dimensions.x, floor.dimensions.y, floor.dimensions.z].sorted(by: >)
        return d[0] * d[1]
    }

    /// Convex outline of a set of points (monotone chain).
    static func hull(of points: [SIMD2<Float>]) -> [SIMD2<Float>] {
        let pts = points.sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
        guard pts.count >= 3 else { return pts }
        func cross(_ o: SIMD2<Float>, _ a: SIMD2<Float>, _ b: SIMD2<Float>) -> Float {
            (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
        }
        var lower: [SIMD2<Float>] = []
        for p in pts {
            while lower.count >= 2 && cross(lower[lower.count - 2], lower[lower.count - 1], p) <= 0 { lower.removeLast() }
            lower.append(p)
        }
        var upper: [SIMD2<Float>] = []
        for p in pts.reversed() {
            while upper.count >= 2 && cross(upper[upper.count - 2], upper[upper.count - 1], p) <= 0 { upper.removeLast() }
            upper.append(p)
        }
        lower.removeLast()
        upper.removeLast()
        return lower + upper
    }

    private static func topDownEndpoints(of surface: CapturedRoom.Surface) -> (SIMD2<Float>, SIMD2<Float>) {
        let t = surface.transform
        let center = SIMD3<Float>(t.columns.3.x, t.columns.3.y, t.columns.3.z)
        let xAxis = SIMD3<Float>(t.columns.0.x, t.columns.0.y, t.columns.0.z)
        let half = surface.dimensions.x / 2
        let p1 = center - xAxis * half
        let p2 = center + xAxis * half
        return (SIMD2(p1.x, p1.z), SIMD2(p2.x, p2.z))
    }

    /// RoomPlan ties a door/window/opening to its containing wall via
    /// `Surface.parentIdentifier`. Fall back to nearest-wall-by-center (for
    /// any case where a parent identifier isn't populated) so an opening is
    /// never silently dropped.
    private static func makeOpening(_ surface: CapturedRoom.Surface, kind: OpeningKind,
                                     walls: [CapturedRoom.Surface]) -> FloorPlanOpening {
        let wall: CapturedRoom.Surface? = surface.parentIdentifier.flatMap { parentID in
            walls.first { $0.identifier == parentID }
        } ?? walls.min { distanceBetweenCenters($0, surface) < distanceBetweenCenters($1, surface) }

        guard let wall else {
            // No walls at all in this scan (shouldn't normally happen) --
            // keep the opening with a dangling wallID rather than crash;
            // the blueprint renderer simply won't find a wall to draw it on.
            return FloorPlanOpening(wallID: UUID(), kind: kind,
                                     distanceFromWallStart: 0, width: surface.dimensions.x)
        }

        let (wallStart, _) = topDownEndpoints(of: wall)
        let t = surface.transform
        let center2D = SIMD2<Float>(t.columns.3.x, t.columns.3.z)
        let distance = simd_length(center2D - wallStart)

        return FloorPlanOpening(wallID: wall.identifier, kind: kind,
                                 distanceFromWallStart: distance, width: surface.dimensions.x)
    }

    private static func distanceBetweenCenters(_ a: CapturedRoom.Surface, _ b: CapturedRoom.Surface) -> Float {
        let ac = SIMD3<Float>(a.transform.columns.3.x, a.transform.columns.3.y, a.transform.columns.3.z)
        let bc = SIMD3<Float>(b.transform.columns.3.x, b.transform.columns.3.y, b.transform.columns.3.z)
        return simd_length(ac - bc)
    }
}

/// Human-readable labels for RoomPlan's own ML-based object recognition
/// (`CapturedRoom.objects`) — surfaced in `ScanDetailView` as a "Detected
/// Fixtures & Furniture" list. RoomPlan already does the classification
/// (toilets, bathtubs, sinks, appliances, furniture); this just presents it.
extension CapturedRoom.Object.Category {
    var displayName: String {
        switch self {
        case .bathtub: return "Bathtub"
        case .bed: return "Bed"
        case .chair: return "Chair"
        case .dishwasher: return "Dishwasher"
        case .fireplace: return "Fireplace"
        case .oven: return "Oven"
        case .refrigerator: return "Refrigerator"
        case .sink: return "Sink"
        case .sofa: return "Sofa"
        case .stairs: return "Stairs"
        case .storage: return "Storage"
        case .stove: return "Stove"
        case .table: return "Table"
        case .television: return "Television"
        case .toilet: return "Toilet"
        case .washerDryer: return "Washer/Dryer"
        @unknown default: return "Object"
        }
    }

    var symbolName: String {
        switch self {
        case .bathtub: return "bathtub.fill"
        case .bed: return "bed.double.fill"
        case .chair: return "chair.fill"
        case .dishwasher: return "dishwasher.fill"
        case .fireplace: return "fireplace.fill"
        case .oven: return "oven.fill"
        case .refrigerator: return "refrigerator.fill"
        case .sink: return "sink.fill"
        case .sofa: return "sofa.fill"
        case .stairs: return "figure.stairs"
        case .storage: return "cabinet.fill"
        case .stove: return "stove.fill"
        case .table: return "table.furniture.fill"
        case .television: return "tv.fill"
        case .toilet: return "toilet.fill"
        case .washerDryer: return "washer.fill"
        @unknown default: return "cube.fill"
        }
    }
}
#endif
