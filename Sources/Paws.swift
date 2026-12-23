import Foundation
import simd

/// Original procedural forepaws of a red squirrel, seen by the squirrel.
///
/// Mesh space is local to the paw, in metres: the origin is the palm centre on the bark
/// tangent plane (z = 0), +Z leaves the bark, +Y runs up the trunk, +X is the player's right.
///
/// Every triangle carries one material, so interpolating `position.w` is safe:
/// 2 fur, 3 claw, 4 dark skin, 5 guard hair.
/// `normal.w` is occlusion. `uvAux.z` is warm colour variation, `uvAux.w` runs root to tip.
/// The undercoat texture follows the arm and spreads across the toes. On claws UV runs around and along.
///
/// The body is one implicit surface (bones, joints, pads), so toes, palm and wrist flow together.
/// All sculpting below is in millimetres for a right paw; the left paw is its mirror
/// with differently seeded hair. Results are deterministic. Build once and keep.
enum Paws {
    static let triangleLimit = 18_000

    static func make(side: Float) -> OakMesh {
        let right = side >= 0
        var sculptor = Sculptor(seed: right ? 0x5C1_0B5 : 0xA11_CE5)
        sculptor.addBody()
        sculptor.addClaws()
        sculptor.addWristWhiskers()
        sculptor.addGuardHair(limit: triangleLimit - 100)
        return sculptor.finished(mirrored: !right)
    }

    private typealias V3 = SIMD3<Float>

    private enum Surface {
        static let fur: Float = 2
        static let claw: Float = 3
        static let skin: Float = 4
        static let guardHair: Float = 5
    }

    // MARK: - Small maths

    private static func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
    private static func clamp01(_ v: Float) -> Float { min(1, max(0, v)) }
    private static func ramp(_ a: Float, _ b: Float, _ v: Float) -> Float {
        let t = clamp01((v - a) / (b - a))
        return t * t * (3 - 2 * t)
    }
    private static func unit(_ v: V3, or fallback: V3) -> V3 {
        let l = simd_length(v)
        return l > 1e-6 ? v / l : fallback
    }
    /// Union with a fillet of roughly `k` millimetres.
    private static func blend(_ a: Float, _ b: Float, _ k: Float) -> Float {
        let h = max(k - abs(a - b), 0) / k
        return min(a, b) - h * h * k * 0.25
    }

    private struct Random {
        var state: UInt64
        mutating func next() -> Float {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            z ^= z >> 31
            return Float(z >> 40) / 16_777_216
        }
        mutating func signed() -> Float { next() * 2 - 1 }
    }

    /// Smooth value noise, about -1...1, used to gather hair into tufts and vary the coat.
    private static func noise(_ p: V3, _ salt: Int32) -> Float {
        let base = p.rounded(.down)
        let f = p - base
        let u = f * f * (V3(repeating: 3) - 2 * f)
        let x = Int32(base.x), y = Int32(base.y), z = Int32(base.z)
        func corner(_ i: Int32, _ j: Int32, _ k: Int32) -> Float {
            var h = UInt32(bitPattern: (x + i) &* 374_761_393 &+ (y + j) &* 668_265_263
                &+ (z + k) &* 1_274_126_177 &+ salt &* 974_634_777)
            h = (h ^ (h >> 13)) &* 1_103_515_245
            h ^= h >> 16
            return Float(h & 0xFFFF) / 32_767.5 - 1
        }
        let a = mix(mix(corner(0, 0, 0), corner(1, 0, 0), u.x), mix(corner(0, 1, 0), corner(1, 1, 0), u.x), u.y)
        let b = mix(mix(corner(0, 0, 1), corner(1, 0, 1), u.x), mix(corner(0, 1, 1), corner(1, 1, 1), u.x), u.y)
        return mix(a, b, u.z)
    }

    // MARK: - Anatomy (millimetres, right paw: -X is the thumb side)

