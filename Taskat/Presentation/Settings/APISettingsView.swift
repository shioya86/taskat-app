//
//  APISettingsView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import AppKit
import SwiftUI

/// 設定ウィンドウの「API」タブ。AI や外部ツール向けのサーバー（REST と MCP）のアドレスと状態を表示する。
struct APISettingsView: View {
    let status: APIServerStatus

    var body: some View {
        Form {
            Section {
                LabeledContent("状態") {
                    stateLabel
                }
                LabeledContent("アドレス") {
                    HStack {
                        Text(status.baseURL)
                            .font(.body.monospaced())
                            .textSelection(.enabled)
                        Button {
                            copy(status.baseURL)
                        } label: {
                            Image(systemName: "doc.on.doc")
                        }
                        .buttonStyle(.borderless)
                        .help("アドレスをコピー")
                    }
                }
            } header: {
                Text("サーバー")
            } footer: {
                Text("アプリを起動している間、この Mac の中からだけ接続できます。ブラウザで開いた Web ページからの要求は受け付けません。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack {
                    Text(openAPIURL)
                        .font(.body.monospaced())
                        .textSelection(.enabled)
                    Spacer()
                    Button {
                        copy(openAPIURL)
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .buttonStyle(.borderless)
                    .help("定義のアドレスをコピー")
                }
            } header: {
                Text("API の定義（OpenAPI）")
            } footer: {
                Text("AI エージェントには、このアドレスを読んでから API を使うよう伝えてください。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack {
                    Text(mcpURL)
                        .font(.body.monospaced())
                        .textSelection(.enabled)
                    Spacer()
                    Button {
                        copy(mcpURL)
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .buttonStyle(.borderless)
                    .help("MCP のアドレスをコピー")
                }
                HStack(alignment: .top) {
                    Text(claudeCodeCommand)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                    Spacer()
                    Button {
                        copy(claudeCodeCommand)
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .buttonStyle(.borderless)
                    .help("コマンドをコピー")
                }
            } header: {
                Text("MCP")
            } footer: {
                Text("AI クライアントにこのアドレスを登録すると、Taskat の操作をツールとして使えます。Claude Code には、上のコマンドで登録できます。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("動作の確認") {
                HStack(alignment: .top) {
                    Text(healthCommand)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                    Spacer()
                    Button {
                        copy(healthCommand)
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .buttonStyle(.borderless)
                    .help("コマンドをコピー")
                }
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private var stateLabel: some View {
        switch status.state {
        case .starting:
            Label("起動中", systemImage: "circle.dotted")
                .foregroundStyle(.secondary)
        case .running:
            Label("動作中", systemImage: "circle.fill")
                .foregroundStyle(.green)
        case .failed(let message):
            Label("起動できません：\(message)", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
        }
    }

    private var openAPIURL: String {
        "\(status.baseURL)/api/openapi.yaml"
    }

    private var mcpURL: String {
        "\(status.baseURL)/mcp"
    }

    private var claudeCodeCommand: String {
        "claude mcp add --transport http taskat \(mcpURL)"
    }

    private var healthCommand: String {
        "curl \(status.baseURL)/api/health"
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

#Preview {
    APISettingsView(status: APIServerStatus(baseURL: "http://127.0.0.1:47600"))
        .frame(width: 480, height: 360)
}
