import SwiftUI

enum PanelSection: String, CaseIterable, Identifiable {
    case tasks
    case focus
    case prayer

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tasks: return "Tugas"
        case .focus: return "Fokus"
        case .prayer: return "Sholat"
        }
    }

    var iconName: String {
        switch self {
        case .tasks: return "checklist"
        case .focus: return "timer"
        case .prayer: return "moon.stars.fill"
        }
    }
}

struct TodoPanelContentView: View {
    @Bindable var store: TodoStore
    @Bindable var wellnessStore: WellnessStore
    @Binding var isPinned: Bool
    var focusQuickAddToken: Int
    var openSettingsToken: Int = 0
    var requestedSection: PanelSection? = nil
    var requestedSectionToken: Int = 0
    var showsNotchChrome: Bool
    var onClose: () -> Void

    @Namespace private var tabIndicatorNamespace
    @Namespace private var sectionIndicatorNamespace

    @State private var activeSection: PanelSection = .tasks
    @State private var showingSettings = false
    @State private var isQuickAddExpanded = false
    @State private var newTaskTitle = ""
    @State private var newTaskNotes = ""
    @State private var newTaskDueDate: Date? = nil
    @State private var newTaskStarred = false
    @State private var showNewTaskDatePicker = false

    @State private var isCreatingList = false
    @State private var newListName = ""
    @State private var newListColorHex = "#4285F4"

    @State private var renamingListId: UUID? = nil
    @State private var renameListText = ""

    @FocusState private var quickAddFocused: Bool
    @FocusState private var newListFocused: Bool
    @FocusState private var renameListFocused: Bool

    private let paletteHexes = ["#4285F4", "#34A853", "#FBBC04", "#EA4335", "#A142F4", "#24C1E0"]

    private var effectiveColorScheme: ColorScheme {
        store.resolvedColorScheme
    }

    private var palette: AppPalette {
        AppPalette(colorScheme: effectiveColorScheme)
    }

