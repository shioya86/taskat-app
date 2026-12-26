//
//  PriorityPicker.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// 優先度を「なし、低、中、高」の切り替えボタンで選ぶ。Issue の追加画面と詳細パネルで使う。
struct PriorityPicker: View {
    @Binding var selection: IssuePriority?

    var body: some View {
        Picker("優先度", selection: $selection) {
            Text(IssuePriority?.none.title).tag(IssuePriority?.none)
            ForEach(IssuePriority.allCases, id: \.self) { option in
                Text(option.title).tag(Optional(option))
            }
        }
        .pickerStyle(.segmented)
    }
}
