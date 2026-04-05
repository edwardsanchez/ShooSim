//
//  FocusGuardian.swift
//  Paws Off Sim
//
//  Created by Edward Sanchez on 4/5/26.
//

import AppKit
import CoreGraphics
import Observation

@MainActor
@Observable
final class FocusGuardian {
    private enum DefaultsKey {
        static let protectionEnabled = "protectionEnabled"
        static let deliberateSwitchesEnabled = "deliberateSwitchesEnabled"
    }

    private enum UserGestureKind {
        case pointerClick
        case commandTab

        var description: String {
            switch self {
            case .pointerClick:
                "a recent pointer click"
            case .commandTab:
                "a recent Command-Tab"
            }
        }

        var graceInterval: TimeInterval {
            switch self {
            case .pointerClick:
                0.35
            case .commandTab:
                1.0
            }
        }
    }

    private struct RecentUserGesture {
        let kind: UserGestureKind
        let recordedAt: Date
        let sourceBundleIdentifier: String?

        func isStillValid(at date: Date) -> Bool {
            date.timeIntervalSince(recordedAt) <= kind.graceInterval
        }
    }

    let protectedApplicationName = "Simulator"
    let protectedBundleIdentifier = "com.apple.iphonesimulator"

    var isProtectionEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isProtectionEnabled, forKey: DefaultsKey.protectionEnabled)
        }
    }

    var allowDeliberateSimulatorSwitches: Bool {
        didSet {
            UserDefaults.standard.set(
                allowDeliberateSimulatorSwitches,
                forKey: DefaultsKey.deliberateSwitchesEnabled
            )
        }
    }

    var hasInputMonitoringAccess = CGPreflightListenEventAccess()
    var lastReturnedAppName: String?
    var lastDecisionDescription = "Watching Simulator for surprise activations."

    @ObservationIgnored private let workspace = NSWorkspace.shared
    @ObservationIgnored private let workspaceNotificationCenter = NSWorkspace.shared.notificationCenter
    @ObservationIgnored private let currentBundleIdentifier = Bundle.main.bundleIdentifier
    @ObservationIgnored private var activationObserver: NSObjectProtocol?
    @ObservationIgnored private var globalMonitors: [Any] = []
    @ObservationIgnored private var lastGoodApplication: AppSnapshot?
    @ObservationIgnored private var recentUserGesture: RecentUserGesture?
    @ObservationIgnored private var isSimulatorSessionAllowed = false
    @ObservationIgnored private var isCommandModifierDown = false
    @ObservationIgnored private var lastCommandModifierReleaseAt: Date?
    @ObservationIgnored private var pendingFocusReturnTask: Task<Void, Never>?

    init() {
        let defaults = UserDefaults.standard
        self.isProtectionEnabled = defaults.object(forKey: DefaultsKey.protectionEnabled) as? Bool ?? true
        self.allowDeliberateSimulatorSwitches =
            defaults.object(forKey: DefaultsKey.deliberateSwitchesEnabled) as? Bool ?? true

        seedReturnTarget()
        startWatchingActivationChanges()
        startMonitoringUserIntent()
    }

    deinit {
        pendingFocusReturnTask?.cancel()

        if let activationObserver {
            workspaceNotificationCenter.removeObserver(activationObserver)
        }

        for monitor in globalMonitors {
            NSEvent.removeMonitor(monitor)
        }
    }

    var statusSymbolName: String {
        if isProtectionEnabled {
            return "iphone.slash"
        }

        return "iphone"
    }

    var protectionSummary: String {
        if !isProtectionEnabled {
            return "Protection is paused."
        }

        if allowDeliberateSimulatorSwitches {
            if hasInputMonitoringAccess {
                return "Unexpected Simulator focus steals will be bounced back. Pointer clicks and Command-Tab are treated as deliberate."
            }

            return "Unexpected Simulator focus steals will be bounced back. Pointer clicks are treated as deliberate; enable Input Monitoring to recognize Command-Tab."
        }

        return "Unexpected Simulator focus steals will be bounced back immediately."
    }

    var lastReturnedSummary: String? {
        guard let lastReturnedAppName else {
            return nil
        }

        return "Last gave focus back to \(lastReturnedAppName)."
    }

    func requestInputMonitoringAccess() {
        hasInputMonitoringAccess = CGRequestListenEventAccess() || CGPreflightListenEventAccess()
    }

    func refreshPermissionStatus() {
        hasInputMonitoringAccess = CGPreflightListenEventAccess()
    }

    private func seedReturnTarget() {
        guard
            let frontmostApplication = workspace.frontmostApplication,
            let snapshot = rememberableSnapshot(for: frontmostApplication)
        else {
            return
        }

        lastGoodApplication = snapshot
        lastDecisionDescription = "Current return target is \(snapshot.displayName)."
    }

    private func startWatchingActivationChanges() {
        activationObserver = workspaceNotificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
                return
            }

            Task { @MainActor [weak self] in
                self?.handleActivation(of: application)
            }
        }
    }

    private func startMonitoringUserIntent() {
        let mouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.recordUserGesture(.pointerClick)
            }
        }

        if let mouseMonitor {
            globalMonitors.append(mouseMonitor)
        }

        let flagsMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handleFlagsChanged(event)
            }
        }

        if let flagsMonitor {
            globalMonitors.append(flagsMonitor)
        }

        let keyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handleKeyDown(event)
            }
        }

        if let keyMonitor {
            globalMonitors.append(keyMonitor)
        }
    }

    private func handleFlagsChanged(_ event: NSEvent) {
        guard allowDeliberateSimulatorSwitches else {
            return
        }

        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let commandIsDown = modifiers.contains(.command)

        if commandIsDown {
            isCommandModifierDown = true
            return
        }

        if isCommandModifierDown {
            isCommandModifierDown = false
            lastCommandModifierReleaseAt = .now
        }
    }

    private func handleKeyDown(_ event: NSEvent) {
        guard allowDeliberateSimulatorSwitches else {
            return
        }

        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard modifiers.contains(.command), event.keyCode == 48 else {
            return
        }

        recordUserGesture(.commandTab)
    }

    private func recordUserGesture(_ kind: UserGestureKind) {
        recentUserGesture = RecentUserGesture(
            kind: kind,
            recordedAt: .now,
            sourceBundleIdentifier: workspace.frontmostApplication?.bundleIdentifier
        )
    }

    private func handleActivation(of application: NSRunningApplication) {
        let bundleIdentifier = application.bundleIdentifier

        guard bundleIdentifier != currentBundleIdentifier else {
            return
        }

        refreshPermissionStatus()

        if bundleIdentifier == protectedBundleIdentifier {
            handleSimulatorActivation()
            return
        }

        pendingFocusReturnTask?.cancel()
        pendingFocusReturnTask = nil
        isSimulatorSessionAllowed = false
        lastCommandModifierReleaseAt = nil

        if let snapshot = rememberableSnapshot(for: application) {
            lastGoodApplication = snapshot
            lastDecisionDescription = "Current return target is \(snapshot.displayName)."
        }
    }

    private func handleSimulatorActivation() {
        guard isProtectionEnabled else {
            lastDecisionDescription = "Protection is paused, leaving Simulator alone."
            return
        }

        if isSimulatorSessionAllowed {
            lastDecisionDescription = "Simulator is already in an allowed session."
            return
        }

        if let deliberateReason = deliberateActivationReason() {
            isSimulatorSessionAllowed = true
            lastDecisionDescription = "Leaving Simulator in front because there was \(deliberateReason)."
            return
        }

        guard let returnTarget = lastGoodApplication else {
            lastDecisionDescription = "Simulator stole focus, but there was no previous regular app to restore."
            return
        }

        lastDecisionDescription = "Returning focus to \(returnTarget.displayName)."
        scheduleFocusReturn(to: returnTarget)
    }

    private func deliberateActivationReason() -> String? {
        guard allowDeliberateSimulatorSwitches, let recentUserGesture else {
            return commandTabFallbackReason()
        }

        guard recentUserGesture.sourceBundleIdentifier != currentBundleIdentifier else {
            return commandTabFallbackReason()
        }

        guard recentUserGesture.isStillValid(at: .now) else {
            return commandTabFallbackReason()
        }

        return recentUserGesture.kind.description
    }

    private func commandTabFallbackReason() -> String? {
        guard allowDeliberateSimulatorSwitches, hasInputMonitoringAccess else {
            return nil
        }

        if isCommandModifierDown {
            return "an in-progress Command-Tab switch"
        }

        guard let lastCommandModifierReleaseAt else {
            return nil
        }

        guard Date.now.timeIntervalSince(lastCommandModifierReleaseAt) <= 0.8 else {
            return nil
        }

        self.lastCommandModifierReleaseAt = nil
        return "a recent Command-Tab release"
    }

    private func rememberableSnapshot(for application: NSRunningApplication) -> AppSnapshot? {
        guard let snapshot = AppSnapshot(application: application) else {
            return nil
        }

        guard snapshot.bundleIdentifier != protectedBundleIdentifier else {
            return nil
        }

        guard snapshot.bundleIdentifier != currentBundleIdentifier else {
            return nil
        }

        guard application.activationPolicy == .regular else {
            return nil
        }

        return snapshot
    }

    private func scheduleFocusReturn(to snapshot: AppSnapshot) {
        pendingFocusReturnTask?.cancel()
        pendingFocusReturnTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(150))

            guard let self else {
                return
            }

            guard self.isProtectionEnabled else {
                return
            }

            guard self.workspace.frontmostApplication?.bundleIdentifier == self.protectedBundleIdentifier else {
                return
            }

            guard let application = snapshot.runningApplication else {
                self.lastDecisionDescription = "\(snapshot.displayName) is no longer running, so focus could not be restored."
                return
            }

            self.lastReturnedAppName = snapshot.displayName
            _ = application.activate()
        }
    }
}
