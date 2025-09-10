//
//  YourCatalogsView.swift
//  Proj06
//
//  Created by Lucca Pivoto on 21/07/25.
//
import SwiftUI
import Foundation
import SwiftData

struct YourCatalogsView: View{
    @Environment(\.modelContext) private var context
    @Query var catalogs: [CatalogModel]
    @ObservedObject var catalogViewModel = CatalogViewModel()
    let paddingValue: Int = 40
    @State var showButton: Bool = false
    var body: some View{
        NavigationStack(){
            VStack{
                List(){
                    ForEach(catalogs){catalogo in
                        NavigationLink(destination: InsideCatalogView(catalogo: catalogo, image: catalogo.images, catalogViewModel: catalogViewModel)){
                            CatalogView(catalogo: catalogo, viewModel: catalogViewModel)
                        }.swipeActions(allowsFullSwipe: false){
                            Button(role: .destructive) {
                                context.delete(catalogo)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }.navigationTitle("Your catalogs")
                .onAppear(){
                    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge , .sound]){ success, error in
                        if success{
                            print("Tudo Pronto")
                        } else if let error{
                            print(error.localizedDescription)
                        }
                        
                    }
                }
                .toolbar(content: {
                    ToolbarItem(placement: .topBarTrailing){
                        Button(){
                            let notificationContent = UNMutableNotificationContent()
                            notificationContent.title = " Venha continuar seu projeto 😃 "
                            notificationContent.subtitle = "Faz mais de 3 dias que você tem projetos não visitados"
                            notificationContent.sound = UNNotificationSound.defaultRingtone
                            
                            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
                            
                            let request = UNNotificationRequest(identifier: UUID().uuidString, content: notificationContent, trigger: trigger)
                            
                            UNUserNotificationCenter.current().add(request)
                            
                        } label:{
                            Image(systemName: "bell.fill")
                                .font(.system(size: 28))
                                .foregroundStyle(Color.gray)
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing){
                        NavigationLink() {
                            SheetCatalogView(catalogViewModel: catalogViewModel)
                        }label: {
                            Image(systemName: "plus.app.fill")
                                .font(.system(size: 32))
                                .foregroundStyle(Color.highlight)
                        }
                    }
                })
        }
        
    }
}







#Preview {
    YourCatalogsView()
}
