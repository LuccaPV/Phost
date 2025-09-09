//
//  YourCatalogsView.swift
//  Proj06
//
//  Created by Lucca Pivoto on 21/07/25.
//
import SwiftUI
import Foundation

struct YourCatalogsView: View{
    
    @ObservedObject var catalogImage = Catalog_ImageViewModel()
    @ObservedObject var catalogViewModel = CatalogViewModel()
    @ObservedObject var imageViewModel = ImageViewModel ()
    
    let paddingValue: Int = 40
    @State var showButton: Bool = false
    var body: some View{
        NavigationStack(){
            List(){
                ForEach(catalogViewModel.catalogs){catalogo in
                    NavigationLink(destination:InsideCatalogView(catalogo: catalogo , image: imageViewModel.images,catalogImage: catalogImage,catalogViewModel: catalogViewModel,imageViewModel: imageViewModel)){
                        CatalogView(catalogo: catalogo, viewModel: catalogViewModel, imageViewModel: imageViewModel)
                    }.swipeActions(allowsFullSwipe: false){
                        Button(role: .destructive) {
                            catalogViewModel.deleteCatalog(catalogo)
                            catalogViewModel.getCatalog()
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
            .task {
                //catalogViewModel.deleteAll(catalogViewModel.catalogs)
                imageViewModel.getImage()
                print(imageViewModel.images)
                catalogViewModel.getCatalog()
                
            }
            .navigationTitle("Your catalogs")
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
            .onAppear(){
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge , .sound]){ success, error in
                    if success{
                        print("Tudo Pronto")
                    } else if let error{
                        print(error.localizedDescription)
                    }
                    
                }
            }
            
        }
        .onAppear(){
            catalogImage.getRelationships()
            catalogViewModel.getCatalog()
            imageViewModel.getImage()
        }
        
    }
    
}







#Preview {
    YourCatalogsView()
}
