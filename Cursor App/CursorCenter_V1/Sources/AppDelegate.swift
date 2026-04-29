import AppKit
import Carbon
import CoreGraphics

private enum DefaultsKey {
    static let keyCode = "hotkey.keyCode"
    static let carbonModifiers = "hotkey.carbonModifiers"
    static let targetMode = "target.mode"
    static let targetDisplayIndex = "target.displayIndex"
    static let autoDetectDisplays = "displays.autoDetect"
    static let manualDisplayCount = "displays.manualCount"
    static let centerMainOnLaunch = "startup.centerMainOnLaunch"
}

private enum TargetMode: Int {
    case mainDisplay = 0
    case displayWithCursor = 1
    case numberedDisplay = 2
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow!
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let defaults = UserDefaults.standard
    private var hotKeyRef: EventHotKeyRef?
    private var hotKeyHandler: EventHandlerRef?
    private var keyCaptureMonitor: Any?

    private let shortcutButton = NSButton(title: "", target: nil, action: nil)
    private let targetPopup = NSPopUpButton()
    private let autoDetectCheckbox = NSButton(checkboxWithTitle: "Detect displays automatically", target: nil, action: nil)
    private let manualCountStepper = NSStepper()
    private let manualCountLabel = NSTextField(labelWithString: "")
    private let runAtLoginCheckbox = NSButton(checkboxWithTitle: "Start at login", target: nil, action: nil)
    private let centerOnLaunchCheckbox = NSButton(checkboxWithTitle: "Center cursor on main display when app starts", target: nil, action: nil)
    private let statusLabel = NSTextField(labelWithString: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        registerDefaultSettings()
        buildMenu()
        buildWindow()
        refreshControls()
        registerHotKey()

        if defaults.bool(forKey: DefaultsKey.centerMainOnLaunch) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                self.centerCursor(targetMode: .mainDisplay)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        unregisterHotKey()
        if let monitor = keyCaptureMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    private func registerDefaultSettings() {
        defaults.register(defaults: [
            DefaultsKey.keyCode: UInt32(kVK_ANSI_C),
            DefaultsKey.carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
            DefaultsKey.targetMode: TargetMode.mainDisplay.rawValue,
            DefaultsKey.targetDisplayIndex: 0,
            DefaultsKey.autoDetectDisplays: true,
            DefaultsKey.manualDisplayCount: 2,
            DefaultsKey.centerMainOnLaunch: true
        ])
    }

    private func buildMenu() {
        statusItem.button?.title = "CursorC"
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Center Cursor Now", action: #selector(centerNow), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Preferences...", action: #selector(showPreferences), keyEquivalent: ","))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q"))
        statusItem.menu = menu
    }

    private func buildWindow() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 330),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "CursorC"
        window.center()

        let root = NSStackView()
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 16
        root.edgeInsets = NSEdgeInsets(top: 22, left: 24, bottom: 22, right: 24)
        root.translatesAutoresizingMaskIntoConstraints = false

        let title = NSTextField(labelWithString: "CursorC")
        title.font = NSFont.boldSystemFont(ofSize: 20)

        let subtitle = NSTextField(wrappingLabelWithString: "Use a global shortcut to move the pointer to the center of a selected display.")
        subtitle.textColor = .secondaryLabelColor

        shortcutButton.target = self
        shortcutButton.action = #selector(captureShortcut)
        shortcutButton.bezelStyle = .rounded

        autoDetectCheckbox.target = self
        autoDetectCheckbox.action = #selector(settingsChanged)

        manualCountStepper.minValue = 1
        manualCountStepper.maxValue = 8
        manualCountStepper.increment = 1
        manualCountStepper.target = self
        manualCountStepper.action = #selector(settingsChanged)

        targetPopup.target = self
        targetPopup.action = #selector(settingsChanged)

        runAtLoginCheckbox.target = self
        runAtLoginCheckbox.action = #selector(toggleRunAtLogin)

        centerOnLaunchCheckbox.target = self
        centerOnLaunchCheckbox.action = #selector(settingsChanged)

        statusLabel.textColor = .secondaryLabelColor

