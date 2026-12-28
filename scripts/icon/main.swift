// Draws the app icon at every size macOS wants. Compiled together with Brand.swift and WordDiff.swift by build.sh.
import AppKit
import SwiftUI

MainActor.assumeIsolated {
    let out = CommandLine.arguments[1]
    for points in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let renderer = ImageRenderer(content: AppIconView())
            renderer.scale = CGFloat(points * scale) / 1024
            let png = NSBitmapImageRep(cgImage: renderer.cgImage!).representation(using: .png, properties: [:])!
            let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
            try! png.write(to: URL(fileURLWithPath: "\(out)/\(name)"))
        }
    }
}