    var body: some View {
        ZStack {
            if showingSettings {
                SettingsView(store: store, wellnessStore: wellnessStore, palette: palette) {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                        showingSettings = false
                    }
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .trailing).combined(with: .opacity)
                ))
            } else {
                mainTabbedView
                    .transition(.asymmetric(
                        insertion: .move(edge: .leading).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            }
        }
        .background(showsNotchChrome ? Color.clear : palette.surface)
        .preferredColorScheme(effectiveColorScheme)
        .animation(.spring(response: 0.34, dampingFraction: 0.84), value: showingSettings)
        .animation(.easeInOut(duration: 0.2), value: effectiveColorScheme)
        .onChange(of: focusQuickAddToken) { _, _ in
            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                showingSettings = false
                activeSection = .tasks
                isQuickAddExpanded = true
            }
            quickAddFocused = true
        }
        .onChange(of: openSettingsToken) { _, newValue in
            if newValue > 0 {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    showingSettings = true
                }
            }
        }
        .onChange(of: requestedSectionToken) { _, _ in
            if let section = requestedSection {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                    showingSettings = false
                    activeSection = section
                }
            }
        }
        .onAppear {
            if openSettingsToken > 0 {
                showingSettings = true
            } else if let section = requestedSection {
                activeSection = section
            }
        }
    }

    private var mainTabbedView: some View {
        VStack(spacing: 0) {
            topHeaderBar
            sectionSwitcherBar

            switch activeSection {
            case .tasks:
                tasksContentBody
            case .focus:
                FocusWellnessView(todoStore: store, wellnessStore: wellnessStore, palette: palette)
            case .prayer:
                PrayerScheduleView(wellnessStore: wellnessStore, palette: palette)
            }
        }
    }

    private var sectionSwitcherBar: some View {
        HStack(spacing: 4) {
            ForEach(PanelSection.allCases) { section in
                let selected = activeSection == section
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        activeSection = section
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: section.iconName)
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(section.title)
                            .font(.system(size: 11.5, weight: selected ? .semibold : .medium))

                        if section == .focus && wellnessStore.pomodoroIsRunning {
                            Text(wellnessStore.pomodoroTimeFormatted)
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(selected ? .white : palette.accent)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(
                                    selected ? Color.white.opacity(0.22) : palette.accentFill.opacity(0.15),
                                    in: Capsule()
                                )
                        }
                    }
                    .foregroundStyle(selected ? .white : palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background {
                        if selected {
                            Capsule()
                                .fill(palette.accentFill)
                                .matchedGeometryEffect(id: "activeSectionPill", in: sectionIndicatorNamespace)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(palette.subtleFill, in: Capsule())
        .padding(.horizontal, 14)
        .padding(.bottom, 6)
    }

    private var tasksContentBody: some View {
        VStack(spacing: 0) {
            listTabsBar

            if isCreatingList {
                createListInlineBar
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            if renamingListId != nil {
                renameListInlineBar
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            Divider()
                .overlay(palette.divider)

            quickAddSection
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 8)

            taskScrollArea
        }
    }

    // MARK: - Top Header

    private var topHeaderBar: some View {
        HStack(spacing: 6) {
            HStack(spacing: 7) {
                MizanBrandBadge()
                Text("Mizan")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)

                if store.totalIncompleteCount > 0 {
                    Text("\(store.totalIncompleteCount)")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(palette.accent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(palette.accentFill.opacity(0.15), in: Capsule())
                        .contentTransition(.numericText())
                }
            }

            Spacer()

            // Quick dark/light theme toggle right in header
            Button {
                let next: AppTheme = effectiveColorScheme == .dark ? .light : .dark
                withAnimation(.easeInOut(duration: 0.22)) {
                    store.setTheme(next)
                }
            } label: {
                Image(systemName: effectiveColorScheme == .dark ? "sun.max" : "moon.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(effectiveColorScheme == .dark ? "Beralih ke Tema Terang" : "Beralih ke Tema Gelap")

            // Sort & completed options menu (list rename/delete moved to right-click on each list tab)
            if activeSection == .tasks {
                Menu {
                    Section("Urutkan") {
                        ForEach(TaskSortOption.allCases) { option in
                            Button {
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                    store.setSortOption(option)
                                }
                            } label: {
                                HStack {
                                    Text(option.rawValue)
                                    if store.preferences.sortOption == option {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    }

                    if !store.completedTasks.isEmpty {
                        Divider()
                        Button("Hapus semua yang selesai") {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                store.clearCompletedInCurrentView()
                            }
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 13.5))
                        .foregroundStyle(palette.textSecondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Urutkan tugas")
            }

            // Settings button
            Button {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    showingSettings = true
                }
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 12.5))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Pengaturan")

            if showsNotchChrome {
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                        isPinned.toggle()
                    }
                } label: {
                    Image(systemName: isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 12))
                        .foregroundStyle(isPinned ? palette.accent : palette.textSecondary)
                        .frame(width: 24, height: 24)
                        .background(
                            Circle().fill(isPinned ? palette.accentFill.opacity(0.18) : Color.clear)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(isPinned ? "Lepas pin notch" : "Pin notch tetap terbuka")

                Button(action: onClose) {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Tutup (Esc)")
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 6)
    }

    // MARK: - Horizontal List Tabs

    private var listTabsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                tabButton(
                    isSelected: store.selectedTab == .starred,
                    accentColor: palette.star
                ) {
                    HStack(spacing: 4) {
                        Image(systemName: store.selectedTab == .starred ? "star.fill" : "star")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(store.selectedTab == .starred ? palette.star : palette.textSecondary)
                        if store.starredIncompleteCount > 0 {
                            Text("\(store.starredIncompleteCount)")
                                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                .foregroundStyle(palette.textMuted)
                        }
                    }
                } action: {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.80)) {
                        store.selectedTab = .starred
                        store.expandedTaskId = nil
                        renamingListId = nil
                    }
                }

                ForEach(store.lists) { list in
                    let isSelected = store.selectedTab == .list(list.id)
                    let count = store.incompleteCount(for: list.id)
                    tabButton(
                        isSelected: isSelected,
                        accentColor: Color(hex: list.colorHex)
                    ) {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(Color(hex: list.colorHex))
                                .frame(width: 6, height: 6)
                            Text(list.name)
                                .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? palette.textPrimary : palette.textSecondary)
                                .lineLimit(1)
                            if count > 0 {
                                Text("\(count)")
                                    .font(.system(size: 10, weight: .medium, design: .rounded))
                                    .foregroundStyle(palette.textMuted)
                            }
                        }
                    } action: {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.80)) {
                            store.selectedTab = .list(list.id)
                            store.expandedTaskId = nil
                            renamingListId = nil
                        }
                    }
                    .contextMenu {
                        Button {
                            renameListText = list.name
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                                store.selectedTab = .list(list.id)
                                isCreatingList = false
                                renamingListId = list.id
                            }
                            renameListFocused = true
                        } label: {
                            Label("Ubah nama list", systemImage: "pencil")
                        }

                        if store.lists.count > 1 {
                            Divider()
                            Button(role: .destructive) {
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                    if renamingListId == list.id { renamingListId = nil }
                                    store.deleteList(id: list.id)
                                }
                            } label: {
                                Label("Hapus list", systemImage: "trash")
                            }
                        }
                    }
                    .help("Klik kanan untuk ubah nama atau hapus list")
                }

                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        renamingListId = nil
                        isCreatingList.toggle()
                    }
                    if isCreatingList {
                        newListFocused = true
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "plus")
                            .font(.system(size: 10.5, weight: .bold))
                        Text("New list")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundStyle(palette.textSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(palette.subtleFill, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.leading, 4)
            }
            .padding(.horizontal, 12)
        }
        .padding(.bottom, 2)
    }

    private func tabButton<Label: View>(
        isSelected: Bool,
        accentColor: Color,
        @ViewBuilder label: () -> Label,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                label()
                    .padding(.horizontal, 10)
                    .padding(.top, 5)

                ZStack {
                    Capsule()
                        .fill(Color.clear)
                        .frame(height: 2.5)
                    if isSelected {
                        Capsule()
                            .fill(accentColor)
                            .frame(height: 2.5)
                            .matchedGeometryEffect(id: "activeTabIndicator", in: tabIndicatorNamespace)
                    }
                }
                .padding(.horizontal, 6)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Inline Create / Rename List

    private var createListInlineBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                TextField("Nama list baru...", text: $newListName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .foregroundStyle(palette.textPrimary)
                    .focused($newListFocused)
                    .onSubmit { submitNewList() }

                Button("Batal") {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        isCreatingList = false
                    }
                    newListName = ""
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5))
                .foregroundStyle(palette.textSecondary)

                Button("Buat") { submitNewList() }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(newListName.trimmingCharacters(in: .whitespaces).isEmpty ? palette.textMuted : palette.accent)
                    .disabled(newListName.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            HStack(spacing: 8) {
                Text("Warna")
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.textMuted)
                ForEach(paletteHexes, id: \.self) { hex in
                    Circle()
                        .fill(Color(hex: hex))
                        .frame(width: 14, height: 14)
                        .overlay(
                            Circle()
                                .stroke(palette.textPrimary, lineWidth: newListColorHex == hex ? 1.8 : 0)
                                .padding(-2)
                        )
                        .onTapGesture {
                            withAnimation(.easeOut(duration: 0.15)) {
                                newListColorHex = hex
                            }
                        }
                }
                Spacer()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(palette.subtleBanner)
    }

    private var renameListInlineBar: some View {
        HStack(spacing: 8) {
            TextField("Nama list...", text: $renameListText)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .foregroundStyle(palette.textPrimary)
                .focused($renameListFocused)
                .onSubmit { submitRenameList() }

            Button("Batal") {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                    renamingListId = nil
                }
            }
            .buttonStyle(.plain)
            .font(.system(size: 11.5))
            .foregroundStyle(palette.textSecondary)

            Button("Simpan") { submitRenameList() }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(palette.accent)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(palette.subtleBanner)
    }

    private func submitNewList() {
        if store.addList(name: newListName, colorHex: newListColorHex) != nil {
            newListName = ""
            withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                isCreatingList = false
            }
        }
    }

    private func submitRenameList() {
        if let id = renamingListId {
            store.renameList(id: id, newName: renameListText)
        }
        withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
            renamingListId = nil
        }
    }

    // MARK: - Quick Add Task

    private var quickAddSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(palette.accent)

                TextField("Tambah tugas...", text: $newTaskTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .foregroundStyle(palette.textPrimary)
                    .focused($quickAddFocused)
                    .onTapGesture {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                            isQuickAddExpanded = true
                        }
                    }
                    .onSubmit { submitNewTask() }

                if !newTaskTitle.trimmingCharacters(in: .whitespaces).isEmpty {
                    Button(action: submitNewTask) {
                        Text("Tambah")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(palette.accentFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
                }
            }

            if isQuickAddExpanded {
                VStack(alignment: .leading, spacing: 8) {
                    TextField("Detail (opsional)", text: $newTaskNotes)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundStyle(palette.textSecondary)
                        .padding(.leading, 27)
                        .onSubmit { submitNewTask() }

                    HStack(spacing: 6) {
                        quickDateChip("Today", date: Calendar.current.startOfDay(for: Date()))
                        quickDateChip("Tomorrow", date: Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date()))!)

                        Button {
                            showNewTaskDatePicker.toggle()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "calendar")
                                    .font(.system(size: 10.5))
                                if let due = newTaskDueDate,
                                   !Calendar.current.isDateInToday(due),
                                   !Calendar.current.isDateInTomorrow(due) {
                                    Text(TaskDateFormatter.label(for: due))
                                        .font(.system(size: 11, weight: .medium))
                                }
                            }
                            .foregroundStyle(newTaskDueDate != nil ? palette.accent : palette.textSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(palette.subtleFill, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .popover(isPresented: $showNewTaskDatePicker, arrowEdge: .bottom) {
                            VStack(spacing: 8) {
                                DatePicker(
                                    "Due date",
                                    selection: Binding(
                                        get: { newTaskDueDate ?? Date() },
                                        set: { newTaskDueDate = Calendar.current.startOfDay(for: $0) }
                                    ),
                                    displayedComponents: .date
                                )
                                .datePickerStyle(.graphical)
                                .labelsHidden()

                                if newTaskDueDate != nil {
                                    Button("Hapus tanggal", role: .destructive) {
                                        newTaskDueDate = nil
                                        showNewTaskDatePicker = false
                                    }
                                    .buttonStyle(.plain)
                                    .font(.system(size: 12))
                                    .foregroundStyle(palette.danger)
                                }
                            }
                            .padding(12)
                        }

                        if newTaskDueDate != nil {
                            Button {
                                newTaskDueDate = nil
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 11))
                                    .foregroundStyle(palette.textMuted)
                            }
                            .buttonStyle(.plain)
                        }

                        Spacer()

                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.72)) {
                                newTaskStarred.toggle()
                            }
                        } label: {
                            Image(systemName: (newTaskStarred || store.selectedTab == .starred) ? "star.fill" : "star")
                                .font(.system(size: 13))
                                .foregroundStyle((newTaskStarred || store.selectedTab == .starred) ? palette.star : palette.textMuted)
                                .frame(width: 24, height: 24)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("Tandai bintang")

                        Button {
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                                isQuickAddExpanded = false
                                newTaskNotes = ""
                                newTaskDueDate = nil
                                newTaskStarred = false
                                quickAddFocused = false
                            }
                        } label: {
                            Image(systemName: "chevron.up")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(palette.textMuted)
                                .frame(width: 22, height: 22)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.leading, 27)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(palette.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(
                    quickAddFocused ? palette.accentFill.opacity(0.6) : palette.border,
                    lineWidth: 1
                )
        )
        .animation(.spring(response: 0.32, dampingFraction: 0.84), value: isQuickAddExpanded)
    }

    private func quickDateChip(_ title: String, date: Date) -> some View {
        let isSelected: Bool = {
            guard let due = newTaskDueDate else { return false }
            return Calendar.current.isDate(due, inSameDayAs: date)
        }()

        return Button {
            withAnimation(.easeOut(duration: 0.15)) {
                newTaskDueDate = isSelected ? nil : date
            }
        } label: {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(isSelected ? .white : palette.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    isSelected ? palette.accentFill : palette.subtleFill,
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }

    private func submitNewTask() {
        let trimmed = newTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
            store.addTask(
                title: trimmed,
                notes: newTaskNotes,
                dueDate: newTaskDueDate,
                isStarred: store.selectedTab == .starred ? true : newTaskStarred
            )
            newTaskTitle = ""
            newTaskNotes = ""
            newTaskDueDate = nil
            newTaskStarred = false
        }
    }

    // MARK: - Task List & Completed Section

    private var taskScrollArea: some View {
        ScrollView {
            LazyVStack(spacing: 4) {
                let active = store.activeTasks
                let completed = store.completedTasks

                if active.isEmpty && completed.isEmpty {
                    emptyStateView
                        .padding(.top, 44)
                } else if active.isEmpty {
                    allDoneBanner
                        .padding(.vertical, 20)
                } else {
                    ForEach(active) { task in
                        TaskRowView(
                            store: store,
                            task: task,
                            palette: palette,
                            showListBadge: store.selectedTab == .starred
                        )
                        .transition(.asymmetric(
                            insertion: .move(edge: .top).combined(with: .opacity),
                            removal: .scale(scale: 0.96).combined(with: .opacity)
                        ))
                    }
                }

                if !completed.isEmpty {
                    completedSectionView(completed)
                        .padding(.top, 10)
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 16)
            .animation(.spring(response: 0.34, dampingFraction: 0.84), value: store.activeTasks.map(\.id))
            .animation(.spring(response: 0.34, dampingFraction: 0.84), value: store.completedTasks.map(\.id))
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 8) {
            Image(systemName: store.selectedTab == .starred ? "star.circle" : "checkmark.circle")
                .font(.system(size: 32, weight: .light))
                .foregroundStyle(store.selectedTab == .starred ? palette.star.opacity(0.65) : palette.accent.opacity(0.65))
            Text(store.selectedTab == .starred ? "Belum ada tugas berbintang" : "Belum ada tugas")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
            Text(store.selectedTab == .starred ? "Tandai bintang pada tugas penting agar cepat ditemukan di sini." : "Tambahkan tugas di atas untuk memulai.")
                .font(.system(size: 11.5))
                .foregroundStyle(palette.textMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
    }

    private var allDoneBanner: some View {
        VStack(spacing: 6) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 26))
                .foregroundStyle(palette.success)
            Text("Semua tugas selesai!")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
            Text("Kerja bagus!")
                .font(.system(size: 11.5))
                .foregroundStyle(palette.textMuted)
        }
    }

    private func completedSectionView(_ completed: [TodoItem]) -> some View {
        VStack(spacing: 4) {
            HStack {
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        store.showCompletedSection.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .rotationEffect(.degrees(store.showCompletedSection ? 90 : 0))
                        Text("Selesai (\(completed.count))")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(palette.textSecondary)
                    .padding(.vertical, 3)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Spacer()

                if store.showCompletedSection {
                    Button("Bersihkan") {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                            store.clearCompletedInCurrentView()
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.danger)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)

            if store.showCompletedSection {
                ForEach(completed) { task in
                    TaskRowView(
                        store: store,
                        task: task,
                        palette: palette,
                        showListBadge: store.selectedTab == .starred
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }
}

/// Miniature vector badge matching Mizan's official Monogram M app icon.
private struct MizanBrandBadge: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.06, green: 0.28, blue: 0.34),
                            Color(red: 0.05, green: 0.10, blue: 0.18)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            Canvas { ctx, size in
                let cx = size.width / 2
                var path = Path()
                path.move(to: CGPoint(x: cx - 4.4, y: size.height - 4.2))
                path.addLine(to: CGPoint(x: cx - 4.4, y: 5.5))
                path.addLine(to: CGPoint(x: cx, y: size.height - 6.6))
                path.addLine(to: CGPoint(x: cx + 4.4, y: 5.5))
                path.addLine(to: CGPoint(x: cx + 4.4, y: size.height - 4.2))
                ctx.stroke(
                    path,
                    with: .color(.white),
                    style: StrokeStyle(lineWidth: 1.55, lineCap: .round, lineJoin: .round)
                )

                let dotRect = CGRect(x: cx - 1.35, y: 3.4, width: 2.7, height: 2.7)
                ctx.fill(Path(ellipseIn: dotRect), with: .color(Color.googleStar))
            }
        }
        .frame(width: 19, height: 19)
    }
}
