import Foundation
import AppKit
import Combine

@MainActor
public final class AuraNotchStore: ObservableObject {
    // MARK: - Island UI State
    @Published public var isExpanded: Bool = false
    @Published public var isPinnedExpanded: Bool = false
    @Published public var activeNotchTab: NotchTab = .cockpit
    @Published public var activeStudioSection: StudioSection = .dashboard
    @Published public var isCameraMirrorActive: Bool = false
    @Published public var isFloatingAICapsuleVisible: Bool = false

    // MARK: - Settings
    @Published public var settings: AuraNotchSettings {
        didSet {
            if !isSavingSuppressed && settings.aiAPIKey != oldValue.aiAPIKey {
                secretStore.writeSecret(settings.aiAPIKey, account: AuraNotchSecretAccount.aiAPIKey)
            }
            saveStateToDisk()
        }
    }

    // MARK: - Todo & Calendar State
    @Published public var todos: [TodoItem] {
        didSet { saveStateToDisk() }
    }
    @Published public var todoFilter: TodoFilterMode = .all
    @Published public var todoSortOrder: TodoSortOrder = .priorityDesc
    @Published public var calendarViewSpan: CalendarViewSpan = .month
    @Published public var calendarReferenceDate: Date = Date()

    // MARK: - Pomodoro State
    @Published public var pomodoroConfig: PomodoroConfiguration {
        didSet {
            if !isPomodoroRunning && oldValue != pomodoroConfig {
                pomodoroRemainingSeconds = pomodoroConfig.durationSeconds(for: pomodoroPhase)
            }
            saveStateToDisk()
        }
    }
    @Published public var pomodoroPhase: PomodoroPhase = .focus
    @Published public var pomodoroRemainingSeconds: Int = 25 * 60
    @Published public var isPomodoroRunning: Bool = false
    @Published public var linkedTodoId: UUID? = nil
    @Published public var completedFocusCyclesInStreak: Int = 0
    @Published public var pomodoroSessions: [PomodoroSessionRecord] {
        didSet { saveStateToDisk() }
    }
    @Published public var focusMinutesByDayKey: [String: Int] {
        didSet { saveStateToDisk() }
    }

    // MARK: - Music & Lyrics State
    @Published public var nowPlaying: NowPlayingTrack
    @Published public var currentSoundscapePreset: AmbientSoundscapePreset = .midnightRain
    @Published public var musicVolume: Float = 0.25 {
        didSet { musicService.setVolume(musicVolume) }
    }

    // MARK: - File Shelf & Tools State
    @Published public var fileShelfItems: [FileShelfItem] {
        didSet { saveStateToDisk() }
    }
    @Published public var shelfStatusBanner: String? = nil

    // MARK: - Launchpad State
    @Published public var launchpadEntries: [LaunchpadEntry] = []
    @Published public var launchpadSearchQuery: String = ""
    @Published public var launchpadCategory: LaunchpadEntry.SourceCategory = .all
    @Published public var launchpadSortOrder: LaunchpadSortOrder = .favoritesFirst
    @Published public var currentLaunchpadFolderPath: String? = nil
    @Published public var launchpadCurrentPage: Int = 0
    @Published public var pinnedAppPaths: Set<String> {
        didSet { saveStateToDisk() }
    }
    @Published public var quickActionShortcuts: [QuickActionShortcut] = QuickActionShortcut.defaultShortcuts

    // MARK: - AI Assistant State
    @Published public var aiMessages: [AIChatMessage] {
        didSet { saveStateToDisk() }
    }
    @Published public var pendingAIImageAttachments: [String] = []
    @Published public var isAIGenerating: Bool = false

    // MARK: - Weather & System Monitor State
    @Published public var weather: WeatherSnapshot = WeatherSnapshot()
    @Published public var systemStatus: SystemStatusSnapshot = SystemStatusSnapshot()

    // MARK: - Live Island Notifications & Developer Live Activity State
    @Published public var activeLiveNotification: LiveNotificationPayload? = nil
    @Published public var activeLiveTask: LiveTaskActivity? = nil
    @Published public var notificationHistory: [LiveNotificationPayload] = []

    /// Isolated high-frequency motion state (spectrum bars & pet walking) to avoid invalidating the main store every 180ms.
    public let motion = NotchMotionState()

    // MARK: - Services
    private let musicService = MusicNowPlayingService()
    private let weatherService = WeatherService()
    private let systemMonitor = SystemMonitorService()
    private let aiService = AIAssistantService()

    private var mainTickerTimer: Timer?
    private var subSecondVisualizerTimer: Timer?
    private var notificationDismissWorkItem: DispatchWorkItem?
    private var liveTaskDismissWorkItem: DispatchWorkItem?
    private var debouncedSaveWorkItem: DispatchWorkItem?
    private var workspaceObserver: NSObjectProtocol?
    private let storageFileURL: URL
    private let secretStore: SecretStorage
    private let debounceDiskWrites: Bool
    private var isSavingSuppressed = false
    private var previousChargingState: Bool = true
    private var minutesSinceHydrationAlert: Int = 0
    private var minutesSinceSedentaryAlert: Int = 0
    private var lastBedtimeAlertDayKey: String = ""
    private var tickCounter: Int = 0

    /// Returns true when the current process is running inside the Mac App Store App Sandbox.
    public static var isRunningInAppSandbox: Bool {
        ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil
    }

