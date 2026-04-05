//
//  AppSnapshot.swift
//  Paws Off Sim
//
//  Created by Edward Sanchez on 4/5/26.
//

import AppKit

struct AppSnapshot: Equatable {
    let processIdentifier: pid_t
    let bundleIdentifier: String
    let displayName: String
    let capturedAt: Date

    init?(application: NSRunningApplication, capturedAt: Date = .now) {
        guard let bundleIdentifier = application.bundleIdentifier else {
            return nil
        }

        self.processIdentifier = application.processIdentifier
        self.bundleIdentifier = bundleIdentifier
        self.displayName = application.localizedName ?? bundleIdentifier
        self.capturedAt = capturedAt
    }

    var runningApplication: NSRunningApplication? {
        NSRunningApplication(processIdentifier: processIdentifier)
            ?? NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).first
    }
}
