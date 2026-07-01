//
//  SaveArchive.swift
//  Persistence
//
//  独立存档系统。用 Codable 编码 RanchSnapshot，FileManager 落盘到 Application Support。
//  原子写入避免半截存档损坏。不依赖 Realm / CoreData。
//

import Foundation

/// 存档读写门面（无状态工具）。
enum SaveArchive {

    private static let fileName = "ranch_snapshot.json"

    /// 存档文件 URL（Application Support / 包名目录下）。
    private static var fileURL: URL {
        let fm = FileManager.default
        let base = (try? fm.url(for: .applicationSupportDirectory,
                                in: .userDomainMask,
                                appropriateFor: nil,
                                create: true)) ?? fm.temporaryDirectory
        let dir = base.appendingPathComponent("MahjongRanch", isDirectory: true)
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir.appendingPathComponent(fileName)
    }

    /// 读取存档；不存在或损坏则返回 nil。
    static func load() -> RanchSnapshot? {
        let url = fileURL
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(RanchSnapshot.self, from: data)
    }

    /// 原子写入存档。
    static func save(_ snapshot: RanchSnapshot) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted]
        guard let data = try? encoder.encode(snapshot) else { return }
        try? data.write(to: fileURL, options: [.atomic])
    }

    /// 清档（调试/重置）。
    static func wipe() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