    /// Exact distance to a cone with spherical ends.
    private struct Bone {
        let a: V3, axis: V3, direction: V3
        let ra: Float, rb: Float, l2: Float, rr: Float, a2: Float, il2: Float
        init(_ a: V3, _ b: V3, _ ra: Float, _ rb: Float) {
            self.a = a; self.ra = ra; self.rb = rb
            axis = b - a
            direction = simd_normalize(b - a)
            l2 = simd_dot(axis, axis)
            rr = ra - rb
            a2 = l2 - rr * rr
            il2 = 1 / l2
        }
        func distance(_ p: V3) -> Float {
            let pa = p - a
            let y = simd_dot(pa, axis), z = y - l2
            let x2 = simd_length_squared(pa * l2 - axis * y)
            let y2 = y * y * l2, z2 = z * z * l2
            let k = (rr < 0 ? -1 : 1) * rr * rr * x2
            if (z < 0 ? -1 : 1) * a2 * z2 > k { return (x2 + z2).squareRoot() * il2 - rb }
            if (y < 0 ? -1 : 1) * a2 * y2 < k { return (x2 + y2).squareRoot() * il2 - ra }
            return ((x2 * a2 * il2).squareRoot() + y * rr) * il2 - ra
        }
    }

    private struct Ball {
        let c: V3, r: Float
        func distance(_ p: V3) -> Float { simd_length(p - c) - r }
    }

    private struct Toe {
        let knuckle: V3, middle: V3, last: V3, pad: V3
        let bones: [Bone], joints: [Ball]
        /// Direction of the toe across the bark.
        let heading: V3
        init(_ knuckle: V3, _ middle: V3, _ last: V3, _ pad: V3) {
            self.knuckle = knuckle; self.middle = middle; self.last = last; self.pad = pad
            bones = [Bone(knuckle, middle, 2.45, 1.9),
                     Bone(middle, last, 1.95, 1.65),
                     Bone(last, pad + V3(0, 0, 0.5), 1.65, 1.6)]
            joints = [Ball(c: middle, r: 2.12), Ball(c: last, r: 1.8), Ball(c: pad - V3(0, 0, 0.25), r: 2.12)]
            heading = simd_normalize(V3(pad.x - last.x, pad.y - last.y, 0))
        }
        func distance(_ p: V3) -> Float {
            var d = bones[0].distance(p)
            d = Paws.blend(d, bones[1].distance(p), 0.8)
            d = Paws.blend(d, bones[2].distance(p), 0.8)
            for joint in joints { d = Paws.blend(d, joint.distance(p), 1.1) }
            return d
        }
        /// Rises off the last joint, arches, then hooks straight into the bark at z = 0.
        func claw(_ t: Float) -> V3 {
            let tip = V3(pad.x, pad.y, 0) + heading * 7.1
            let p0 = pad + V3(0, 0, 1.0) - heading * 0.4
            let p1 = p0 + heading * 3.6 + V3(0, 0, 2.1)
            let p2 = tip + heading * 0.15 + V3(0, 0, 4.4)
            let s = 1 - t
            return p0 * (s * s * s) + p1 * (3 * s * s * t) + p2 * (3 * s * t * t) + tip * (t * t * t)
        }
    }

    private struct Anatomy {
        /// Digits II to V. A squirrel's fourth digit reaches furthest.
        let toes: [Toe] = [
            Toe(V3(-7.6, 8.2, 7.0), V3(-10.5, 15.5, 9.4), V3(-12.1, 21.2, 6.2), V3(-12.8, 24.5, 2.4)),
            Toe(V3(-2.6, 10.4, 7.8), V3(-3.5, 19.2, 10.3), V3(-4.1, 25.7, 6.5), V3(-4.6, 28.7, 2.4)),
            Toe(V3(2.7, 10.6, 7.8), V3(4.1, 20.3, 10.6), V3(4.8, 27.1, 6.6), V3(4.9, 30.4, 2.4)),
            Toe(V3(7.7, 7.6, 6.8), V3(10.7, 13.8, 9.0), V3(12.5, 19.4, 5.9), V3(13.4, 22.1, 2.4))
        ]
        let hand: [Bone]
        let pads: [Ball]
        let arm: [Bone]
        let grain: [Bone]

