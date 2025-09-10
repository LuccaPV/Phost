//
//  ContentView.swift
//  Proj06
//
//  Created by Lucca Pivoto on 14/07/25.
//

import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var context
    var body: some View {
        YourCatalogsView()
    }
}

#Preview {
    ContentView()
}
