// Draws the app icon: a usage gauge in the panel's colors.
// Usage: swift icon/make-icon.swift <output.iconset>, then: iconutil -c icns <output.iconset> -o icon/AppIcon.icns
import AppKit
import SwiftUI

struct Icon: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 186, style: .continuous)
                .fill(LinearGradient(colors: [Color(white: 0.27), Color(white: 0.09)], startPoint: .top, endPoint: .bottom))
            RoundedRectangle(cornerRadius: 186, style: .continuous)
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.35), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 6)
            ZStack {
                arc(1, Color.white.opacity(0.16))
                arc(0.64, LinearGradient(colors: [Color(red: 0.36, green: 0.72, blue: 1), Color(red: 0.12, green: 0.40, blue: 1)], startPoint: .top, endPoint: .bottom))
                // Needle, pointing at the end of the filled arc.
                Capsule().fill(.white).frame(width: 40, height: 200).offset(y: -88)
                    .rotationEffect(.degrees(-135 + 270 * 0.64))
                Circle().fill(.white).frame(width: 96, height: 96)
            }
            .offset(y: 28)
        }
        .frame(width: 824, height: 824)
        .frame(width: 1024, height: 1024)
    }
    func arc(_ f: Double, _ s: some ShapeStyle) -> some View {
        Circle().trim(from: 0, to: 0.75 * f)
            .stroke(s, style: StrokeStyle(lineWidth: 84, lineCap: .round))
            .rotationEffect(.degrees(135))
            .frame(width: 500, height: 500)
    }
}

MainActor.assumeIsolated {
    let dir = CommandLine.arguments[1]
    for pt in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let r = ImageRenderer(content: Icon())
            r.scale = CGFloat(pt * scale) / 1024
            let name = "icon_\(pt)x\(pt)\(scale == 2 ? "@2x" : "").png"
            try! NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!
                .write(to: URL(fileURLWithPath: "\(dir)/\(name)"))
        }
    }
}
