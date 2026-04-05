//
//  StatusItemController.swift
//  Paws Off Sim
//
//  Created by Edward Sanchez on 4/5/26.
//

import AppKit

@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private let focusGuardian: FocusGuardian
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()

    init(focusGuardian: FocusGuardian) {
        self.focusGuardian = focusGuardian
        super.init()

        menu.delegate = self
        statusItem.menu = menu
        statusItem.button?.toolTip = "Paws Off Sim"
        updateStatusItemAppearance()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        rebuildMenu()
        updateStatusItemAppearance()
    }

    @objc private func toggleProtection(_ sender: Any?) {
        focusGuardian.isProtectionEnabled.toggle()
        rebuildMenu()
        updateStatusItemAppearance()
    }

    @objc private func toggleDeliberateSwitches(_ sender: Any?) {
        focusGuardian.allowDeliberateSimulatorSwitches.toggle()
        rebuildMenu()
    }

    @objc private func requestInputMonitoring(_ sender: Any?) {
        focusGuardian.requestInputMonitoringAccess()
        rebuildMenu()
    }

    @objc private func refreshPermissionStatus(_ sender: Any?) {
        focusGuardian.refreshPermissionStatus()
        rebuildMenu()
    }

    @objc private func quitApplication(_ sender: Any?) {
        NSApplication.shared.terminate(nil)
    }

    private func rebuildMenu() {
        menu.removeAllItems()

        let protectionItem = NSMenuItem(
            title: "Block Simulator Focus Steals",
            action: #selector(toggleProtection(_:)),
            keyEquivalent: ""
        )
        protectionItem.target = self
        protectionItem.state = focusGuardian.isProtectionEnabled ? .on : .off
        menu.addItem(protectionItem)

        let deliberateItem = NSMenuItem(
            title: "Allow Deliberate Dock / Command-Tab Switches",
            action: #selector(toggleDeliberateSwitches(_:)),
            keyEquivalent: ""
        )
        deliberateItem.target = self
        deliberateItem.state = focusGuardian.allowDeliberateSimulatorSwitches ? .on : .off
        menu.addItem(deliberateItem)

        if !focusGuardian.hasInputMonitoringAccess {
            menu.addItem(.separator())

            let requestAccessItem = NSMenuItem(
                title: "Request Input Monitoring",
                action: #selector(requestInputMonitoring(_:)),
                keyEquivalent: ""
            )
            requestAccessItem.target = self
            menu.addItem(requestAccessItem)

            let refreshPermissionItem = NSMenuItem(
                title: "Refresh Permission Status",
                action: #selector(refreshPermissionStatus(_:)),
                keyEquivalent: ""
            )
            refreshPermissionItem.target = self
            menu.addItem(refreshPermissionItem)
        }

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit Paws Off Sim",
            action: #selector(quitApplication(_:)),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)
    }

    private func updateStatusItemAppearance() {
        let symbolName = focusGuardian.statusSymbolName
        statusItem.button?.image = NSImage(
            systemSymbolName: symbolName,
            accessibilityDescription: "Paws Off Sim"
        )
    }
}
