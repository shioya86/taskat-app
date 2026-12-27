//
//  ChecklistItemState+Display.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

extension ChecklistItemState {
    /// 項目の丸に使う SF Symbols の名前。完了は塗りつぶしたチェック、取りやめはバツ、未完了は輪郭だけの丸。
    var symbolName: String {
        switch self {
        case .open: "circle"
        case .done: "checkmark.circle.fill"
        case .cancelled: "xmark.circle"
        }
    }

    /// 丸を押すたびに切り替える、次の状態。未完了、完了、取りやめの順に回る。
    var next: ChecklistItemState {
        switch self {
        case .open: .done
        case .done: .cancelled
        case .cancelled: .open
        }
    }
}
