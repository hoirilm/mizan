import AppKit
import SwiftUI

/// Headless Retina screenshot generator invoked only when running:
///   Mizan --generate-screenshots <output-dir>
/// Renders the real SwiftUI views with clean demo data (never touches user data).
@MainActor
enum ScreenshotGenerator {
    static func run(outputDir: String) {
        let outURL = URL(fileURLWithPath: outputDir, isDirectory: true)
        try? FileManager.default.createDirectory(at: outURL, withIntermediateDirectories: true)

        // 1. Export crisp 256x256 logo PNG for README header
        exportLogo(to: outURL.deletingLastPathComponent().appendingPathComponent("logo.png"))

        // 2. Prepare clean showcase stores (in-memory only, zero writes to user disk)
        let darkStore = makeDemoTodoStore(theme: .dark)
        let lightStore = makeDemoTodoStore(theme: .light)
        let wellness = makeDemoWellnessStore()

        // 3. Render 4 studio-grade showcase images at 2x Retina
        let heroTasksDark = renderCardImage(width: 376, height: 530, colorScheme: .dark) {
            TodoPanelContentView(
                store: darkStore,
                wellnessStore: wellness,
                isPinned: .constant(false),
                focusQuickAddToken: 0,
                requestedSection: .tasks,
                requestedSectionToken: 1,
                showsNotchChrome: false,
                onClose: {}
            )
        }
        let heroFocusDark = renderCardImage(width: 376, height: 530, colorScheme: .dark) {
            TodoPanelContentView(
                store: darkStore,
                wellnessStore: wellness,
                isPinned: .constant(false),
                focusQuickAddToken: 0,
                requestedSection: .focus,
                requestedSectionToken: 1,
                showsNotchChrome: false,
                onClose: {}
            )
        }
        let heroPrayerLight = renderCardImage(width: 376, height: 530, colorScheme: .light) {
            TodoPanelContentView(
                store: lightStore,
                wellnessStore: wellness,
                isPinned: .constant(false),
                focusQuickAddToken: 0,
                requestedSection: .prayer,
                requestedSectionToken: 1,
                showsNotchChrome: false,
                onClose: {}
            )
        }

        let tasksDarkImg = renderCardImage(width: 400, height: 520, colorScheme: .dark) {
            TodoPanelContentView(
                store: darkStore,
                wellnessStore: wellness,
                isPinned: .constant(false),
                focusQuickAddToken: 0,
                requestedSection: .tasks,
                requestedSectionToken: 1,
                showsNotchChrome: false,
                onClose: {}
            )
        }
        let tasksLightImg = renderCardImage(width: 400, height: 520, colorScheme: .light) {
            TodoPanelContentView(
                store: lightStore,
                wellnessStore: wellness,
                isPinned: .constant(false),
                focusQuickAddToken: 0,
                requestedSection: .tasks,
                requestedSectionToken: 1,
                showsNotchChrome: false,
                onClose: {}
            )
        }

        let focusDarkImg = renderCardImage(width: 400, height: 520, colorScheme: .dark) {
            TodoPanelContentView(
                store: darkStore,
                wellnessStore: wellness,
                isPinned: .constant(false),
                focusQuickAddToken: 0,
                requestedSection: .focus,
                requestedSectionToken: 1,
                showsNotchChrome: false,
                onClose: {}
            )
        }
        let prayerDarkImg = renderCardImage(width: 400, height: 520, colorScheme: .dark) {
            TodoPanelContentView(
                store: darkStore,
                wellnessStore: wellness,
                isPinned: .constant(false),
                focusQuickAddToken: 0,
                requestedSection: .prayer,
                requestedSectionToken: 1,
                showsNotchChrome: false,
                onClose: {}
            )
        }

        let settingsLightImg = renderCardImage(width: 400, height: 490, colorScheme: .light) {
            SettingsView(
                store: lightStore,
                wellnessStore: wellness,
                palette: AppPalette(colorScheme: .light),
                onBack: {}
            )
        }

        renderView(
            heroShowcase(tasksImg: heroTasksDark, focusImg: heroFocusDark, prayerImg: heroPrayerLight),
            size: CGSize(width: 1280, height: 740),
            appearance: .darkAqua,
            to: outURL.appendingPathComponent("hero.png")
        )

        renderView(
            tasksThemesShowcase(darkImg: tasksDarkImg, lightImg: tasksLightImg),
            size: CGSize(width: 1160, height: 660),
            appearance: .darkAqua,
            to: outURL.appendingPathComponent("tasks-themes.png")
        )

        renderView(
            focusAndPrayerShowcase(focusImg: focusDarkImg, prayerImg: prayerDarkImg),
            size: CGSize(width: 1160, height: 660),
            appearance: .darkAqua,
            to: outURL.appendingPathComponent("focus-prayer.png")
        )

        renderView(
            notchAndSettingsShowcase(settingsImg: settingsLightImg),
            size: CGSize(width: 1160, height: 620),
            appearance: .darkAqua,
            to: outURL.appendingPathComponent("notch-settings.png")
        )

        print("Generated all Mizan showcase screenshots in \(outputDir)")
    }