    public init(
        customStorageURL: URL? = nil,
        startTimers: Bool = true,
        secretStore: SecretStorage? = nil
    ) {
        self.debounceDiskWrites = startTimers
        self.secretStore = secretStore ?? (customStorageURL != nil ? InMemorySecretStore() : KeychainSecretStore())
        if let customURL = customStorageURL {
            self.storageFileURL = customURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            let dir = appSupport.appendingPathComponent("AuraNotch", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.storageFileURL = dir.appendingPathComponent("auranotch_state_v1.json")
        }

        let defaultSettings = AuraNotchSettings()
        let defaultPomodoro = PomodoroConfiguration()
        let defaultTodos = Self.makeDefaultSampleTodos()
        let defaultFocusMap = Self.makeDefaultSampleFocusMap()
        let defaultAIMessages = Self.makeDefaultSampleAIMessages()

        self.settings = defaultSettings
        self.todos = defaultTodos
        self.pomodoroConfig = defaultPomodoro
        self.pomodoroRemainingSeconds = defaultPomodoro.focusMinutes * 60
        self.pomodoroSessions = [
            PomodoroSessionRecord(
                phase: .focus,
                durationMinutes: 25,
                linkedTodoTitle: "完成 AuraNotch 灵动方舱架构设计",
                completedAt: Date().addingTimeInterval(-3600)
            )
        ]
        self.focusMinutesByDayKey = defaultFocusMap
        self.nowPlaying = musicService.track
        self.fileShelfItems = []
        self.pinnedAppPaths = [
            "/System/Applications/Notes.app",
            "/System/Applications/Calendar.app",
            "/System/Applications/Reminders.app",
            "/System/Applications/Music.app",
            "/System/Applications/Utilities/Terminal.app"
        ]
        self.aiMessages = defaultAIMessages

        loadStateFromDisk()
        hydrateAndMigrateAPIKey()
        refreshLaunchpadCatalog()
        self.systemStatus = systemMonitor.sampleCurrentStatus()
        self.previousChargingState = systemStatus.isCharging

        if startTimers {
            setupRuntimeTimersAndObservers()
            Task {
                await refreshWeather()
            }
        }
    }

    // MARK: - Island Expand / Collapse & Navigation

    public func expandIsland() {
        isExpanded = true
    }

    public func collapseIslandIfNotPinned() {
        guard !isPinnedExpanded else { return }
        isExpanded = false
        isCameraMirrorActive = false
    }

    public func togglePinExpanded() {
        isPinnedExpanded.toggle()
        if isPinnedExpanded {
            isExpanded = true
        }
    }

    public func selectNextNotchTab() {
        let all = NotchTab.allCases
        if let idx = all.firstIndex(of: activeNotchTab) {
            activeNotchTab = all[(idx + 1) % all.count]
        }
    }

    public func selectPreviousNotchTab() {
        let all = NotchTab.allCases
        if let idx = all.firstIndex(of: activeNotchTab) {
            activeNotchTab = all[(idx - 1 + all.count) % all.count]
        }
    }

    // MARK: - Todo & Calendar Management

    public var filteredAndSortedTodos: [TodoItem] {
        let filtered = todos.filter { item in
            switch todoFilter {
            case .all: return true
            case .pending: return item.status != .completed
            case .inProgress: return item.status == .inProgress
            case .completed: return item.status == .completed
            case .highPriority: return item.priority == .high || item.priority == .urgent
            }
        }

        return filtered.sorted { lhs, rhs in
            if lhs.isCompleted != rhs.isCompleted {
                return !lhs.isCompleted
            }
            switch todoSortOrder {
            case .priorityDesc:
                if lhs.priority != rhs.priority {
                    return lhs.priority > rhs.priority
                }
                return lhs.createdAt > rhs.createdAt
            case .priorityAsc:
                if lhs.priority != rhs.priority {
                    return lhs.priority < rhs.priority
                }
                return lhs.createdAt < rhs.createdAt
            case .dueDateAsc:
                if lhs.dueDate != rhs.dueDate {
                    return lhs.dueDate < rhs.dueDate
                }
                return lhs.createdAt > rhs.createdAt
            case .dueDateDesc:
                if lhs.dueDate != rhs.dueDate {
                    return lhs.dueDate > rhs.dueDate
                }
                return lhs.createdAt > rhs.createdAt
            case .createdDesc:
                return lhs.createdAt > rhs.createdAt
            case .createdAsc:
                return lhs.createdAt < rhs.createdAt
            }
        }
    }

    public func addTodo(
        title: String,
        notes: String = "",
        categoryTag: String = "工作",
        priority: TodoPriority = .medium,
        dueDate: Date = Date(),
        estimatedPomodoros: Int = 2
    ) {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { return }
        let newItem = TodoItem(
            title: cleanTitle,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            categoryTag: categoryTag,
            priority: priority,
            status: .backlog,
            dueDate: dueDate,
            estimatedPomodoros: max(1, estimatedPomodoros)
        )
        todos.insert(newItem, at: 0)
    }

    public func toggleTodoCompletion(_ id: UUID) {
        guard let idx = todos.firstIndex(where: { $0.id == id }) else { return }
        if todos[idx].status == .completed {
            todos[idx].status = .backlog
            todos[idx].completedAt = nil
        } else {
            todos[idx].status = .completed
            todos[idx].completedAt = Date()
            if linkedTodoId == id {
                linkedTodoId = nil
            }
        }
    }

    public func updateTodoStatus(_ id: UUID, status: TodoStatus) {
        guard let idx = todos.firstIndex(where: { $0.id == id }) else { return }
        todos[idx].status = status
        todos[idx].completedAt = (status == .completed) ? Date() : nil
    }

    public func toggleTodoExpandedInIsland(_ id: UUID) {
        guard let idx = todos.firstIndex(where: { $0.id == id }) else { return }
        todos[idx].isExpandedInIsland.toggle()
    }

    public func deleteTodo(_ id: UUID) {
        todos.removeAll { $0.id == id }
        if linkedTodoId == id {
            linkedTodoId = nil
        }
    }

    public var currentCalendarCheckInCells: [CalendarDayCheckInCell] {
        CalendarGridGenerator.generateCells(
            for: calendarViewSpan,
            referenceDate: calendarReferenceDate,
            todos: todos,
            focusMinutesByDayKey: focusMinutesByDayKey
        )
    }

    public func shiftCalendarReference(by step: Int) {
        let cal = Calendar.current
        let comp: Calendar.Component
        switch calendarViewSpan {
        case .day: comp = .day
        case .week: comp = .weekOfYear
        case .month: comp = .month
        }
        if let nextDate = cal.date(byAdding: comp, value: step, to: calendarReferenceDate) {
            calendarReferenceDate = nextDate
        }
    }

    // MARK: - Pomodoro Engine

    public var formattedPomodoroTime: String {
        let mins = pomodoroRemainingSeconds / 60
        let secs = pomodoroRemainingSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    public var pomodoroProgressFraction: Double {
        let total = max(1, pomodoroConfig.durationSeconds(for: pomodoroPhase))
        let elapsed = total - pomodoroRemainingSeconds
        return min(max(Double(elapsed) / Double(total), 0.0), 1.0)
    }

    public var linkedTodoItem: TodoItem? {
        guard let id = linkedTodoId else { return nil }
        return todos.first(where: { $0.id == id })
    }

    public func bindAndStartPomodoro(for todoId: UUID) {
        linkedTodoId = todoId
        if let idx = todos.firstIndex(where: { $0.id == todoId }) {
            if todos[idx].status == .backlog {
                todos[idx].status = .inProgress
            }
            let taskTitle = todos[idx].title
            resetPomodoro(to: .focus)
            isPomodoroRunning = true

            triggerLiveNotification(
                LiveNotificationPayload(
                    category: .pomodoroFocus,
                    title: "已锁定专注待办 🎯",
                    subtitle: "正在专注：\(taskTitle) · 25 分钟倒计时已开启",
                    sfSymbol: "flame.fill",
                    accentHex: "#F97316"
                ),
                playSoundOverride: pomodoroConfig.playSoundOnCompletion
            )
        }
    }

    public func togglePomodoroForTodo(todoId: UUID) {
        if linkedTodoId == todoId {
            isPomodoroRunning.toggle()
        } else {
            bindAndStartPomodoro(for: todoId)
        }
    }

    public func unlinkPomodoro() {
        linkedTodoId = nil
    }

    public func startOrPausePomodoro() {
        isPomodoroRunning.toggle()
    }

    public func resetPomodoro(to phase: PomodoroPhase? = nil) {
        isPomodoroRunning = false
        if let newPhase = phase {
            pomodoroPhase = newPhase
        }
        pomodoroRemainingSeconds = pomodoroConfig.durationSeconds(for: pomodoroPhase)
    }

    public func skipPomodoroPhase() {
        advancePomodoroUponCompletion(recordSession: false)
    }

    public func tickPomodoroOneSecond() {
        guard isPomodoroRunning else { return }
        if pomodoroRemainingSeconds > 1 {
            pomodoroRemainingSeconds -= 1
        } else {
            pomodoroRemainingSeconds = 0
            advancePomodoroUponCompletion(recordSession: true)
        }
    }

    private func advancePomodoroUponCompletion(recordSession: Bool) {
        let finishedPhase = pomodoroPhase
        let durationMins = pomodoroConfig.durationSeconds(for: finishedPhase) / 60

        if recordSession && finishedPhase == .focus {
            let activeTodo = linkedTodoItem
            let record = PomodoroSessionRecord(
                phase: .focus,
                durationMinutes: durationMins,
                linkedTodoId: activeTodo?.id,
                linkedTodoTitle: activeTodo?.title,
                completedAt: Date()
            )
            pomodoroSessions.insert(record, at: 0)

            let todayKey = CalendarGridGenerator.dayKey(for: Date())
            focusMinutesByDayKey[todayKey, default: 0] += durationMins

            if let todoId = activeTodo?.id, let idx = todos.firstIndex(where: { $0.id == todoId }) {
                todos[idx].completedPomodoros += 1
                if todos[idx].status == .backlog {
                    todos[idx].status = .inProgress
                }
            }

            completedFocusCyclesInStreak += 1
            triggerLiveNotification(
                LiveNotificationPayload(
                    category: .pomodoroDone,
                    title: "番茄专注已完成 🎉",
                    subtitle: "已专注 \(durationMins) 分钟，起身喝杯水休息一下吧",
                    sfSymbol: "flame.fill",
                    accentHex: "#F97316"
                ),
                playSoundOverride: pomodoroConfig.playSoundOnCompletion
            )
        }

        // Transition phase
        switch finishedPhase {
        case .focus:
            if completedFocusCyclesInStreak > 0 && completedFocusCyclesInStreak % pomodoroConfig.cyclesBeforeLongBreak == 0 {
                pomodoroPhase = .longBreak
            } else {
                pomodoroPhase = .shortBreak
            }
        case .shortBreak, .longBreak:
            pomodoroPhase = .focus
        }

        pomodoroRemainingSeconds = pomodoroConfig.durationSeconds(for: pomodoroPhase)
        isPomodoroRunning = pomodoroConfig.autoStartNextPhase && recordSession
    }

    // MARK: - Music & Lyrics

    public var currentAndNextLyric: (current: LyricLine?, next: LyricLine?, index: Int) {
        LRCParser.activeAndNextLine(
            in: nowPlaying.lyrics,
            at: nowPlaying.elapsedSeconds,
            loopDuration: nowPlaying.durationSeconds
        )
    }

    public func togglePlayPauseMusic() {
        musicService.togglePlayPause(preferredSource: settings.preferredMusicSource)
        nowPlaying = musicService.track
    }

    public func nextMusicTrack() {
        musicService.nextTrack()
        currentSoundscapePreset = musicService.currentPreset
        nowPlaying = musicService.track
    }

    public func previousMusicTrack() {
        musicService.previousTrack()
        currentSoundscapePreset = musicService.currentPreset
        nowPlaying = musicService.track
    }

    public func selectSoundscapePreset(_ preset: AmbientSoundscapePreset, autoPlay: Bool = true) {
        currentSoundscapePreset = preset
        musicService.selectPreset(preset, autoPlay: autoPlay)
        settings.customLyricsLRC = ""
        nowPlaying = musicService.track
    }

    public func applyCustomLyrics(_ rawLRC: String) {
        let parsed = LRCParser.parse(rawLRC)
        guard !parsed.isEmpty else { return }
        musicService.updateCustomLyrics(rawLRC)
        settings.customLyricsLRC = rawLRC
        nowPlaying = musicService.track
    }

    // MARK: - File Shelf & Format Conversion

    public func addFilesToShelf(urls: [URL]) {
        var addedCount = 0
        for url in urls {
            if let item = FileShelfService.makeShelfItem(from: url) {
                if !fileShelfItems.contains(where: { $0.filePath == item.filePath }) {
                    fileShelfItems.insert(item, at: 0)
                    addedCount += 1
                }
            }
        }
        if addedCount > 0 {
            shelfStatusBanner = "已暂存 \(addedCount) 个文件到刘海岛"
        }
    }

    public func removeShelfItem(_ id: UUID) {
        fileShelfItems.removeAll { $0.id == id }
    }

    public func clearFileShelf() {
        fileShelfItems.removeAll()
        shelfStatusBanner = "暂存箱已清空"
    }

    public func convertShelfImage(_ item: FileShelfItem, to format: ImageConvertFormat) {
        if let converted = FileShelfService.convertImageItem(item, to: format) {
            fileShelfItems.insert(converted, at: 0)
            shelfStatusBanner = "已转换为 \(converted.fileName) (\(converted.formattedSize))"
        } else {
            shelfStatusBanner = "转换失败：请确认源文件是有效图片"
        }
    }

    public func archiveShelfToZip() {
        if let zipItem = FileShelfService.compressItemsToZip(fileShelfItems) {
            fileShelfItems.insert(zipItem, at: 0)
            shelfStatusBanner = "已打包压缩：\(zipItem.fileName) (\(zipItem.formattedSize))"
        } else {
            shelfStatusBanner = "归档失败：暂存箱中没有可打包文件"
        }
    }

    // MARK: - Launchpad & Quick Actions

    public func refreshLaunchpadCatalog() {
        launchpadEntries = AppLaunchpadService.scanApplications(pinnedPaths: pinnedAppPaths)
    }

    public var visibleLaunchpadEntries: [LaunchpadEntry] {
        let query = launchpadSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let filtered = launchpadEntries.filter { entry in
            // If searching, search across all apps
            if !query.isEmpty {
                return !entry.isDirectoryFolder && entry.name.lowercased().contains(query)
            }
            // If inside a subfolder, show only items in that subfolder
            if let folder = currentLaunchpadFolderPath {
                return entry.parentFolderPath == folder
            }
            // Top-level view: exclude nested subfolder apps unless at root
            let isTopLevel = ["/Applications", "/System/Applications", "/System/Applications/Utilities", (NSHomeDirectory() as NSString).appendingPathComponent("Applications")].contains(entry.parentFolderPath)
            guard isTopLevel else { return false }

            if launchpadCategory != .all {
                return entry.sourceCategory == launchpadCategory
            }
            return true
        }

        return filtered.sorted { lhs, rhs in
            if lhs.isDirectoryFolder != rhs.isDirectoryFolder {
                return lhs.isDirectoryFolder
            }
            switch launchpadSortOrder {
            case .favoritesFirst:
                if lhs.isPinnedFavorite != rhs.isPinnedFavorite {
                    return lhs.isPinnedFavorite
                }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            case .nameAsc:
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            case .nameDesc:
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedDescending
            }
        }
    }

    public func togglePinApp(_ path: String) {
        if pinnedAppPaths.contains(path) {
            pinnedAppPaths.remove(path)
        } else {
            pinnedAppPaths.insert(path)
        }
        for idx in launchpadEntries.indices {
            launchpadEntries[idx].isPinnedFavorite = pinnedAppPaths.contains(launchpadEntries[idx].path)
        }
    }

    public func openLaunchpadEntry(_ entry: LaunchpadEntry) {
        if entry.isDirectoryFolder {
            currentLaunchpadFolderPath = entry.path
            launchpadCurrentPage = 0
        } else {
            let url = URL(fileURLWithPath: entry.path)
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    public func executeQuickAction(_ shortcut: QuickActionShortcut) {
        switch shortcut.actionKind {
        case .toggleDarkMode:
            let src = "tell application \"System Events\" to tell appearance preferences to set dark mode to not dark mode"
            var err: NSDictionary?
            NSAppleScript(source: src)?.executeAndReturnError(&err)
            triggerLiveNotification(
                LiveNotificationPayload(
                    category: .systemStatus,
                    title: "系统外观已切换",
                    subtitle: "已执行快捷指令：深浅色外观切换",
                    sfSymbol: "moon.circle.fill",
                    accentHex: "#6366F1"
                )
            )
        case .interactiveScreenshot:
            if let url = URL(string: "shortcuts://run-shortcut?name=Screenshot"), NSWorkspace.shared.open(url) {
                // Handled via Shortcuts
            } else if Self.isRunningInAppSandbox {
                triggerLiveNotification(
                    LiveNotificationPayload(
                        category: .systemStatus,
                        title: "沙盒环境受限",
                        subtitle: "App Store 沙盒版请使用 ⌘⇧4 或添加「Screenshot」快捷指令",
                        sfSymbol: "lock.shield.fill",
                        accentHex: "#F59E0B"
                    )
                )
            } else {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
                proc.arguments = ["-i", "-c"]
                try? proc.run()
            }
        case .lockScreen:
            let src = "tell application \"System Events\" to keystroke \"q\" using {command down, control down}"
            var err: NSDictionary?
            NSAppleScript(source: src)?.executeAndReturnError(&err)
        case .cleanClipboard:
            if let plain = NSPasteboard.general.string(forType: .string) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(plain, forType: .string)
                triggerLiveNotification(
                    LiveNotificationPayload(
                        category: .systemStatus,
                        title: "剪贴板格式已净化",
                        subtitle: "已剥离富文本样式，保留纯文本 (\(plain.count) 字符)",
                        sfSymbol: "doc.on.clipboard.fill",
                        accentHex: "#10B981"
                    )
                )
            }
        case .toggleDesktopIcons:
            if Self.isRunningInAppSandbox {
                triggerLiveNotification(
                    LiveNotificationPayload(
                        category: .systemStatus,
                        title: "沙盒环境暂不支持隐藏桌面图标",
                        subtitle: "请使用 GitHub 开源直装版或通过 macOS 快捷指令执行",
                        sfSymbol: "lock.shield.fill",
                        accentHex: "#F59E0B"
                    )
                )
                return
            }
            var toggleSuccess = false
            let readProc = Process()
            readProc.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
            readProc.arguments = ["read", "com.apple.finder", "CreateDesktop"]
            let pipe = Pipe()
            readProc.standardOutput = pipe
            if (try? readProc.run()) != nil {
                readProc.waitUntilExit()
                let currentStr = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "true"
                let nextVal = (currentStr == "false" || currentStr == "0") ? "true" : "false"

                let writeProc = Process()
                writeProc.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
                writeProc.arguments = ["write", "com.apple.finder", "CreateDesktop", "-bool", nextVal]
                if (try? writeProc.run()) != nil {
                    writeProc.waitUntilExit()
                    let killProc = Process()
                    killProc.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
                    killProc.arguments = ["Finder"]
                    try? killProc.run()
                    toggleSuccess = true
                }
            }

            triggerLiveNotification(
                LiveNotificationPayload(
                    category: .systemStatus,
                    title: "桌面图标状态切换",
                    subtitle: toggleSuccess ? "演示纯净桌面模式已更新" : "如需深度隐藏桌面图标，可使用系统快捷指令或专注模式",
                    sfSymbol: "menubar.dock.rectangle",
                    accentHex: "#F59E0B"
                )
            )
        case .openActivityMonitor:
            let url = URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        case .triggerHydrationAlert:
            triggerSampleNotification(category: .hydration)
        case .openFloatingAICapsule:
            isFloatingAICapsuleVisible.toggle()
        }
    }

    // MARK: - AI Assistant & Agent Actions

    public func attachImagesForAI(urls: [URL]) {
        for url in urls {
            let path = url.path
            if !pendingAIImageAttachments.contains(path) {
                pendingAIImageAttachments.append(path)
            }
        }
        activeNotchTab = .aiChat
        expandIsland()
    }

    public func sendAIMessage(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty || !pendingAIImageAttachments.isEmpty else { return }

        let attachments = pendingAIImageAttachments
        pendingAIImageAttachments.removeAll()

        let priorHistory = aiMessages
        let userMsg = AIChatMessage(
            role: .user,
            content: trimmed.isEmpty ? "请分析拖入刘海的图片内容" : trimmed,
            modelBadge: "You",
            attachedImagePaths: attachments
        )
        aiMessages.append(userMsg)
        isAIGenerating = true

        let selectedModel = settings.selectedAIModel
        let baseURL = settings.customAIBaseURL
        let customModel = settings.customAIModelName
        let apiKey = settings.aiAPIKey
        let activeBadge = selectedModel == .customOpenAI
            ? (customModel.isEmpty ? "Custom-AI" : customModel)
            : selectedModel.displayName

        let streamingMsgId = UUID()
        var insertedStreamingBubble = false

        Task {
            let reply = await aiService.streamReply(
                prompt: userMsg.content,
                attachedImagePaths: attachments,
                history: priorHistory,
                model: selectedModel,
                customBaseURL: baseURL,
                customModelName: customModel,
                apiKey: apiKey,
                onDelta: { [weak self] partialText in
                    guard let self else { return }
                    if !insertedStreamingBubble {
                        insertedStreamingBubble = true
                        self.aiMessages.append(
                            AIChatMessage(
                                id: streamingMsgId,
                                role: .assistant,
                                content: partialText,
                                modelBadge: "\(activeBadge) · 生成中"
                            )
                        )
                    } else if let idx = self.aiMessages.firstIndex(where: { $0.id == streamingMsgId }) {
                        self.aiMessages[idx].content = partialText
                    }
                }
            )

            if insertedStreamingBubble,
               let idx = self.aiMessages.firstIndex(where: { $0.id == streamingMsgId }) {
                self.aiMessages[idx] = AIChatMessage(
                    id: streamingMsgId,
                    role: reply.role,
                    content: reply.content,
                    modelBadge: reply.modelBadge,
                    attachedImagePaths: reply.attachedImagePaths,
                    agentActionProposal: reply.agentActionProposal,
                    createdAt: reply.createdAt
                )
            } else {
                self.aiMessages.append(reply)
            }
            self.isAIGenerating = false
        }
    }

    public func approveAgentProposal(messageId: UUID) {
        guard let idx = aiMessages.firstIndex(where: { $0.id == messageId }),
              var proposal = aiMessages[idx].agentActionProposal else { return }

        proposal.isApproved = true
        aiMessages[idx].agentActionProposal = proposal

        switch proposal.actionType {
        case .createTodos:
            let lines = proposal.payloadText.components(separatedBy: .newlines)
            var addedCount = 0
            for line in lines {
                let cleaned = line.replacingOccurrences(of: #"^\s*(?:[-*•]|\d+[.)、])\s*"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces)
                if !cleaned.isEmpty {
                    addTodo(title: cleaned, categoryTag: "AI 规划", priority: .high)
                    addedCount += 1
                }
            }
            triggerLiveNotification(
                LiveNotificationPayload(
                    category: .systemStatus,
                    title: "AI Agent 已执行审批",
                    subtitle: "\(addedCount) 项规划任务已同步写入待办看板",
                    sfSymbol: "checkmark.seal.fill",
                    accentHex: "#10B981"
                )
            )
        case .appendQuickNote:
            settings.scratchpadText += "\n" + proposal.payloadText
            triggerLiveNotification(
                LiveNotificationPayload(
                    category: .systemStatus,
                    title: "AI Agent 已写入速记",
                    subtitle: "内容已追加至灵动方舱临时笔记",
                    sfSymbol: "note.text.badge.plus",
                    accentHex: "#F59E0B"
                )
            )
        case .startPomodoro:
            let requestedMinutes = Int(proposal.payloadText.trimmingCharacters(in: .whitespacesAndNewlines))
            if let mins = requestedMinutes, (5...120).contains(mins) {
                pomodoroConfig.focusMinutes = mins
            }
            resetPomodoro(to: .focus)
            isPomodoroRunning = true
            triggerLiveNotification(
                LiveNotificationPayload(
                    category: .pomodoroDone,
                    title: "AI Agent 已开启番茄钟",
                    subtitle: "\(pomodoroConfig.focusMinutes) 分钟深度专注倒计时已启动",
                    sfSymbol: "flame.fill",
                    accentHex: "#F97316"
                )
            )
        }
    }

    public func rejectAgentProposal(messageId: UUID) {
        guard let idx = aiMessages.firstIndex(where: { $0.id == messageId }),
              var proposal = aiMessages[idx].agentActionProposal else { return }
        proposal.isApproved = false
        aiMessages[idx].agentActionProposal = proposal
    }

    public func clearAIHistory() {
        aiMessages = Self.makeDefaultSampleAIMessages()
    }

    // MARK: - Weather & Notifications

    public func refreshWeather() async {
        let snap = await weatherService.fetchWeather(for: settings.weatherCity)
        self.weather = snap
    }

    public func triggerLiveNotification(_ payload: LiveNotificationPayload, playSoundOverride: Bool? = nil) {
        activeLiveNotification = payload
        notificationHistory.insert(payload, at: 0)
        if notificationHistory.count > 30 {
            notificationHistory = Array(notificationHistory.prefix(30))
        }

        let shouldPlaySound = playSoundOverride ?? settings.notificationSoundEnabled
        if shouldPlaySound && settings.notificationSoundEnabled {
            NSSound(named: NSSound.Name("Glass"))?.play()
        }

        notificationDismissWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.activeLiveNotification = nil
            }
        }
        notificationDismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.2, execute: work)
    }

    public func dismissLiveNotification() {
        notificationDismissWorkItem?.cancel()
        activeLiveNotification = nil
    }

    // MARK: - Developer Live Activity Bridge (`auranotch://`)

    public func updateLiveTask(_ task: LiveTaskActivity) {
        liveTaskDismissWorkItem?.cancel()
        activeLiveTask = task

        if task.state != .running {
            if settings.notificationSoundEnabled {
                NSSound(named: NSSound.Name(task.state == .success ? "Glass" : "Basso"))?.play()
            }
            let work = DispatchWorkItem { [weak self] in
                Task { @MainActor in
                    guard let self, self.activeLiveTask?.id == task.id else { return }
                    self.activeLiveTask = nil
                }
            }
            liveTaskDismissWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 6.0, execute: work)
        }
    }

