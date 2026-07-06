import AppKit
import Foundation
import SwiftUI

@main
struct SnapshotRenderer {
    static func main() {
        guard CommandLine.arguments.count >= 2 else {
            fputs("Usage: SnapshotRenderer <output-png-path>\n", stderr)
            exit(1)
        }

        let outputPath = CommandLine.arguments[1]

        let vm = DownloadViewModel()
        vm.urlsText = "https://www.youtube.com/watch?v=yG6Xu_gAgh4\nhttps://www.youtube.com/watch?v=dQw4w9WgXcQ"
        vm.outputFolder = "~/Downloads"
        vm.cookiesFile = ""
        vm.logs = "準備完了\n[INFO] デザイン確認用スナップショット\n"
        vm.hasYtDlp = true
        vm.hasFfmpeg = true
        vm.hasJsRuntime = true
        vm.ytDlpStatus = .ready
        vm.ffmpegStatus = .ready
        vm.jsRuntimeStatus = .ready

        let view = ContentView()
            .environmentObject(vm)
            .frame(width: 1200, height: 980, alignment: .top)

        let renderer = ImageRenderer(content: view)
        renderer.scale = 2.0

        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else {
            fputs("Failed to render snapshot\n", stderr)
            exit(1)
        }

        do {
            try png.write(to: URL(fileURLWithPath: outputPath))
        } catch {
            fputs("Failed to write snapshot: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }
}
