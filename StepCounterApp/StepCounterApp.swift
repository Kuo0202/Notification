//
//  StepCounterAppApp.swift
//  StepCounterApp
//
//  Created by TYK on 2025/2/19.
//

import Firebase
import FirebaseDatabase
import SwiftUI

@main
struct StepCounterApp: App {
    init() {
        FirebaseApp.configure()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