    public func dismissLiveTask(id: String? = nil) {
        if let id, activeLiveTask?.id != id { return }
        liveTaskDismissWorkItem?.cancel()
        activeLiveTask = nil
    }

    @discardableResult
    public func handleURLCommand(_ url: URL) -> Bool {
        guard let command = NotchURLCommandParser.parse(url) else { return false }

        switch command {
        case .notify(let title, let subtitle, let accentHex, let sfSymbol):
            triggerLiveNotification(
                LiveNotificationPayload(
                    category: .systemStatus,
                    title: title,
                    subtitle: subtitle,
                    sfSymbol: sfSymbol,
                    accentHex: accentHex
                )
            )
        case .progress(let task):
            updateLiveTask(task)
        case .clearProgress(let id):
            dismissLiveTask(id: id)
        case .pomodoro(let action, let minutes, let taskTitle):
            if let minutes {
                pomodoroConfig.focusMinutes = minutes
            }
            if let taskTitle, !taskTitle.isEmpty {
                addTodo(title: taskTitle, categoryTag: "CLI", priority: .high)
                linkedTodoId = todos.first?.id
            }
            switch action {
            case .start:
                resetPomodoro(to: .focus)
                isPomodoroRunning = true
                triggerLiveNotification(
                    LiveNotificationPayload(
                        category: .pomodoroFocus,
                        title: "🍅 番茄专注已启动",
                        subtitle: "\(pomodoroConfig.focusMinutes) 分钟专注" + (taskTitle.map { " · \($0)" } ?? ""),
                        sfSymbol: "flame.fill",
                        accentHex: "#F97316"
                    )
                )
            case .pause:
                isPomodoroRunning = false
            case .reset:
                resetPomodoro(to: .focus)
            }
        case .ask(let prompt):
            activeNotchTab = .aiChat
            expandIsland()
            sendAIMessage(prompt)
        }
        return true
    }

