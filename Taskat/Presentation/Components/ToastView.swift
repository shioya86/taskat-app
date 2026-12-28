//
//  ToastView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/28.
//

import SwiftUI

/// 画面の下に短く出す知らせ。押せる部品は持たず、出した側が少し経ってから消す。
struct ToastView: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "checkmark.circle.fill")
            .font(.callout)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            // macOS が出す知らせ（音量の変更など）に合わせ、カプセル型ではなく角丸の四角にする。
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
    }
}

#Preview {
    ToastView(message: "WORK-12 の指示をコピーしました")
        .padding()
}