        init() {
            let wrist = V3(1.5, -13, 9)
            let reach = simd_normalize(V3(0.115, -0.96, 0.247))
            let elbow = wrist + reach * 80
            arm = [
                // Ulna and radius side by side keep the wrist broader than it is deep.
                Bone(wrist + V3(2.7, 0, 0), elbow, 4.3, 9.0),
                Bone(wrist + V3(-2.7, 0.6, 0), wrist + reach * 48 + V3(-2.4, 0, 0), 4.1, 6.6),
                // Flexor belly.
                Bone(wrist + reach * 32 + V3(-0.8, -1.2, -1), wrist + reach * 66, 6.4, 8.8),
                Bone(elbow, V3(4,-172,55), 9.5, 13.5)
            ]
            var hand = toes.map { toe in
                Bone(V3(toe.knuckle.x * 0.45 + 0.9, -11, 8.8), toe.knuckle, 3.0, 2.75)
            }
            hand.append(Bone(V3(-3.6, -7, 6), V3(-4.8, 4.5, 5.6), 3.9, 3.8))
            hand.append(Bone(V3(4.4, -7, 6), V3(4.8, 4, 5.6), 3.9, 3.8))
            // The vestigial thumb is only a low knob.
            hand.append(Bone(V3(-6.6, -5, 5.4), V3(-9.6, -1.6, 4.1), 2.4, 1.6))
            self.hand = hand
            pads = [Ball(c: V3(-5.3, 5.6, 2.8), r: 2.9), Ball(c: V3(0, 7.4, 2.8), r: 2.9),
                    Ball(c: V3(5.4, 5.0, 2.8), r: 2.9),
                    Ball(c: V3(-4.4, -7.4, 3.4), r: 3.5), Ball(c: V3(5.0, -8.0, 3.4), r: 3.6)]
            // Fur lies from elbow to toes.
            grain = [Bone(elbow, wrist, 9, 5)] + hand.prefix(4) + toes.flatMap(\.bones)
        }

        func distance(_ p: V3) -> Float {
            var palm = hand[0].distance(p)
            for bone in hand.dropFirst() { palm = Paws.blend(palm, bone.distance(p), 2.0) }
            for pad in pads { palm = Paws.blend(palm, pad.distance(p), 1.3) }
            var forearm = arm[0].distance(p)
            for bone in arm.dropFirst() { forearm = Paws.blend(forearm, bone.distance(p), 5) }
            var d = Paws.blend(palm, forearm, 5)
            var digits = Float.greatestFiniteMagnitude
            for toe in toes { digits = min(digits, toe.distance(p)) }
            d = Paws.blend(d, digits, 1.8)
            // Soft tissue flattens where it meets the bark.
            return -Paws.blend(-d, p.z, 0.4)
        }

        func normal(_ p: V3) -> V3 {
            let e: Float = 0.06
            let a = V3(1, -1, -1), b = V3(-1, -1, 1), c = V3(-1, 1, -1), d = V3(1, 1, 1)
            let g = a * distance(p + a * e) + b * distance(p + b * e)
                + c * distance(p + c * e) + d * distance(p + d * e)
            return Paws.unit(g, or: V3(0, 0, 1))
        }

        /// Openness to the sky: neighbouring anatomy and the bark both close it.
        func openness(_ p: V3, _ n: V3) -> Float {
            var shade: Float = 0
            for (reach, weight) in [(Float(1.0), Float(0.30)), (2.6, 0.17), (6.0, 0.07)] {
                let q = p + n * reach
                shade += max(0, reach - min(distance(q), q.z)) * weight
            }
            let contact = Paws.mix(0.5, 1, Paws.ramp(0, 5, p.z))
            return max(0.12, (1 - min(0.82, shade)) * contact)
        }

