//
//  Tags.swift
//  Proj06
//
//  Created by Lucca Pivoto on 15/07/25.
//
import SwiftUI
import Foundation

struct SheetTagView: View{
    @StateObject var viewModel = TagsViewModel()
    var body: some View{
            ZStack(){
                RoundedRectangle(cornerRadius: 22)
                    .frame(width: 136 , height: 24)
                    .foregroundStyle(viewModel.tags.first?.color ?? .red)
                Text("\(viewModel.tags.first?.name ?? "  ")")
                    .font(.system(size: 18))
                    .fontWeight(.semibold)
            }
        }
    }

#Preview {
    SheetTagView()
}
