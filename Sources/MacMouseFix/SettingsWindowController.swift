import AppKit

enum SettingsStatus {
    case active
    case disabled
    case warning
    case error
}

struct SettingsState {
    let enabled: Bool
    let launchAtLogin: Bool
    let status: SettingsStatus
    let statusTitle: String
    let statusDetail: String
    let permissionButtonTitle: String?
}

@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let onEnabledChanged: (Bool) -> Void
    private let onLaunchAtLoginChanged: (Bool) -> Void
    private let onOpenPermissions: () -> Void
    private let onQuit: () -> Void

    private let statusDot = NSView()
    private let statusTitleLabel = NSTextField(labelWithString: "")
    private let statusDetailLabel = NSTextField(wrappingLabelWithString: "")
    private let enabledCheckbox = NSButton(checkboxWithTitle: "Enable Mouse Fix", target: nil, action: nil)
    private let launchAtLoginCheckbox = NSButton(checkboxWithTitle: "Launch at login", target: nil, action: nil)
    private let permissionButton = NSButton(title: "Open Permission Settings", target: nil, action: nil)
    private let quitButton = NSButton(title: "Quit Mouse Fix", target: nil, action: nil)

    var isWindowVisible: Bool {
        window?.isVisible == true
    }

    init(
        onEnabledChanged: @escaping (Bool) -> Void,
        onLaunchAtLoginChanged: @escaping (Bool) -> Void,
        onOpenPermissions: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.onEnabledChanged = onEnabledChanged
        self.onLaunchAtLoginChanged = onLaunchAtLoginChanged
        self.onOpenPermissions = onOpenPermissions
        self.onQuit = onQuit

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 330),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Mouse Fix Settings"
        window.isReleasedWhenClosed = false
        window.center()

        super.init(window: window)
        window.delegate = self
        configureContent()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func showWindow() {
        guard let window else { return }
        window.center()
        super.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
        window.deminiaturize(nil)
        window.makeKeyAndOrderFront(nil)
    }

    func update(with state: SettingsState) {
        enabledCheckbox.state = state.enabled ? .on : .off
        launchAtLoginCheckbox.state = state.launchAtLogin ? .on : .off
        statusTitleLabel.stringValue = state.statusTitle
        statusDetailLabel.stringValue = state.statusDetail

        let color: NSColor
        switch state.status {
        case .active:
            color = .systemGreen
        case .disabled:
            color = .secondaryLabelColor
        case .warning:
            color = .systemOrange
        case .error:
            color = .systemRed
        }
        statusDot.layer?.backgroundColor = color.cgColor

        if let permissionButtonTitle = state.permissionButtonTitle {
            permissionButton.title = permissionButtonTitle
            permissionButton.isHidden = false
        } else {
            permissionButton.isHidden = true
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }

    private func configureContent() {
        guard let contentView = window?.contentView else { return }

        let titleLabel = NSTextField(labelWithString: "Mouse Fix")
        titleLabel.font = .systemFont(ofSize: 24, weight: .semibold)

        let subtitleLabel = NSTextField(wrappingLabelWithString: "Natural scrolling for your trackpad, reversed scrolling for a wheel mouse.")
        subtitleLabel.textColor = .secondaryLabelColor

        statusDot.wantsLayer = true
        statusDot.layer?.cornerRadius = 5
        statusDot.translatesAutoresizingMaskIntoConstraints = false

        statusTitleLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        statusDetailLabel.textColor = .secondaryLabelColor

        enabledCheckbox.target = self
        enabledCheckbox.action = #selector(enabledChanged)
        launchAtLoginCheckbox.target = self
        launchAtLoginCheckbox.action = #selector(launchAtLoginChanged)
        permissionButton.target = self
        permissionButton.action = #selector(openPermissions)
        permissionButton.bezelStyle = .rounded
        quitButton.target = self
        quitButton.action = #selector(quit)
        quitButton.bezelStyle = .rounded

        let statusTextStack = NSStackView(views: [statusTitleLabel, statusDetailLabel])
        statusTextStack.orientation = .vertical
        statusTextStack.alignment = .leading
        statusTextStack.spacing = 3

        let statusRow = NSStackView(views: [statusDot, statusTextStack])
        statusRow.orientation = .horizontal
        statusRow.alignment = .top
        statusRow.spacing = 10

        let checkboxStack = NSStackView(views: [enabledCheckbox, launchAtLoginCheckbox])
        checkboxStack.orientation = .vertical
        checkboxStack.alignment = .leading
        checkboxStack.spacing = 12

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let buttonRow = NSStackView(views: [permissionButton, spacer, quitButton])
        buttonRow.orientation = .horizontal
        buttonRow.alignment = .centerY
        buttonRow.spacing = 8

        let rootStack = NSStackView(views: [titleLabel, subtitleLabel, statusRow, checkboxStack, buttonRow])
        rootStack.orientation = .vertical
        rootStack.alignment = .leading
        rootStack.spacing = 14
        rootStack.setCustomSpacing(6, after: titleLabel)
        rootStack.setCustomSpacing(24, after: subtitleLabel)
        rootStack.setCustomSpacing(24, after: statusRow)
        rootStack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(rootStack)

        NSLayoutConstraint.activate([
            rootStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 28),
            rootStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -28),
            rootStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 26),
            rootStack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -24),
            statusDot.widthAnchor.constraint(equalToConstant: 10),
            statusDot.heightAnchor.constraint(equalToConstant: 10),
            statusTextStack.widthAnchor.constraint(equalTo: rootStack.widthAnchor, constant: -20),
            buttonRow.widthAnchor.constraint(equalTo: rootStack.widthAnchor)
        ])
    }

    @objc
    private func enabledChanged() {
        onEnabledChanged(enabledCheckbox.state == .on)
    }

    @objc
    private func launchAtLoginChanged() {
        onLaunchAtLoginChanged(launchAtLoginCheckbox.state == .on)
    }

    @objc
    private func openPermissions() {
        onOpenPermissions()
    }

    @objc
    private func quit() {
        onQuit()
    }
}
