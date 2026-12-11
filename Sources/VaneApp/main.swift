import AppKit

if CommandLine.arguments.contains("--snapshot") {
    Snapshot.renderAndExit()
}

if CommandLine.arguments.contains("--glyphs") {
    GlyphLab.renderAndExit()
}

if CommandLine.arguments.contains("--icon") {
    IconLab.renderAndExit()
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