    public func triggerSampleNotification(category: LiveNotificationPayload.NotificationCategory) {
        let payload: LiveNotificationPayload
        switch category {
        case .hydration:
            payload = LiveNotificationPayload(
                category: .hydration,
                title: "💧 喝水时间到啦",
                subtitle: "已连续工作 \(settings.hydrationIntervalMinutes) 分钟，补充 200ml 温水保持专注活力",
                sfSymbol: "drop.fill",
                accentHex: "#38BDF8"
            )
        case .sedentary:
            payload = LiveNotificationPayload(
                category: .sedentary,
                title: "🧘 久坐起立提醒",
                subtitle: "已久坐 \(settings.sedentaryIntervalMinutes) 分钟，转动肩颈远眺 30 秒吧",
                sfSymbol: "figure.walk",
                accentHex: "#10B981"
            )
        case .bedtime:
            payload = LiveNotificationPayload(
                category: .bedtime,
                title: "🌙 夜深助眠提醒",
                subtitle: "已到设定入睡时间 (\(settings.bedtimeHour):00)，调暗屏幕准备休息",
                sfSymbol: "moon.stars.fill",
                accentHex: "#8B5CF6"
            )
        case .weatherAlert:
            payload = LiveNotificationPayload(
                category: .weatherAlert,
                title: "🌤️ \(weather.city)实时天气提醒",
                subtitle: "当前 \(Int(weather.temperatureCelsius))°C \(weather.conditionText)，湿度 \(weather.humidityPercent)%",
                sfSymbol: weather.sfSymbol,
                accentHex: "#F59E0B"
            )
        case .charging:
            payload = LiveNotificationPayload(
                category: .charging,
                title: "⚡ 电源已连接 · 极速闪充中",
                subtitle: "当前电量 \(systemStatus.batteryPercent)% · 灵动能量守护中",
                sfSymbol: "bolt.batteryblock.fill",
                accentHex: "#22C55E"
            )
        case .systemStatus:
            payload = LiveNotificationPayload(
                category: .systemStatus,
                title: "🖥️ 系统性能状态正常",
                subtitle: "CPU 负载 \(systemStatus.cpuUsagePercent)% · 内存占用 \(systemStatus.memoryUsagePercent)% · ↓\(systemStatus.downloadSpeedText)",
                sfSymbol: "cpu.fill",
                accentHex: "#06B6D4"
            )
        case .activeApp:
            payload = LiveNotificationPayload(
                category: .activeApp,
                title: "🔄 前台联动：\(systemStatus.activeAppName)",
                subtitle: "已自动同步当前工作区上下文",
                sfSymbol: "app.connected.to.app.below.fill",
                accentHex: "#EC4899"
            )
        case .pomodoroDone:
            payload = LiveNotificationPayload(
                category: .pomodoroDone,
                title: "🍅 番茄专注目标达成",
                subtitle: "完成 1 个完整心流周期，今日累计专注再创新高",
                sfSymbol: "flame.fill",
                accentHex: "#F97316"
            )
        case .pomodoroFocus:
            payload = LiveNotificationPayload(
                category: .pomodoroFocus,
                title: "🎯 专注待办已就绪",
                subtitle: "已锁定心流任务，25 分钟倒计时开启",
                sfSymbol: "flame.fill",
                accentHex: "#F97316"
            )
        }
        triggerLiveNotification(payload)
    }

