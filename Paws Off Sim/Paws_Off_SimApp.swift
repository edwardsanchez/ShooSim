//
//  Paws_Off_SimApp.swift
//  Paws Off Sim
//
//  Created by Edward Sanchez on 4/5/26.
//

import SwiftUI

@main
struct Paws_Off_SimApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
