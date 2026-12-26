//
//  ServerStatusIndicator.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// AI や外部ツール向けのサーバーの状態を示す小さな表示。サイドバーの下に置く。
///
/// 色の付いた点で状態を示し、押すと API と MCP の詳しい状態を表示する。
/// API と MCP は同じサーバーで動くため、状態は共通である。
struct ServerStatusIndicator: View {
    let status: APIServerStatus

    @State private var isShowingDetails = false

    var body: some View {
        Button {
            isShowingDetails.toggle()
        } label: {
            HStack(spacing: 4) {
                Circle()
                    .fill(color)
                    .frame(width: 7, height: 7)
                Text("API")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.borderless)
        .help("API サーバー：\(summary)")
        .accessibilityLabel("API サーバー：\(summary)")
        .popover(isPresented: $isShowingDetails, arrowEdge: .top) {
            details
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("サーバーの状態")
                .font(.headline)

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                GridRow {
                    Text("API")
                        .foregroundStyle(.secondary)
                    stateLabel
                }
                GridRow {
                    Text("アドレス")
                        .foregroundStyle(.secondary)
                    Text("\(status.baseURL)/api")
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                }
                GridRow {
                    Text("定義")
                        .foregroundStyle(.secondary)
                    Text("\(status.baseURL)/api/openapi.yaml")
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                }
                Divider()
                GridRow {
                    Text("MCP")
                        .foregroundStyle(.secondary)
                    stateLabel
                }
                GridRow {
                    Text("アドレス")
                        .foregroundStyle(.secondary)
                    Text("\(status.baseURL)/mcp")
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                }
            }

            Text("アプリを起動している間、この Mac の中から接続できます。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(width: 380, alignment: .leading)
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

    private var color: Color {
        switch status.state {
        case .starting: .gray
        case .running: .green
        case .failed: .red
        }
    }

    private var summary: String {
        switch status.state {
        case .starting: "起動中"
        case .running: "動作中"
        case .failed: "起動できません"
        }
    }
}

#Preview {
    ServerStatusIndicator(status: APIServerStatus(baseURL: "http://127.0.0.1:47600"))
        .padding()
}
