import Foundation
import simd

/// The four things to pick up, and the wood a Fireball tears off, as small closed meshes.
///
/// Mesh space is in metres and lies on the bark: z = 0 is the surface, +Z leaves it, +Y runs
/// up the trunk and +X is across. The squirrel sees a find from below and almost level with
/// the bark, so each outline is shaped to read in the X-Z plane.
///
/// `position.w` is the material: 8 shell, 9 cup and stalks, 10 red seed, 11 wing, 12 husk,
/// 13 ember, 14 torn wood. Every triangle carries one material and winds anticlockwise seen
/// from outside. The charts in `uvAux`:
/// shell x round, y cup end to tip; cup x round, y scale root to tip, z shade of one scale;
/// red seed x round, y point to crown; wing x root to tip, y thick edge to thin, and y = -1
/// on the nutlet; husk x across, y base to tip, z = 1 inside; ember x round, y base to crown;
/// torn wood x along in metres, y = 1 on the bark face, z number / 24, w random.
enum FindModels {
    static let chipCount = 24

    static func mesh(_ kind: Find.Kind) -> OakMesh {
        var maker = Maker()
        switch kind {
        case .acorn: maker.acorn()
        case .heart: maker.heart()
        case .speed: maker.keys()
        case .fireball: maker.ember()
        }
        return maker.settled()
    }

    /// Splinters and flakes, each centred on the origin with its long side on X, so that the
    /// shader can turn and throw them one by one.
    static func chips() -> OakMesh {
        var maker = Maker()
        for i in 0..<chipCount { maker.chip(i) }
        return maker.mesh
    }

    private typealias V3 = SIMD3<Float>
    private typealias V2 = SIMD2<Float>

    private enum Material {
        static let shell: Float = 8
        static let cup: Float = 9
        static let seed: Float = 10
        static let wing: Float = 11
        static let husk: Float = 12
        static let ember: Float = 13
        static let wood: Float = 14
    }

    private static let mm: Float = 0.001
    private static let turn = Float.pi * 2

    /// A right-handed frame: turning from `u` to `w` is anticlockwise seen from `axis`.
    private struct Basis {
        let origin, u, w, axis: V3
        init(_ origin: V3, _ axis: V3, _ reference: V3 = V3(0, 1, 0)) {
            self.origin = origin
            self.axis = simd_normalize(axis)
            u = simd_normalize(simd_cross(reference, self.axis))
            w = simd_cross(self.axis, u)
        }
        func radial(_ angle: Float) -> V3 { u * cos(angle) + w * sin(angle) }
    }

    private static func noise(_ a: Int, _ b: Int) -> Float {
        var h = UInt32(truncatingIfNeeded: a) &* 374_761_393 &+ UInt32(truncatingIfNeeded: b) &* 668_265_263 &+ 0x5C1
        h = (h ^ (h >> 13)) &* 1_274_126_177
        h ^= h >> 16
        return Float(h & 0xFFFF) / 65_535
    }

    private struct Maker {
        var mesh = OakMesh()

        // MARK: - Surfaces

        /// A patch with smooth normals. Points repeated along a seam share one normal.
        mutating func smooth(_ points: [V3], _ charts: [V2], _ triangles: [Int], _ material: Float,
                             shade: Float = 1, aux: V2 = .zero) {
            var sums: [V3: V3] = [:]
            for k in stride(from: 0, to: triangles.count, by: 3) {
                let a = points[triangles[k]], b = points[triangles[k+1]], c = points[triangles[k+2]]
                let n = simd_cross(b - a, c - a)
                for p in [a, b, c] { sums[p, default: .zero] += n }
            }
            let base = UInt32(mesh.vertices.count)
            for (p, uv) in zip(points, charts) {
                let n = sums[p] ?? V3(0, 0, 1)
                mesh.vertices.append(OakVertex(p, simd_normalize(n), uv, material: material, occlusion: shade, aux: aux))
            }
            mesh.indices += triangles.map { base + UInt32($0) }
        }

