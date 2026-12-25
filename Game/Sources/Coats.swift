import SwiftUI

/// Coats of the red squirrel as they are met in the wild, from pale ginger to nearly black. Acorns earn
/// them and are not spent. The fur is drawn by Squirrel.h and Arms.h; a coat only says in what colours.
enum Coat: String, CaseIterable, Sendable {
    case chestnut, ginger, bleached, winter, darkBrush, umber, frost, sable

    var name: String {
        switch self {
        case .chestnut: "Chestnut"
        case .ginger: "Pale ginger"
        case .bleached: "Summer blond tail"
        case .winter: "Grey winter flanks"
        case .darkBrush: "Dark tail"
        case .umber: "Dark brown"
        case .frost: "Deep winter"
        case .sable: "Nearly black"
        }
    }
    /// Acorns in all until it can be worn.
    var price: Int {
        switch self {
        case .chestnut: 0
        case .ginger: 25
        case .bleached: 75
        case .winter: 150
        case .darkBrush: 250
        case .umber: 400
        case .frost: 600
        case .sable: 900
        }
    }
    var paint: CoatPaint {
        switch self {
        case .chestnut: .chestnut
        case .ginger: CoatPaint(body:[1.42,1.62,1.50,0],tail:[1.40,1.58,1.42,0])
        case .bleached: CoatPaint(body:[1.08,1.12,1.05,0],tail:[2.05,2.85,3.10,0])
        case .winter: CoatPaint(body:[0.86,0.95,1.08,0],tail:[0.88,0.84,0.86,0],flank:[1.36,1.30,1.24,0.80])
        case .darkBrush: CoatPaint(body:[0.92,0.86,0.84,0],tail:[0.24,0.27,0.36,0])
        case .umber: CoatPaint(body:[0.44,0.52,0.66,0],tail:[0.36,0.42,0.54,0])
        case .frost: CoatPaint(body:[0.74,0.98,1.36,0],tail:[0.46,0.55,0.74,0],flank:[1.45,1.36,1.26,0.88])
        case .sable: CoatPaint(body:[0.150,0.205,0.330,0],tail:[0.105,0.150,0.250,0])
        }
    }

    /// The same colours for the small picture beside its name: back, tail and flank.
    var swatch: (back: Color, tail: Color, flank: Color) {
        // The middle of the chestnut fur, linear: coatBack and coatSide in Fur.h as the light shows them.
        let russet = SIMD4<Float>(0.240,0.074,0.032,1), paint = paint
        func colour(_ c: SIMD4<Float>) -> Color {
            Color(.sRGBLinear,red:Double(min(1,c.x)),green:Double(min(1,c.y)),blue:Double(min(1,c.z)))
        }
        let body = russet*paint.body, grey = body.x*0.25+body.y*0.62+body.z*0.13
        return (colour(body),colour(russet*paint.tail),colour(body+(paint.flank*grey-body)*paint.flank.w))
    }
}
