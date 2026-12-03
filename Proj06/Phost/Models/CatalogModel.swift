//
//  CatalogModel.swift
//  Phost
//
//  Created by Lucca Pivoto on 22/07/25.
//
import Foundation
import SwiftData

@Model
final class CatalogModel {
    var title: String
    /// Quando o catálogo foi criado: a Home mostra os mais novos primeiro. Catálogos de antes deste
    /// campo ganham a data da atualização do app (e empatam; aí vale a ordem do nome).
    var createdAt: Date = Date.now
    /// Álbum do app Fotos onde as escolhidas foram postas ("Adicionar a um álbum no Fotos").
    /// Guardado para as próximas irem para o mesmo álbum, mesmo que o catálogo mude de nome.
    var photosAlbumID: String? = nil
    /// JPEG da capa (até 1200 px), guardado no app para a home abrir rápido
    /// mesmo sem acesso à galeria. Se a capa for um vídeo, é o primeiro quadro dele.
    var imageShown: Data?
    /// Capa animada pronta (`CoverPreset.id`). Quando existe, tem prioridade sobre a imagem.
    var coverPresetID: String? = nil
    /// Nome do clipe de 3 s da capa em vídeo, dentro de `CoverStorage.folder`.
    var coverVideoFile: String? = nil
    /// Quantas fotos o usuário pediu na escolha em andamento. `nil` enquanto a pergunta ainda não
    /// foi respondida (antes ou durante a primeira passada, ou parado na tela da pergunta).
    var choiceTarget: Int? = nil
    /// A escolha chegou ao resultado. Enquanto for `false`, sair e voltar retoma de onde parou.
    var isChoiceFinished: Bool = false
    /// As fotos do catálogo. Guardam só a referência para a galeria, não a imagem.
    @Relationship(deleteRule: .cascade, inverse: \Photo.catalog)
    var photos: [Photo] = []

    init(title: String, imageShown: Data?) {
        self.title = title
        self.imageShown = imageShown
    }

    /// Relacionamentos no SwiftData não têm ordem garantida, então ordenamos pela data em que foram adicionadas.
    var sortedPhotos: [Photo] {
        photos.sorted { $0.addedAt < $1.addedAt }
    }

    /// Fotos escolhidas (✓), na ordem em que entraram.
    var keptPhotos: [Photo] {
        sortedPhotos.filter { $0.isKept == true }
    }

    /// Fotos ainda sem ✓ nem ✗, na ordem em que entraram.
    var undecidedPhotos: [Photo] {
        sortedPhotos.filter { $0.isKept == nil }
    }

    /// Ordem do grid: as fotos escolhidas (✓) primeiro, depois o resto, cada grupo na ordem em que entrou.
    var photosKeptFirst: [Photo] {
        let sorted = sortedPhotos
        return sorted.filter { $0.isKept == true } + sorted.filter { $0.isKept != true }
    }

    /// Ainda há fotos sem ✓ nem ✗ (por exemplo, fotos adicionadas depois da última escolha).
    var hasUndecided: Bool {
        photos.contains { $0.isKept == nil }
    }

    /// Fotos que ainda podem acabar escolhidas: as sem decisão e as mantidas (as descartadas saíram do jogo).
    var photosInPlay: Int {
        photos.filter { $0.isKept != false }.count
    }

    /// Alguma foto já tem ✓ ou ✗.
    var hasChoices: Bool {
        photos.contains { $0.isKept != nil }
    }

    /// Há uma escolha começada e ainda não terminada.
    var isChoiceInProgress: Bool {
        hasChoices && !(isChoiceFinished && !hasUndecided)
    }

    /// Apaga o catálogo e o clipe da capa em vídeo, se houver (o arquivo fica fora do SwiftData).
    /// As fotos vão junto pela regra de cascata; na galeria elas continuam.
    func delete(from context: ModelContext) {
        if let coverVideoFile { CoverStorage.remove(coverVideoFile) }
        context.delete(self)
    }

    /// Apaga as escolhas e os descartes: a próxima escolha começa da primeira leva, com todas as fotos.
    func resetChoices() {
        for photo in photos { photo.isKept = nil }
        choiceTarget = nil
        isChoiceFinished = false
    }
}
