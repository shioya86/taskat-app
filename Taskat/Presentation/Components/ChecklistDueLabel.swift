//
//  ChecklistDueLabel.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import SwiftUI

/// チェックリストの項目の期限。近い期限は橙、過ぎた期限は赤で目立たせる。
struct ChecklistDueLabel: View {
    let dueDate: Date

    /// 近さを色で示すか。終わった項目や、完了した Issue の項目では `false` にする。
    let isEmphasized: Bool

    var body: some View {
        Label(dueDate.dueDateText, systemImage: "calendar")
            .foregroundStyle(style)
            .help(helpText)
            .accessibilityLabel("\(helpText) \(dueDate.dueDateText)")
    }

    private var status: DueStatus {
        isEmphasized ? DueStatus(dueDate: dueDate) : .later
    }

    private var style: AnyShapeStyle {
        switch status {
        case .overdue: AnyShapeStyle(.red)
        case .soon: AnyShapeStyle(.orange)
        case .later: AnyShapeStyle(.secondary)
        }
    }

    private var helpText: String {
        switch status {
        case .overdue: "項目の期限切れ"
        case .soon: "項目の期限が近い"
        case .later: "項目の期限"
        }
    }
}

#Preview {
    VStack(alignment: .leading) {
        ChecklistDueLabel(dueDate: .now.addingTimeInterval(-86400), isEmphasized: true)
        ChecklistDueLabel(dueDate: .now, isEmphasized: true)
        ChecklistDueLabel(dueDate: .now.addingTimeInterval(86400 * 10), isEmphasized: true)
    }
    .padding()
}