        func flow(_ p: V3) -> V3 {
            var sum = V3.zero
            for bone in grain {
                let d = max(0, bone.distance(p))
                sum += bone.direction / (d * d + 0.35)
            }
            return Paws.unit(sum, or: V3(0, 1, 0))
        }
    }

    // MARK: - Mesh construction

    private struct Follicle {
        var a: Int, b: Int, c: Int
        var weight: Float
    }

    private struct Sculptor {
        let anatomy = Anatomy()
        var random: Random
        var mesh = OakMesh()
        var follicles: [Follicle] = []

        init(seed: UInt64) { random = Random(state: seed) }

        static func along(_ y: Float) -> Float { Paws.clamp01((y + 88) / 124) }

        func warmth(_ p: V3, _ n: V3) -> Float {
            let coat = Paws.mix(0.65, 0.43, Paws.ramp(-45, 8, p.y))
            let mottling = Paws.noise(p / 7, 3) * 0.13 + Paws.noise(p / 2.3, 4) * 0.07
            return Paws.clamp01(coat + mottling + min(0, n.z) * 0.14)
        }

        mutating func add(_ p: V3, _ n: V3, _ uv: SIMD2<Float>, _ material: Float, _ occlusion: Float, _ aux: SIMD2<Float>) -> UInt32 {
            mesh.vertices.append(OakVertex(p, n, uv, material: material, occlusion: occlusion, aux: aux))
            return UInt32(mesh.vertices.count - 1)
        }

        // MARK: Body

        /// Fine spacing across the paw, relaxed along the forearm.
        static func spacing(from start: Float, to end: Float, fine: ClosedRange<Float>, _ step: Float, _ coarse: Float) -> [Float] {
            var values = [start]
            while let last = values.last, last < end {
                let away = max(fine.lowerBound - last, last - fine.upperBound, 0)
                values.append(last + Paws.mix(step, coarse, Paws.clamp01(away / 12)))
            }
            return values
        }

