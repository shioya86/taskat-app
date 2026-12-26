//
//  LabelSettingsView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// 設定ウィンドウの「ラベル」タブ。ラベルの一覧を表示し、追加画面を開く。
///
/// 名前と色の変更、削除は、今後ここに加える。
struct LabelSettingsView: View {
    let viewModel: BoardViewModel

    @State private var isAddingLabel = false

    var body: some View {
        Form {
            Section {
                if viewModel.labels.isEmpty {
                    Text("ラベルはまだありません。")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(viewModel.labels) { label in
                        Label {
                            Text(label.name)
                        } icon: {
                            Circle()
                                .fill(label.color.color)
                                .frame(width: 10, height: 10)
                        }
                    }
                }
            } header: {
                Text("ラベル")
            } footer: {
                HStack(alignment: .top) {
                    Text("Issue を分類するためのラベルです。すべてのプロジェクトで共通です。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("ラベルを追加…") {
                        isAddingLabel = true
                    }
                }
            }
        }
        .formStyle(.grouped)
        .sheet(isPresented: $isAddingLabel) {
            NewLabelView(viewModel: viewModel)
        }
    }
}

#Preview {
    LabelSettingsView(viewModel: .sample())
        .frame(width: 480, height: 360)
}
