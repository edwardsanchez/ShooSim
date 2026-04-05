//
//  ShooSimApp.swift
//  ShooSim
//
//  Created by Edward Sanchez on 4/5/26.
//

import SwiftUI

@main
struct ShooSimApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
