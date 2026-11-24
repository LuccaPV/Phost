//
//  ShareSheet.swift
//  Phost
//

import UIKit

/// Abre a folha de compartilhamento do sistema (Instagram, editores de foto, AirDrop, Salvar em Arquivos…).
/// Fica no UIKit porque o `ShareLink` precisa dos arquivos prontos antes do toque,
/// e as fotos só são preparadas (às vezes baixadas do iCloud) depois que o usuário pede.
enum ShareSheet {
    @MainActor static func present(_ items: [Any]) {
        guard !items.isEmpty,
              let window = UIApplication.shared.connectedScenes
                .compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first,
              var top = window.rootViewController else { return }
        while let presented = top.presentedViewController { top = presented }

        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        // No iPad a folha abre num balão: sai do topo da tela, perto da barra onde está o menu.
        controller.popoverPresentationController?.sourceView = window
        controller.popoverPresentationController?.sourceRect = CGRect(x: window.bounds.maxX - 60, y: window.safeAreaInsets.top, width: 1, height: 1)
        top.present(controller, animated: true)
    }
}
