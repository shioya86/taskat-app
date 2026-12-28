//
//  PageHeader.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/28.
//

import SwiftUI

/// ページの一番上に置く見出し。ページの名前、説明、ページについての情報を、ツールバーではなくページの中に並べる。
///
/// 1 行目に、アイコン、名前、名前の補足（キーや「アーカイブ済み」の印など）を並べ、右端にページの操作を置く。
/// その下に説明と、件数などの情報を並べる。説明が空なら、説明の行は出さない。
struct PageHeader<Icon: View, TitleAccessory: View, Trailing: View, Details: View>: View {
    let title: String
    var description: String = ""
    @ViewBuilder var icon: Icon
    @ViewBuilder var titleAccessory: TitleAccessory
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var details: Details

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // タイトルと説明は 1 つのまとまりとして詰めて並べ、件数などの情報はまとまりの外に少し離して置く。
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(title)
                            .font(.title2.weight(.semibold))
                        titleAccessory
                        Spacer()
                        trailing
                    }
                    if !trimmedDescription.isEmpty {
                        Text(trimmedDescription)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .frame(maxWidth: 720, alignment: .leading)
                            .help(trimmedDescription)
                    }
                }
                details
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)

            Divider()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var trimmedDescription: String {
        description.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension PageHeader where TitleAccessory == EmptyView, Trailing == EmptyView, Details == EmptyView {
    /// 名前と説明だけの見出し。
    init(title: String, description: String = "", @ViewBuilder icon: () -> Icon) {
        self.init(title: title, description: description, icon: icon, titleAccessory: { EmptyView() }, trailing: { EmptyView() }, details: { EmptyView() })
    }
}

extension PageHeader where TitleAccessory == EmptyView, Trailing == EmptyView {
    /// 名前と説明に、件数などの情報を添えた見出し。
    init(title: String, description: String = "", @ViewBuilder icon: () -> Icon, @ViewBuilder details: () -> Details) {
        self.init(title: title, description: description, icon: icon, titleAccessory: { EmptyView() }, trailing: { EmptyView() }, details: details)
    }
}

/// 件数の並び。1 つずつ、アイコン、名前、数を 1 行に詰めた小さな印にする。場所を取らないよう、文字の高さに収める。
struct CountList: View {
    /// 名前と数の組。`isWarning` なら赤で出す。
    struct Item: Identifiable {
        let title: String
        let count: Int
        var systemImage: String?
        var isWarning = false

        var id: String { title }
    }

    let items: [Item]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(items) { item in
                HStack(spacing: 4) {
                    if let systemImage = item.systemImage {
                        Image(systemName: systemImage)
                            .imageScale(.small)
                    }
                    Text(item.title)
                    Text("\(item.count)")
                        .monospacedDigit()
                        .fontWeight(.semibold)
                        .foregroundStyle(item.isWarning ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
                }
                .font(.caption)
                .foregroundStyle(item.isWarning ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    item.isWarning ? AnyShapeStyle(.red.opacity(0.1)) : AnyShapeStyle(.quaternary.opacity(0.5)),
                    in: RoundedRectangle(cornerRadius: 6)
                )
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// パンくず。今どこを見ているかを、サイドバーの区切りから「区切り › ページ」の形で示す。ツールバーの左側に置く。
struct Breadcrumb<Icon: View>: View {
    let section: String
    let title: String
    @ViewBuilder var icon: Icon

    var body: some View {
        HStack(spacing: 6) {
            Text(section)
                .foregroundStyle(.secondary)
            Image(systemName: "chevron.right")
                .imageScale(.small)
                .foregroundStyle(.tertiary)
            HStack(spacing: 4) {
                icon
                Text(title)
            }
        }
        .font(.callout)
        .padding(.horizontal, 8)
        .accessibilityElement(children: .combine)
    }
}
