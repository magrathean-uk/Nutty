import MetalKit
import simd

/// The four things to pick up, and the wood a Fireball tears off, as small closed meshes.
///
/// Mesh space is in metres and lies on the bark: z = 0 is the surface, +Z leaves it, +Y runs
/// up the trunk and +X is across. The squirrel sees a find from below and almost level with
/// the bark, so each outline is shaped to read in the X-Z plane.
///
/// `position.w` is the material: 8 shell, 9 cup and stalks, 10 berry, 11 wing, 12 spider's silk,
/// 13 resin, 14 torn wood, 15 leaf. Every triangle carries one material and winds
/// anticlockwise seen from outside. The charts in `uvAux`:
/// shell x round, y cup end to tip; cup x round, y stalk to rim, z = 2 where Finds.h draws the scales;
/// berry x round, y point to crown; wing x root to tip, y thick edge to thin, and y = -1
/// on the nutlet; resin is worked out from its place; leaf x across, y stalk to tip, z = 1 below;
/// torn wood x along in metres, y = 1 on the bark face, z number / 24,
/// w random.
enum FindModels {
    static let chipCount = 24
    /// How many times the size of its mesh a find is drawn. They are larger than in nature, so that one sees them at
    /// 7 m/s. The fireball has its own light and keeps its size.
    static func size(_ kind: Find.Kind) -> Float {kind == .acorn ? 2.55 : kind == .fireball ? 1.8 : 3.06}
    /// Half its width and half its height as it lies there, in metres.
    static func extent(_ kind: Find.Kind) -> SIMD2<Float> {
        switch kind {
        case .acorn: SIMD2(0.050,0.042)
        case .heart: SIMD2(0.052,0.050)
        case .speed: SIMD2(0.080,0.040)
        case .fireball: SIMD2(0.024,0.040)
        }
    }

    /// `far` leaves out the teeth of the leaves, which are finer than a pixel from some metres off. The outline stays, so
    /// that nothing moves where one follows the other.
    static func mesh(_ kind: Find.Kind, far: Bool = false) -> OakMesh {
        var maker = Maker()
        maker.far = far
        switch kind {
        case .acorn: maker.acorn()
        case .heart: maker.strawberry()
        case .speed:
            // It hangs clear of the bark on its thread, and turns there.
            maker.keys()
            return maker.mesh
        case .fireball: maker.resin()
        }
        return maker.settled(kind == .fireball ? 0.4 : 0.2)
    }

    /// Splinters and flakes, each centred on the origin with its long side on X, so that the
    /// shader can turn and throw them one by one.
    static func chips() -> OakMesh {
        var maker = Maker()
        for i in 0..<chipCount { maker.chip(i) }
        return maker.mesh
    }

    /// An acorn that hangs by its cup from a thread of gossamer, as things do between two trees in a still wood. The
    /// thread is thinner than a point of the picture from a little way off, and only its glint is seen.
    static func hung() -> OakMesh {
        var maker = Maker()
        maker.acorn()
        let turned = simd_quatf(from: acornWay, to: simd_normalize(V3(0.22, -0.96, 0.17)))
        for i in maker.mesh.vertices.indices {
            let v = maker.mesh.vertices[i], p = turned.act(V3(v.position.x, v.position.y, v.position.z)), n = turned.act(V3(v.normal.x, v.normal.y, v.normal.z))
            maker.mesh.vertices[i].position = SIMD4(p, v.position.w)
            maker.mesh.vertices[i].normal = SIMD4(n, v.normal.w)
        }
        maker.stalk([V3(-1, 5, -1) * mm, V3(-1.5, 60, 0) * mm, V3(1, 160, 3) * mm, V3(6, 280, 1) * mm], [0.22, 0.17, 0.13, 0.05], sides: 3, Material.silk)
        return maker.mesh
    }

    private typealias V3 = SIMD3<Float>
    private typealias V2 = SIMD2<Float>

    private enum Material {
        static let shell: Float = 8
        static let cup: Float = 9
        static let berry: Float = 10
        static let wing: Float = 11
        static let silk: Float = 12
        static let resin: Float = 13
        static let wood: Float = 14
        static let leaf: Float = 15
    }

