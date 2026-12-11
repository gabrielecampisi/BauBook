import AppKit
import Foundation
import ImageIO
import PDFKit
import Vision

func image(path: String, dpi: CGFloat) throws -> CGImage {
    let url = URL(fileURLWithPath: path)
    if path.lowercased().hasSuffix(".pdf") {
        guard let pdf = PDFDocument(url: url), let page = pdf.page(at: 0) else {
            throw NSError(domain: "QRTest", code: 1)
        }
        let bounds = page.bounds(for: .mediaBox)
        let scale = dpi / 72
        let width = Int(ceil(bounds.width * scale))
        let height = Int(ceil(bounds.height * scale))
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "QRTest", code: 2)
        }
        context.setFillColor(NSColor.white.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.scaleBy(x: scale, y: scale)
        page.draw(with: .mediaBox, to: context)
        guard let result = context.makeImage() else {
            throw NSError(domain: "QRTest", code: 3)
        }
        return result
    }
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let result = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        throw NSError(domain: "QRTest", code: 4)
    }
    return result
}

let dpi = CGFloat(Double(CommandLine.arguments[1])!)
let paths = CommandLine.arguments.dropFirst(2)
var decoded = [[String]]()
for path in paths {
    let request = VNDetectBarcodesRequest()
    request.symbologies = [.qr]
    try VNImageRequestHandler(cgImage: image(path: path, dpi: dpi)).perform([request])
    decoded.append((request.results ?? []).compactMap(\.payloadStringValue))
}
let json = try JSONEncoder().encode(decoded)
print(String(data: json, encoding: .utf8)!)
