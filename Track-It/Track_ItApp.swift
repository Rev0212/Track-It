//
//  Track_ItApp.swift
//  Track-It
//
//  Created by Revanth A on 22/03/26.
//

import SwiftUI
import CoreData

@main
struct Track_ItApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
