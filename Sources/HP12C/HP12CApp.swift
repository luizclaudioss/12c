import SwiftUI
import AppKit
import HP12CCore

@MainActor
final class WindowChromeController: NSObject {
    private weak var window: NSWindow?
    private weak var trackedView: NSView?
    private var trackingArea: NSTrackingArea?
    private var eventMonitor: Any?
    private var resignObserver: NSObjectProtocol?

    func attach(to window: NSWindow) {
        guard self.window !== window else { return }
        detach()
        self.window = window

        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask.insert(.fullSizeContentView)
        window.isMovableByWindowBackground = false
        window.contentMinSize = NSSize(width: 600, height: 400)
        window.contentAspectRatio = NSSize(width: 900, height: 600)

        let cur = window.frame.size
        let targetW = max(600.0, cur.width)
        let targetH = round(targetW * (2.0 / 3.0))
        if abs(cur.width - targetW) > 1 || abs(cur.height - targetH) > 1 {
            window.setContentSize(NSSize(width: targetW, height: targetH))
        }

        setButtonsVisible(false)

        if let rootView = window.contentView?.superview ?? window.contentView {
            let area = NSTrackingArea(
                rect: .zero,
                options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
                owner: self,
                userInfo: nil
            )
            rootView.addTrackingArea(area)
            self.trackedView = rootView
            self.trackingArea = area
        }

        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .mouseExited]) { [weak self] event in
            self?.handleMouseEvent(event)
            return event
        }

        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.setButtonsVisible(false)
            }
        }
    }

    func detach() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
        if let observer = resignObserver {
            NotificationCenter.default.removeObserver(observer)
            resignObserver = nil
        }
        if let view = trackedView, let area = trackingArea {
            view.removeTrackingArea(area)
        }
        trackedView = nil
        trackingArea = nil
        window = nil
    }

    @objc func mouseMoved(with event: NSEvent) {
        handleMouseEvent(event)
    }

    @objc func mouseExited(with event: NSEvent) {
        setButtonsVisible(false)
    }

    private func handleMouseEvent(_ event: NSEvent) {
        guard let window else { return }
        if event.type == .mouseExited {
            let mouseScreen = NSEvent.mouseLocation
            let hotRect = hotZoneScreenRect(for: window)
            setButtonsVisible(hotRect.contains(mouseScreen))
            return
        }
        guard event.window === window else {
            setButtonsVisible(false)
            return
        }
        let loc = event.locationInWindow
        let h = window.frame.height
        let inHotZone = loc.x >= 0 && loc.x <= 88 && loc.y >= h - 36 && loc.y <= h
        setButtonsVisible(inHotZone)
    }

    private func hotZoneScreenRect(for window: NSWindow) -> NSRect {
        let f = window.frame
        return NSRect(x: f.minX, y: f.maxY - 36, width: 88, height: 36)
    }

    private func setButtonsVisible(_ visible: Bool) {
        guard let window else { return }
        for btnType: NSWindow.ButtonType in [.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(btnType)?.isHidden = !visible
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var viewModel: CalculatorViewModel?
    let chromeController = WindowChromeController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let icon = NSImage(contentsOf: url) {
            NSApp.applicationIconImage = icon
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        chromeController.detach()
        viewModel?.saveState()
    }
}

@main
struct HP12CApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var viewModel = CalculatorViewModel()

    var body: some Scene {
        WindowGroup("HP 12C") {
            CalculatorView(viewModel: viewModel)
                .onAppear {
                    appDelegate.viewModel = viewModel
                    DispatchQueue.main.async {
                        if let window = NSApp.windows.first {
                            appDelegate.chromeController.attach(to: window)
                        }
                    }
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 900, height: 600)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .pasteboard) {
                Button("Copiar X") {
                    let text = viewModel.copyXString()
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                }
                .keyboardShortcut("c", modifiers: .command)

                Button("Colar em X") {
                    if let text = NSPasteboard.general.string(forType: .string) {
                        viewModel.pasteFromString(text)
                    }
                }
                .keyboardShortcut("v", modifiers: .command)
            }

            CommandMenu("Calculadora") {
                Toggle("Conversão de taxa (R/S)", isOn: Binding(
                    get: { viewModel.isRateConversionEnabled },
                    set: { _ in viewModel.toggleRateConversion() }
                ))
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Divider()

                Button("Alternar separador decimal (ON + .)") {
                    viewModel.toggleSeparator()
                }
                Button("Reset da memória contínua (ON + −)") {
                    viewModel.resetContinuousMemory()
                }
            }

            CommandGroup(replacing: .help) {
                Button("Atalhos de teclado") {
                    viewModel.showingShortcuts = true
                }
            }
        }
    }
}
