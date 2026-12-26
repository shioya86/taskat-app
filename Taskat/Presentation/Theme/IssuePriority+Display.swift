//
//  IssuePriority+Display.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

extension IssuePriority {
    /// 画面に表示する名前。
    var title: String {
        switch self {
        case .low: "低"
        case .medium: "中"
        case .high: "高"
        }
    }

    /// カードに出す印（SF Symbols の名前）。
    var systemImage: String {
        switch self {
        case .low: "arrow.down"
        case .medium: "equal"
        case .high: "arrow.up"
        }
    }

    /// 印の色。
    var color: Color {
        switch self {
        case .low: .blue
        case .medium: .orange
        case .high: .red
        }
    }
}

extension Optional where Wrapped == IssuePriority {
    /// 画面に表示する名前。`nil` なら「なし」。
    var title: String {
        self?.title ?? "なし"
    }
}

/// 優先度の印。優先度なしなら何も表示しない。
struct PriorityIcon: View {
    let priority: IssuePriority?

    var body: some View {
        if let priority {
            Image(systemName: priority.systemImage)
                .font(.caption.bold())
                .foregroundStyle(priority.color)
                .help("優先度：\(priority.title)")
                .accessibilityLabel("優先度：\(priority.title)")
        }
    }
}
