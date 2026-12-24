import CoreImage
import Foundation
import Vision

// Lifts the main subject out of a picture and writes it with a clear background.
let input = URL(fileURLWithPath: CommandLine.arguments[1])
let output = URL(fileURLWithPath: CommandLine.arguments[2])
let handler = VNImageRequestHandler(url: input)
let request = VNGenerateForegroundInstanceMaskRequest()
try handler.perform([request])
guard let found = request.results?.first else { fatalError("No subject found") }
let pixels = try found.generateMaskedImage(ofInstances: found.allInstances, from: handler, croppedToInstancesExtent: false)
let image = CIImage(cvPixelBuffer: pixels)
try CIContext().writePNGRepresentation(of: image, to: output, format: .RGBA8,
                                       colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
