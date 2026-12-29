import AppKit

let args = CommandLine.arguments
if let idx = args.firstIndex(of: "--generate-screenshots"), idx + 1 < args.count {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    ScreenshotGenerator.run(outputDir: args[idx + 1])
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
