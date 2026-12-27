//
//  UpdateCheckModel.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// メニューの「アップデートを確認…」の状態。確かめた結果を、画面の知らせ（アラート）として出す。
///
/// 通信するのは、利用者がメニューを選んだときだけにする。
@Observable
final class UpdateCheckModel {
    /// 知らせる内容。
    enum Notice: Identifiable {
        case upToDate(current: String)
        case available(version: String, current: String, pageURL: URL)
        case noRelease
        case failed

        var id: String {
            switch self {
            case .upToDate: "upToDate"
            case .available: "available"
            case .noRelease: "noRelease"
            case .failed: "failed"
            }
        }
    }

    private let checker: UpdateChecker

    /// 確かめている途中か。途中は、メニューを押せなくする。
    private(set) var isChecking = false

    /// 表示している知らせ。`nil` なら表示しない。
    var notice: Notice?

    init(checker: UpdateChecker) {
        self.checker = checker
    }

    func check() {
        guard !isChecking else {
            return
        }
        isChecking = true
        Task {
            defer { isChecking = false }
            do {
                switch try await checker.check() {
                case .upToDate(let current):
                    notice = .upToDate(current: current.description)
                case .available(let release, let current):
                    notice = .available(version: release.version.description, current: current.description, pageURL: release.pageURL)
                case .noRelease:
                    notice = .noRelease
                }
            } catch {
                notice = .failed
            }
        }
    }
}

extension View {
    /// アップデートを確かめた結果の知らせを出す。
    func updateCheckNotice(_ model: UpdateCheckModel?) -> some View {
        modifier(UpdateCheckNotice(model: model))
    }
}

private struct UpdateCheckNotice: ViewModifier {
    let model: UpdateCheckModel?
    @Environment(\.openURL) private var openURL

    func body(content: Content) -> some View {
        if let model {
            @Bindable var model = model
            content.alert(item: $model.notice) { notice in
                alert(for: notice)
            }
        } else {
            content
        }
    }

    private func alert(for notice: UpdateCheckModel.Notice) -> Alert {
        switch notice {
        case .upToDate(let current):
            Alert(title: Text("Taskat は最新の版です"), message: Text("今の版：\(current)"))
        case .available(let version, let current, let pageURL):
            Alert(
                title: Text("新しい版があります"),
                message: Text("新しい版：\(version)（今の版：\(current)）\nダウンロードのページから入手して、今のアプリと入れ替えてください。"),
                primaryButton: .default(Text("ダウンロードのページを開く")) {
                    openURL(pageURL)
                },
                secondaryButton: .cancel(Text("あとで"))
            )
        case .noRelease:
            Alert(title: Text("公開されている版はまだありません"))
        case .failed:
            Alert(title: Text("アップデートを確認できませんでした"), message: Text("インターネットへの接続を確かめて、もう一度試してください。"))
        }
    }
}
