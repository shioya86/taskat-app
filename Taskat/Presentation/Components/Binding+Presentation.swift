//
//  Binding+Presentation.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

extension Binding where Value == Bool {
    /// ダイアログやシートを表示しているかを表す。
    ///
    /// `isPresented` が `true` のあいだ表示し、利用者が閉じたら `onDismiss` を呼ぶ。
    /// 表示の対象を `Optional` で持ち、閉じたら `nil` に戻す、という使い方をまとめたもの。
    init(isPresented: @escaping @MainActor () -> Bool, onDismiss: @escaping @MainActor () -> Void) {
        self.init(
            get: { isPresented() },
            set: { newValue in
                if !newValue {
                    onDismiss()
                }
            }
        )
    }
}