        /// Surface nets over a stretched grid. Distant blocks are rejected by one distance sample.
        mutating func addBody() {
            let xs = Self.spacing(from: -19.3, to: 42, fine: -19.3...16, 1.2, 3.1)
            let ys = Self.spacing(from: -198.7, to: 37, fine: -11...37, 1.3, 4.2)
            let zs = Self.spacing(from: -1.3, to: 75, fine: -1.3...11, 1.2, 3.1)
            let nx = xs.count, ny = ys.count, nz = zs.count
            var field = [Float](repeating: .nan, count: nx * ny * nz)
            var cellVertex = [Int32](repeating: -1, count: nx * ny * nz)
            var cells: [SIMD3<Int32>] = []
            var points: [V3] = []
            func at(_ i: Int, _ j: Int, _ k: Int) -> Int { i + nx * (j + ny * k) }

            let block = 4
            for k0 in stride(from: 0, to: nz - 1, by: block) {
                for j0 in stride(from: 0, to: ny - 1, by: block) {
                    for i0 in stride(from: 0, to: nx - 1, by: block) {
                        let i1 = min(i0 + block, nx - 1), j1 = min(j0 + block, ny - 1), k1 = min(k0 + block, nz - 1)
                        let low = V3(xs[i0], ys[j0], zs[k0]), high = V3(xs[i1], ys[j1], zs[k1])
                        if abs(anatomy.distance((low + high) / 2)) > simd_length(high - low) / 2 + 0.2 { continue }
                        for k in k0...k1 { for j in j0...j1 { for i in i0...i1 where field[at(i, j, k)].isNaN {
                            field[at(i, j, k)] = anatomy.distance(V3(xs[i], ys[j], zs[k]))
                        } } }
                        for k in k0..<k1 { for j in j0..<j1 { for i in i0..<i1 {
                            var sum = V3.zero
                            var crossings: Float = 0
                            for axis in 0..<3 { for m in 0..<4 {
                                let u = m & 1, v = m >> 1
                                let s = axis == 0 ? (0, u, v) : axis == 1 ? (u, 0, v) : (u, v, 0)
                                let e = axis == 0 ? (1, u, v) : axis == 1 ? (u, 1, v) : (u, v, 1)
                                let da = field[at(i + s.0, j + s.1, k + s.2)], db = field[at(i + e.0, j + e.1, k + e.2)]
                                guard (da < 0) != (db < 0) else { continue }
                                let a = V3(xs[i + s.0], ys[j + s.1], zs[k + s.2])
                                let b = V3(xs[i + e.0], ys[j + e.1], zs[k + e.2])
                                sum += a + (b - a) * (da / (da - db))
                                crossings += 1
                            } }
                            guard crossings > 0 else { continue }
                            cellVertex[at(i, j, k)] = Int32(points.count)
                            points.append(sum / crossings)
                            cells.append(SIMD3(Int32(i), Int32(j), Int32(k)))
                        } } }
                    }
                }
            }

            // Settle on the true surface and shade.
            var normals: [V3] = [], open: [Float] = []
            for i in points.indices {
                var p = points[i]
                for _ in 0..<2 {
                    let step = -anatomy.distance(p)
                    p += anatomy.normal(p) * max(-0.4, min(0.4, step))
                }
                p.z = max(0, p.z)
                points[i] = p
                let n = anatomy.normal(p)
                normals.append(n)
                open.append(anatomy.openness(p, n))
            }

            // Materials split at triangle borders, never inside one.
            var furVertex = [Int32](repeating: -1, count: points.count)
            var skinVertex = furVertex
            func isSkin(_ p: V3, _ n: V3) -> Bool {
                if n.z < -0.3 && p.y > -13 && p.z < 4.5 { return true }
                // Pads are bare to their rims.
                if n.z < 0.25 && anatomy.pads.contains(where: { $0.distance(p) < 0.35 }) { return true }
                // Bare cuticle where each claw leaves the toe.
                return anatomy.toes.contains { simd_distance(p, $0.claw(0.2)) < 1.4 }
            }
            func vertex(_ index: Int, _ skin: Bool) -> UInt32 {
                let known = skin ? skinVertex[index] : furVertex[index]
                if known >= 0 { return UInt32(known) }
                let p = points[index], n = normals[index]
                let uv = SIMD2(acos(max(-1, min(1, n.z))) / .pi, Self.along(p.y))
                let warm = skin ? Paws.clamp01(0.4 + Paws.noise(p / 1.6, 9) * 0.2) : warmth(p, n)
                // The undercoat reads a little darker than the hair above it.
                let made = add(p, n, uv, skin ? Surface.skin : Surface.fur, open[index] * (skin ? 0.9 : 0.62), SIMD2(warm, 0.35))
                if skin { skinVertex[index] = Int32(made) } else { furVertex[index] = Int32(made) }
                return made
            }
            func triangle(_ a: Int, _ b: Int, _ c: Int) {
                let face = simd_cross(points[b] - points[a], points[c] - points[a])
                let area = simd_length(face) / 2
                guard area > 1e-5 else { return }
                let p = (points[a] + points[b] + points[c]) / 3
                let n = Paws.unit(normals[a] + normals[b] + normals[c], or: face / (area * 2))
                let skin = isSkin(p, n)
                let ia = vertex(a, skin), ib = vertex(b, skin), ic = vertex(c, skin)
                mesh.indices += simd_dot(face, n) >= 0 ? [ia, ib, ic] : [ia, ic, ib]
                if !skin {
                    let density = Paws.mix(1, 2.7, Paws.ramp(-24, 14, p.y)) * Paws.mix(0.14, 1, Paws.ramp(-0.8, 0.15, n.z))
                    follicles.append(Follicle(a: Int(ia), b: Int(ib), c: Int(ic), weight: area * density))
                }
            }
            for cell in cells {
                let i = Int(cell.x), j = Int(cell.y), k = Int(cell.z)
                let origin = field[at(i, j, k)] < 0
                for axis in 0..<3 {
                    let end = axis == 0 ? at(i + 1, j, k) : axis == 1 ? at(i, j + 1, k) : at(i, j, k + 1)
                    guard (field[end] < 0) != origin else { continue }
                    let u = axis == 0 ? (0, 1, 0) : (1, 0, 0), v = axis == 2 ? (0, 1, 0) : (0, 0, 1)
                    guard i >= u.0 + v.0, j >= u.1 + v.1, k >= u.2 + v.2 else { continue }
                    let ring = [cellVertex[at(i, j, k)],
                                cellVertex[at(i - u.0, j - u.1, k - u.2)],
                                cellVertex[at(i - u.0 - v.0, j - u.1 - v.1, k - u.2 - v.2)],
                                cellVertex[at(i - v.0, j - v.1, k - v.2)]].map(Int.init)
                    guard ring.allSatisfy({ $0 >= 0 }) else { continue }
                    if simd_distance(points[ring[0]], points[ring[2]]) <= simd_distance(points[ring[1]], points[ring[3]]) {
                        triangle(ring[0], ring[1], ring[2]); triangle(ring[0], ring[2], ring[3])
                    } else {
                        triangle(ring[1], ring[2], ring[3]); triangle(ring[1], ring[3], ring[0])
                    }
                }
            }
        }

