// Renders the 1024×1024 app icon from the same SwiftUI code the app uses.
//
//   swiftc -parse-as-library MoneyLens/Design/LensMark.swift Tools/render_app_icon.swift -o /tmp/render_icon
//   /tmp/render_icon MoneyLens/Assets.xcassets/AppIcon.appiconset/AppIcon.png
import AppKit
import SwiftUI

@main
struct RenderAppIcon {
    @MainActor
    static func main() throws {
        let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "AppIcon.png")
        let renderer = ImageRenderer(content: AppIconArtwork())
        renderer.scale = 1
        guard let cgImage = renderer.cgImage else { throw CocoaError(.fileWriteUnknown) }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        guard let png = rep.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try png.write(to: output)
        print("wrote \(output.path) \(cgImage.width)x\(cgImage.height)")
    }
}