        /// One flat triangle, for edges that must stay crisp.
        mutating func facet(_ a: V3, _ b: V3, _ c: V3, _ charts: (V2, V2, V2), _ material: Float,
                            shade: Float = 1, aux: V2 = .zero) {
            let n = simd_normalize(simd_cross(b - a, c - a))
            let base = UInt32(mesh.vertices.count)
            for (p, uv) in [(a, charts.0), (b, charts.1), (c, charts.2)] {
                mesh.vertices.append(OakVertex(p, n, uv, material: material, occlusion: shade, aux: aux))
            }
            mesh.indices += [base, base + 1, base + 2]
        }

        /// Joins rings of points. A ring of one point closes the surface there. Rings repeat
        /// their first point at the end so that the chart can run once round.
        mutating func loft(_ rings: [[V3]], _ along: [Float], _ material: Float, shade: Float = 1) {
            var points: [V3] = [], charts: [V2] = [], triangles: [Int] = [], starts: [Int] = []
            for (ring, v) in zip(rings, along) {
                starts.append(points.count)
                points += ring
                for j in ring.indices { charts.append(V2(ring.count == 1 ? 0.5 : Float(j) / Float(ring.count - 1), v)) }
            }
            for i in 0..<rings.count - 1 {
                let a = starts[i], b = starts[i+1], sides = max(rings[i].count, rings[i+1].count) - 1
                for j in 0..<sides {
                    if rings[i].count == 1 { triangles += [a, b+j+1, b+j] }
                    else if rings[i+1].count == 1 { triangles += [a+j, a+j+1, b] }
                    else { triangles += [a+j, a+j+1, b+j+1, a+j, b+j+1, b+j] }
                }
            }
            smooth(points, charts, triangles, material, shade: shade)
        }

        /// A surface of revolution. `profile` is (distance along the axis, radius) in millimetres.
        mutating func lathe(_ basis: Basis, _ profile: [V2], sides: Int, _ material: Float,
                            flatten: Float = 1, shade: Float = 1, bumps: Float = 0) {
            var rings: [[V3]] = []
            for (i, q) in profile.enumerated() {
                let centre = basis.origin + basis.axis * (q.x * mm)
                if q.y == 0 { rings.append([centre]); continue }
                rings.append((0...sides).map { j in
                    let a = turn * Float(j % sides) / Float(sides)
                    let r = q.y * mm * (1 + bumps * (noise(i, j % sides) - 0.5))
                    return centre + (basis.u * cos(a) + basis.w * (sin(a) * flatten)) * r
                })
            }
            loft(rings, profile.indices.map { Float($0) / Float(profile.count - 1) }, material, shade: shade)
        }

        /// A round stalk through `path`, closed at both ends. `radii` are in millimetres.
        mutating func stalk(_ path: [V3], _ radii: [Float], sides: Int, _ material: Float) {
            var rings: [[V3]] = [[path[0]]]
            for i in path.indices {
                let ahead = path[min(i + 1, path.count - 1)] - path[max(i - 1, 0)]
                let basis = Basis(path[i], ahead, V3(1, 0, 0))
                rings.append((0...sides).map { path[i] + basis.radial(turn * Float($0 % sides) / Float(sides)) * (radii[i] * mm) })
            }
            rings.append([path[path.count - 1]])
            loft(rings, rings.indices.map { Float($0) / Float(rings.count - 1) }, material)
        }

        /// A thin closed blade round the sheet `middle(s, t)`, which returns a point, the unit
        /// normal of its front face and half its thickness there.
        mutating func blade(rows: Int, columns: Int, _ material: Float, back: Float,
                            _ middle: (Float, Float) -> (V3, V3, Float)) {
            var front: [V3] = [], rear: [V3] = [], charts: [V2] = []
            for i in 0...rows {
                for j in 0...columns {
                    let s = Float(i) / Float(rows), t = Float(j) / Float(columns)
                    let (p, n, half) = middle(s, t)
                    front.append(p + n * half)
                    rear.append(p - n * half)
                    charts.append(V2(t, s))
                }
            }
            var triangles: [Int] = []
            let step = columns + 1
            for i in 0..<rows {
                for j in 0..<columns {
                    let a = i * step + j
                    triangles += [a, a+step, a+step+1, a, a+step+1, a+1]
                }
            }
            // The husk charts across then along, the wing along then across.
            let chart = material == Material.wing ? charts.map { V2($0.y, $0.x) } : charts
            let reversed = stride(from: 0, to: triangles.count, by: 3).flatMap { [triangles[$0], triangles[$0+2], triangles[$0+1]] }
            smooth(front, chart, triangles, material)
            smooth(rear, chart, reversed, material, aux: V2(back, 0))
            var rim: [Int] = (0...columns).map { $0 }
            rim += (1...rows).map { $0 * step + columns }
            rim += (0..<columns).reversed().map { rows * step + $0 }
            rim += (1..<rows).reversed().map { $0 * step }
            for k in rim.indices {
                let a = rim[k], b = rim[(k + 1) % rim.count]
                facet(front[a], front[b], rear[b], (chart[a], chart[b], chart[b]), material)
                facet(front[a], rear[b], rear[a], (chart[a], chart[b], chart[a]), material)
            }
        }

