import MetalKit

/// The maps of the birch and its curls of paper. KindModel has the pixels of its wood.
final class BirchModel: ScenePart {
    private let curl, curlShade: MTLRenderPipelineState
    let textures: [Int:MTLTexture]
    var pipelines: [MTLRenderPipelineState] {[curl,curlShade]}

    init(_ kit: SceneKit) throws {
        curl = try kit.pipeline("curlVertex","curlPixel")
        curlShade = try kit.pipeline("curlShadowVertex")
        textures = try [26:kit.texture("BirchPaper"),27:kit.texture("BirchForm"),28:kit.texture("BirchMarks"),
                        29:kit.texture("BirchColour"),30:kit.texture("BirchRelief")]
    }

    /// The curls of the piece of trunk before the eye. `shade` is for the sun's map. In a leap both trees have theirs,
    /// so that none can spring up when the squirrel lands.
    func draw(_ e: some ForestDrawing, _ tree: OakModel, near height: Float, place: Placement = Placement(), shade: Bool) {
        guard let buffer = tree.curls else {return}
        let last = tree.curlStarts.count-1
        func row(_ y: Float) -> Int {max(0,min(last,Int(y*BirchCurls.rows)))}
        let first = tree.curlStarts[row(height-1.2)], end = tree.curlStarts[row(height+(shade ? 2.6 : 3.4))]
        guard end > first else {return}
        e.pipeline(shade ? curlShade : curl)
        e.mesh(buffer,offset:first*MemoryLayout<BirchCurl>.stride,place:place,wind:nil)
        e.draw(.triangleStrip,count:28,instances:end-first)
    }
}
