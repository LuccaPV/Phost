//
//  Tags.swift
//  Proj06
//
//  Created by Lucca Pivoto on 15/07/25.
//
import SwiftUI
import Foundation

struct TagView: View{
    var tagEx: TagsModel = tags[1]
    var body: some View{
        RoundedRectangle(cornerRadius: 22)
            .frame(width: 136 , height: 24)
            .foregroundStyle(tagEx.color)
    }
}

#Preview {
    TagView()
}
