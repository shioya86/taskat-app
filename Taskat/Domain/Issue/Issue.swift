//
//  Issue.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// カンバン上の 1 枚のカードにあたる作業の単位。
///
/// 1 つの Issue だけで判断できる規則（タイトルは空にできず、50 文字以内）は、この型が守る。
/// ほかとの比較が必要な規則（番号の採番、移動先のステータスが存在するか）は、リポジトリとユースケースが守る。
nonisolated struct Issue: Identifiable, Equatable, Sendable {
    /// タイトルの最大文字数。Git のコミットメッセージの 1 行目を 50 文字以内に収める慣習にならう。
    static let titleLimit = 50

    /// 内部の識別子。
    let id: UUID

    /// 所属するプロジェクト。
    private(set) var projectID: UUID

    /// 課題キー。番号はリポジトリが保存時に振る。別のプロジェクトへ移すと変わる。
    private(set) var key: IssueKey

    /// タイトル。前後の空白を取り除いた値を保持する。
    private(set) var title: String

    /// 説明。プレーンテキストで、空でもよい。
    private(set) var body: String

    /// 現在のステータス。
    private(set) var statusID: UUID

    /// 開始日。日付だけを持ち、その日の 0 時（利用者のカレンダー）として保持する。`nil` なら開始日なし。
    ///
    /// 期限と両方あるときは、期限より後にできない（同じ日はよい）。
    private(set) var startDate: Date?

    /// 期限。日付だけを持ち、その日の 0 時（利用者のカレンダー）として保持する。`nil` なら期限なし。
    private(set) var dueDate: Date?

    /// 優先度。`nil` なら優先度なし。
    private(set) var priority: IssuePriority?

    /// 「すぐやる」の印。優先度（どれくらい大事か）とは別に、今取りかかるものを示す。
    ///
    /// 完了のカテゴリのステータスへ移すと、自動で外れる。
    private(set) var isFlagged: Bool

    /// 完了理由。完了のカテゴリのステータスにある間だけ値を持ち、それ以外では `nil`。
    ///
    /// 完了理由を記録する前に完了のカテゴリへ移した Issue は `nil` のままなので、
    /// 表示や API では `resolution(in:)` を使い、「完了」として扱う。
    private(set) var resolution: IssueResolution?

    /// 完了日時。完了のカテゴリのステータスに入った日時で、完了のカテゴリにある間だけ値を持ち、それ以外では `nil`。
    ///
    /// 完了のカテゴリのステータスどうしで移しても変えない。記録が変わっても、利用者がこの Issue を編集したわけではないため、更新日時は変えない。
    private(set) var completedAt: Date?

    /// 取り込み元。リモートの Issue を起票した「同期」の Issue だけが持ち、通常の Issue は `nil`。
    ///
    /// 取り込みで更新しても、利用者がこの Issue を編集したわけではないため、更新日時は変えない。
    private(set) var remote: RemoteSource?

    /// 同期の Issue か。
    var isSynced: Bool {
        remote != nil
    }

    /// 列内の順序。同じプロジェクトかつ同じステータスの Issue の中での位置（0 始まり）。
    ///
    /// 連番の振り直しは、移動を行う側（ユースケース）が組み合わせ全体に対して行う。
    private(set) var position: Int

    /// 付いているラベル。付けなくてもよく、同じラベルは 1 回だけ付く。
    ///
    /// ラベルが存在するかは、ラベルを付ける側（ユースケース）が確認する。
    private(set) var labelIDs: Set<UUID>

    /// 属する取り組みの id。取り組みに属さなければ `nil`。
    private(set) var initiativeID: UUID?

    /// 関連リンク。追加した順に並べる。同じ URL は 1 回だけ持てる。
    private(set) var links: [ExternalLink]

    /// チェックリスト。追加した順に並べる。
    private(set) var checklist: [ChecklistItem]

    /// 作成日時。
    let createdAt: Date

    /// どこから作ったか。記録を始める前に作った Issue は `nil`。
    let createdBy: Creator?

    /// 最終更新日時。プロジェクト、タイトル、説明、ステータス、完了理由、開始日、期限、優先度、「すぐやる」の印、ラベル、リンク、チェックリストを変更すると更新される。
    /// 変更用のメソッドに今と同じ値を渡したときは更新しない。
    private(set) var updatedAt: Date

    /// - Throws: タイトルが空なら `DomainError.emptyIssueTitle`。
    ///   50 文字を超えていれば `DomainError.issueTitleTooLong`。
    ///   同じ URL のリンクが含まれていれば `DomainError.duplicateLink`。
    ///   開始日が期限より後なら `DomainError.startDateAfterDueDate`。
    init(
        id: UUID = UUID(),
        projectID: UUID,
        key: IssueKey,
        title: String,
        body: String = "",
        statusID: UUID,
        startDate: Date? = nil,
        dueDate: Date? = nil,
        priority: IssuePriority? = .default,
        isFlagged: Bool = false,
        resolution: IssueResolution? = nil,
        completedAt: Date? = nil,
        remote: RemoteSource? = nil,
        position: Int = 0,
        labelIDs: Set<UUID> = [],
        initiativeID: UUID? = nil,
        links: [ExternalLink] = [],
        checklist: [ChecklistItem] = [],
        createdAt: Date = .now,
        createdBy: Creator? = nil,
        updatedAt: Date? = nil
    ) throws {
        self.id = id
        self.projectID = projectID
        self.key = key
        self.title = try Self.validatedTitle(title)
        self.body = body
        self.statusID = statusID
        self.startDate = startDate.map(Self.startOfDay)
        self.dueDate = dueDate.map(Self.startOfDay)
        self.priority = priority
        self.isFlagged = isFlagged
        self.resolution = resolution
        self.completedAt = completedAt
        self.remote = remote
        self.position = position
        self.labelIDs = labelIDs
        self.initiativeID = initiativeID
        try ExternalLink.checkNoDuplicates(links)
        self.links = links
        self.checklist = checklist
        self.createdAt = createdAt
        self.createdBy = createdBy
        self.updatedAt = updatedAt ?? createdAt
        try checkDateOrder()
    }

    /// 別のプロジェクトへ移す。課題キーは、移動先のプロジェクトで振った新しいものに替える。
    /// 移動先のプロジェクトが存在するかは、呼び出す側が確認する。
    mutating func changeProject(to newProjectID: UUID, key newKey: IssueKey) {
        guard newProjectID != projectID else {
            return
        }
        projectID = newProjectID
        key = newKey
        updatedAt = .now
    }

    /// タイトルを変更する。
    ///
    /// - Throws: タイトルが空なら `DomainError.emptyIssueTitle`。
    ///   50 文字を超えていれば `DomainError.issueTitleTooLong`。
    mutating func retitle(to newTitle: String) throws {
        let validated = try Self.validatedTitle(newTitle)
        guard validated != title else {
            return
        }
        title = validated
        updatedAt = .now
    }

    /// 説明を変更する。
    mutating func updateBody(_ newBody: String) {
        guard newBody != body else {
            return
        }
        body = newBody
        updatedAt = .now
    }

    /// ステータスを変更する。移動先のステータスが存在するかは、呼び出す側が確認する。
    ///
    /// 完了のカテゴリのステータスへ移したときは、「すぐやる」の印を外す。片付いた Issue に印が残らないようにするため。
    ///
    /// 完了理由は、完了のカテゴリへ移すときに `resolution` を付ける。`nil` なら今の完了理由を保ち、なければ「完了」にする。
    /// 完了のカテゴリ以外へ移すときは外す。`resolution` を渡すかどうかの規則は、呼び出す側が確かめる。
    /// 完了日時は、完了のカテゴリに入ったときに記録し、出たときに外す。
    mutating func changeStatus(to newStatus: Status, resolution newResolution: IssueResolution? = nil) {
        guard newStatus.id != statusID else {
            return
        }
        statusID = newStatus.id
        if newStatus.category == .done {
            isFlagged = false
            resolution = newResolution ?? resolution ?? .done
        }
        applyStatusCategory(newStatus.category)
        updatedAt = .now
    }

    /// 完了理由を変更する。
    ///
    /// - Parameter statusCategory: 今のステータスのカテゴリ。Issue はステータスのカテゴリを持たないため、呼び出す側が渡す。
    /// - Throws: 完了のカテゴリのステータスでなければ `DomainError.resolutionRequiresDoneStatus`。
    mutating func changeResolution(to newResolution: IssueResolution, statusCategory: StatusCategory) throws {
        guard statusCategory == .done else {
            throw DomainError.resolutionRequiresDoneStatus
        }
        guard newResolution != resolution else {
            return
        }
        resolution = newResolution
        updatedAt = .now
    }

    /// 完了理由と完了日時を、今のステータスのカテゴリに合わせる。
    /// 完了のカテゴリなら、完了日時がなければ今の日時を記録する。完了のカテゴリ以外なら、完了理由と完了日時を外す。
    ///
    /// ステータスを移したときのほか、Issue がいるステータスのカテゴリが変わったときに使う。
    /// 利用者がこの Issue を編集したわけではないため、更新日時は変えない。
    mutating func applyStatusCategory(_ category: StatusCategory) {
        if category == .done {
            completedAt = completedAt ?? .now
        } else {
            resolution = nil
            completedAt = nil
        }
    }

    /// 表示や API で使う完了理由。完了のカテゴリで完了理由が記録されていなければ「完了」として扱う。
    func resolution(in statusCategory: StatusCategory) -> IssueResolution? {
        statusCategory == .done ? (resolution ?? .done) : nil
    }

    /// 取り込み元のリモートの状態を、新しく同期した内容で置き換える。Taskat の値（タイトル、ステータスなど）は変えない。
    mutating func updateRemote(_ newRemote: RemoteSource) {
        remote = newRemote
    }

    /// Taskat の値とリモートの値が食い違っている項目。通常の Issue と、食い違いがない同期の Issue では空。
    ///
    /// - Parameter statusCategory: 今のステータスのカテゴリ。Issue はステータスのカテゴリを持たないため、呼び出す側が渡す。
    func remoteMismatches(statusCategory: StatusCategory) -> Set<RemoteMismatch> {
        guard let remote else {
            return []
        }
        var mismatches: Set<RemoteMismatch> = []
        // 完了かどうかだけを比べる。未着手と進行中を区別しないサービス（例：open と closed だけのもの）があるため。
        // タイトルは、Taskat で短く書き直すことがあるため比べない。
        if (remote.category == .done) != (statusCategory == .done) {
            mismatches.insert(.status)
        }
        return mismatches
    }

    /// 開始日を変更する。時刻は切り捨てて日付だけを保持する。`nil` を渡すと開始日を外す。
    ///
    /// 期限との前後は確かめない。開始日と期限をまとめて変えることがあるため、変え終えてから `checkDateOrder()` で確かめる。
    mutating func changeStartDate(to newStartDate: Date?) {
        let normalized = newStartDate.map(Self.startOfDay)
        guard normalized != startDate else {
            return
        }
        startDate = normalized
        updatedAt = .now
    }

    /// 開始日と、未完了のチェックリストの項目の期限が、Issue の期限より後になっていないことを確かめる。
    /// どちらかの日付がなければ確かめない。
    ///
    /// - Throws: 開始日が期限より後なら `DomainError.startDateAfterDueDate`。
    ///   項目の期限が Issue の期限より後なら `DomainError.checklistDueDateAfterIssue`。
    func checkDateOrder() throws {
        if let startDate, let dueDate, startDate > dueDate {
            throw DomainError.startDateAfterDueDate
        }
        guard let dueDate else {
            return
        }
        for item in checklist where item.isOpen {
            if let itemDueDate = item.dueDate, itemDueDate > dueDate {
                throw DomainError.checklistDueDateAfterIssue(text: item.text, dueDate: itemDueDate, issueDueDate: dueDate)
            }
        }
    }

    /// 期限を変更する。時刻は切り捨てて日付だけを保持する。`nil` を渡すと期限を外す。過去の日付も設定できる。
    mutating func changeDueDate(to newDueDate: Date?) {
        let normalized = newDueDate.map(Self.startOfDay)
        guard normalized != dueDate else {
            return
        }
        dueDate = normalized
        updatedAt = .now
    }

    /// 優先度を変更する。`nil` を渡すと優先度なしにする。
    mutating func changePriority(to newPriority: IssuePriority?) {
        guard newPriority != priority else {
            return
        }
        priority = newPriority
        updatedAt = .now
    }

    /// 「すぐやる」の印を付ける、または外す。
    mutating func setFlagged(_ flagged: Bool) {
        guard flagged != isFlagged else {
            return
        }
        isFlagged = flagged
        updatedAt = .now
    }

    /// 付けるラベルを変更する。渡した集合で置き換える。ラベルが存在するかは、呼び出す側が確認する。
    mutating func changeLabels(to newLabelIDs: Set<UUID>) {
        guard newLabelIDs != labelIDs else {
            return
        }
        labelIDs = newLabelIDs
        updatedAt = .now
    }

    /// 属する取り組みを変更する。`nil` を渡すと取り組みから外す。取り組みが存在するかは、呼び出す側が確認する。
    mutating func changeInitiative(to newInitiativeID: UUID?) {
        guard newInitiativeID != initiativeID else {
            return
        }
        initiativeID = newInitiativeID
        updatedAt = .now
    }

    /// 取り組みから外す。取り組み自体を削除したときに使う。
    ///
    /// 利用者がこの Issue を編集したわけではないため、更新日時は変えない。
    mutating func detachInitiative() {
        initiativeID = nil
    }

    /// ラベルを外す。ラベル自体を削除したときに使う。
    ///
    /// 利用者がこの Issue を編集したわけではないため、更新日時は変えない。
    mutating func detachLabel(id labelID: UUID) {
        labelIDs.remove(labelID)
    }

    /// リンクを末尾に追加する。
    ///
    /// - Throws: 同じ URL のリンクがすでにあれば `DomainError.duplicateLink`。
    mutating func addLink(_ link: ExternalLink) throws {
        try ExternalLink.checkNoDuplicates(links + [link])
        links.append(link)
        updatedAt = .now
    }

    /// 指定された id のリンクを外す。見つからなければ何もしない。
    mutating func removeLink(id: ExternalLink.ID) {
        guard let index = links.firstIndex(where: { $0.id == id }) else {
            return
        }
        links.remove(at: index)
        updatedAt = .now
    }

    /// チェックリストの末尾に項目を加える。
    mutating func addChecklistItem(_ item: ChecklistItem) {
        checklist.append(item)
        updatedAt = .now
    }

    /// チェックリストを並べ替える。渡した id の順に並べ、渡さなかった項目は、その後ろに今の順で並べる。
    /// 順番が変わらなければ何もしない。
    ///
    /// - Throws: チェックリストにない id が含まれていれば `DomainError.checklistItemNotFound`。
    mutating func reorderChecklist(_ orderedIDs: [ChecklistItem.ID]) throws {
        if let unknown = orderedIDs.first(where: { id in !checklist.contains { $0.id == id } }) {
            throw DomainError.checklistItemNotFound(id: unknown)
        }
        let reordered = checklist.reordered(by: orderedIDs, id: \.id)
        guard reordered.map(\.id) != checklist.map(\.id) else {
            return
        }
        checklist = reordered
        updatedAt = .now
    }

    /// チェックリストの項目を、指定した状態（未完了、完了、取りやめ）にする。すでにその状態なら何もしない。
    mutating func setChecklistItem(id: ChecklistItem.ID, state: ChecklistItemState) {
        guard let index = checklist.firstIndex(where: { $0.id == id }), checklist[index].state != state else {
            return
        }
        checklist[index].state = state
        updatedAt = .now
    }

    /// チェックリストの項目を削除する。見つからなければ何もしない。
    mutating func removeChecklistItem(id: ChecklistItem.ID) {
        guard let index = checklist.firstIndex(where: { $0.id == id }) else {
            return
        }
        checklist.remove(at: index)
        updatedAt = .now
    }

    /// チェックリストの項目の文、やることの詳細、先に終わらせること、期限を変更する。状態は変えない。
    /// 内容が変わらなければ何もしない。
    ///
    /// - Throws: 項目がなければ `DomainError.checklistItemNotFound`。
    ///   文などが規則に違反していれば、`ChecklistItem` の初期化と同じ `DomainError`。
    mutating func editChecklistItem(id: ChecklistItem.ID, text: String, note: String, prerequisite: String, dueDate: Date?) throws {
        guard let index = checklist.firstIndex(where: { $0.id == id }) else {
            throw DomainError.checklistItemNotFound(id: id)
        }
        let edited = try ChecklistItem(
            id: id,
            text: text,
            state: checklist[index].state,
            note: note,
            prerequisite: prerequisite,
            dueDate: dueDate
        )
        guard edited != checklist[index] else {
            return
        }
        checklist[index] = edited
        updatedAt = .now
    }

    /// 列内の順序を変更する。並べ替えは内容の変更ではないため、更新日時は変えない。
    mutating func updatePosition(_ newPosition: Int) {
        position = newPosition
    }

    /// 期限切れかどうか。
    ///
    /// ステータスのカテゴリが `done` 以外で、期限の日付が `now` の日付より前なら期限切れとする。
    /// 期限当日はまだ期限切れではない。
    func isOverdue(statusCategory: StatusCategory, now: Date = .now) -> Bool {
        guard let dueDate, statusCategory != .done else {
            return false
        }
        return dueDate < Self.startOfDay(now)
    }

    private static func startOfDay(_ date: Date) -> Date {
        Calendar.current.startOfDay(for: date)
    }

    /// タイトルを規則に合わせて整え、規則を満たすか確かめる。
    ///
    /// タイトルは 1 行の文にするため、改行は空白に置き換える（貼り付けや AI エージェントの入力で混ざることがある）。
    private static func validatedTitle(_ title: String) throws -> String {
        try title
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .validatedText(limit: titleLimit, ifEmpty: .emptyIssueTitle, ifTooLong: DomainError.issueTitleTooLong)
    }
}
