import AppKit
import SwiftUI

// Gera build/AppIcon.icns a partir do próprio desenho do Tico.
@MainActor
func render(_ size: CGFloat) -> Data? {
    let view = ZStack {
        RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
            .fill(LinearGradient(colors: [Color(hex: 0x2A2B36), Color(hex: 0x15161A)], startPoint: .top, endPoint: .bottom))
            .frame(width: size * 0.82, height: size * 0.82)
        TicoView(mood: .calm, stage: 1, size: size * 0.6)
            .offset(y: size * 0.02)
    }
    .frame(width: size, height: size)
    let r = ImageRenderer(content: view)
    r.scale = 1
    guard let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return nil }
    return rep.representation(using: .png, properties: [:])
}

let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for (name, px) in [("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64), ("icon_128x128", 128),
                   ("icon_128x128@2x", 256), ("icon_256x256", 256), ("icon_256x256@2x", 512), ("icon_512x512", 512), ("icon_512x512@2x", 1024)] {
    let data = MainActor.assumeIsolated { render(CGFloat(px)) }
    FileManager.default.createFile(atPath: "\(out)/\(name).png", contents: data)
}