        // MARK: Claws

        mutating func addClaws() {
            let rings = 11, sides = 10
            for toe in anatomy.toes {
                let across = simd_normalize(simd_cross(toe.heading, V3(0, 0, 1)))
                let start = mesh.vertices.count
                for ring in 0..<rings {
                    let t = Float(ring) / Float(rings)
                    let centre = toe.claw(t)
                    let tangent = simd_normalize(toe.claw(t + 0.02) - toe.claw(max(0, t - 0.02)))
                    let up = simd_normalize(simd_cross(across, tangent))
                    // Narrow blade, deeper than wide, drawn to a point.
                    let taper = pow(1 - t, 0.72)
                    let width = 0.78 * taper, depth = 1.22 * taper
                    for s in 0..<sides {
                        let angle = Float(s) / Float(sides) * 2 * .pi
                        let c = cos(angle), h = sin(angle)
                        // Tighter along the back, broader below.
                        let pinch = 1 - 0.28 * max(0, h)
                        var p = centre + across * (c * width * pinch) + up * (h * depth)
                        p.z = max(p.z, 0)
                        let slope = Float(0.12) + 0.35 * t
                        let n = Paws.unit(across * (c / width) + up * (h / depth) + tangent * (slope / width), or: up)
                        let shade = Paws.mix(0.4, 1, Paws.ramp(0, 3.6, p.z)) * Paws.mix(0.55, 1, Paws.ramp(0.1, 0.35, t))
                        _ = add(p, n, SIMD2(abs(Float(s) / Float(sides) * 2 - 1), t), Surface.claw, shade,
                                SIMD2(Paws.clamp01(0.35 + 0.25 * t + Paws.noise(p, 12) * 0.1), t))
                    }
                }
                let point = add(toe.claw(1), Paws.unit(toe.heading + V3(0, 0, 0.35), or: toe.heading), SIMD2(0.5, 1), Surface.claw, 0.4, SIMD2(0.6, 1))
                for ring in 0..<rings {
                    for s in 0..<sides {
                        let a = UInt32(start + ring * sides + s), b = UInt32(start + ring * sides + (s + 1) % sides)
                        if ring == rings - 1 { addFacing(a, b, point); continue }
                        let c = a + UInt32(sides), d = b + UInt32(sides)
                        addFacing(a, b, d); addFacing(a, d, c)
                    }
                }
            }
        }