        /// Rests the find on the bark, centred over its place.
        func settled() -> OakMesh {
            var low = V3(repeating: .greatestFiniteMagnitude), high = -low
            for v in mesh.vertices {
                let p = V3(v.position.x, v.position.y, v.position.z)
                low = simd_min(low, p)
                high = simd_max(high, p)
            }
            // A few tenths of a millimetre sink in, so that nothing hovers.
            let shift = V3(-(low.x + high.x) / 2, -(low.y + high.y) / 2, -low.z - 0.4 * mm)
            var out = mesh
            for i in out.vertices.indices {
                out.vertices[i].position += SIMD4(shift, 0)
                // The bark closes off the light near the foot of anything lying on it.
                let t = min(1, max(0, out.vertices[i].position.z / (9 * mm)))
                out.vertices[i].normal.w *= 0.5 + 0.5 * t * (2 - t)
            }
            return out
        }

        // MARK: - Acorn

        /// Tilted on its belly with the point low on the left and the cup raised on the right,
        /// so that the whole length shows from below.
        mutating func acorn() {
            let basis = Basis(.zero, V3(-0.83, -0.22, -0.47))
            let nut: [V2] = [V2(0, 0), V2(0.7, 4.6), V2(2.6, 7.2), V2(5.8, 8.6), V2(9.8, 9.0), V2(14.2, 8.7),
                             V2(18.0, 7.7), V2(21.2, 6.0), V2(23.4, 4.1), V2(24.6, 2.4), V2(25.1, 1.2),
                             V2(25.7, 0.85), V2(26.2, 0)]
            lathe(basis, nut, sides: 22, Material.shell)
            let outer: [V2] = [V2(-2.8, 0), V2(-2.4, 3.6), V2(-1.2, 6.5), V2(0.8, 8.6), V2(3.3, 9.8),
                               V2(6.1, 10.3), V2(8.8, 10.4), V2(10.9, 10.1)]
            lathe(basis, outer + [V2(11.5, 9.4), V2(10.8, 8.2), V2(4.5, 0)], sides: 22, Material.cup, shade: 0.72)

            // Overlapping scales, root towards the stalk and tip towards the rim.
            var lengths: [Float] = [0]
            for i in 1..<outer.count { lengths.append(lengths[i-1] + simd_distance(outer[i-1], outer[i])) }
            func skin(_ q: Float, _ a: Float, _ lift: Float) -> V3 {
                var i = 0
                while i < outer.count - 2 && lengths[i+1] < q { i += 1 }
                let t = (q - lengths[i]) / (lengths[i+1] - lengths[i])
                let p = outer[i] + (outer[i+1] - outer[i]) * t
                let slope = simd_normalize(outer[i+1] - outer[i])
                let h = p.x - slope.y * lift, r = p.y + slope.x * lift
                return basis.origin + basis.axis * (h * mm) + basis.radial(a) * (r * mm)
            }
            let end = lengths[lengths.count - 1]
            let rows: [(Float, Int)] = [(0.22, 8), (0.36, 11), (0.50, 13), (0.64, 14), (0.78, 15), (0.91, 15)]
            for (row, (place, count)) in rows.enumerated() {
                for k in 0..<count {
                    let a = turn * (Float(k) + 0.5 * Float(row & 1) + 0.12 * (noise(row, k) - 0.5)) / Float(count)
                    let q = place * end, half = .pi / Float(count) * 1.12
                    let size = 0.9 + 0.22 * noise(k, row + 7)
                    let root = skin(q - 2.3, a, -0.1), left = skin(q, a - half, 0.15), right = skin(q, a + half, 0.15)
                    let ridge = skin(q + 0.3, a, 0.82 * size), tip = skin(q + 2.3 * size, a, 0.62 * size)
                    let u = a / turn
                    let r = V2(u, 0.05), l = V2(u, 0.35), m = V2(u, 0.55), t = V2(u, 1)
                    let tone = V2(noise(k + 31, row), 0)
                    facet(root, ridge, left, (r, m, l), Material.cup, aux: tone)
                    facet(root, right, ridge, (r, l, m), Material.cup, aux: tone)
                    facet(ridge, tip, left, (m, t, l), Material.cup, aux: tone)
                    facet(ridge, right, tip, (m, l, t), Material.cup, aux: tone)
                    facet(root, left, right, (r, l, l), Material.cup, shade: 0.6, aux: tone)
                    facet(left, tip, right, (l, t, l), Material.cup, shade: 0.6, aux: tone)
                }
            }
            let apex = basis.origin - basis.axis * (2.4 * mm)
            let lean = simd_normalize(-basis.axis + V3(0, 0, 0.55))
            stalk([apex - basis.axis * (-0.6 * mm), apex - basis.axis * (2.2 * mm), apex + lean * (4.6 * mm),
                   apex + lean * (6.6 * mm)], [2.3, 1.45, 1.5, 1.95], sides: 8, Material.cup)
        }

