//
//  UserProfileView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import AppKit
import Collaboration
import SwiftUI

/// この Mac のユーザーのアイコンと名前。サイドバーの左下に表示し、誰のタスクかを示す。
/// 右端には、設定ウィンドウを開くボタンを置く。
///
/// 名前は macOS のユーザーアカウントのフルネーム、アイコンはアカウントの写真を使う。
/// 写真を読めなかったときは、名前の頭文字を丸の中に表示する。
struct UserProfileView: View {
    private let profile = UserProfile.current

    /// サーバーの状態。アプリの起動部分が環境に入れる。プレビューなどで入っていなければ、表示しない。
    @Environment(APIServerStatus.self) private var serverStatus: APIServerStatus?

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                avatar
                    .frame(width: 28, height: 28)
                    .clipShape(Circle())
                Text(profile.name)
                    .font(.callout)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            // アイコンと名前を 1 つのまとまりとして読み上げる。設定のボタンは別に読み上げる。
            .accessibilityElement(children: .combine)

            Spacer()

            if let serverStatus {
                ServerStatusIndicator(status: serverStatus)
            }

            // 設定ウィンドウを開く。メニューの「Taskat ▸ 設定…」（⌘,）と同じウィンドウが開く。
            SettingsLink {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("設定")
            .help("設定（⌘,）")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var avatar: some View {
        if let image = profile.image {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
        } else {
            Circle()
                .fill(.tint.opacity(0.2))
                .overlay {
                    Text(profile.initials)
                        .font(.caption.bold())
                        .foregroundStyle(.tint)
                }
        }
    }
}

// MARK: - UserProfile

/// この Mac のユーザーの名前とアイコン。
struct UserProfile {
    let name: String
    let image: NSImage?

    /// 名前の頭文字。空白で区切った語の先頭の文字を、最大 2 文字つなげる（例：Taro Yamada → TY）。
    var initials: String {
        let words = name.split(separator: " ").prefix(2)
        let letters = words.compactMap(\.first).map { String($0).uppercased() }
        return letters.isEmpty ? "?" : letters.joined()
    }

    /// 現在ログインしているユーザーの情報。
    static var current: UserProfile {
        let fullName = NSFullUserName()
        let name = fullName.isEmpty ? NSUserName() : fullName
        let identity = CBUserIdentity(posixUID: getuid(), authority: .default())
        return UserProfile(name: name, image: identity?.image)
    }
}

#Preview {
    UserProfileView()
        .frame(width: 220)
}
