//
//  ContentView.swift
//  Phost
//
//  Created by Lucca Pivoto on 14/07/25.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Query private var catalogs: [CatalogModel]

    var body: some View {
        YourCatalogsView()
            .onChange(of: scenePhase){ _, phase in
                switch phase {
                case .active:
                    // O usuário voltou: o lembrete não é mais necessário.
                    Reminder.cancel()
                case .background:
                    // Só lembra se ainda houver fotos sem escolher.
                    if catalogs.contains(where: { $0.photos.contains { $0.isKept == nil } }) {
                        Reminder.schedule()
                    }
                default:
                    break
                }
            }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: CatalogModel.self, inMemory: true)
}
