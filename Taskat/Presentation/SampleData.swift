//
//  SampleData.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

extension BoardViewModel {
    /// プレビュー用の仮データを入れた ViewModel。メモリ上のリポジトリを使う。
    ///
    /// 値はすべて固定で規則を満たすので、`try!` で作る。
    ///
    /// 期限は今日からの日数で指定する（負の値は過去の日付）。いつ起動しても期限切れの例が含まれるようにするため。
    static func sample() -> BoardViewModel {
        // 列の番号。どのプロジェクトも、初期値の To Do、In Progress、Done を使う。
        let todo = 0, inProgress = 1, done = 2

        let samples: [(key: String, name: String, issues: [(title: String, body: String, column: Int, dueInDays: Int?)])] = [
            ("WORK", "仕事", [
                ("見積書を送る", "先方の担当者に PDF で送る。\n金額は先週の打ち合わせで合意した内容に合わせる。", todo, -2),
                ("定例会議の議事録をまとめる", "", todo, nil),
                ("来期の予算案を確認する", "", todo, 10),
                ("提案資料を作る", "来週の打ち合わせまでに初版を作る。\n- 現状の課題\n- 改善案と効果\n- スケジュール", inProgress, 3),
                ("経費精算を提出する", "", done, -5),
                ("新メンバーのアカウントを申請する", "", done, nil),
            ]),
            ("HOME", "私用", [
                ("粗大ごみの回収を申し込む", "", todo, 7),
                ("確定申告の書類をそろえる", "源泉徴収票、医療費の領収書、ふるさと納税の受領証明書をそろえる。", inProgress, 30),
                ("エアコンのフィルターを掃除する", "", done, nil),
            ]),
            ("HOBBY", "趣味", [
                ("読みかけの本を読み終える", "", todo, nil),
                ("写真を整理してアルバムを作る", "", todo, 0),
                ("自転車のタイヤを交換する", "前輪のみ。サイズは 700x28C。", inProgress, nil),
            ]),
        ]

        let contact = try! IssueLabel(name: "連絡", color: .blue)
        let research = try! IssueLabel(name: "調べもの", color: .purple)
        let shopping = try! IssueLabel(name: "買い物", color: .orange)
        let labels = [contact, research, shopping]

        // 仮データの Issue の優先度。タイトルで指定し、どちらにもなければ中にする。
        let priorityByTitle: [String: IssuePriority] = [
            "見積書を送る": .high,
            "提案資料を作る": .high,
            "定例会議の議事録をまとめる": .low,
            "確定申告の書類をそろえる": .high,
            "エアコンのフィルターを掃除する": .low,
        ]
        // 仮データの Issue に付けるリンク。タイトルで指定する。
        let linksByTitle: [String: [ExternalLink]] = [
            "提案資料を作る": [
                try! ExternalLink(url: "https://example.com/proposal/draft", title: "提案資料の下書き"),
                try! ExternalLink(url: "https://example.com/meeting/notes"),
            ],
        ]
        // 仮データの Issue のチェックリスト。タイトルで指定する。
        let checklistByTitle: [String: [ChecklistItem]] = [
            "提案資料を作る": [
                try! ChecklistItem(text: "現状の課題をまとめる", isDone: true),
                try! ChecklistItem(text: "改善案と効果を書く", isDone: true),
                try! ChecklistItem(text: "スケジュールを引く"),
                try! ChecklistItem(text: "上長にレビューを依頼する"),
            ],
            "確定申告の書類をそろえる": [
                try! ChecklistItem(text: "源泉徴収票", isDone: true),
                try! ChecklistItem(text: "医療費の領収書"),
                try! ChecklistItem(text: "ふるさと納税の受領証明書"),
            ],
        ]
        let noPriorityTitles: Set<String> = ["読みかけの本を読み終える", "写真を整理してアルバムを作る"]

        // 仮データの Issue に付けるラベル。タイトルで指定する。
        let labelsByTitle: [String: Set<UUID>] = [
            "見積書を送る": [contact.id],
            "来期の予算案を確認する": [research.id],
            "新メンバーのアカウントを申請する": [contact.id],
            "粗大ごみの回収を申し込む": [contact.id],
            "確定申告の書類をそろえる": [research.id, contact.id],
            "自転車のタイヤを交換する": [shopping.id, research.id],
        ]

        // 仮データのプロジェクトの説明とリンク。キーで指定する。
        let projectBodies: [String: String] = [
            "WORK": "会社の業務。打ち合わせの準備、資料作成、事務手続きを入れる。",
            "HOME": "家のことと手続き。",
        ]
        let projectLinks: [String: [ExternalLink]] = [
            "WORK": [try! ExternalLink(url: "https://example.com/team/wiki", title: "チームの Wiki")],
        ]

        let projectStyles: [String: (color: PaletteColor, icon: ProjectIcon)] = [
            "WORK": (.blue, .briefcase),
            "HOME": (.green, .house),
            "HOBBY": (.orange, .gameController),
        ]

        var projects: [Project] = []
        var statusLists: [Project.ID: StatusList] = [:]
        var issues: [Issue] = []
        for sample in samples {
            let key = try! ProjectKey(sample.key)
            let project = try! Project(
                key: key,
                name: sample.name,
                body: projectBodies[sample.key] ?? "",
                links: projectLinks[sample.key] ?? [],
                color: projectStyles[sample.key]?.color ?? .blue,
                icon: projectStyles[sample.key]?.icon ?? .folder
            )
            projects.append(project)
            let statusList = StatusList.defaults()
            statusLists[project.id] = statusList
            var positions: [Int: Int] = [:]
            for (index, issue) in sample.issues.enumerated() {
                let position = positions[issue.column, default: 0]
                positions[issue.column] = position + 1
                issues.append(try! Issue(
                    projectID: project.id,
                    key: IssueKey(projectKey: key, number: index + 1),
                    title: issue.title,
                    body: issue.body,
                    statusID: statusList.statuses[issue.column].id,
                    dueDate: issue.dueInDays.map { Calendar.current.date(byAdding: .day, value: $0, to: .now)! },
                    priority: noPriorityTitles.contains(issue.title) ? nil : priorityByTitle[issue.title] ?? .default,
                    position: position,
                    labelIDs: labelsByTitle[issue.title] ?? [],
                    links: linksByTitle[issue.title] ?? [],
                    checklist: checklistByTitle[issue.title] ?? []
                ))
            }
        }
        // 仮データのコメント。「提案資料を作る」に、人間と AI のやり取りの例を付ける。
        var comments: [IssueComment] = []
        if let proposal = issues.first(where: { $0.title == "提案資料を作る" }) {
            comments = [
                try! IssueComment(
                    issueID: proposal.id,
                    body: "現状の課題を 3 点にまとめました。改善案は来週の定例で相談したいです。",
                    createdAt: Calendar.current.date(byAdding: .day, value: -2, to: .now)!
                ),
                try! IssueComment(
                    issueID: proposal.id,
                    body: "改善案の効果を試算し、資料の下書きに追記しました。\n前提にした数字は表の注記に書いています。",
                    createdAt: Calendar.current.date(byAdding: .hour, value: -3, to: .now)!
                ),
            ]
        }
        let useCases = UseCases.inMemory(
            projects: projects,
            issues: issues,
            comments: comments,
            statusLists: statusLists,
            labels: labels
        )
        let sortedLabels = labels.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return BoardViewModel(
            useCases: useCases,
            snapshot: Snapshot(
                projects: projects,
                statusLists: statusLists,
                issues: issues,
                labels: sortedLabels,
                comments: comments
            )
        )
    }
}
