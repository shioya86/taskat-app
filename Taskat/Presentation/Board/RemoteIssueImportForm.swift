//
//  RemoteIssueImportForm.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// リモート（GitHub Issues、Jira など）の Issue を、同期の Issue として取り込むフォーム。新規 Issue の画面の中に置く。
///
/// Taskat はリモートにつながらないため、リモートの状態は利用者がここで入れる。
/// 取り込んだあとにリモートの状態を最新に保つのは AI エージェントの役目であることを、フォームの上で知らせる。
///
/// サービスの名前と ID の書き方は、AI エージェントの同期の手順（MCP のプロンプト `sync_remote`）とそろえる。
/// 書き方が違うと、同じリモートの Issue を別のものとして取り込んでしまうため。
struct RemoteIssueImportForm: View {
    let viewModel: BoardViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var projectID: Project.ID?
    @State private var url = ""
    @State private var service: RemoteService = .github
    @State private var otherServiceName = ""
    @State private var externalID = ""
    @State private var remoteTitle = ""
    @State private var title = ""
    @State private var bodyText = ""
    @State private var githubState: GitHubIssueState = .open
    @State private var remoteStatus = ""
    @State private var category: StatusCategory = .todo
    @State private var errorMessage: String?
    /// すでにある同期の Issue だったため、新しく作らずに更新したか。
    @State private var updatedExisting = false

