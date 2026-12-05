import Foundation
import Vision
import CoreGraphics

enum VisionReader {
    static func read(_ image: CGImage, request: VNRecognizeTextRequest = VNRecognizeTextRequest()) throws -> OCRFrame {
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-US"]
        request.usesLanguageCorrection = false
        request.customWords = ["Infantry", "Lancer", "Marksman", "Lethality", "Battle Overview", "Troop Power Comparison"]
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        var tokens: [OCRToken] = []
        for observation in request.results ?? [] {
            guard let text = observation.topCandidates(1).first else { continue }
            let value = text.string
            func add(_ value: String, _ box: CGRect) {
                tokens.append(OCRToken(text: value, x: box.midX, y: 1-box.midY, height: box.height))
            }
            // Keep multi-word anchors as a line, but numbers individually for left/right geometry.
            if value.contains(where: \.isLetter) { add(value, observation.boundingBox) }
            // Do not turn Lv.11.0, timestamps, 7/9 progress or arbitrary prose into troop counts.
            if ReportScanner.integer(value) != nil || ReportScanner.percent(value) != nil {
                if !value.contains(where: \.isLetter) { add(value, observation.boundingBox) }
            } else if !value.contains(where: \.isLetter), !value.contains("/"), !value.contains(":"), !value.contains("-") {
                let regex = try NSRegularExpression(pattern: #"(?<![\S])[+]?\d[\d,.]*(?:\s*%)?(?![\S])"#)
                for match in regex.matches(in: value, range: NSRange(value.startIndex..., in: value)) {
                    guard let range = Range(match.range, in: value), let box = try text.boundingBox(for: range)?.boundingBox else { continue }
                    let token = String(value[range])
                    if ReportScanner.integer(token) != nil || ReportScanner.percent(token) != nil { add(token, box) }
                }
            }
        }
        return OCRFrame(tokens: tokens, detectedRole: detectRole(image), comparisonBars: comparisonBars(image, tokens: tokens), countRowGap: 0.035 * Double(image.width) / Double(image.height))
    }
    private static func comparisonBars(_ image: CGImage, tokens: [OCRToken]) -> [ComparisonBar]? {
        let top = tokens.first { $0.text.lowercased().contains("troop power comparison") }?.y ?? 0
        let end = tokens.first { $0.text.lowercased().contains("stat bonuses") }?.y ?? 1
        let labels = ["infantry", "lancer", "marksman"].compactMap { name in
            tokens.first { $0.text.lowercased() == name && $0.x < 0.25 && $0.y > top && $0.y < end }
        }
        guard labels.count == 3 else { return nil }
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let rendered = pixels.withUnsafeMutableBytes { bytes -> Bool in
            guard let ctx = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width*4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.translateBy(x: 0, y: CGFloat(height)); ctx.scaleBy(x: 1, y: -1)
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height)); return true
        }
        guard rendered else { return nil }
        var result: [ComparisonBar] = []
        for label in labels {
            let y = Int(label.y * Double(height))
            guard y >= 2, y < height-2 else { return nil }
            var longest = 0, blues = 0, reds = 0
            for dy in -2...2 {
                var first = -1, last = -1, blue = 0, red = 0
                for x in Int(Double(width)*0.25)..<Int(Double(width)*0.95) {
                    let offset = ((y+dy)*width+x)*4
                    let r = Int(pixels[offset]), g = Int(pixels[offset+1]), b = Int(pixels[offset+2])
                    let isBlue = b>110 && b>r+35 && b>g+8
                    let isRed = r>135 && r>g+40 && r>b+30
                    if isBlue || isRed { if first<0 { first=x }; last=x; if isBlue { blue+=1 } else { red+=1 } }
                }
                let span = last-first+1
                if first>=0 && span>longest && Double(blue+red)>=Double(span)*0.91 { longest=span; blues=blue; reds=red }
            }
            guard Double(longest)>=Double(width)*0.62 else { return nil }
            let total = Double(blues+reds)
            if Double(blues)>=total*0.995 { result.append(.blueOnly) }
            else if Double(reds)>=total*0.995 { result.append(.redOnly) }
            else if blues>0 && reds>0 { result.append(.mixed) }
            else { return nil }
        }
        return result
    }
    private static func detectRole(_ image: CGImage) -> BattleRole? {
        // Android's left overview red/blue heuristic, sampled in a bounded buffer.
        let width = 180, height = max(1, image.height * width / image.width)
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let rendered = pixels.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.translateBy(x: 0, y: CGFloat(height)); context.scaleBy(x: 1, y: -1)
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard rendered else { return nil }
        var red = 0, blue = 0
        for y in Int(Double(height)*0.20)..<Int(Double(height)*0.58) {
            for x in Int(Double(width)*0.04)..<Int(Double(width)*0.48) {
                let offset = (y * width + x) * 4
                let r = Int(pixels[offset]), g = Int(pixels[offset+1]), b = Int(pixels[offset+2])
                if max(r,g,b)-min(r,g,b) > 45 && max(r,g,b) > 105 {
                    if r > b+35 && r > g+20 { red += 1 }
                    else if b > r+35 && b > g+5 { blue += 1 }
                }
            }
        }
        guard red+blue >= 80 else { return nil }
        if Double(red) > Double(blue)*1.22 { return .attack }
        if Double(blue) > Double(red)*1.22 { return .defense }
        return nil
    }
}
