import MetalKit

/// What the bark of the climb needs besides the shared scans: the plates near the eye, their
/// form, moss, and the bare wood of a scar.
final class WoodModel: ScenePart {
    let textures: [Int:MTLTexture]
    init(_ kit: SceneKit) throws {
        textures = try [13:kit.texture("Plates"),14:kit.texture("Form"),15:kit.texture("Cushion"),
                        12:kit.texture("BareWood")]
    }
}