        /// Appends a triangle wound counterclockwise about its shading normals.
        mutating func addFacing(_ a: UInt32, _ b: UInt32, _ c: UInt32) {
            let va = mesh.vertices[Int(a)], vb = mesh.vertices[Int(b)], vc = mesh.vertices[Int(c)]
            let pa = Self.xyz(va.position)
            let face = simd_cross(Self.xyz(vb.position) - pa, Self.xyz(vc.position) - pa)
            guard simd_length(face) > 1e-5 else { return }
            let n = Self.xyz(va.normal) + Self.xyz(vb.normal) + Self.xyz(vc.normal)
            mesh.indices += simd_dot(face, n) >= 0 ? [a, b, c] : [a, c, b]
        }

        static func xyz(_ v: SIMD4<Float>) -> V3 { V3(v.x, v.y, v.z) }

        // MARK: Hair

        /// One triangle when `segments` is 1, otherwise a tapered strip that bends back to the limb.
        mutating func addHair(root: V3, normal: V3, direction: V3, length: Float, width: Float, bend: V3,
                              segments: Int, open: Float, warm: Float) {
            // A random roll keeps some of each tuft broadside from every view, including the silhouette.
            let flat = Paws.unit(simd_cross(direction, normal), or: V3(1, 0, 0))
            let roll = random.signed() * 1.15
            let across = flat * cos(roll) + simd_cross(direction, flat) * sin(roll)
            // Lit with the coat it belongs to, not as a loose card.
            let shading = Paws.unit(normal + across * (random.signed() * 0.35), or: normal)
            let tipOpen = min(1, open * 0.8 + 0.25)
            let first = UInt32(mesh.vertices.count)
            for step in 0..<segments {
                let t = Float(step) / Float(segments)
                var centre = root + direction * (length * t) + bend * (length * t * t)
                centre.z = max(centre.z, 0.05)
                let half = across * (width * 0.5 * (1 - 0.7 * t))
                let shade = Paws.mix(open * 0.6, tipOpen, t.squareRoot())
                for (x, offset) in [(Float(0), -half), (1, half)] {
                    var p = centre + offset
                    p.z = max(p.z, 0)
                    _ = add(p, shading, SIMD2(x, t), Surface.guardHair, shade, SIMD2(warm, t))
                }
            }
            var tip = root + (direction + bend) * length
            tip.z = max(tip.z, 0.05)
            let end = add(tip, shading, SIMD2(0.5, 1), Surface.guardHair, tipOpen * Paws.mix(0.55, 1, Paws.ramp(0, 3, tip.z)), SIMD2(warm, 1))
            for step in 0..<segments {
                let a = first + UInt32(step * 2)
                if step == segments - 1 { addFacing(a, a + 1, end) } else { addFacing(a, a + 1, a + 3); addFacing(a, a + 3, a + 2) }
            }
        }

        /// The few long, stiff feeling hairs squirrels carry inside the wrist.
        mutating func addWristWhiskers() {
            for i in 0..<5 {
                let f = Float(i)
                var p = V3(-7 - f * 0.4, -11 - f * 1.3, 8 + f * 0.5)
                for _ in 0..<5 { p -= anatomy.normal(p) * anatomy.distance(p) }
                let n = anatomy.normal(p)
                let direction = Paws.unit(n * 0.9 + anatomy.flow(p) * (0.5 + 0.12 * f) + V3(0, 0, 0.25), or: n)
                addHair(root: p - n * 0.2, normal: n, direction: direction, length: 10 + random.next() * 4, width: 0.24,
                        bend: V3(0, 0.22, -0.12), segments: 4, open: 0.8, warm: 0.04)
            }
        }

