import AppKit
import Vision

// Prints the text on each screenshot, top to bottom.
for path in CommandLine.arguments.dropFirst() {
    guard let image = NSImage(contentsOfFile: path)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        print("== \(path): unreadable")
        continue
    }
    let request = VNRecognizeTextRequest()
    request.recognitionLanguages = ["pt-BR", "en-US"]
    request.usesLanguageCorrection = false
    try VNImageRequestHandler(cgImage: image).perform([request])
    let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
    print("== \(path) \(image.width)x\(image.height): " + lines.joined(separator: " | "))
}
