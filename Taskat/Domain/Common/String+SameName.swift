//
//  String+SameName.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

nonisolated extension String {
    /// 名前として同じか。ステータスとラベルの名前は、大文字と小文字を区別せずに比べる。
    func isSameName(as other: String) -> Bool {
        compare(other, options: .caseInsensitive) == .orderedSame
    }
}
