import Foundation
import SwiftData

enum Seed {
    // 새 다이어리에 기본 카테고리 3종 시드
    static func defaultCategories(for diary: Diary, in ctx: ModelContext) {
        let defs: [(String, String)] = [
            ("업무", "2A4670"),
            ("생활", "35553E"),
            ("공부", "C29A3E")
        ]
        for (i, def) in defs.enumerated() {
            let cat = Category(name: def.0, colorHex: def.1, order: i)
            cat.diary = diary
            ctx.insert(cat)
        }
    }
}
