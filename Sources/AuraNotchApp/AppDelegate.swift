import AppKit
import SwiftUI
import AuraNotchCore

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    public let store = AuraNotchStore()
    private var notchController: NotchWindowController?
    private var aiCapsuleController: FloatingAICapsuleController?
    private var danmakuController: LyricDanmakuController?
    private var studioWindow: NSWindow?
    private var statusItem: NSStatusItem?

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)

        if let iconPath = Bundle.main.path(forResource: "AppIcon", ofType: "icns"),
           let iconImg = NSImage(contentsOfFile: iconPath) {
            NSApp.applicationIconImage = iconImg
        }

        notchController = NotchWindowController(store: store) { [weak self] in
            self?.openStudioWindow()
        }
        aiCapsuleController = FloatingAICapsuleController(store: store)
        danmakuController = LyricDanmakuController(store: store)

        setupMenuBarStatusItem()
        openStudioWindow()

        // Expand the Notch island briefly on first launch or show a welcome notification
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
            self?.store.triggerLiveNotification(
                LiveNotificationPayload(
                    category: .systemStatus,
                    title: AuraL10n.t("✨ AuraNotch 流光效率岛已就绪", en: "✨ AuraNotch Ready"),
                    subtitle: AuraL10n.t(
                        "将鼠标移至屏幕顶部刘海区域即可丝滑展开 6 大生产力场景",
                        en: "Hover over the top notch or press Option + ~ to expand your workspace"
                    ),
                    sfSymbol: "sparkles",
                    accentHex: "#38BDF8"
                )
            )
        }
    }

    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if studioWindow?.isVisible != true {
            openStudioWindow()
        } else {
            studioWindow?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
        return true
    }

    public func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            _ = store.handleURLCommand(url)
        }
    }

    public func openStudioWindow() {
        if let existing = studioWindow {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1020, height: 680),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = AuraL10n.t("AuraNotch - 灵动效率岛控制台", en: "AuraNotch Studio")
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        window.contentView = NSHostingView(rootView: StudioMainWindowView(store: store))
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.studioWindow = window
    }

    public func windowWillClose(_ notification: Notification) {
        if let closing = notification.object as? NSWindow, closing === studioWindow {
            closing.contentView = nil
            studioWindow = nil
        }
    }

    private func setupMenuBarStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let btn = item.button {
            btn.image = NSImage(systemSymbolName: "sparkles.rectangle.stack.fill", accessibilityDescription: "AuraNotch")
        }

        let menu = NSMenu()

        let expandItem = NSMenuItem(title: AuraL10n.t("展开 / 收起顶部灵动岛", en: "Toggle Notch Island"), action: #selector(toggleIslandMenuAction), keyEquivalent: "e")
        expandItem.target = self
        menu.addItem(expandItem)

        let pinItem = NSMenuItem(title: AuraL10n.t("锁定 / 解锁灵动岛展开状态", en: "Pin / Unpin Expanded Notch"), action: #selector(togglePinMenuAction), keyEquivalent: "p")
        pinItem.target = self
        menu.addItem(pinItem)

        menu.addItem(.separator())

        let pomodoroItem = NSMenuItem(title: AuraL10n.t("开始 / 暂停 番茄钟专注", en: "Start / Pause Pomodoro"), action: #selector(togglePomodoroMenuAction), keyEquivalent: "t")
        pomodoroItem.target = self
        menu.addItem(pomodoroItem)

        let musicItem = NSMenuItem(title: AuraL10n.t("播放 / 暂停 流光声域音景", en: "Play / Pause Music & Soundscape"), action: #selector(toggleMusicMenuAction), keyEquivalent: "m")
        musicItem.target = self
        menu.addItem(musicItem)

        let aiItem = NSMenuItem(title: AuraL10n.t("唤起桌面 AI 悬浮胶囊 (⌥+1)", en: "Toggle AI Floating Capsule (⌥+1)"), action: #selector(toggleAICapsuleMenuAction), keyEquivalent: "")
        aiItem.target = self
        menu.addItem(aiItem)

        menu.addItem(.separator())

        let studioItem = NSMenuItem(title: AuraL10n.t("打开 AuraNotch · 流光岛主控制台…", en: "Open AuraNotch Studio…"), action: #selector(openStudioMenuAction), keyEquivalent: ",")
        studioItem.target = self
        menu.addItem(studioItem)

        let updateItem = NSMenuItem(title: AuraL10n.t("检查新版本更新…", en: "Check for Updates…"), action: #selector(checkForUpdatesMenuAction), keyEquivalent: "")
        updateItem.target = self
        menu.addItem(updateItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: AuraL10n.t("退出 AuraNotch", en: "Quit AuraNotch"), action: #selector(quitMenuAction), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
        self.statusItem = item
    }

    @objc private func toggleIslandMenuAction() {
        if store.isExpanded {
            store.isPinnedExpanded = false
            store.collapseIslandIfNotPinned()
        } else {
            store.expandIsland()
        }
    }

    @objc private func togglePinMenuAction() {
        store.togglePinExpanded()
    }

    @objc private func togglePomodoroMenuAction() {
        store.startOrPausePomodoro()
    }

    @objc private func toggleMusicMenuAction() {
        store.togglePlayPauseMusic()
    }

    @objc private func toggleAICapsuleMenuAction() {
        store.isFloatingAICapsuleVisible.toggle()
    }

    @objc private func openStudioMenuAction() {
        openStudioWindow()
    }

    @objc private func checkForUpdatesMenuAction() {
        Task { [weak self] in
            guard let self else { return }
            await self.store.checkForUpdates(manual: true)
            if self.store.availableUpdate != nil {
                self.store.activeStudioSection = .shortcutsAbout
                self.openStudioWindow()
            }
        }
    }

    @objc private func quitMenuAction() {
        NSApp.terminate(nil)
    }
}