        // MARK: - Heart

        /// Two seeds meeting point to point, their crowns parted: a heart facing down the trunk
        /// and leaning back a little towards the eye above the bark.
        mutating func heart() {
            let junction = V3(0, 0, 6.5) * mm
            let lean: Float = 0.24
            let length: Float = 26.5, widest: Float = 0.66, radius: Float = 8.8
            var profile: [V2] = [V2(0, 0)]
            for s: Float in [0.07, 0.18, 0.31, 0.44, 0.56, 0.66, 0.74, 0.82, 0.89, 0.945, 0.985] {
                let r = s <= widest ? pow(sin(s / widest * .pi / 2), 1.05)
                                    : (1 - pow((s - widest) / (1 - widest), 2)).squareRoot()
                profile.append(V2(s * length, radius * max(r, 0.075)))
            }
            profile.append(V2(length, 0))
            for side: Float in [-1, 1] {
                let tilt: Float = 0.58
                let axis = V3(side * sin(tilt), cos(tilt) * sin(lean), cos(tilt) * cos(lean))
                // Start a touch below the meeting point so that the two points merge.
                let basis = Basis(junction - axis * (1.3 * mm) + V3(side * 0.45 * mm, 0, 0), axis)
                lathe(basis, profile, sides: 20, Material.seed, flatten: 0.74)
            }
            // Each seed shades the other where they touch, which keeps them two.
            for i in mesh.vertices.indices {
                let t = min(1, abs(mesh.vertices[i].position.x) / (3.5 * mm))
                mesh.vertices[i].normal.w *= 0.3 + 0.7 * t
            }
            stalk([V3(1.6, 5.5, -0.4) * mm, V3(1.0, 4.4, 3.2) * mm, V3(0.25, 1.8, 5.8) * mm, junction + V3(0, 0, 2) * mm],
                  [1.25, 0.95, 0.9, 1.15], sides: 8, Material.cup)
        }

        // MARK: - Winged seeds

