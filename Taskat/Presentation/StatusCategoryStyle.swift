//
//  StatusCategoryStyle.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

extension StatusCategory {
    /// 画面に表示する名前。
    var displayName: String {
        switch self {
        case .todo:
            "未着手"
        case .inProgress:
            "進行中"
        case .done:
            "完了"
        }
    }
}
