//
//  Array+Reordered.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

nonisolated extension Array {
    /// 渡した id の順に並べ替えた配列を返す。渡さなかった要素は、その後ろに今の順で並べる。
    ///
    /// 同じ id が何度も渡されたときは、最初の 1 回だけを使う。どの要素にもない id は無視する。
    func reordered<ID: Hashable>(by orderedIDs: [ID], id: (Element) -> ID) -> [Element] {
        var seen = Set<ID>()
        let listed = orderedIDs.filter { seen.insert($0).inserted }
        return listed.compactMap { orderedID in first { id($0) == orderedID } }
            + filter { !seen.contains(id($0)) }
    }
}
