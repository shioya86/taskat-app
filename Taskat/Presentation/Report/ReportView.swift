//
//  ReportView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// レポートの画面。サイドバーで「レポート」を選んだときに、カンバンの代わりに表示する。
///
/// 上部で期間を選び、その期間に完了した Issue を、取り組みごとの見出しを付けて並べる。Issue を押すと、詳細パネルを開く。
struct ReportView: View {
    @Bindable var viewModel: BoardViewModel

    var body: some View {
        VStack(spacing: 0) {
            controls
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            Divider()
            content
        }
    }

    // MARK: - 条件

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("期間", selection: $viewModel.reportSettings.kind) {
                ForEach(ReportSettings.Kind.allCases) { kind in
                    Text(kind.title).tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            HStack(spacing: 12) {
                periodDetail
                Spacer()
                Toggle("「修正しない」を含める", isOn: $viewModel.reportSettings.includesWontDo)
                    .toggleStyle(.checkbox)
            }
            .controlSize(.small)

            summary
        }
    }

    /// 四半期、半期、任意のときに出す、細かい期間の選択。
    @ViewBuilder
    private var periodDetail: some View {
        switch viewModel.reportSettings.kind {
        case .quarter:
            fiscalYearPicker
            Picker("四半期", selection: $viewModel.reportSettings.quarter) {
                ForEach(1...4, id: \.self) { quarter in
                    Text(ReportSettings.quarterTitle(quarter)).tag(quarter)
                }
            }
            .labelsHidden()
            .fixedSize()
        case .half:
            fiscalYearPicker
            Picker("半期", selection: $viewModel.reportSettings.half) {
                Text("上期（4〜9 月）").tag(1)
                Text("下期（10〜3 月）").tag(2)
            }
            .labelsHidden()
            .fixedSize()
        case .custom:
            DatePicker("開始", selection: $viewModel.reportSettings.from, displayedComponents: .date)
                .fixedSize()
            DatePicker("終了", selection: $viewModel.reportSettings.to, displayedComponents: .date)
                .fixedSize()
        default:
            EmptyView()
        }
    }

    private var fiscalYearPicker: some View {
        Picker("年度", selection: $viewModel.reportSettings.fiscalYear) {
            ForEach(ReportSettings.fiscalYearChoices, id: \.self) { year in
                Text(verbatim: "\(year)年度").tag(year)
            }
        }
        .labelsHidden()
        .fixedSize()
    }

    /// 期間の日付と件数。
    @ViewBuilder
    private var summary: some View {
        switch viewModel.currentReport {
        case .success(let report):
            Text(verbatim: "\(report.firstDay.dueDateText) 〜 \(report.lastDay.dueDateText)　完了 \(report.issueCount) 件")
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
        case .failure(let error):
            Text(error.displayMessage)
                .font(.callout)
                .foregroundStyle(.red)
        }
    }

    // MARK: - 中身

    @ViewBuilder
    private var content: some View {
        if case .success(let report) = viewModel.currentReport, !report.groups.isEmpty {
            List {
                ForEach(Array(report.groups.enumerated()), id: \.offset) { _, group in
                    Section {
                        ForEach(group.issues) { issue in
                            row(issue)
                        }
                    } header: {
                        HStack {
                            Label(group.initiative?.name ?? "取り組みなし", systemImage: group.initiative == nil ? "tray" : "target")
                            Spacer()
                            Text(verbatim: "\(group.issues.count) 件")
                                .monospacedDigit()
                        }
                        .font(.headline)
                    }
                }
            }
            .listStyle(.inset)
        } else {
            ContentUnavailableView {
                Label {
                    Text("この期間に完了した Issue はありません")
                } icon: {
                    MuscatBerryImage()
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    /// 完了した Issue の 1 行。押すと詳細パネルを開く。
    private func row(_ issue: Issue) -> some View {
        let isWontDo = issue.resolution == .wontDo
        return Button {
            viewModel.toggleSelection(of: issue)
        } label: {
            HStack(spacing: 8) {
                Text(issue.key.description)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                Text(issue.title)
                    .strikethrough(isWontDo)
                    .foregroundStyle(isWontDo ? .secondary : .primary)
                    .lineLimit(1)
                if isWontDo {
                    Label("修正しない", systemImage: "nosign")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if let project = viewModel.projects.first(where: { $0.id == issue.projectID }) {
                    Text(project.name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let completedAt = issue.completedAt {
                    Text(completedAt.dueDateText)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .help("完了日時：\(completedAt.formatted(date: .numeric, time: .shortened))")
                }
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(issue.id == viewModel.selectedIssueID ? Color.accentColor.opacity(0.12) : nil)
    }
}

#Preview {
    ReportView(viewModel: .sample())
        .frame(width: 700, height: 500)
}