    // MARK: - Runtime Timers & Observers

    private func setupRuntimeTimersAndObservers() {
        mainTickerTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.handleOneSecondTick()
            }
        }

        subSecondVisualizerTimer = Timer.scheduledTimer(withTimeInterval: 0.18, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.handleVisualizerAndPetTick()
            }
        }

        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            Task { @MainActor in
                self?.handleActivatedApplication(app)
            }
        }
    }

    private func handleOneSecondTick() {
        tickCounter += 1
        tickPomodoroOneSecond()
        musicService.tick(deltaSeconds: 1.0, preferredSource: settings.preferredMusicSource) { [weak self] updatedTrack in
            guard let self else { return }
            if self.nowPlaying != updatedTrack {
                self.nowPlaying = updatedTrack
            }
        }
        if nowPlaying != musicService.track {
            nowPlaying = musicService.track
        }

        if tickCounter % 3 == 0 {
            let newSys = systemMonitor.sampleCurrentStatus()
            if settings.enableChargingAnimation && newSys.isCharging && !previousChargingState {
                triggerSampleNotification(category: .charging)
            }
            previousChargingState = newSys.isCharging
            systemStatus = newSys
        }

        if tickCounter % 60 == 0 {
            if settings.enableHydrationReminder {
                minutesSinceHydrationAlert += 1
                if minutesSinceHydrationAlert >= max(5, settings.hydrationIntervalMinutes) {
                    minutesSinceHydrationAlert = 0
                    triggerSampleNotification(category: .hydration)
                }
            }
            if settings.enableSedentaryReminder {
                minutesSinceSedentaryAlert += 1
                if minutesSinceSedentaryAlert >= max(10, settings.sedentaryIntervalMinutes) {
                    minutesSinceSedentaryAlert = 0
                    triggerSampleNotification(category: .sedentary)
                }
            }
            if settings.enableBedtimeReminder {
                let now = Date()
                let cal = Calendar.current
                let currentHour = cal.component(.hour, from: now)
                let todayKey = CalendarGridGenerator.dayKey(for: now, calendar: cal)
                if currentHour == settings.bedtimeHour && lastBedtimeAlertDayKey != todayKey {
                    lastBedtimeAlertDayKey = todayKey
                    triggerSampleNotification(category: .bedtime)
                }
            }
        }
    }

    private func handleVisualizerAndPetTick() {
        motion.tickSpectrum(
            isPlaying: nowPlaying.isPlaying,
            realSynthBars: musicService.sampleLiveSpectrumBars()
        )
        motion.tickPet(enabled: settings.notchPetStyle != .none)
    }

    private func handleActivatedApplication(_ app: NSRunningApplication?) {
        guard let app = app,
              let name = app.localizedName,
              let bundleId = app.bundleIdentifier,
              !name.contains("AuraNotch") else { return }

        let changed = (systemStatus.activeAppBundleId != bundleId)
        systemStatus.activeAppName = name
        systemStatus.activeAppBundleId = bundleId

        if changed && settings.enableActiveAppLinkageNotification && settings.rightWingMode == .activeAppLinkage && !isExpanded {
            triggerSampleNotification(category: .activeApp)
        }
    }

    // MARK: - Persistence

    private struct PersistedBundle: Codable {
        var settings: AuraNotchSettings
        var todos: [TodoItem]
        var pomodoroConfig: PomodoroConfiguration
        var pomodoroSessions: [PomodoroSessionRecord]
        var focusMinutesByDayKey: [String: Int]
        var fileShelfItems: [FileShelfItem]
        var pinnedAppPaths: Set<String>
        var aiMessages: [AIChatMessage]
    }

    public func saveStateToDisk(immediate: Bool = false) {
        guard !isSavingSuppressed else { return }
        if debounceDiskWrites && !immediate {
            debouncedSaveWorkItem?.cancel()
            let work = DispatchWorkItem { [weak self] in
                Task { @MainActor in
                    self?.writeBundleImmediately()
                }
            }
            debouncedSaveWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
        } else {
            writeBundleImmediately()
        }
    }

    private func writeBundleImmediately() {
        guard !isSavingSuppressed else { return }
        let bundle = PersistedBundle(
            settings: settings,
            todos: todos,
            pomodoroConfig: pomodoroConfig,
            pomodoroSessions: pomodoroSessions,
            focusMinutesByDayKey: focusMinutesByDayKey,
            fileShelfItems: fileShelfItems,
            pinnedAppPaths: pinnedAppPaths,
            aiMessages: aiMessages
        )
        if let data = try? JSONEncoder().encode(bundle) {
            try? data.write(to: storageFileURL, options: .atomic)
        }
    }

    private func loadStateFromDisk() {
        guard let data = try? Data(contentsOf: storageFileURL),
              let bundle = try? JSONDecoder().decode(PersistedBundle.self, from: data) else {
            return
        }
        isSavingSuppressed = true
        defer { isSavingSuppressed = false }

        self.settings = bundle.settings
        self.todos = bundle.todos
        self.pomodoroConfig = bundle.pomodoroConfig
        self.pomodoroRemainingSeconds = bundle.pomodoroConfig.durationSeconds(for: pomodoroPhase)
        self.pomodoroSessions = bundle.pomodoroSessions
        self.focusMinutesByDayKey = bundle.focusMinutesByDayKey
        self.fileShelfItems = bundle.fileShelfItems
        self.pinnedAppPaths = bundle.pinnedAppPaths
        if !bundle.aiMessages.isEmpty {
            self.aiMessages = bundle.aiMessages
        }
        if !bundle.settings.customLyricsLRC.isEmpty {
            musicService.updateCustomLyrics(bundle.settings.customLyricsLRC)
            self.nowPlaying = musicService.track
        }
    }

    /// Migrates any legacy plaintext `aiAPIKey` from the JSON state file into macOS Keychain
    /// and rewrites the JSON immediately so plaintext secrets never remain on disk.
    private func hydrateAndMigrateAPIKey() {
        let legacyKey = settings.aiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !legacyKey.isEmpty {
            secretStore.writeSecret(legacyKey, account: AuraNotchSecretAccount.aiAPIKey)
            writeBundleImmediately()
            return
        }

        if let storedKey = secretStore.readSecret(account: AuraNotchSecretAccount.aiAPIKey), !storedKey.isEmpty {
            isSavingSuppressed = true
            settings.aiAPIKey = storedKey
            isSavingSuppressed = false
        }
    }

    // MARK: - Default Seed Data

    private static func makeDefaultSampleTodos() -> [TodoItem] {
        let cal = Calendar.current
        let now = Date()
        return [
            TodoItem(
                title: "体验 AuraNotch 灵动方舱与流光声域歌词",
                notes: "将鼠标移至屏幕顶部刘海区域即可丝滑展开，支持固定展开态与双指滑动切换标签页。",
                categoryTag: "核心体验",
                priority: .urgent,
                status: .inProgress,
                dueDate: now,
                estimatedPomodoros: 2,
                completedPomodoros: 1
            ),
            TodoItem(
                title: "测试拖拽文件或图片到刘海暂存箱",
                notes: "支持图片一键压缩转换 PNG/JPEG 以及多文件打包 ZIP、隔空投送。",
                categoryTag: "效率工具",
                priority: .high,
                status: .backlog,
                dueDate: now,
                estimatedPomodoros: 1,
                completedPomodoros: 0
            ),
            TodoItem(
                title: "使用 Option+1 呼出 AI 悬浮胶囊协作",
                notes: "支持 DeepSeek V3/R1、Qwen、GLM-4.5 及 AI Agent 审批自动生成待办。",
                categoryTag: "AI 智脑",
                priority: .medium,
                status: .backlog,
                dueDate: cal.date(byAdding: .day, value: 1, to: now) ?? now,
                estimatedPomodoros: 2,
                completedPomodoros: 0
            ),
            TodoItem(
                title: "优化多屏幕刘海高度与非激活悬停交互",
                notes: "已默认开启非抢占式 NSPanel 与外接屏幕菜单栏等高对齐。",
                categoryTag: "架构升级",
                priority: .high,
                status: .completed,
                dueDate: cal.date(byAdding: .day, value: -1, to: now) ?? now,
                completedAt: now.addingTimeInterval(-7200),
                estimatedPomodoros: 2,
                completedPomodoros: 2
            )
        ]
    }

    private static func makeDefaultSampleFocusMap() -> [String: Int] {
        let cal = Calendar.current
        let today = Date()
        var map: [String: Int] = [:]
        let sampleMinutes = [50, 75, 25, 100, 50, 0, 75, 95, 45, 60]
        for (offset, mins) in sampleMinutes.enumerated() {
            if let d = cal.date(byAdding: .day, value: -offset, to: today), mins > 0 {
                map[CalendarGridGenerator.dayKey(for: d, calendar: cal)] = mins
            }
        }
        return map
    }

    private static func makeDefaultSampleAIMessages() -> [AIChatMessage] {
        [
            AIChatMessage(
                role: .assistant,
                content: "👋 您好！我是 **AuraNotch 流光智脑**。支持 **DeepSeek-V3/R1、Qwen、GLM-4.5、Doubao** 等多模型切换。\n\n您可以直接向我提问、拖拽图片到刘海分析，或让我帮您**拆解今日待办计划**（支持 AI Agent 一键审批上岛）！",
                modelBadge: "DeepSeek-V3 · 灵动智脑",
                agentActionProposal: AIAgentActionProposal(
                    actionType: .createTodos,
                    title: "AI Agent 提议：一键导入今日 3 项高效心流待办",
                    payloadText: "1. 梳理今日核心产出目标 (MIT)\n2. 开启 25 分钟番茄钟深度推进\n3. 整理今日灵感速记并归档"
                )
            )
        ]
    }
}
