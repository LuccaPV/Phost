//
//  StartingPhotosSection.swift
//  Phost
//
//  Ao criar um catálogo, dá para já começar com as fotos de um álbum do Fotos ou de um período
//  (o fim de semana da viagem, por exemplo), em vez de escolher foto por foto na galeria.
//

import SwiftUI

/// De onde vêm as fotos do catálogo novo.
enum StartingPhotos: Hashable {
    /// Nenhuma: a galeria abre depois de criar, como antes.
    case none
    case album
    case dates
}

/// Seção "Fotos" da tela de criar catálogo.
struct StartingPhotosSection: View {
    @ObservedObject var model: CatalogViewModel

    var body: some View {
        Section{
            Picker("Start with", selection: $model.photoSource){
                Text("No photos").tag(StartingPhotos.none)
                Text("An album").tag(StartingPhotos.album)
                Text("A period").tag(StartingPhotos.dates)
            }
            switch model.photoSource {
            case .none:
                EmptyView()
            case .album:
                NavigationLink{
                    AlbumPickerList(selection: $model.sourceAlbum)
                } label: {
                    LabeledContent("Album"){
                        if let album = model.sourceAlbum {
                            Text(album.title)
                        } else {
                            Text("Choose")
                        }
                    }
                }
            case .dates:
                DatePicker("From", selection: $model.sourceStart, in: ...Date.now, displayedComponents: .date)
                DatePicker("To", selection: $model.sourceEnd, in: model.sourceStart...Date.now, displayedComponents: .date)
            }
        } header: {
            Text("Photos")
        } footer: {
            footer
        }
        .animation(.snappy, value: model.photoSource)
    }

    @ViewBuilder private var footer: some View{
        if model.photoSource == .none {
            Text("Start from an album or a period in Photos, or pick photos one by one after creating.")
        } else if model.libraryDenied {
            Text("Allow access to your photos in Settings to use this.")
        } else if model.photoSource == .album && model.sourceAlbum == nil {
            EmptyView()
        } else {
            Text("\(model.startingPhotoIDs.count) photos will be added")
                .contentTransition(.numericText(value: Double(model.startingPhotoIDs.count)))
                .animation(.snappy, value: model.startingPhotoIDs.count)
        }
    }
}

/// Lista dos álbuns do Fotos, com miniatura e quantidade, como a aba "Álbuns".
private struct AlbumPickerList: View {
    @Binding var selection: PhotoLibrary.Album?
    @Environment(\.dismiss) private var dismiss
    /// `nil` enquanto carrega.
    @State private var albums: [PhotoLibrary.Album]?

    var body: some View{
        Group{
            if let albums {
                if albums.isEmpty {
                    ContentUnavailableView("No albums", systemImage: "rectangle.stack",
                                           description: Text("Albums you create in the Photos app show up here."))
                } else {
                    List(albums){ album in
                        Button{
                            selection = album
                            dismiss()
                        } label: {
                            row(album)
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                ProgressView()
            }
        }
        .navigationTitle("Albums")
        .navigationBarTitleDisplayMode(.inline)
        .task{
            guard albums == nil, await PhotoLibrary.requestAccess() else {
                if albums == nil { albums = [] }
                return
            }
            // Contar as fotos de cada álbum pode demorar em galerias grandes: fora da main thread.
            albums = await Task.detached{ PhotoLibrary.albums() }.value
        }
    }

    private func row(_ album: PhotoLibrary.Album) -> some View{
        HStack(spacing: 12){
            Group{
                if let cover = album.coverID {
                    AssetImage(assetID: cover, pointSize: CGSize(width: 56, height: 56))
                } else {
                    Rectangle().fill(.fill.tertiary)
                }
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 2){
                Text(album.title)
                    .font(.body)
                Text("\(album.count) photos")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if selection?.id == album.id {
                Image(systemName: "checkmark")
                    .fontWeight(.semibold)
                    .foregroundStyle(.tint)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selection?.id == album.id ? [.isButton, .isSelected] : .isButton)
    }
}