        mutating func addGuardHair(limit: Int) {
            let total = follicles.reduce(Float(0)) { $0 + $1.weight }
            let budget = limit - mesh.indices.count / 3
            guard total > 0, budget > 0 else { return }
            // One hair in seven is a longer, three-triangle strand: nine triangles for seven hairs.
            let count = budget * 7 / 9
            let stride = total / Float(count)
            var index = 0
            var before: Float = 0
            for hair in 0..<count {
                // Even steps through the surface, jittered: no bald patches, no rows.
                let target = (Float(hair) + random.next()) * stride
                while index < follicles.count - 1 && before + follicles[index].weight < target {
                    before += follicles[index].weight
                    index += 1
                }
                let f = follicles[index]
                let va = mesh.vertices[f.a], vb = mesh.vertices[f.b], vc = mesh.vertices[f.c]
                let s = random.next().squareRoot(), r = random.next()
                let wa = 1 - s, wb = s * (1 - r), wc = s * r
                let p = Self.xyz(va.position) * wa + Self.xyz(vb.position) * wb + Self.xyz(vc.position) * wc
                let n = Paws.unit(Self.xyz(va.normal) * wa + Self.xyz(vb.normal) * wb + Self.xyz(vc.normal) * wc, or: V3(0, 0, 1))
                let open = va.normal.w * wa + vb.normal.w * wb + vc.normal.w * wc
                let warm = va.uvAux.z * wa + vb.uvAux.z * wb + vc.uvAux.z * wc

                let flow = anatomy.flow(p)
                let lie = Paws.unit(flow - n * simd_dot(flow, n), or: flow)
                let sideways = simd_cross(n, lie)
                let tuft = Paws.noise(p / 3.2, 21), stray = random.next()
                let strand = hair % 7 == 3
                // Long on the forearm, close on the hand, velvet on the toes.
                var length = Paws.mix(6.8, 4.0, Paws.ramp(-34, -4, p.y))
                length = Paws.mix(length, 2.35, Paws.ramp(3, 17, p.y))
                length *= 0.72 + 0.5 * random.next() + tuft * 0.12 + (strand ? 0.28 : 0)
                let lift = 0.12 + 0.20 * random.next() + (stray > 0.94 ? 0.3 : 0)
                let sweep = tuft * 0.24 + random.signed() * 0.16
                let direction = Paws.unit(lie + n * lift + sideways * sweep, or: lie)
                let width = Paws.mix(0.31, 0.22, Paws.ramp(-30, 14, p.y)) * (0.75 + 0.5 * random.next())
                let tone = Paws.clamp01(warm + random.signed() * 0.29 + tuft*0.095
                    + (stray > 0.88 ? 0.17 : (stray < 0.07 ? -0.3 : 0)))
                addHair(root: p - n * 0.15, normal: n, direction: direction, length: length, width: width,
                        bend: n * -0.12 + sideways * (random.signed() * 0.08), segments: strand ? 2 : 1, open: open / 0.62, warm: tone)
            }
        }

        /// Millimetres to metres, and the mirror for the left paw.
        func finished(mirrored: Bool) -> OakMesh {
            var result = mesh
            for i in result.vertices.indices {
                let p = result.vertices[i].position
                result.vertices[i].position = SIMD4(mirrored ? -p.x * 0.001 : p.x * 0.001, p.y * 0.001, p.z * 0.001, p.w)
                if p.w == Surface.fur || p.w == Surface.guardHair {
                    // A continuous coat across skin and strands. Let the grain
                    // turn with the elbow and fan out like the digits.
                    let reach = min(77,max(0,-p.y-13))
                    let centre = 1.5 + reach * 0.12 - max(0,-p.y-91) * 0.08
                    let spread = 1 + Paws.ramp(2,30,p.y) * 0.78
                    let across = (p.x-centre)/spread
                    let stripe = across + 0.31*sin(p.y*0.21 + across*0.35)
                        + 0.16*sin(p.y*0.34 - across*0.21) + 0.10*Paws.noise(Self.xyz(p)/5.6,18)
                    result.vertices[i].uvAux.x = stripe/16 + (mirrored ? 0.415 : 0)
                    result.vertices[i].uvAux.y = (p.y + 0.25*across)/24 + (mirrored ? 0.27 : 0)
                }
                if mirrored { result.vertices[i].normal.x.negate() }
            }
            if mirrored {
                for i in stride(from: 0, to: result.indices.count, by: 3) { result.indices.swapAt(i + 1, i + 2) }
            }
            return result
        }
    }
}