        /// A pair of maple keys joined at the seeds, their wings swept up and out in a V.
        mutating func keys() {
            for side: Float in [-1, 1] {
                let junction = V3(side * 3.1, 0, 4.6) * mm
                let along = simd_normalize(V3(side * 0.73, 0.22, 0.69))
                // From the straight thick edge to the thin curved one: outwards and down.
                var across = V3(side * 0.69, -0.06, -0.72)
                across = simd_normalize(across - along * simd_dot(across, along))
                var face = simd_normalize(simd_cross(along, across))
                if face.y > 0 { face = -face }
                let basis = Basis(junction, along)
                let nutlet = mesh.vertices.count
                lathe(basis, [V2(-3.8, 0), V2(-2.9, 2.2), V2(-0.8, 3.2), V2(1.5, 2.9), V2(3.5, 1.8), V2(4.8, 0)],
                      sides: 12, Material.wing, flatten: 0.82)
                for i in nutlet..<mesh.vertices.count { mesh.vertices[i].uvAux.y = -1 }
                let wing = mesh.vertices.count
                // The front face must wind with the normal it claims.
                let flip = simd_dot(simd_cross(along, across), face) < 0
                blade(rows: 13, columns: 6, Material.wing, back: 0) { s, t in
                    let column = flip ? 1 - t : t
                    let reach = (2.0 + 20.6 * s) * mm
                    let lead = (-1.7 - 0.5 * sin(s * .pi) + 1.6 * s * s * s) * mm
                    let belly = sin(min(1, s / 0.72) * .pi / 2)
                    let tail = s <= 0.72 ? 1 : (1 - pow((s - 0.72) / 0.29, 2)).squareRoot()
                    let trail = lead + (3.0 + 8.8 * belly * belly) * tail * mm
                    let cup = sin(column * .pi) * sin(s * .pi) * 0.9 * mm
                    let p = junction + along * reach + across * (lead + (trail - lead) * column) - face * cup
                    let half = (0.62 - 0.45 * min(1, column * 3.2)) * (1 - 0.4 * s) * mm
                    return (p, face, half)
                }
                // The chart keeps the thick edge at zero whichever way the face was wound.
                if flip {
                    for i in wing..<mesh.vertices.count { mesh.vertices[i].uvAux.y = 1 - mesh.vertices[i].uvAux.y }
                }
            }
        }

        // MARK: - Ember

        /// A husk split in four, its mouth tipped down the trunk, holding one live coal.
        mutating func ember() {
            let centre = V3(0, 0, 15) * mm
            let mouth = Basis(centre, V3(0, -0.66, 0.75))
            func direction(_ polar: Float, _ around: Float) -> V3 {
                mouth.radial(around) * sin(polar) - mouth.axis * cos(polar)
            }
            for lobe in 0..<4 {
                let middle = turn * (Float(lobe) + 0.5) / 4
                // The two lobes under the coal fold further back so as not to hide it.
                let low = sin(middle) * mouth.w.z + cos(middle) * mouth.u.z < 0
                let open: Float = low ? 1.72 : 2.03
                let flare: Float = low ? 5.2 : 4.2
                func surface(_ s: Float, _ t: Float) -> V3 {
                    let taper = s < 0.34 ? 1 : max(0.04, 1 - pow((s - 0.34) / 0.66, 1.15))
                    let ragged = (noise(lobe + 3, Int(s * 8)) - 0.5) * 0.16 * (abs(t - 0.5) * 2) * min(1, s * 3) * taper
                    let around = middle + (t - 0.5) * 1.50 * taper + ragged
                    let polar = 0.2 + (open - 0.2) * s
                    let r = (13.6 + flare * s * s * s) * mm
                    return centre + direction(polar, around) * r
                }
                func outward(_ s: Float, _ t: Float) -> V3 {
                    let e: Float = 0.01
                    let a = surface(min(1, s + e), t) - surface(max(0, s - e), t)
                    let b = surface(s, min(1, t + e)) - surface(s, max(0, t - e))
                    let n = simd_normalize(simd_cross(a, b))
                    return simd_dot(n, surface(s, t) - centre) < 0 ? -n : n
                }
                // `blade` winds its front for rows crossed with columns.
                let flip = simd_dot(simd_cross(surface(0.6, 0.5) - surface(0.4, 0.5), surface(0.5, 0.6) - surface(0.5, 0.4)),
                                    outward(0.5, 0.5)) < 0
                blade(rows: 8, columns: 6, Material.husk, back: 1) { s, t in
                    let column = flip ? 1 - t : t
                    return (surface(s, column), outward(s, column), (1.05 - 0.6 * s) * mm)
                }
                // Stiff bristles give the husk its ragged outline.
                for k in 0..<9 {
                    let s = 0.2 + 0.72 * (Float(k) + 0.5) / 9
                    let t = 0.5 + 0.34 * (k % 2 == 0 ? -1 : 1) * (0.4 + 0.6 * noise(lobe, k))
                    let n = outward(s, t), foot = surface(s, t) + n * (0.4 * mm)
                    let side = simd_normalize(simd_cross(n, mouth.axis)), other = simd_cross(n, side)
                    let a = foot + side * (1.0 * mm), b = foot - side * (0.5 * mm) + other * (0.9 * mm)
                    let c = foot - side * (0.5 * mm) - other * (0.9 * mm)
                    let tip = foot + simd_normalize(n + mouth.axis * 0.55) * ((2.6 + 1.6 * noise(k, lobe)) * mm)
                    let uv = V2(t, s)
                    for (p, q, r) in [(a, b, tip), (b, c, tip), (c, a, tip), (a, c, b)] {
                        facet(p, q, r, (uv, uv, uv), Material.husk)
                    }
                }
            }
            let coal = Basis(centre + mouth.axis * (0.4 * mm), mouth.axis)
            var profile: [V2] = [V2(-8.4, 0)]
            for i in 1..<10 {
                let a = Float(i) / 10 * .pi
                profile.append(V2(-8.4 * cos(a), 8.5 * sin(a)))
            }
            profile.append(V2(8.4, 0))
            lathe(coal, profile, sides: 20, Material.ember, bumps: 0.11)
        }

