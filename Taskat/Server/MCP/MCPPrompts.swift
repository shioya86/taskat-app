//
//  MCPPrompts.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// AI クライアント向けのプロンプト（MCP の `prompts`）。利用者が選んで呼ぶ、決まった作業の手順を渡す。
///
/// プロンプトの一覧は、アプリに同梱した `mcp-prompts.json` に書く。各プロンプトの本文は、`file` に書いた名前の Markdown ファイルに書く。
nonisolated struct MCPPrompts: Sendable {
    /// プロンプトの名前、題、説明と本文。
    struct Prompt: Sendable {
        let name: String
        let title: String
        let description: String
        let text: String
    }

    let prompts: [Prompt]

    init() {
        do {
            prompts = try Self.load()
        } catch {
            assertionFailure("mcp-prompts.json を読み込めませんでした。（\(error)）")
            prompts = []
        }
    }

    /// `prompts/list` で返すプロンプトの一覧。
    func list() -> [[String: Any]] {
        prompts.map { ["name": $0.name, "title": $0.title, "description": $0.description] }
    }

    /// `prompts/get` で返すプロンプト。存在しないプロンプトなら `nil` を返す。
    func get(_ name: String) -> [String: Any]? {
        guard let prompt = prompts.first(where: { $0.name == name }) else {
            return nil
        }
        return [
            "description": prompt.description,
            "messages": [["role": "user", "content": ["type": "text", "text": prompt.text]]],
        ]
    }

    private struct Catalog: Decodable {
        struct Entry: Decodable {
            let name: String
            let title: String
            let description: String
            let file: String
        }

        let prompts: [Entry]
    }

    private struct MissingResource: Error {
        let name: String
    }

    private static func load() throws -> [Prompt] {
        let catalog = try JSONDecoder().decode(Catalog.self, from: try resource("mcp-prompts", withExtension: "json"))
        return try catalog.prompts.map { entry in
            Prompt(
                name: entry.name,
                title: entry.title,
                description: entry.description,
                text: String(decoding: try resource(entry.file, withExtension: "md"), as: UTF8.self)
            )
        }
    }

    private static func resource(_ name: String, withExtension ext: String) throws -> Data {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext) else {
            throw MissingResource(name: "\(name).\(ext)")
        }
        return try Data(contentsOf: url)
    }
}
