//
//  IssueKeyCopyButton.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import SwiftUI

/// 課題キー。押すと、課題キーをコピーする。
struct IssueKeyCopyButton: View {
    let key: IssueKey

    /// 押せることがわかるよう、コピーのアイコンを添えるか。
    var showsIcon = false

    let onCopy: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: onCopy) {
            HStack(spacing: 4) {
                Text(key.description)
                    .font(.caption.monospaced())
                    .underline(isHovering)
                if showsIcon {
                    Image(systemName: "square.on.square")
                        .font(.caption)
                }
            }
            // borderless のボタンの中では色が一段薄くなるため、primary でほかの補足の文字と同じ濃さになる。
            .foregroundStyle(.primary)
            .fixedSize()
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .onHover { isHovering = $0 }
        .help("課題キーをコピー")
        .accessibilityLabel("課題キー \(key.description) をコピー")
    }
}
