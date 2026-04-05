//
//  AppDelegate.swift
//  Paws Off Sim
//
//  Created by Edward Sanchez on 4/5/26.
//

import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var focusGuardian: FocusGuardian?
    private var statusItemController: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        terminateOlderInstances()
        let focusGuardian = FocusGuardian()
        self.focusGuardian = focusGuardian
        self.statusItemController = StatusItemController(focusGuardian: focusGuardian)
    }

    private func terminateOlderInstances() {
        guard let bundleIdentifier = Bundle.main.bundleIdentifier else {
            return
        }

        let currentProcessIdentifier = ProcessInfo.processInfo.processIdentifier
        let siblings = NSRunningApplication
            .runningApplications(withBundleIdentifier: bundleIdentifier)
            .filter { $0.processIdentifier != currentProcessIdentifier }

        for sibling in siblings {
            if !sibling.terminate() {
                sibling.forceTerminate()
                continue
            }

            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1))

                if !sibling.isTerminated {
                    sibling.forceTerminate()
                }
            }
        }
    }
}