    var body: some View {
        Form {
            Section {
                Label {
                    Text("Taskat はリモートにつながりません。取り込んだあとのリモートのステータスとタイトルは、AI エージェントに MCP のプロンプト「sync_remote」で同期を頼むと更新されます。頼むまでは、ここで入れた状態のままです。")
                        .font(.callout)
                } icon: {
                    Image(systemName: "info.circle")
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Picker("プロジェクト", selection: $projectID) {
                    ForEach(viewModel.activeProjects) { project in
                        Text("\(project.name) (\(project.key.rawValue))")
                            .tag(Optional(project.id))
                    }
                }
            }

            Section {
                TextField("URL", text: $url, prompt: Text("Issue のページの URL"))
                    .onChange(of: url) { _, newValue in
                        fill(from: newValue)
                    }
                Picker("サービス", selection: $service) {
                    ForEach(RemoteService.allCases) { service in
                        Text(service.title).tag(service)
                    }
                }
                if service == .other {
                    TextField("サービスの名前", text: $otherServiceName, prompt: Text("英小文字で（例：linear）"))
                }
                TextField("ID", text: $externalID, prompt: Text(service.idPrompt))
            } header: {
                Text("リモートの Issue")
            } footer: {
                Text("GitHub と Jira の URL を貼ると、サービスと ID を埋めます。サービスと ID の組み合わせでリモートの Issue を見分け、同じ組み合わせの同期の Issue がすでにあれば、新しく作らずにその状態を更新します。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                TextField("タイトル", text: $remoteTitle, prompt: Text("リモートのタイトル"))
                if service == .github {
                    Picker("ステータス", selection: $githubState) {
                        ForEach(GitHubIssueState.allCases) { state in
                            Text(state.rawValue).tag(state)
                        }
                    }
                    .pickerStyle(.segmented)
                } else {
                    TextField("ステータス", text: $remoteStatus, prompt: Text("例：In Review"))
                    Picker("カテゴリ", selection: $category) {
                        ForEach(StatusCategory.allCases, id: \.self) { category in
                            Text(category.displayName).tag(category)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            } header: {
                Text("リモートの今の状態")
            } footer: {
                Text(service == .github
                     ? "open は未着手、closed は完了として扱います。取り込んだ Issue は、そのカテゴリの一番左の列に入ります。"
                     : "カテゴリは、リモートのステータスを Taskat の分け方に当てはめたものです。取り込んだ Issue は、このカテゴリの一番左の列に入ります。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                TextField("Taskat でのタイトル", text: $title, prompt: Text("省くと、リモートのタイトルを使います"))
                    .labelsHidden()
            } header: {
                Text("Taskat でのタイトル（省略可）")
            } footer: {
                Text("リモートのタイトルが \(Issue.titleLimit) 文字を超えるときは、短いタイトルを入れてください。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                TextField("説明", text: $bodyText, prompt: Text("リモートの説明を貼り付けます"), axis: .vertical)
                    .lineLimit(4...10)
                    .labelsHidden()
            } header: {
                Text("説明（省略可）")
            } footer: {
                Text("新しく作るときだけ使います。すでに同期の Issue があれば、その説明は変えません。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 600)
        .onAppear {
            projectID = viewModel.defaultProjectIDForNewIssue
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("キャンセル") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("取り込む") {
                    importIssue()
                }
                .disabled(projectID == nil)
            }
        }
        .alert("すでに取り込まれていました", isPresented: $updatedExisting) {
            Button("OK") {
                dismiss()
            }
        } message: {
            Text("同じサービスと ID の同期の Issue があったため、新しく作らずに、その Issue のリモートの状態を更新しました。Taskat のタイトルと説明は変えていません。")
        }
    }

    /// URL が GitHub か Jira の Issue のページなら、サービスと ID を埋める。どちらでもなければ何もしない。
    private func fill(from url: String) {
        guard let parsed = RemoteService.parse(url: url) else {
            return
        }
        service = parsed.service
        externalID = parsed.externalID
    }

    private func importIssue() {
        guard let projectID else {
            return
        }
        let serviceName = service == .other ? otherServiceName : service.rawValue
        let status = service == .github ? githubState.rawValue : remoteStatus
        let statusCategory = service == .github ? githubState.category : category
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        Task {
            do {
                let isNew = try await viewModel.importRemoteIssue(
                    projectID: projectID,
                    service: serviceName,
                    externalID: externalID,
                    url: url,
                    remoteStatus: status,
                    category: statusCategory,
                    remoteTitle: remoteTitle,
                    title: trimmedTitle.isEmpty ? nil : trimmedTitle,
                    body: bodyText
                )
                if isNew {
                    dismiss()
                } else {
                    updatedExisting = true
                }
            } catch {
                errorMessage = error.displayMessage
            }
        }
    }
}

// MARK: - サービス

/// 取り込み元のサービス。GitHub と Jira は、AI エージェントの同期の手順と同じ名前で記録する。
enum RemoteService: String, CaseIterable, Identifiable {
    case github
    case jira
    case other

    var id: Self { self }

    var title: String {
        switch self {
        case .github: "GitHub"
        case .jira: "Jira"
        case .other: "その他"
        }
    }

    /// ID の入力欄の例。
    var idPrompt: String {
        switch self {
        case .github: "owner/repo#45"
        case .jira: "TEAM-102"
        case .other: "サービスの中での Issue の ID"
        }
    }

    /// Issue のページの URL から、サービスと ID を読み取る。GitHub と Jira の形でなければ `nil`。
    ///
    /// - GitHub：`https://github.com/<owner>/<repo>/issues/<番号>` → `<owner>/<repo>#<番号>`
    /// - Jira：`https://<サイト>/browse/<課題キー>` → `<課題キー>`
    static func parse(url: String) -> (service: RemoteService, externalID: String)? {
        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let components = URLComponents(string: trimmed), let host = components.host else {
            return nil
        }
        let parts = components.path.split(separator: "/").map(String.init)
        if host == "github.com", parts.count >= 4, parts[2] == "issues", Int(parts[3]) != nil {
            return (.github, "\(parts[0])/\(parts[1])#\(parts[3])")
        }
        if let index = parts.firstIndex(of: "browse"), index + 1 < parts.count,
           parts[index + 1].wholeMatch(of: /[A-Z][A-Z0-9_]*-\d+/) != nil {
            return (.jira, parts[index + 1])
        }
        return nil
    }
}

/// GitHub の Issue の状態。同期の手順と同じく、open は未着手、closed は完了に当てはめる。
enum GitHubIssueState: String, CaseIterable, Identifiable {
    case open
    case closed

    var id: Self { self }

    var category: StatusCategory {
        switch self {
        case .open: .todo
        case .closed: .done
        }
    }
}

#Preview {
    RemoteIssueImportForm(viewModel: .sample())
}
