import SwiftUI
import AppKit
import PapayaCore

@main
struct PapayaPowerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var model = AppModel.shared
    @AppStorage(Pref.menuBarEnabled) private var menuBarEnabled = true

    var body: some Scene {
        // The PapayaPower window: the tabbed view the menu bar panel expands into.
        Window("PapayaPower", id: "main") {
            MenuBarContent()
                .environmentObject(model)
                .background(WindowBridgeInstaller())
        }
        .windowResizability(.contentSize)

        // Every detail: overview, lifetime, raw keys, network, UPS, and the history.
        Window(tr("Détails PapayaPower"), id: "details") {
            MainView()
                .environmentObject(model)
                .frame(minWidth: 760, minHeight: 520)
        }
        .defaultSize(width: 900, height: 620)
        .commands {
            CommandGroup(after: .newItem) {
                Button(tr("Enregistrer le relevé")) {
                    if let m = model.mac { model.saveNow(m) }
                }
                .keyboardShortcut("s")
                .disabled(model.mac == nil)
            }
            CommandGroup(replacing: .printItem) {
                Button(tr("Imprimer le rapport…")) { ReportPrinter.print(model.mac) }
                    .keyboardShortcut("p")
                    .disabled(model.mac == nil)
            }
            CommandGroup(replacing: .help) {
                Button(tr("Aide \(SocleApp.name)")) { HelpWindow.shared.show() }.keyboardShortcut("?")
            }
            CommandMenu(tr("Appareils")) {
                Button(tr("Actualiser")) { model.refresh() }.keyboardShortcut("r")
                Button(tr("Chercher les iPhone et iPad")) { model.scanIOS() }.keyboardShortcut("r", modifiers: [.command, .shift])
            }
        }

        Settings {
            SettingsView()
                .environmentObject(model)
        }

        MenuBarExtra(isInserted: $menuBarEnabled) {
            CompactMenuView()
                .environmentObject(model)
                .background(WindowBridgeInstaller())
        } label: {
            MenuBarLabel()
                .environmentObject(model)
                .background(WindowBridgeInstaller())
        }
        .menuBarExtraStyle(.window)
    }
}

/// Dock icon, separate from the menu bar item. `LSUIElement` in the plist would hide the Dock
/// for good; the policy is applied at launch (before the icon is drawn) and again when the
/// setting changes. Accessory = menu bar only. Regular = Dock icon.
@MainActor
enum Presence {
    static func apply() {
        Pref.registerDefaults()
        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: Pref.menuBarEnabled) && !defaults.bool(forKey: Pref.dockIconEnabled) {
            defaults.set(true, forKey: Pref.menuBarEnabled)
        }
        let showDock = defaults.bool(forKey: Pref.dockIconEnabled)
        let policy: NSApplication.ActivationPolicy = showDock ? .regular : .accessory
        guard NSApp.activationPolicy() != policy else { return }
        let keepWindows = NSApp.windows.contains { $0.isVisible }
        NSApp.setActivationPolicy(policy)
        if showDock || keepWindows {
            NSApp.unhide(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}

/// `openWindow` only exists inside a scene. The installer captures it; a Dock click with no
/// window falls back to the Window menu item SwiftUI creates for the "PapayaPower" scene
/// (the menu's own title follows the system language, the item title does not).
@MainActor
enum WindowBridge {
    static var openMain: (() -> Void)?

    static func open() {
        if let openMain {
            openMain()
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        if let item = menuItem(titled: "PapayaPower") {
            NSApp.sendAction(item.action!, to: item.target, from: item)
            return
        }
        DispatchQueue.main.async {
            if let openMain { openMain(); return }
            if let item = menuItem(titled: "PapayaPower") {
                NSApp.sendAction(item.action!, to: item.target, from: item)
            }
        }
    }

    private static func menuItem(titled title: String) -> NSMenuItem? {
        guard let menu = NSApp.mainMenu else { return nil }
        for top in menu.items {
            if let item = top.submenu?.item(withTitle: title), item.action != nil { return item }
        }
        return nil
    }
}

struct WindowBridgeInstaller: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Color.clear
            .onAppear {
                WindowBridge.openMain = {
                    NSApp.activate(ignoringOtherApps: true)
                    openWindow(id: "main")
                }
            }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// `open -a` can deliver reopen in the same breath as launch. A dock click comes later.
    private var launchTime = Date.distantFuture

    func applicationWillFinishLaunching(_ notification: Notification) {
        Presence.apply()
        Appearance.apply()
        Journal.add("launch \(AppModel.version) (\(AppModel.build))")
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        launchTime = Date()
        let menu = UserDefaults.standard.bool(forKey: Pref.menuBarEnabled)
        Presence.apply()
        DispatchQueue.main.async { Presence.apply() }
        // Dock only: nothing is on screen until the window opens. The menu bar label,
        // which usually captures openWindow, is not inserted.
        if !menu {
            DispatchQueue.main.async { WindowBridge.open() }
        } else if !UserDefaults.standard.bool(forKey: Pref.dockIconEnabled) {
            // SwiftUI puts the main window back on the next launch (identifier "main")
            // without calling reopen and without a Saved Application State folder.
            // Measured on the Mac Pro, build 17: ApplePersistenceIgnoreState did not stop it.
            for delay in [0.0, 0.4, 1.0] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    Self.closeRestoredMainWindow()
                }
            }
        }
    }

    /// Closes the restored "main" scene. Leaves the menu-bar panel alone (different window).
    static func closeRestoredMainWindow() {
        for w in NSApp.windows {
            guard let raw = w.identifier?.rawValue else { continue }
            if raw == "main" || raw.hasPrefix("main-") { w.close() }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard !flag, Date().timeIntervalSince(launchTime) > 1.5 else { return true }
        let dock = UserDefaults.standard.bool(forKey: Pref.dockIconEnabled)
        let menu = UserDefaults.standard.bool(forKey: Pref.menuBarEnabled)
        if dock || !menu { WindowBridge.open() }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Menu bar on: keep running after the window closes. Dock only: quit, like any app.
        Pref.registerDefaults()
        return !UserDefaults.standard.bool(forKey: Pref.menuBarEnabled)
    }
}
