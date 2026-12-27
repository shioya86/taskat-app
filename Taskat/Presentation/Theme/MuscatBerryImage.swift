//
//  MuscatBerryImage.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// アプリのアイコンと同じ水彩画から切り抜いた、マスカットの粒の絵。
///
/// 何もないときの画面など、限られた場所にだけ置いて、アプリの印にする。
/// 飾りのため、読み上げの対象にしない。
struct MuscatBerryImage: View {
    /// 絵の幅と高さ。
    var size: CGFloat = 64

    var body: some View {
        Image("MuscatBerry")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

#Preview {
    MuscatBerryImage(size: 96)
        .padding()
}
