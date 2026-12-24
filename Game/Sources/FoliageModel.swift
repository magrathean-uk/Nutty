import MetalKit

/// Draws the leaves of a tree.
final class FoliageModel: ScenePart {
    init(_ kit: SceneKit) throws {}

    /// `colour` is the pipeline of the solid things. It is set before this and expected after it.
    func draw(_ e: some ForestDrawing, _ leaves: GpuMesh, place: Placement, volume: ClipVolume?, without gone: [Int],
              colour: MTLRenderPipelineState) {
        leaves.draw(e,place:place,volume:volume,without:gone)
    }
}
