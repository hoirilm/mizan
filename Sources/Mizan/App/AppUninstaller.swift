import AppKit
import Foundation

@MainActor
enum AppUninstaller {
    static let bundleIdentifier = Bundle.main.bundleIdentifier ?? "com.local.mizan"
    static let legacyBundleIdentifiers = ["com.local.todo", "com.local.todonotch"]

    /// All local data paths created by or associated with Mizan (including legacy Todo/TodoNotch paths).
    static func localDataPaths(storageDirectory: URL) -> [URL] {
        let fm = FileManager.default
        let library = fm.urls(for: .libraryDirectory, in: .userDomainMask).first!
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let bundleIds = Array(Set([bundleIdentifier] + legacyBundleIdentifiers))
        var urls: [URL] = [
            storageDirectory,
            appSupport.appendingPathComponent("Todo", isDirectory: true),
            appSupport.appendingPathComponent("TodoNotch", isDirectory: true),
        ]
        for bid in bundleIds {
            urls.append(library.appendingPathComponent("Caches/\(bid)", isDirectory: true))
            urls.append(library.appendingPathComponent("Preferences/\(bid).plist", isDirectory: false))
            urls.append(library.appendingPathComponent("Saved Application State/\(bid).savedState", isDirectory: true))
            urls.append(library.appendingPathComponent("HTTPStorages/\(bid)", isDirectory: true))
        }
        var seen = Set<String>()
        urls = urls.filter { seen.insert($0.standardizedFileURL.path).inserted }
        return urls
    }

    /// Removes all local tasks, wellness data, preferences, caches, and UserDefaults without removing the app bundle.
    static func wipeLocalDataOnly(store: TodoStore, wellnessStore: WellnessStore? = nil) {
        let fm = FileManager.default
        for url in localDataPaths(storageDirectory: store.storageDirectoryURL) {
            try? fm.removeItem(at: url)
        }
        for bid in Set([bundleIdentifier] + legacyBundleIdentifiers) {
            UserDefaults.standard.removePersistentDomain(forName: bid)
        }
        UserDefaults.standard.synchronize()
        store.resetToEmptyState()
        wellnessStore?.resetAllData()
    }

    /// Presents a native confirmation dialog to wipe all local data only.
    static func confirmAndWipeDataOnly(store: TodoStore, wellnessStore: WellnessStore? = nil) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Hapus Semua Data Lokal?"
        alert.informativeText = """
        Semua daftar tugas, subtask, data Pomodoro/pengingat, dan pengaturan Mizan yang tersimpan di Mac ini akan dihapus permanen. Aplikasi tetap terpasang.
        """
        alert.addButton(withTitle: "Hapus Semua Data")
        alert.addButton(withTitle: "Batal")
        alert.buttons.first?.hasDestructiveAction = true

        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        guard response == .alertFirstButtonReturn else { return }

        wipeLocalDataOnly(store: store, wellnessStore: wellnessStore)
    }

    /// Presents a native confirmation dialog and performs a full uninstall:
    /// wipes all local data/caches/preferences AND removes Mizan.app, then quits.
    static func confirmAndUninstallApp(store: TodoStore, wellnessStore: WellnessStore? = nil) {
        let runningAppURL = Bundle.main.bundleURL
        let isRunningFromAppBundle = runningAppURL.pathExtension.lowercased() == "app"
        let applicationsAppURL = URL(fileURLWithPath: "/Applications/Mizan.app")

        var bundleTargets: [URL] = []
        if isRunningFromAppBundle {
            bundleTargets.append(runningAppURL)
        }
        if FileManager.default.fileExists(atPath: applicationsAppURL.path),
           !bundleTargets.contains(where: { $0.standardizedFileURL.path == applicationsAppURL.standardizedFileURL.path }) {
            bundleTargets.append(applicationsAppURL)
        }

        let appSummary: String
        if bundleTargets.isEmpty {
            appSummary = "• Semua data lokal & pengaturan di Library"
        } else {
            let pathsText = bundleTargets.map { "• \($0.path)" }.joined(separator: "\n")
            appSummary = """
            • Semua tugas, pengaturan, dan cache lokal di Library
            \(pathsText)
            """
        }

        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = "Uninstall Mizan?"
        alert.informativeText = """
        Tindakan ini tidak dapat dibatalkan dan akan menghapus:

        \(appSummary)

        Aplikasi akan langsung ditutup setelah penghapusan.
        """
        alert.addButton(withTitle: "Uninstall & Hapus Semua")
        alert.addButton(withTitle: "Batal")
        alert.buttons.first?.hasDestructiveAction = true

        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        guard response == .alertFirstButtonReturn else { return }

        performUninstall(store: store, wellnessStore: wellnessStore, bundleTargets: bundleTargets)
    }

    private static func performUninstall(store: TodoStore, wellnessStore: WellnessStore?, bundleTargets: [URL]) {
        store.suppressPersistence = true
        wellnessStore?.suppressPersistence = true

        let fm = FileManager.default
        for url in localDataPaths(storageDirectory: store.storageDirectoryURL) {
            try? fm.removeItem(at: url)
        }
        for bid in Set([bundleIdentifier] + legacyBundleIdentifiers) {
            UserDefaults.standard.removePersistentDomain(forName: bid)
        }
        UserDefaults.standard.synchronize()

        if !bundleTargets.isEmpty {
            let pid = ProcessInfo.processInfo.processIdentifier
            let quotedPaths = bundleTargets
                .map { "'" + $0.path.replacingOccurrences(of: "'", with: "'\\''") + "'" }
                .joined(separator: " ")

            let script = """
            while kill -0 \(pid) 2>/dev/null; do sleep 0.2; done
            rm -rf \(quotedPaths)
            """

            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/sh")
            process.arguments = ["-c", script]
            try? process.run()
        }

        NSApp.terminate(nil)
    }
}
