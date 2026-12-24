import MetalKit
import simd

/// The squirrel's own arms, seen through its eyes.
final class ArmsModel: ScenePart {
    private let left, right: GpuMesh

    init(_ kit: SceneKit) throws {
        left = try GpuMesh(kit.device,Paws.make(side: -1), label: "Left paw")
        right = try GpuMesh(kit.device,Paws.make(side: 1), label: "Right paw")
    }
    var buffers: [MTLBuffer] {left.buffers+right.buffers}

    /// `shown` below one lets them go grain by grain as the camera leaves the head. `colour` is the
    /// pipeline to go back to afterwards. It is nil in the sun's pass, where only the outline counts
    /// and the pipeline is already set.
    func draw(_ e: some ForestDrawing, pose: ViewPose, frame: ForestFrame, shown: Float, colour: MTLRenderPipelineState?) {
        var first = Placement.paw(1), second = Placement.paw(2)
        first.origin.w = shown
        second.origin.w = shown
        left.draw(e,place:first)
        right.draw(e,place:second)
    }
}
