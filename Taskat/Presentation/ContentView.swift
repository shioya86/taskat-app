//
//  ContentView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// 画面全体。左にサイドバー、中央に選択中の項目のカンバン（取り組みを選んでいるときは取り組みの一覧）、右に選択中の Issue の詳細を表示する。
struct ContentView: View {
    @Bindable var viewModel: BoardViewModel

    /// 外観の設定。次に起動したときも同じ外観になるよう保存する。
    @AppStorage("appearanceMode") private var appearanceMode: AppearanceMode = .system

    var body: some View {
        NavigationSplitView {
            ProjectSidebarView(
                projects: viewModel.activeProjects,
                archivedProjects: viewModel.archivedProjects,
                allIssuesCount: viewModel.allIssuesCount,
                flaggedIssuesCount: viewModel.flaggedIssuesCount,
                selection: $viewModel.selectedItem,
                onAddProject: { viewModel.isAddingProject = true },
                onEditProject: { viewModel.editingProject = $0 },
                onDeleteProject: { viewModel.projectPendingDeletion = $0 },
                onMoveProjects: { viewModel.moveProjects(fromOffsets: $0, toOffset: $1) },
                onArchiveProject: { viewModel.archiveProject($0.id) },
                onUnarchiveProject: { viewModel.unarchiveProject($0.id) },
                initiativeCount: viewModel.sortedInitiatives.count
            )
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            if let title = viewModel.selectedItemTitle {
                // 詳細パネルは標準のインスペクター（.inspector）を使わず、カンバンの横に並べる。
                // インスペクターはツールバーを含むウィンドウ全体の高さで開き、ツールバーの配置を変えてしまうため。
                HStack(spacing: 0) {
                    // ページの名前と情報は、ツールバーではなくページの一番上の見出しに出す。
                    VStack(spacing: 0) {
                        pageHeader
                        if viewModel.isShowingTimeline {
                            ProjectTimelineView(viewModel: viewModel)
                        } else if viewModel.isShowingReport {
                            ReportView(viewModel: viewModel)
                        } else if viewModel.selectedItem == .statuses {
                            sharedSettings(StatusListView(viewModel: viewModel))
                        } else if viewModel.selectedItem == .labels {
                            sharedSettings(LabelListView(viewModel: viewModel))
                        } else if viewModel.isShowingInitiatives {
                            InitiativeTimelineView(viewModel: viewModel)
                        } else {
                            BoardView(viewModel: viewModel)
                        }
                    }
                    if let issue = viewModel.selectedIssue {
                        Divider()
                        IssueDetailView(
                            issue: issue,
                            viewModel: viewModel,
                            onClose: { viewModel.isDetailPresented = false }
                        )
                        // 選ぶ Issue が変わったら作り直し、入力途中の文字が次の Issue に残らないようにする。
                        .id(issue.id)
                        // タブの名前が収まる幅にする。
                        .frame(width: 420)
                        .transition(.move(edge: .trailing))
                    }
                }
                .background {
                    BoardBackground()
                }
                // 開閉のときだけアニメーションする。別の Issue に切り替えたときは中身を入れ替えるだけにする。
                .animation(.default, value: viewModel.isDetailPresented)
                .overlay(alignment: .bottom) {
                    if let message = viewModel.toastMessage {
                        ToastView(message: message)
                            .padding(.bottom, 24)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(.default, value: viewModel.toastMessage)
                // ウィンドウの名前（メニューバーの「ウィンドウ」などに出る）には使うが、ツールバーには出さない。
                .navigationTitle(title)
                .toolbar(removing: .title)
                .toolbar {
                    // ページの名前はページの見出しに出すため、ツールバーの中央にはアプリの名前と版番号を置く。
                    ToolbarItem(placement: .principal) {
                        AppTitleView()
                    }
                    // 押せる部品ではないので、ツールバーの項目に付くガラスの背景を付けない。
                    .sharedBackgroundVisibility(.hidden)
                    // 今どこを見ているかを示すパンくずを、ツールバーの左側に置く。
                    ToolbarItem(placement: .navigation) {
                        breadcrumb
                    }
                    .sharedBackgroundVisibility(.hidden)
                    ToolbarItem(placement: .primaryAction) {
                        appearanceMenu
                    }
                }
            } else {
                ContentUnavailableView {
                    Label {
                        Text("サイドバーから項目を選択してください")
                    } icon: {
                        MuscatBerryImage()
                    }
                }
            }
        }
        // 詳細パネルを開いても、サイドバー（200）、カンバンの列 1 つ分（260 と余白 32）、詳細パネル（420）が収まる幅にする。
        // 詳細パネルの開け閉めでウィンドウの大きさが変わらないよう、閉じているときも同じ幅にする。
        .frame(minWidth: 920, minHeight: 500)
        .onChange(of: appearanceMode, initial: true) { _, mode in
            NSApp.appearance = mode.nsAppearance
        }
        // 起動時に、保存されているデータを読み込む。
        .task {
            await viewModel.load()
        }
        .alert("操作を完了できませんでした", isPresented: isShowingError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .sheet(isPresented: $viewModel.isAddingIssue) {
            NewIssueView(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.isAddingProject) {
            ProjectFormView(viewModel: viewModel)
        }
        .sheet(item: $viewModel.editingProject) { project in
            ProjectFormView(viewModel: viewModel, project: project)
        }
        .alert(
            deletionTitle,
            isPresented: isConfirmingDeletion,
            presenting: viewModel.projectPendingDeletion
        ) { project in
            Button("削除", role: .destructive) {
                viewModel.deleteProject(project.id)
            }
            Button("キャンセル", role: .cancel) {}
        } message: { project in
            Text(viewModel.projectDeletionMessage(for: project))
        }
        .sheet(isPresented: $viewModel.isAddingInitiative) {
            InitiativeFormView(viewModel: viewModel)
        }
        .sheet(item: $viewModel.editingInitiative) { initiative in
            InitiativeFormView(viewModel: viewModel, initiative: initiative)
        }
        .alert(
            initiativeDeletionTitle,
            isPresented: isConfirmingInitiativeDeletion,
            presenting: viewModel.initiativePendingDeletion
        ) { initiative in
            Button("削除", role: .destructive) {
                viewModel.deleteInitiative(initiative.id)
            }
            Button("キャンセル", role: .cancel) {}
        } message: { initiative in
            Text(initiativeDeletionMessage(for: initiative))
        }
        .alert(
            issueDeletionTitle,
            isPresented: isConfirmingIssueDeletion,
            presenting: viewModel.issuePendingDeletion
        ) { issue in
            Button("削除", role: .destructive) {
                viewModel.deleteIssue(issue.id)
            }
            Button("キャンセル", role: .cancel) {}
        } message: { _ in
            Text("コメントも削除されます。この操作は取り消せません。")
        }
        .alert(
            projectChangeTitle,
            isPresented: isConfirmingProjectChange,
            presenting: viewModel.pendingProjectChange
        ) { change in
            Button("移す") {
                viewModel.changeProject(change)
            }
            Button("キャンセル", role: .cancel) {}
        } message: { change in
            Text(change.message)
        }
        .alert(
            "完了理由を選んでください",
            isPresented: isChoosingResolution,
            presenting: viewModel.pendingResolutionMove
        ) { _ in
            Button("完了") {
                viewModel.confirmPendingResolutionMove(.done)
            }
            Button("修正しない") {
                viewModel.confirmPendingResolutionMove(.wontDo)
            }
            Button("キャンセル", role: .cancel) {
                viewModel.cancelPendingResolutionMove()
            }
        } message: { move in
            Text(resolutionMessage(for: move))
        }
    }
}

extension ContentView {
    /// 失敗を知らせるダイアログを表示しているか。閉じたら、メッセージを消す。
    private var isShowingError: Binding<Bool> {
        Binding(isPresented: { viewModel.errorMessage != nil }, onDismiss: { viewModel.errorMessage = nil })
    }

    /// プロジェクトの削除の確認を表示しているか。閉じたら、削除の対象を外す。
    private var isConfirmingDeletion: Binding<Bool> {
        Binding(isPresented: { viewModel.projectPendingDeletion != nil }, onDismiss: { viewModel.projectPendingDeletion = nil })
    }

    /// Issue の削除の確認を表示しているか。閉じたら、削除の対象を外す。
    private var isConfirmingIssueDeletion: Binding<Bool> {
        Binding(isPresented: { viewModel.issuePendingDeletion != nil }, onDismiss: { viewModel.issuePendingDeletion = nil })
    }

    /// 別のプロジェクトへ移す確認を表示しているか。閉じたら、移動の対象を外す。
    private var isConfirmingProjectChange: Binding<Bool> {
        Binding(isPresented: { viewModel.pendingProjectChange != nil }, onDismiss: { viewModel.pendingProjectChange = nil })
    }

    private var projectChangeTitle: String {
        guard let change = viewModel.pendingProjectChange else {
            return ""
        }
        return "「\(change.issue.title)」を「\(change.project.name)」へ移しますか？"
    }

    /// 取り組みの削除の確認を表示しているか。閉じたら、削除の対象を外す。
    private var isConfirmingInitiativeDeletion: Binding<Bool> {
        Binding(isPresented: { viewModel.initiativePendingDeletion != nil }, onDismiss: { viewModel.initiativePendingDeletion = nil })
    }

    private var initiativeDeletionTitle: String {
        guard let initiative = viewModel.initiativePendingDeletion else {
            return ""
        }
        return "取り組み「\(initiative.name)」を削除しますか？"
    }

    /// 取り組みの削除の確認の本文。取り組みなしになる Issue の件数を示す。Issue そのものは消えない。
    private func initiativeDeletionMessage(for initiative: Initiative) -> String {
        let count = viewModel.issueCount(inInitiative: initiative.id)
        if count == 0 {
            return "この取り組みには Issue がありません。この操作は取り消せません。"
        }
        return "属している \(count) 件の Issue は、取り組みなしになります。Issue は削除されません。この操作は取り消せません。"
    }

    /// 完了理由を選ぶ画面を表示しているか。閉じたら、移動をやめる。
    private var isChoosingResolution: Binding<Bool> {
        Binding(isPresented: { viewModel.pendingResolutionMove != nil }, onDismiss: { viewModel.cancelPendingResolutionMove() })
    }

    private func resolutionMessage(for move: PendingResolutionMove) -> String {
        let issue = viewModel.issues.first { $0.id == move.issueID }
        let status = viewModel.statuses.first { $0.id == move.statusID }
        return "「\(issue?.title ?? "")」を「\(status?.name ?? "")」へ移します。やり遂げたときは「完了」、やらないことにしたときは「修正しない」を選びます。"
    }

    private var issueDeletionTitle: String {
        guard let issue = viewModel.issuePendingDeletion else {
            return ""
        }
        return "「\(issue.key) \(issue.title)」を削除しますか？"
    }

    private var deletionTitle: String {
        guard let project = viewModel.projectPendingDeletion else {
            return ""
        }
        return "プロジェクト「\(project.name)」を削除しますか？"
    }

    /// ツールバーの左側に置くパンくず。
    @ViewBuilder
    private var breadcrumb: some View {
        switch viewModel.selectedItem {
        case .project:
            if let project = viewModel.selectedProject {
                Breadcrumb(section: project.isArchived ? "プロジェクト › アーカイブ済み" : "プロジェクト", title: project.name) {
                    project.iconImage
                }
            }
        case .allIssues:
            Breadcrumb(section: "Issue", title: "すべて") { Image(systemName: "tray.full") }
        case .flagged:
            Breadcrumb(section: "Issue", title: "すぐやる") { Image(systemName: "flag") }
        case .initiatives:
            Breadcrumb(section: "取り組み", title: "すべての取り組み") { Image(systemName: "target") }
        case .timeline:
            Breadcrumb(section: "Issue", title: "タイムライン") { Image(systemName: "chart.bar.xaxis") }
        case .report:
            Breadcrumb(section: "Issue", title: "レポート") { Image(systemName: "doc.text.magnifyingglass") }
        case .statuses:
            Breadcrumb(section: "共通", title: "ステータス") { Image(systemName: "rectangle.split.3x1") }
        case .labels:
            Breadcrumb(section: "共通", title: "ラベル") { Image(systemName: "tag") }
        case nil:
            EmptyView()
        }
    }

    /// 開いているページの見出し。
    @ViewBuilder
    private var pageHeader: some View {
        switch viewModel.selectedItem {
        case .project:
            if let project = viewModel.selectedProject {
                ProjectHeaderView(project: project, viewModel: viewModel)
            }
        case .allIssues:
            PageHeader(title: "すべて", description: "すべてのプロジェクトの Issue を、プロジェクトごとに分けて並べます。アーカイブしたプロジェクトの Issue は含みません。") {
                Image(systemName: "tray.full")
                    .foregroundStyle(.secondary)
            } details: {
                CountList(items: viewModel.countItems(of: viewModel.boardIssues))
            }
        case .flagged:
            PageHeader(title: "すぐやる", description: "「すぐやる」の印を付けた Issue です。今取りかかるものに印を付けます。完了の列へ移すと、印は外れます。") {
                Image(systemName: "flag")
                    .foregroundStyle(.secondary)
            } details: {
                CountList(items: viewModel.countItems(of: viewModel.boardIssues))
            }
        case .initiatives:
            PageHeader(title: "すべての取り組み", description: "Issue がつながる成果をまとめる入れ物です。帯は、属する Issue の開始日から期限までを表します。") {
                Image(systemName: "target")
                    .foregroundStyle(.secondary)
            } details: {
                CountList(items: [
                    .init(title: "取り組み", count: viewModel.sortedInitiatives.count, systemImage: "target"),
                    .init(title: "アーカイブ済み", count: viewModel.archivedInitiatives.count, systemImage: "archivebox"),
                ])
            }
        case .timeline:
            PageHeader(title: "タイムライン", description: "Issue の開始日から期限までを、プロジェクトごとに帯で並べます。プロジェクトを押すと、Issue ごとの帯を表示します。") {
                Image(systemName: "chart.bar.xaxis")
                    .foregroundStyle(.secondary)
            }
        case .report:
            PageHeader(title: "レポート", description: "期間内に完了した Issue を、プロジェクトかラベルごとにまとめます。") {
                Image(systemName: "doc.text.magnifyingglass")
                    .foregroundStyle(.secondary)
            }
        case .statuses:
            PageHeader(title: "ステータス", description: "すべてのプロジェクトのカンバンに共通の列です。上から順に、左から右へ並びます。行をドラッグすると並べ替えられます。") {
                Image(systemName: "rectangle.split.3x1")
                    .foregroundStyle(.secondary)
            }
        case .labels:
            PageHeader(title: "ラベル", description: "Issue を分類するためのラベルです。プロジェクトごとに作ります。プロジェクトをまたいで使うものは「共通」に並びます。") {
                Image(systemName: "tag")
                    .foregroundStyle(.secondary)
            }
        case nil:
            EmptyView()
        }
    }

    /// ステータスとラベルの一覧を、読みやすい幅に収めて上寄せで置く。
    private func sharedSettings(_ content: some View) -> some View {
        content
            .frame(maxWidth: 640, maxHeight: .infinity, alignment: .top)
            .frame(maxWidth: .infinity, alignment: .center)
            .background(.background, ignoresSafeAreaEdges: [])
    }

    /// 外観を切り替えるボタン。押すと、システム、ライト、ダークから選べるメニューが開く。
    private var appearanceMenu: some View {
        Menu {
            Picker("外観", selection: $appearanceMode) {
                ForEach(AppearanceMode.allCases) { mode in
                    Label(mode.title, systemImage: mode.systemImage)
                        .tag(mode)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Label("外観", systemImage: appearanceMode.systemImage)
        }
        .help("外観（\(appearanceMode.title)）")
    }
}

#Preview {
    ContentView(viewModel: .sample())
}