    private static let mm: Float = 0.001
    /// Where the point of the nut looks: down the trunk to the one who comes up, a little to the side and off the bark.
    private static let acornWay = simd_normalize(SIMD3<Float>(-0.83, -0.52, 0.19))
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
        var far = false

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
                            flatten: Float = 1, shade: Float = 1) {
            var rings: [[V3]] = []
            for q in profile {
                let centre = basis.origin + basis.axis * (q.x * mm)
                if q.y == 0 { rings.append([centre]); continue }
                rings.append((0...sides).map { j in
                    let a = turn * Float(j % sides) / Float(sides)
                    let r = q.y * mm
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
            // The leaf charts across then along, the wing along then across.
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

        /// Rests the find on the bark, centred over its place, and lets it sink in by so many millimetres.
        func settled(_ sunk: Float) -> OakMesh {
            var low = V3(repeating: .greatestFiniteMagnitude), high = -low
            for v in mesh.vertices {
                let p = V3(v.position.x, v.position.y, v.position.z)
                low = simd_min(low, p)
                high = simd_max(high, p)
            }
            // Some of it always sinks in, so that nothing hovers.
            let shift = V3(-(low.x + high.x) / 2, -(low.y + high.y) / 2, -low.z - sunk * mm)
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

        /// It rests on its cup and shows the smooth nut to the eye below, the cup behind it.
        mutating func acorn() {
            let basis = Basis(.zero, FindModels.acornWay)
            let nut: [V2] = [V2(0, 0), V2(0.7, 4.6), V2(2.6, 7.2), V2(5.8, 8.6), V2(9.8, 9.0), V2(14.2, 8.7),
                             V2(18.0, 7.7), V2(21.2, 6.0), V2(23.4, 4.1), V2(24.6, 2.4), V2(25.1, 1.2),
                             V2(25.7, 0.85), V2(26.2, 0)]
            lathe(basis, nut, sides: 22, Material.shell)
            let outer: [V2] = [V2(-2.8, 0), V2(-2.4, 3.6), V2(-1.2, 6.5), V2(0.8, 8.6), V2(3.3, 9.8),
                               V2(6.1, 10.3), V2(8.8, 10.4), V2(10.9, 10.1)]
            let first = mesh.vertices.count, whole = outer + [V2(11.5, 9.4), V2(10.8, 8.2), V2(4.5, 0)]
            lathe(basis, whole, sides: 30, Material.cup, shade: 0.9)
            // Finds.h draws the scales: along runs from the stalk to the rim in equal steps, and 2 says that there are some.
            var lengths: [Float] = [0]
            for i in 1..<whole.count { lengths.append(lengths[i-1] + simd_distance(whole[i-1], whole[i])) }
            let end = lengths[outer.count - 1]
            for i in first..<mesh.vertices.count {
                let ring = Int((mesh.vertices[i].uvAux.y * Float(whole.count - 1)).rounded())
                mesh.vertices[i].uvAux.y = min(1.05, lengths[ring] / end)
                mesh.vertices[i].uvAux.z = 2
            }

            let apex = basis.origin - basis.axis * (2.4 * mm)
            let lean = simd_normalize(-basis.axis + V3(0.35, 0, 0.75))
            stalk([apex - basis.axis * (-0.6 * mm), apex - basis.axis * (2.2 * mm), apex + lean * (4.6 * mm),
                   apex + lean * (6.6 * mm)], [2.3, 1.45, 1.5, 1.95], sides: 8, Material.cup)
        }

        // MARK: - Leaf

        /// A leaf from its stalk at `foot`, `size` millimetres long and half as wide as `size.y`. `teeth` are
        /// counted along each side.
        mutating func leaf(_ foot: V3, _ way: V3, facing: V3, _ size: V2, droop: Float, teeth: Int, rows: Int, columns: Int) {
            let along = simd_normalize(way), n = simd_normalize(facing - along * simd_dot(facing, along))
            let across = simd_cross(n, along)
            func place(_ s: Float, _ t: Float) -> V3 {
                let x = 2 * t - 1
                var wide = pow(sin(.pi * pow(min(0.985, max(0.02, s)), 0.72)), 0.8)
                if teeth > 0 {
                    let k = s * Float(teeth), saw = k - floor(k)
                    wide *= 1 - 0.22 * saw * abs(x) * abs(x)
                }
                let bow = 0.20 * abs(x) * wide * size.y - droop * s * s * size.x + 0.35 * sin(abs(x) * 9 + s * 21) * wide * (teeth > 0 ? 1 : 0)
                return foot + (along * (s * size.x) + across * (x * wide * size.y) + n * bow) * mm
            }
            blade(rows: rows, columns: columns, Material.leaf, back: 1) { s, t in
                let e: Float = 0.02
                let a = place(min(1, s + e), t) - place(max(0, s - e), t), b = place(s, min(1, t + e)) - place(s, max(0, t - e))
                return (place(s, t), simd_normalize(simd_cross(a, b)), 0.16 * mm)
            }
        }

        // MARK: - Strawberry

        /// A ripe wild strawberry with the two full shoulders of a heart. It hangs down the bark on its
        /// stalk, with its point to the eye below, and leans on the wood.
        mutating func strawberry() {
            let axis = simd_normalize(V3(0, 0.66, 0.75)), basis = Basis(V3(0, 0, 14) * mm, axis)
            let rows = 26, sides = 32, unit: Float = 1.06 * mm
            /// The old heart curve, its notch half filled. `half` runs from the point to the notch.
            func outline(_ half: Float) -> V2 {
                let a = (1 - half) * Float.pi, wide = 16 * pow(sin(a), 2.05)
                var high = 13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)
                if high > 2 {high = 2 + (high - 2) * 0.82}
                return V2(wide, high)
            }
            let notch = outline(1).y
            var rings: [[V3]] = [], along: [Float] = []
            for i in 0...rows {
                let s = Float(i) / Float(rows), q = outline(s)
                if i == 0 {rings.append([basis.origin + axis * (q.y * unit)])}
                else if i == rows {rings.append([basis.origin + axis * (notch * unit)])}
                else {
                    rings.append((0...sides).map { j in
                        let a = turn * Float(j % sides) / Float(sides), c = cos(a)
                        // Front and back stay as low as the notch, so that it is seen from below.
                        let high = min(q.y, notch - 0.6) + max(0, q.y - notch + 0.6) * c * c
                        return basis.origin + axis * (high * unit) + (basis.u * c + basis.w * (sin(a) * 0.76)) * (q.x * unit)
                    })
                }
                along.append(s)
            }
            loft(rings, along, Material.berry)
            // The calyx lies over the notch, its points turned up at the ends.
            let crown = basis.origin + axis * ((notch + 0.5) * unit)
            for k in 0..<11 {
                let a = turn * (Float(k) + 0.25) / 11, out = basis.radial(a)
                leaf(crown, out + axis * (0.45 + 0.3 * noise(k, 4)), facing: axis, V2(9.5 + 4.5 * noise(k, 3), 1.55), droop: -0.32, teeth: 0, rows: 6, columns: 2)
            }
            stalk([crown - axis * mm, crown + axis * (4 * mm), crown + V3(0.5, 7, 6) * mm, crown + V3(1.5, 13, 2) * mm, V3(2.5, 27, -1) * mm],
                  [1.1, 0.9, 0.8, 0.8, 0.9], sides: 7, Material.leaf)
            // Two of its own leaves, one to each side.
            for side: Float in [-1, 1] {
                let foot = V3(side * 3, 9, 3) * mm
                leaf(foot, V3(side * 0.88, 0.10 + 0.12 * side, 0.52), facing: V3(-side * 0.35, -0.72, 0.62), V2(30, 10.5), droop: 0.22,
                     teeth: far ? 0 : 8, rows: far ? 8 : 24, columns: far ? 2 : 6)
            }
        }

        // MARK: - Winged seeds

        /// How far out it hangs, in millimetres. `carry` in Forest.metal turns it about the same line.
        static let hang: Float = 27

        /// A pair of maple keys caught on a spider's thread. From below one looks at the faces of both wings,
        /// with the light of the sky coming through them.
        mutating func keys() {
            let middle = V3(0, 0, Self.hang)
            stalk([middle * mm, (middle + V3(0, 9, -2)) * mm, V3(0, 31, 9) * mm, V3(0, 44, -1) * mm], [0.5, 0.26, 0.26, 0.4], sides: 5, Material.silk)
            for side: Float in [-1, 1] {
                let junction = (middle + V3(side * 2.6, 0, 0)) * mm
                let along = simd_normalize(V3(side * 0.96, 0.24, 0))
                // From the straight thick edge to the thin curved one, set like the blades of a propeller.
                var across = V3(0, -0.34, -side)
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
                    let reach = (2.0 + 20.0 * s) * mm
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

        // MARK: - Resin

        /// Clear resin that has run out of a crack: a thread from above, one great drop with the light in it,
        /// and two small ones.
        mutating func resin() {
            func drop(_ centre: V3, _ radius: Float, _ axis: V3) {
                var profile: [V2] = []
                for i in 0...16 {
                    let a = Float(i) / 16 * .pi
                    // A little pear-shaped, heavy at the low end.
                    profile.append(V2(-radius * cos(a) * 1.12, i == 0 || i == 16 ? 0 : radius * sin(a) * (1 - 0.14 * cos(a))))
                }
                lathe(Basis(centre * mm, axis), profile, sides: 28, Material.resin)
            }
            drop(V3(0, -1, 9), 11.5, V3(0, 0.88, -0.48))
            stalk([V3(3.0, 36, -0.6) * mm, V3(1.6, 27, 1.6) * mm, V3(-1.0, 18, 3.6) * mm, V3(-0.6, 10, 7.4) * mm, V3(0, 3, 9) * mm],
                  [1.4, 2.8, 4.2, 7.4, 9.4], sides: 18, Material.resin)
            stalk([V3(6, 6, 4) * mm, V3(9.5, -3, 3.4) * mm, V3(10.5, -13, 2.6) * mm, V3(10.5, -18, 2.4) * mm], [5.5, 3.2, 2.2, 3.4], sides: 14, Material.resin)
            stalk([V3(-7, 8, 3.4) * mm, V3(-12, 3, 2.6) * mm, V3(-13.5, -3, 2.2) * mm], [4.6, 3.0, 3.6], sides: 12, Material.resin)
            // Nothing that has run and set is quite round.
            for i in mesh.vertices.indices {
                let p = mesh.vertices[i].position * 1000, n = mesh.vertices[i].normal
                let swell = 0.75 * sin(p.x * 0.43 + p.y * 0.21) + 0.55 * sin(p.y * 0.52 - p.z * 0.37 + 1.3) + 0.4 * sin(p.x * 0.8 - p.y * 0.6)
                mesh.vertices[i].position += SIMD4(n.x, n.y, n.z, 0) * (swell * mm)
            }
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

/// Where finds lie, how far off they are drawn, and the light about them: a soft ray from the crown on the bark round
/// each, a breath of glow and a few motes in the air. See Finds.h.
final class FindLight: ScenePart {
    /// One find in the picture.
    struct Lying {
        let id: Int, kind: Find.Kind, hangs: Bool
        var place: Placement
        /// Metres along the trunk from the eye.
        let away: Float
        /// Half the size of the lit patch, and the radius of the bark there.
        var patch = SIMD2<Float>.zero
        /// 1 near by, 0 where it is too small to be seen.
        var seen: Float = 1
    }
    /// One tree with what lies on it.
    struct Wood {
        let finds: [Find], bark: Bark, foot: SIMD3<Float>, line: UInt32
    }
    private let shine: MTLRenderPipelineState
    private let quad: MTLBuffer
    let far: [GpuMesh]
    var pipelines: [MTLRenderPipelineState] {[shine]}
    var buffers: [MTLBuffer] {[quad]+far.flatMap(\.buffers)}
    /// Finds.h has the same numbers: slices of the lit patch, the glow with its motes, and the motes of one that was taken.
    private static let slices = 7, air = 2+6, burst = 1+16
    /// From here on the simple meshes do, in metres.
    static let plain: Float = 5
    static let flight: Float = 0.34

    init(_ kit: SceneKit) throws {
        shine = try kit.shine("findShineVertex","findShinePixel")
        quad = try kit.buffer([F4](repeating:.zero,count:4),"Light of the finds")
        far = try Find.Kind.allCases.map {try GpuMesh(kit.device,FindModels.mesh($0,far:true),label:"Find far off \($0)")}
    }

    // MARK: Where they lie

    private var rests: [SIMD4<UInt32>:SIMD2<Float>] = [:]
    /// The distance from the middle of the trunk at which its lowest point touches the bark, and that of the bark
    /// itself. The belly of each is round, so a ridge beside it may stand a little higher than what it lies on.
    private func rest(_ find: Find, _ bark: Bark) -> SIMD2<Float> {
        let key = SIMD4(bark.course.seed,find.height.bitPattern,find.angle.bitPattern,UInt32(find.kind.rawValue))
        if let known = rests[key] {return known}
        let size = FindModels.extent(find.kind), middle = bark.radius(find.angle,find.height)
        var high = middle
        for i in -4...4 {
            for j in -3...3 {
                let across = Float(i)/4*size.x, along = Float(j)/3*size.y, turn = across/Course.radius
                let off = across*across+along*along, under = off/(2*0.026)
                high = max(high,bark.radius(find.angle+turn,find.height+along)*cos(turn)-under)
            }
        }
        if rests.count > 600 {rests = [:]}
        // On a coarse ridge it would seem to float, so it never stands further off than this.
        let made = SIMD2(min(high,middle+0.014),middle)
        rests[key] = made
        return made
    }
    /// Everything that is large enough to be seen, the nearest last. `scale` is the pixels to a metre at one metre.
    func lying(_ woods: [Wood], eye: Float, below: Float, scale: Float) -> [Lying] {
        var list = [Lying]()
        for wood in woods {
            for find in wood.finds {
                let away = wood.foot.y+find.height-eye, size = FindModels.extent(find.kind)
                // A clot of burning resin is a light, and seen from further off.
                let reach = find.kind == .fireball ? max(FireModel.reach,Self.reach(size,scale)) : Self.reach(size,scale)
                guard away > -below, away < reach else {continue}
                let rest = rest(find,wood.bark), stands = find.kind == .fireball ? rest.y-0.001 : rest.x
                let place = Course.radial(find.angle)*stands+SIMD3(0,find.height,0)+wood.foot
                var one = Lying(id:find.id,kind:find.kind,hangs:false,
                                place:Placement(origin:F4(place,1),spin:F4(find.angle,FindModels.size(find.kind),Float(find.id),0),
                                                part:[3,UInt32(find.kind.rawValue),0,0],grow:Placement.on(wood.line).grow),away:away)
                one.patch = SIMD2(Self.patch(find.kind),rest.y-stands)
                one.seen = Self.seen(away,reach)
                list.append(one)
            }
        }
        return list.sorted {$0.away > $1.away}
    }
    static func patch(_ kind: Find.Kind) -> Float {kind == .acorn ? 0.20 : 0.24}
    /// Three pixels are the least of it.
    private static func reach(_ size: SIMD2<Float>, _ scale: Float) -> Float {2*min(size.x,size.y)*scale/3}
    private static func seen(_ away: Float, _ reach: Float) -> Float {
        let t = max(0,min(1,(1-away/reach)/0.35))
        return t*t*(3-2*t)
    }

    // MARK: One that was taken

    private var before: (wood: UInt32, tree: Int, strung: Set<Int>, time: Float, list: [Lying])?
    private var bursts: [(kind: Find.Kind, place: Placement, began: Float)] = []
    /// Looks what has gone since the picture before.
    private func follow(_ pose: ViewPose, _ list: [Lying]) {
        let same = before.map {$0.wood == pose.wood && $0.tree == pose.tree && pose.time >= $0.time && pose.time-$0.time < 0.5} == true
        if same, let before {
            for id in pose.strung.subtracting(before.strung) {
                guard let one = before.list.first(where:{$0.id == id && $0.kind != .fireball}) else {continue}
                bursts.append((one.kind,one.place,pose.time))
            }
        }
        if before.map({$0.wood != pose.wood || pose.time < $0.time || $0.tree != pose.tree}) == true {bursts = []}
        bursts.removeAll {pose.time-$0.began > Self.flight}
        before = (pose.wood,pose.tree,pose.strung,pose.time,list)
    }

    // MARK: Their light

    /// The light on the bark of the tree that is climbed. It goes after the bark and before the finds, which cover it.
    /// `share` lets it come up after a landing.
    func lightBark(_ e: some ForestDrawing, _ list: [Lying], share: Float, then main: MTLRenderPipelineState, soft: MTLDepthStencilState, solid: MTLDepthStencilState) {
        let lit = list.filter {$0.kind != .fireball && !$0.hangs && $0.away < 16 && $0.place.grow.x != 2}
        guard !lit.isEmpty, share > 0 else {return}
        e.depth(soft)
        e.pipeline(shine)
        for one in lit {
            var place = one.place
            place.tone = F4(one.patch.x,one.patch.y,share*one.seen*max(0,min(1,(16-one.away)/5)),0)
            e.mesh(quad,offset:0,place:place,wind:nil)
            e.draw(.triangleStrip,count:4,instances:Self.slices)
        }
        e.depth(solid)
        e.pipeline(main)
    }
    /// `air` is the pipeline of what floats, which adds its light.
    func draw(_ e: some ForestDrawing, _ list: [Lying], pose: ViewPose, air: MTLRenderPipelineState, soft: MTLDepthStencilState, solid: MTLDepthStencilState) {
        follow(pose,list)
        let lit = list.filter {$0.kind != .fireball}
        guard !lit.isEmpty || !bursts.isEmpty else {return}
        e.depth(soft)
        e.pipeline(air)
        for one in lit {
            var place = one.place
            (place.part.y,place.tone) = (UInt32(one.kind.rawValue),F4(one.patch.x,one.patch.y,one.seen,0))
            e.mesh(quad,offset:0,place:place,wind:nil)
            // Its motes are finer than a pixel from further off.
            e.draw(.triangleStrip,count:4,instances:one.away < 7 && !pose.reduced ? Self.air : 2)
        }
        for one in bursts where !pose.reduced {
            var place = one.place
            (place.part.y,place.part.z,place.tone) = (UInt32(one.kind.rawValue),1,F4(0.2,0,1,(pose.time-one.began)/Self.flight))
            e.mesh(quad,offset:0,place:place,wind:nil)
            e.draw(.triangleStrip,count:4,instances:Self.burst)
        }
        e.depth(solid)
    }
}
extension SceneKit {
    /// A pipeline that multiplies what is there, as more light on it would: by the colour, and by the alpha for shade.
    func shine(_ vertex: String, _ pixel: String) throws -> MTLRenderPipelineState {
        let desc = MTLRenderPipelineDescriptor()
        desc.label = pixel
        guard let v = library.makeFunction(name:vertex), let f = library.makeFunction(name:pixel) else {throw Renderer.Failure.noShader}
        (desc.vertexFunction,desc.fragmentFunction,desc.rasterSampleCount) = (v,f,samples)
        desc.depthAttachmentPixelFormat = .depth32Float
        let a = desc.colorAttachments[0]!
        (a.pixelFormat,a.isBlendingEnabled) = (Lens.sceneFormat,true)
        (a.sourceRGBBlendFactor,a.destinationRGBBlendFactor) = (.destinationColor,.sourceAlpha)
        (a.sourceAlphaBlendFactor,a.destinationAlphaBlendFactor) = (.zero,.one)
        return try book.make(device,desc)
    }
}
