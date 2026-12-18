import SwiftUI
import AppKit

@main
struct CadenceApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1460, height: 940)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .appInfo) {
                Button("Ambient Mode") { appDelegate.openAmbient() }
                    .keyboardShortcut("a", modifiers: [.command, .shift])
            }
        }
    }
}

final class OverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var ambientWindow: NSWindow?
    private var keyMonitor: Any?
    private var activity: NSObjectProtocol?
    private var menuTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        configureMainWindow()
        setupStatusItem()

        UsageModel.shared.onStatusUpdate = { [weak self] in
            self?.updateStatusTitle()
        }
        UsageModel.shared.start()
        updateStatusTitle()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAmbientNote),
            name: openAmbientNotification,
            object: nil
        )

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53, self?.ambientWindow != nil {
                self?.closeAmbient()
                return nil
            }
            if event.modifierFlags.contains([.command, .shift]),
               event.charactersIgnoringModifiers?.lowercased() == "a" {
                self?.openAmbient()
                return nil
            }
            return event
        }

        NSApp.activate(ignoringOtherApps: true)

        if ProcessInfo.processInfo.environment["CADENCE_AMBIENT"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.openAmbient()
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        closeAmbient()
        if let monitor = keyMonitor { NSEvent.removeMonitor(monitor) }
    }

    // MARK: - Main window

    private func configureMainWindow() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            guard let w = NSApp.windows.first(where: { $0 !== self?.ambientWindow && $0.canBecomeMain }) else { return }
            w.title = "Cadence"
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.styleMask.insert(.fullSizeContentView)
            w.isMovableByWindowBackground = true
            w.backgroundColor = NSColor(red: 0.024, green: 0.027, blue: 0.047, alpha: 1)
            w.minSize = NSSize(width: 1180, height: 780)
            w.isReleasedWhenClosed = false
            let size = NSSize(width: 1460, height: 940)
            if let screen = NSScreen.main {
                let f = screen.visibleFrame
                let origin = NSPoint(x: f.midX - size.width / 2, y: f.midY - size.height / 2)
                w.setFrame(NSRect(origin: origin, size: size), display: true)
            }
            w.makeKeyAndOrderFront(nil)
        }
    }

    @objc private func openMain() {
        NSApp.activate(ignoringOtherApps: true)
        if let w = NSApp.windows.first(where: { $0 !== ambientWindow && $0.canBecomeMain }) {
            w.makeKeyAndOrderFront(nil)
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    // MARK: - Ambient mode

    @objc private func handleAmbientNote() {
        openAmbient()
    }

    @objc func openAmbient() {
        if let existing = ambientWindow {
            existing.makeKeyAndOrderFront(nil)
            return
        }
        guard let screen = NSScreen.main else { return }

        let w = OverlayWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        w.level = .mainMenu + 3
        w.backgroundColor = .black
        w.isOpaque = true
        w.hasShadow = false
        w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        w.contentView = NSHostingView(rootView: AmbientView(model: UsageModel.shared, onClose: { [weak self] in
            self?.closeAmbient()
        }))
        w.makeKeyAndOrderFront(nil)
        ambientWindow = w
        NSApp.activate(ignoringOtherApps: true)
        NSCursor.hide()
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .idleDisplaySleepDisabled],
            reason: "Cadence Ambient Mode"
        )
    }

    func closeAmbient() {
        guard ambientWindow != nil else { return }
        ambientWindow?.orderOut(nil)
        ambientWindow = nil
        NSCursor.unhide()
        if let a = activity {
            ProcessInfo.processInfo.endActivity(a)
            activity = nil
        }
        NSApp.activate(ignoringOtherApps: true)
        if let w = NSApp.windows.first(where: { $0.canBecomeMain }) {
            w.makeKeyAndOrderFront(nil)
        }
    }

    // MARK: - Menu bar

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "circle.hexagongrid.fill", accessibilityDescription: "Cadence")
            button.imagePosition = .imageLeading
            button.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        }
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
        updateStatusTitle()

        let timer = Timer(timeInterval: 15, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.updateStatusTitle() }
        }
        RunLoop.main.add(timer, forMode: .common)
        menuTimer = timer
    }

    private func updateStatusTitle() {
        guard let button = statusItem?.button else { return }
        let total = UsageModel.shared.today.totalSeconds
        if total >= 60 {
            button.title = " " + Fmt.hm(total)
        } else {
            button.title = ""
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let model = UsageModel.shared

        let header = NSMenuItem(title: "Today · \(Fmt.hm(model.today.totalSeconds)) on screen", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        if let top = model.today.topApp {
            let item = NSMenuItem(title: "\(top.name) · \(Fmt.hm(top.seconds))", action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }
        if model.today.focusSeconds >= 60 {
            let item = NSMenuItem(title: "Deep focus · \(Fmt.hm(model.today.focusSeconds))", action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }

        menu.addItem(.separator())

        let open = NSMenuItem(title: "Open Cadence", action: #selector(openMain), keyEquivalent: "o")
        open.target = self
        menu.addItem(open)

        let ambient = NSMenuItem(title: "Ambient Mode", action: #selector(openAmbient), keyEquivalent: "a")
        ambient.keyEquivalentModifierMask = [.command, .shift]
        ambient.target = self
        menu.addItem(ambient)

        if !model.screenTimeImported {
            menu.addItem(.separator())
            let connect = NSMenuItem(title: "Connect Apple Screen Time…", action: #selector(openFullDiskAccess), keyEquivalent: "")
            connect.target = self
            menu.addItem(connect)
        }

        menu.addItem(.separator())
        let quitItem = NSMenuItem(title: "Quit Cadence", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func openFullDiskAccess() {
        UsageModel.shared.openFullDiskAccessSettings()
    }
}
