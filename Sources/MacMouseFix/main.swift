import AppKit
import ApplicationServices

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let permissionsURLs = [
        "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent",
        "x-apple.systempreferences:com.apple.Settings.PrivacySecurity.extension?Privacy_ListenEvent",
        "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility",
        "x-apple.systempreferences:com.apple.Settings.PrivacySecurity.extension?Privacy_Accessibility"
    ]

    private let defaults = UserDefaults.standard
    private let enabledKey = "enabled"
    private let interceptor = ScrollInterceptor()
    private let launchAtLogin = LaunchAtLoginManager()
    private var lastError: String?

    private lazy var settingsWindowController = SettingsWindowController(
        onEnabledChanged: { [weak self] enabled in
            self?.setEnabled(enabled)
        },
        onLaunchAtLoginChanged: { [weak self] enabled in
            self?.setLaunchAtLogin(enabled)
        },
        onOpenPermissions: { [weak self] in
            self?.openPermissionsSettings()
        },
        onQuit: {
            NSApp.terminate(nil)
        }
    )

    func applicationDidFinishLaunching(_ notification: Notification) {
        defaults.register(defaults: [enabledKey: true])
        NSApp.setActivationPolicy(.accessory)

        let launchedAtLogin = currentAppleEventWasLoginItemLaunch()
        refreshState(promptForPermission: !launchedAtLogin)

        if !launchedAtLogin {
            showSettings()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return false
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        if settingsWindowController.isWindowVisible {
            refreshState(promptForPermission: false)
        }
    }

    private func showSettings() {
        refreshState(promptForPermission: false)
        settingsWindowController.showWindow()
    }

    private func setEnabled(_ enabled: Bool) {
        defaults.set(enabled, forKey: enabledKey)
        lastError = nil
        refreshState(promptForPermission: enabled)
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try launchAtLogin.setEnabled(enabled)
            lastError = nil
        } catch {
            lastError = "Could not update launch at login: \(error.localizedDescription)"
        }

        refreshState(promptForPermission: false)
    }

    private func openPermissionsSettings() {
        let didOpenSpecificSettings = permissionsURLs
            .compactMap(URL.init(string:))
            .contains { NSWorkspace.shared.open($0) }

        if !didOpenSpecificSettings, let fallbackURL = URL(string: "x-apple.systempreferences:") {
            _ = NSWorkspace.shared.open(fallbackURL)
        }
    }

    private func refreshState(promptForPermission: Bool) {
        let wantsEnabled = defaults.bool(forKey: enabledKey)
        let needsPrompt = promptForPermission && wantsEnabled
        let hasAccessibilityPermission = accessibilityPermission(prompt: needsPrompt)
        let hasInputMonitoringPermission = inputMonitoringPermission(prompt: needsPrompt)
        let hasPermission = hasAccessibilityPermission && hasInputMonitoringPermission
        let didStartInterceptor = wantsEnabled && hasPermission && interceptor.start()

        if !didStartInterceptor {
            interceptor.stop()
        }

        let state: SettingsState
        if let lastError {
            state = SettingsState(
                enabled: wantsEnabled,
                launchAtLogin: launchAtLogin.isEnabled,
                status: .error,
                statusTitle: "Needs attention",
                statusDetail: lastError,
                permissionButtonTitle: permissionSettingsTitle(
                    hasAccessibilityPermission: hasAccessibilityPermission,
                    hasInputMonitoringPermission: hasInputMonitoringPermission
                )
            )
        } else if !wantsEnabled {
            state = SettingsState(
                enabled: false,
                launchAtLogin: launchAtLogin.isEnabled,
                status: .disabled,
                statusTitle: "Mouse Fix is off",
                statusDetail: "Mouse and trackpad scrolling are unchanged.",
                permissionButtonTitle: nil
            )
        } else if !hasPermission {
            state = SettingsState(
                enabled: true,
                launchAtLogin: launchAtLogin.isEnabled,
                status: .warning,
                statusTitle: "Permission required",
                statusDetail: permissionStatusDetail(
                    hasAccessibilityPermission: hasAccessibilityPermission,
                    hasInputMonitoringPermission: hasInputMonitoringPermission
                ),
                permissionButtonTitle: permissionSettingsTitle(
                    hasAccessibilityPermission: hasAccessibilityPermission,
                    hasInputMonitoringPermission: hasInputMonitoringPermission
                )
            )
        } else if didStartInterceptor {
            state = SettingsState(
                enabled: true,
                launchAtLogin: launchAtLogin.isEnabled,
                status: .active,
                statusTitle: "Mouse Fix is working",
                statusDetail: "Wheel-mouse scrolling is reversed; trackpad scrolling stays natural.",
                permissionButtonTitle: "Open Permission Settings"
            )
        } else {
            state = SettingsState(
                enabled: true,
                launchAtLogin: launchAtLogin.isEnabled,
                status: .error,
                statusTitle: "Mouse Fix could not start",
                statusDetail: "Open permission settings and confirm both permissions are enabled.",
                permissionButtonTitle: "Open Permission Settings"
            )
        }

        settingsWindowController.update(with: state)
    }

    private func accessibilityPermission(prompt: Bool) -> Bool {
        let options = ["AXTrustedCheckOptionPrompt": prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    private func inputMonitoringPermission(prompt: Bool) -> Bool {
        let hasPermission = CGPreflightListenEventAccess()

        if !hasPermission && prompt {
            _ = CGRequestListenEventAccess()
        }

        return hasPermission
    }

    private func permissionSettingsTitle(
        hasAccessibilityPermission: Bool,
        hasInputMonitoringPermission: Bool
    ) -> String {
        switch (hasAccessibilityPermission, hasInputMonitoringPermission) {
        case (_, false):
            return "Open Input Monitoring Settings"
        case (false, true):
            return "Open Accessibility Settings"
        case (true, true):
            return "Open Permission Settings"
        }
    }

    private func permissionStatusDetail(
        hasAccessibilityPermission: Bool,
        hasInputMonitoringPermission: Bool
    ) -> String {
        switch (hasAccessibilityPermission, hasInputMonitoringPermission) {
        case (false, false):
            return "Enable Input Monitoring and Accessibility to change mouse scrolling."
        case (false, true):
            return "Enable Accessibility to change mouse scrolling."
        case (true, false):
            return "Enable Input Monitoring to detect mouse scrolling."
        case (true, true):
            return "Both permissions are enabled."
        }
    }

    private func currentAppleEventWasLoginItemLaunch() -> Bool {
        let launchedAsLoginItem = AEKeyword(0x6C67_6974) // 'lgit'
        return NSAppleEventManager.shared().currentAppleEvent?
            .paramDescriptor(forKeyword: launchedAsLoginItem) != nil
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
