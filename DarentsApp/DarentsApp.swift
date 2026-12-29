//
//  DarentsApp.swift
//  DarentsApp
//
//  Created by Tia Burton on 1/10/26.
//

import SwiftUI
import Firebase

@main
struct DarentsApp: App {
    
    init() {
        // Register the bundled Quicksand typeface before any UI renders
        DarentsFonts.registerAll()
        // Configure Firebase when the app launches
        FirebaseApp.configure()
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