        root.addArrangedSubview(title)
        root.addArrangedSubview(subtitle)
        root.addArrangedSubview(row(label: "Shortcut", control: shortcutButton))
        root.addArrangedSubview(row(label: "Move pointer to", control: targetPopup))
        root.addArrangedSubview(autoDetectCheckbox)
        root.addArrangedSubview(row(label: "Manual display count", control: manualCountRow()))
        root.addArrangedSubview(runAtLoginCheckbox)
        root.addArrangedSubview(centerOnLaunchCheckbox)
        root.addArrangedSubview(statusLabel)

        let testButton = NSButton(title: "Center Cursor Now", target: self, action: #selector(centerNow))
        testButton.bezelStyle = .rounded
        root.addArrangedSubview(testButton)

        window.contentView = NSView()
        window.contentView?.addSubview(root)
        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: window.contentView!.leadingAnchor),
            root.trailingAnchor.constraint(equalTo: window.contentView!.trailingAnchor),
            root.topAnchor.constraint(equalTo: window.contentView!.topAnchor),
            root.bottomAnchor.constraint(equalTo: window.contentView!.bottomAnchor)
        ])
    }

    private func row(label: String, control: NSView) -> NSStackView {
        let row = NSStackView()
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 12

        let text = NSTextField(labelWithString: label)
        text.widthAnchor.constraint(equalToConstant: 140).isActive = true

        row.addArrangedSubview(text)
        row.addArrangedSubview(control)
        return row
    }

    private func manualCountRow() -> NSStackView {
        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 10
        stack.addArrangedSubview(manualCountStepper)
        stack.addArrangedSubview(manualCountLabel)
        return stack
    }

    private func refreshControls() {
        shortcutButton.title = shortcutDescription()
        autoDetectCheckbox.state = defaults.bool(forKey: DefaultsKey.autoDetectDisplays) ? .on : .off
        centerOnLaunchCheckbox.state = defaults.bool(forKey: DefaultsKey.centerMainOnLaunch) ? .on : .off
        manualCountStepper.integerValue = defaults.integer(forKey: DefaultsKey.manualDisplayCount)
        manualCountLabel.stringValue = "\(manualCountStepper.integerValue)"
        manualCountStepper.isEnabled = autoDetectCheckbox.state != .on
        runAtLoginCheckbox.state = launchAgentExists() ? .on : .off
        rebuildTargetPopup()
        updateStatus()
    }

    private func rebuildTargetPopup() {
        let selectedMode = TargetMode(rawValue: defaults.integer(forKey: DefaultsKey.targetMode)) ?? .mainDisplay
        let selectedIndex = defaults.integer(forKey: DefaultsKey.targetDisplayIndex)
        let displayCount = configuredDisplayCount()

        targetPopup.removeAllItems()
        targetPopup.addItem(withTitle: "Main display")
        targetPopup.lastItem?.representedObject = [TargetMode.mainDisplay.rawValue, 0]
        targetPopup.addItem(withTitle: "Display containing pointer")
        targetPopup.lastItem?.representedObject = [TargetMode.displayWithCursor.rawValue, 0]

        for index in 0..<displayCount {
            targetPopup.addItem(withTitle: "Display \(index + 1)")
            targetPopup.lastItem?.representedObject = [TargetMode.numberedDisplay.rawValue, index]
        }

        for (index, item) in targetPopup.itemArray.enumerated() {
            guard let value = item.representedObject as? [Int], value.count == 2 else { continue }
            if value[0] == selectedMode.rawValue && value[1] == selectedIndex {
                targetPopup.selectItem(at: index)
                return
            }
        }
        targetPopup.selectItem(at: 0)
    }

    private func updateStatus(_ message: String? = nil) {
        let actual = onlineDisplays().count
        let configured = configuredDisplayCount()
        statusLabel.stringValue = message ?? "Detected \(actual) display(s). Configured target list has \(configured) display(s)."
    }

    @objc private func showPreferences() {
        refreshControls()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    @objc private func centerNow() {
        centerCursor()
    }

    @objc private func settingsChanged() {
        defaults.set(autoDetectCheckbox.state == .on, forKey: DefaultsKey.autoDetectDisplays)
        defaults.set(manualCountStepper.integerValue, forKey: DefaultsKey.manualDisplayCount)
        defaults.set(centerOnLaunchCheckbox.state == .on, forKey: DefaultsKey.centerMainOnLaunch)
        manualCountLabel.stringValue = "\(manualCountStepper.integerValue)"

        if let value = targetPopup.selectedItem?.representedObject as? [Int], value.count == 2 {
            defaults.set(value[0], forKey: DefaultsKey.targetMode)
            defaults.set(value[1], forKey: DefaultsKey.targetDisplayIndex)
        }

        refreshControls()
    }

    @objc private func captureShortcut() {
        shortcutButton.title = "Press new shortcut..."
        if let monitor = keyCaptureMonitor {
            NSEvent.removeMonitor(monitor)
        }
        keyCaptureMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return nil }
            let carbonModifiers = self.carbonModifiers(from: event.modifierFlags)
            guard carbonModifiers != 0 else {
                self.shortcutButton.title = "Use at least one modifier"
                return nil
            }

            self.defaults.set(UInt32(event.keyCode), forKey: DefaultsKey.keyCode)
            self.defaults.set(UInt32(carbonModifiers), forKey: DefaultsKey.carbonModifiers)
            if let monitor = self.keyCaptureMonitor {
                NSEvent.removeMonitor(monitor)
                self.keyCaptureMonitor = nil
            }
            self.registerHotKey()
            self.refreshControls()
            return nil
        }
    }

    @objc private func toggleRunAtLogin() {
        do {
            if runAtLoginCheckbox.state == .on {
                try installLaunchAgent()
            } else {
                try removeLaunchAgent()
            }
            refreshControls()
        } catch {
            updateStatus("Start at login could not be changed: \(error.localizedDescription)")
            runAtLoginCheckbox.state = launchAgentExists() ? .on : .off
        }
    }

    private func centerCursor(targetMode overrideMode: TargetMode? = nil) {
        let displays = onlineDisplays()
        guard !displays.isEmpty else {
            updateStatus("No displays were detected.")
            return
        }

        let mode = overrideMode ?? TargetMode(rawValue: defaults.integer(forKey: DefaultsKey.targetMode)) ?? .mainDisplay
        let target: CGDirectDisplayID

        switch mode {
        case .mainDisplay:
            target = CGMainDisplayID()
        case .displayWithCursor:
            let point = CGEvent(source: nil)?.location ?? .zero
            target = displays.first { CGDisplayBounds($0).contains(point) } ?? CGMainDisplayID()
        case .numberedDisplay:
            let index = defaults.integer(forKey: DefaultsKey.targetDisplayIndex)
            guard displays.indices.contains(index) else {
                updateStatus("That display is not currently available.")
                return
            }
            target = displays[index]
        }

        let bounds = CGDisplayBounds(target)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        CGWarpMouseCursorPosition(center)
        CGAssociateMouseAndMouseCursorPosition(boolean_t(1))
        updateStatus("Cursor moved to the center of \(displayName(for: target)).")
    }

    private func onlineDisplays() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        CGGetOnlineDisplayList(0, nil, &count)
        var displays = Array(repeating: CGDirectDisplayID(0), count: Int(count))
        CGGetOnlineDisplayList(count, &displays, &count)
        return displays
            .filter { $0 != 0 }
            .sorted {
                let left = CGDisplayBounds($0)
                let right = CGDisplayBounds($1)
                if left.minY == right.minY { return left.minX < right.minX }
                return left.minY < right.minY
            }
    }

    private func configuredDisplayCount() -> Int {
        if defaults.bool(forKey: DefaultsKey.autoDetectDisplays) {
            return max(1, onlineDisplays().count)
        }
        return max(1, defaults.integer(forKey: DefaultsKey.manualDisplayCount))
    }

    private func displayName(for display: CGDirectDisplayID) -> String {
        if display == CGMainDisplayID() {
            return "the main display"
        }
        if let index = onlineDisplays().firstIndex(of: display) {
            return "Display \(index + 1)"
        }
        return "the selected display"
    }

    private func registerHotKey() {
        unregisterHotKey()

        let eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let callback: EventHandlerUPP = { _, event, userData in
            guard let userData else { return noErr }
            let app = Unmanaged<AppDelegate>.fromOpaque(userData).takeUnretainedValue()
            app.centerCursor()
            return noErr
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            [eventType],
            Unmanaged.passUnretained(self).toOpaque(),
            &hotKeyHandler
        )

        let hotKeyID = EventHotKeyID(signature: OSType(0x43435243), id: 1)
        RegisterEventHotKey(
            UInt32(defaults.integer(forKey: DefaultsKey.keyCode)),
            UInt32(defaults.integer(forKey: DefaultsKey.carbonModifiers)),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }

    private func unregisterHotKey() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let hotKeyHandler {
            RemoveEventHandler(hotKeyHandler)
            self.hotKeyHandler = nil
        }
    }

    private func shortcutDescription() -> String {
        let modifiers = UInt32(defaults.integer(forKey: DefaultsKey.carbonModifiers))
        let keyCode = UInt16(defaults.integer(forKey: DefaultsKey.keyCode))
        var parts: [String] = []
        if modifiers & UInt32(controlKey) != 0 { parts.append("Control") }
        if modifiers & UInt32(optionKey) != 0 { parts.append("Option") }
        if modifiers & UInt32(shiftKey) != 0 { parts.append("Shift") }
        if modifiers & UInt32(cmdKey) != 0 { parts.append("Command") }
        parts.append(keyName(for: keyCode))
        return parts.joined(separator: " + ")
    }

    private func carbonModifiers(from flags: NSEvent.ModifierFlags) -> Int {
        var result = 0
        if flags.contains(.control) { result |= controlKey }
        if flags.contains(.option) { result |= optionKey }
        if flags.contains(.shift) { result |= shiftKey }
        if flags.contains(.command) { result |= cmdKey }
        return result
    }

    private func keyName(for keyCode: UInt16) -> String {
        let names: [UInt16: String] = [
            UInt16(kVK_ANSI_A): "A", UInt16(kVK_ANSI_B): "B", UInt16(kVK_ANSI_C): "C",
            UInt16(kVK_ANSI_D): "D", UInt16(kVK_ANSI_E): "E", UInt16(kVK_ANSI_F): "F",
            UInt16(kVK_ANSI_G): "G", UInt16(kVK_ANSI_H): "H", UInt16(kVK_ANSI_I): "I",
            UInt16(kVK_ANSI_J): "J", UInt16(kVK_ANSI_K): "K", UInt16(kVK_ANSI_L): "L",
            UInt16(kVK_ANSI_M): "M", UInt16(kVK_ANSI_N): "N", UInt16(kVK_ANSI_O): "O",
            UInt16(kVK_ANSI_P): "P", UInt16(kVK_ANSI_Q): "Q", UInt16(kVK_ANSI_R): "R",
            UInt16(kVK_ANSI_S): "S", UInt16(kVK_ANSI_T): "T", UInt16(kVK_ANSI_U): "U",
            UInt16(kVK_ANSI_V): "V", UInt16(kVK_ANSI_W): "W", UInt16(kVK_ANSI_X): "X",
            UInt16(kVK_ANSI_Y): "Y", UInt16(kVK_ANSI_Z): "Z", UInt16(kVK_Space): "Space",
            UInt16(kVK_Return): "Return", UInt16(kVK_Escape): "Escape"
        ]
        return names[keyCode] ?? "Key \(keyCode)"
    }

    private func launchAgentPath() -> URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/com.classroom.cursorcenter.plist")
    }

    private func launchAgentExists() -> Bool {
        FileManager.default.fileExists(atPath: launchAgentPath().path)
    }

    private func installLaunchAgent() throws {
        let appPath = Bundle.main.bundlePath
        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>Label</key>
            <string>com.classroom.cursorcenter</string>
            <key>ProgramArguments</key>
            <array>
                <string>\(appPath)/Contents/MacOS/CursorCenter</string>
            </array>
            <key>RunAtLoad</key>
            <true/>
            <key>KeepAlive</key>
            <false/>
        </dict>
        </plist>
        """
        let path = launchAgentPath()
        try FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
        try plist.write(to: path, atomically: true, encoding: .utf8)
        runLaunchctl(arguments: ["bootstrap", "gui/\(getuid())", path.path])
    }

    private func removeLaunchAgent() throws {
        let path = launchAgentPath()
        runLaunchctl(arguments: ["bootout", "gui/\(getuid())", path.path])
        if FileManager.default.fileExists(atPath: path.path) {
            try FileManager.default.removeItem(at: path)
        }
    }

    private func runLaunchctl(arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = arguments
        try? process.run()
        process.waitUntilExit()
    }
}