        // MARK: - Torn wood

        /// A ragged sliver with three rings between two points. Every third one is a broad flake,
        /// the rest are splinters. One side still wears its bark.
        mutating func chip(_ number: Int) {
            // Spread from 6 to 40 mm, mostly short, with the lengths mixed round the set.
            let rank = Float((number * 7 + 3) % chipCount) / Float(chipCount - 1)
            let length = 6 + 34 * pow(rank, 1.5)
            let flake = number % 3 == 0
            let wide = length * (flake ? 0.46 : 0.17) + 0.5
            let thick = length * (flake ? 0.11 : 0.09) + 0.35
            let corners = [V2(-1, 0.55), V2(1, 0.7), V2(0.75, -0.6), V2(-0.8, -0.5)]
            var rings: [[V3]] = []
            for i in 0..<3 {
                rings.append(corners.enumerated().map { j, c in
                    let salt = number * 17 + i * 4 + j
                    let x = (Float(i) - 1) * 0.27 * length + (noise(salt, 1) - 0.5) * 0.3 * length
                    let taper: Float = i == 1 ? 1 : 0.72
                    return V3(x, c.x * wide / 2 * taper * (0.65 + 0.7 * noise(salt, 2)),
                              c.y * thick * taper * (0.7 + 0.6 * noise(salt, 3))) * mm
                })
            }
            let head = V3(-length / 2, (noise(number, 4) - 0.5) * wide, 0) * mm
            let tail = V3(length / 2, (noise(number, 5) - 0.5) * wide, (noise(number, 6) - 0.4) * thick) * mm
            var faces: [(V3, V3, V3, Bool)] = []
            for j in 0..<4 {
                let k = (j + 1) % 4
                // The corners run clockwise seen from +X, so this order faces outwards.
                let bark = j == 0
                faces.append((head, rings[0][j], rings[0][k], bark))
                for i in 0..<2 {
                    faces.append((rings[i][j], rings[i+1][j], rings[i+1][k], bark))
                    faces.append((rings[i][j], rings[i+1][k], rings[i][k], bark))
                }
                faces.append((rings[2][j], tail, rings[2][k], bark))
            }
            var low = head, high = head
            for f in faces {
                for p in [f.0, f.1, f.2] { low = simd_min(low, p); high = simd_max(high, p) }
            }
            let middle = (low + high) / 2
            let aux = V2(Float(number) / Float(chipCount), noise(number, 9))
            for (a, b, c, bark) in faces {
                let side: Float = bark ? 1 : 0
                facet(a - middle, b - middle, c - middle, (V2(a.x, side), V2(b.x, side), V2(c.x, side)),
                      Material.wood, aux: aux)
            }
        }
    }
}