    private static func exportLogo(to url: URL) {
        let icnsURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Resources/AppIcon.icns")
        guard let image = NSImage(contentsOf: icnsURL) else { return }
        let px = 256
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: px,
            pixelsHigh: px,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: CGRect(x: 0, y: 0, width: px, height: px))
        NSGraphicsContext.restoreGraphicsState()
        if let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: url)
        }
    }

    private static func renderCardImage<V: View>(
        width: CGFloat,
        height: CGFloat,
        colorScheme: ColorScheme,
        @ViewBuilder content: () -> V
    ) -> NSImage {
        let palette = AppPalette(colorScheme: colorScheme)
        let cardView = content()
            .frame(width: width, height: height, alignment: .top)
            .background(palette.surface)
            .preferredColorScheme(colorScheme)

        let size = CGSize(width: width, height: height)
        let window = NSWindow(
            contentRect: CGRect(origin: CGPoint(x: -4000, y: -4000), size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.appearance = NSAppearance(named: colorScheme == .dark ? .darkAqua : .aqua)
        window.isOpaque = true
        window.backgroundColor = colorScheme == .dark ? .black : .white
        window.hasShadow = false

        let hosting = NSHostingView(rootView: cardView)
        hosting.frame = CGRect(origin: .zero, size: size)
        hosting.appearance = window.appearance
        window.contentView = hosting
        window.displayIfNeeded()
        window.orderBack(nil)

        for _ in 0..<3 {
            hosting.needsLayout = true
            hosting.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.08))
        }

        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(width * 2),
            pixelsHigh: Int(height * 2),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        rep.size = size
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        window.orderOut(nil)

        let image = NSImage(size: size)
        image.addRepresentation(rep)
        return image
    }

    private static func renderView<V: View>(
        _ view: V,
        size: CGSize,
        appearance: NSAppearance.Name,
        to url: URL
    ) {
        let window = NSWindow(
            contentRect: CGRect(origin: CGPoint(x: -4000, y: -4000), size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.appearance = NSAppearance(named: appearance)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false

        let hosting = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        hosting.frame = CGRect(origin: .zero, size: size)
        hosting.appearance = window.appearance
        window.contentView = hosting
        window.displayIfNeeded()
        window.orderBack(nil)

        for _ in 0..<3 {
            hosting.needsLayout = true
            hosting.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.06))
        }

        let pxW = Int(size.width * 2)
        let pxH = Int(size.height * 2)
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pxW,
            pixelsHigh: pxH,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        rep.size = size
        hosting.cacheDisplay(in: hosting.bounds, to: rep)

        window.orderOut(nil)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            fputs("Failed to encode \(url.lastPathComponent)\n", stderr)
            return
        }
        try? data.write(to: url)
    }

    // MARK: - Demo Stores (Isolated In-Memory)

    private static func makeDemoTodoStore(theme: AppTheme) -> TodoStore {
        let store = TodoStore(ephemeral: true)
        store.preferences.theme = theme
        store.systemIsDark = (theme == .dark)

        let kerja = TaskList(name: "Kerja", colorHex: "#34A853")
        let personal = TaskList(name: "Personal", colorHex: "#FBBC04")
        let ide = TaskList(name: "Ide Produk", colorHex: "#4285F4")
        store.lists = [kerja, personal, ide]
        store.selectedTab = .list(kerja.id)

        let today = Calendar.current.startOfDay(for: Date())
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today)

        let task1 = TodoItem(
            listId: kerja.id,
            title: "Rilis Mizan v1.0 di GitHub & Threads",
            notes: "Siapkan README, screenshot Retina, dan installer .dmg.",
            isStarred: true,
            dueDate: today,
            subtasks: [
                SubTask(title: "Desain ikon Monogram M", isCompleted: true),
                SubTask(title: "Verifikasi jadwal sholat Kemenag RI", isCompleted: true),
                SubTask(title: "Bagikan thread pengenalan aplikasi", isCompleted: false),
            ],
            sortOrder: 0
        )
        let task2 = TodoItem(
            listId: kerja.id,
            title: "Review pull request API pembayaran",
            notes: "",
            isStarred: true,
            dueDate: today,
            sortOrder: 1
        )
        let task3 = TodoItem(
            listId: kerja.id,
            title: "Rapikan catatan sprint mingguan",
            notes: "",
            isStarred: false,
            dueDate: tomorrow,
            sortOrder: 2
        )
        let taskDone = TodoItem(
            listId: kerja.id,
            title: "Siapkan presentasi demo klien",
            isCompleted: true,
            completedAt: Date(),
            sortOrder: 3
        )
        let personalTask = TodoItem(
            listId: personal.id,
            title: "Baca buku 20 menit sebelum tidur",
            dueDate: today,
            sortOrder: 0
        )

        store.tasks = [task1, task2, task3, taskDone, personalTask]
        store.expandedTaskId = task1.id
        return store
    }

    private static func makeDemoWellnessStore() -> WellnessStore {
        let wellness = WellnessStore(ephemeral: true)
        wellness.preferences.prayerCityId = "jakarta"
        wellness.preferences.waterDailyGoalGlasses = 8
        wellness.preferences.waterIntervalMinutes = 45
        wellness.preferences.standIntervalMinutes = 60
        wellness.preferences.prayerLeadMinutes = 5
        wellness.dailyLog.completedPomodoros = 3
        wellness.dailyLog.waterGlassesDrunk = 5
        wellness.dailyLog.standBreaksTaken = 4
        wellness.pomodoroPhase = .focus
        wellness.pomodoroRemainingSeconds = 18 * 60 + 24
        wellness.pomodoroIsRunning = true
        wellness.nextWaterDate = Date().addingTimeInterval(27 * 60)
        wellness.nextStandDate = Date().addingTimeInterval(41 * 60)
        wellness.refreshPrayerSchedules()
        return wellness
    }

    // MARK: - Studio Canvas Wrapper

    private static func studioBackdrop<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.04, green: 0.13, blue: 0.17),
                    Color(red: 0.05, green: 0.08, blue: 0.14),
                    Color(red: 0.07, green: 0.10, blue: 0.18)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Soft ambient teal & gold studio lights
            RadialGradient(
                colors: [Color(red: 0.16, green: 0.65, blue: 0.62).opacity(0.24), .clear],
                center: .topLeading,
                startRadius: 20,
                endRadius: 560
            )
            RadialGradient(
                colors: [Color(red: 0.98, green: 0.75, blue: 0.18).opacity(0.14), .clear],
                center: .bottomTrailing,
                startRadius: 20,
                endRadius: 520
            )

            content()
        }
    }

    private static func framedImage(_ image: NSImage, isLight: Bool = false) -> some View {
        Image(nsImage: image)
            .resizable()
            .frame(width: image.size.width, height: image.size.height)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(isLight ? 0.40 : 0.14), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.45), radius: 28, x: 0, y: 16)
    }

    // MARK: - Screenshot 1: Hero Banner

    private static func heroShowcase(
        tasksImg: NSImage,
        focusImg: NSImage,
        prayerImg: NSImage
    ) -> some View {
        studioBackdrop {
            VStack(spacing: 22) {
                HStack {
                    Text("Mizan")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white.opacity(0.75))
                    Spacer()
                    ZStack(alignment: .bottom) {
                        NotchSilhouetteShape(topEarRadius: 10, bottomCornerRadius: 14)
                            .fill(Color.black)
                            .overlay(
                                NotchSilhouetteShape(topEarRadius: 10, bottomCornerRadius: 14)
                                    .stroke(Color.googleBlueLight.opacity(0.42), lineWidth: 1)
                            )
                        HStack(spacing: 6) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Color.googleBlueLight)
                            Text("Fokus · 18:24")
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Rectangle().fill(Color.white.opacity(0.08))
                                Rectangle().fill(Color.googleBlueLight).frame(width: geo.size.width * 0.28)
                            }
                        }
                        .frame(height: 2)
                        .padding(.horizontal, 26)
                    }
                    .frame(width: 232, height: 32)
                    Spacer()
                    Text("M  4 · 18:24")
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.9))
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 8)
                .background(Color.black.opacity(0.32))

                HStack(alignment: .center, spacing: 26) {
                    framedImage(tasksImg, isLight: false)
                    framedImage(focusImg, isLight: false)
                    framedImage(prayerImg, isLight: true)
                }
                .padding(.top, 10)

                Text("Mizan — Keseimbangan Tugas, Fokus, Kesehatan & Ibadah di Bar macOS")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.84))
                    .padding(.bottom, 18)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    // MARK: - Screenshot 2: Dark & Light Mode Tugas

    private static func tasksThemesShowcase(
        darkImg: NSImage,
        lightImg: NSImage
    ) -> some View {
        studioBackdrop {
            HStack(spacing: 36) {
                VStack(spacing: 12) {
                    framedImage(darkImg, isLight: false)
                    Text("Tema Gelap")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.82))
                }

                VStack(spacing: 12) {
                    framedImage(lightImg, isLight: true)
                    Text("Tema Terang")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.82))
                }
            }
            .padding(32)
        }
    }

    // MARK: - Screenshot 3: Fokus (Pomodoro, Air, Berdiri) & Sholat

    private static func focusAndPrayerShowcase(
        focusImg: NSImage,
        prayerImg: NSImage
    ) -> some View {
        studioBackdrop {
            HStack(spacing: 36) {
                VStack(spacing: 12) {
                    framedImage(focusImg, isLight: false)
                    Text("Fokus · Pomodoro, Minum Air & Berdiri")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.82))
                }

                VStack(spacing: 12) {
                    framedImage(prayerImg, isLight: false)
                    Text("Jadwal & Pengingat Sholat (Offline Kemenag RI)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.82))
                }
            }
            .padding(32)
        }
    }

    // MARK: - Screenshot 4: Notch Island Live Ticker + Compact Settings

    private static func notchAndSettingsShowcase(
        settingsImg: NSImage
    ) -> some View {
        studioBackdrop {
            HStack(spacing: 42) {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Notch Island — Live Ticker")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                    Text("Otomatis berganti mulus menampilkan tugas,\npomodoro, jadwal sholat, minum air & berdiri.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.white.opacity(0.70))

                    notchPillSample(icon: "checkmark.circle.fill", iconColor: Color.googleBlueLight, text: "Rilis Mizan v1.0", progress: nil)
                    notchPillSample(icon: "flame.fill", iconColor: Color.googleBlueLight, text: "Fokus · 18:24", progress: 0.35)
                    notchPillSample(icon: "sun.haze.fill", iconColor: Color.googleStar, text: "Ashar 15:24", progress: nil)
                    notchPillSample(icon: "drop.fill", iconColor: Color(red: 0.22, green: 0.74, blue: 0.97), text: "Air 5/8 gelas", progress: nil)
                    notchPillSample(icon: "figure.stand", iconColor: Color.googleGreen, text: "Berdiri dlm 41m", progress: nil)
                }
                .frame(width: 340, alignment: .leading)

                VStack(spacing: 12) {
                    framedImage(settingsImg, isLight: true)
                    Text("Pengaturan Ringkas (Tampilan · Pengingat · Data)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.82))
                }
            }
            .padding(36)
        }
    }

    private static func notchPillSample(icon: String, iconColor: Color, text: String, progress: Double?) -> some View {
        ZStack(alignment: .bottom) {
            NotchSilhouetteShape(topEarRadius: 10, bottomCornerRadius: 14)
                .fill(Color.black)
                .overlay(
                    NotchSilhouetteShape(topEarRadius: 10, bottomCornerRadius: 14)
                        .stroke(progress != nil ? iconColor.opacity(0.45) : Color.white.opacity(0.14), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.45), radius: 10, x: 0, y: 5)

            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(iconColor)
                Text(text)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.95))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if let progress {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(Color.white.opacity(0.08))
                        Rectangle().fill(iconColor).frame(width: geo.size.width * progress)
                    }
                }
                .frame(height: 2.2)
                .padding(.horizontal, 24)
            }
        }
        .frame(width: 240, height: 34)
    }
}
