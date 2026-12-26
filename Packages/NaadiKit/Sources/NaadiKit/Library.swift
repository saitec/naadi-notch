//
//  Library.swift
//  NaadiKit
//
//  What the books say, as short paraphrases with the book and verse beside each.
//  The files are in Resources/library. Nothing here is written by the app: a
//  passage is shown because the chart meets its rule.
//

import Foundation

/// One paraphrased passage and where it comes from.
public struct Passage: Hashable, Sendable, Identifiable {
    public let text: String
    public let source: String
    /// Read on the opened page of the book, not taken from memory.
    public let isChecked: Bool
    /// The verse also says things this app leaves out: death, illness, caste, a partner's character.
    public let isTrimmed: Bool
    /// Lal Kitab's small deeds, where they are harmless.
    public var remedy: String?
    public var id: String { source + text }

    public init(text: String, source: String, isChecked: Bool = true, isTrimmed: Bool = false, remedy: String? = nil) {
        (self.text, self.source, self.isChecked, self.isTrimmed, self.remedy) = (text, source, isChecked, isTrimmed, remedy)
    }
}

/// One line of a library file, by column name.
public struct Row: Sendable {
    let cells: [String: String]
    public subscript(_ key: String) -> String? { cells[key].flatMap { $0.isEmpty ? nil : $0 } }
    var isChecked: Bool { !(self["flags"] ?? "").contains("u") }
    var isTrimmed: Bool { (self["flags"] ?? "").contains("o") }

    public func passage(_ key: String = "text", _ book: String, verse: String = "verse") -> Passage? {
        self[key].map { Passage(text: $0, source: self[verse].map { "\(book) \($0)" } ?? book, isChecked: isChecked, isTrimmed: isTrimmed, remedy: self["remedy"]) }
    }
}

public final class Library: Sendable {
    public static let shared = Library()
    static let jataka = "Brihat Jataka", phala = "Phaladeepika", bphs = "Brihat Parashara Hora Shastra"

    let planets, rulers, stars, signs, combinations, periods, red: [Row]

    /// Plain text with `|` between columns and the column names on the first line.
    static func rows(_ file: String) -> [Row] {
        let url = URL(fileURLWithPath: EphemerisFiles.directory).appendingPathComponent("library/\(file).txt")
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        let lines = text.split(separator: "\n").map { $0.split(separator: "|", omittingEmptySubsequences: false).map(String.init) }
        guard let head = lines.first else { return [] }
        return lines.dropFirst().map { Row(cells: Dictionary(zip(head, $0), uniquingKeysWith: { a, _ in a })) }
    }

    private init() {
        planets = Self.rows("planets"); rulers = Self.rows("rulers"); stars = Self.rows("stars"); signs = Self.rows("signs")
        combinations = Self.rows("combinations"); periods = Self.rows("periods"); red = Self.rows("lalkitab")
    }

    public func planet(_ graha: Graha, in house: Int) -> Passage? {
        planets.first { $0["planet"] == graha.key && $0["house"] == "\(house)" }?.passage("text", Self.phala)
    }
    public func ruler(of house: Int, in place: Int) -> Passage? {
        rulers.first { $0["lord"] == "\(house)" && $0["house"] == "\(place)" }?.passage("text", Self.bphs)
    }
    public func lalKitab(_ graha: Graha, in house: Int) -> Passage? {
        red.first { $0["planet"] == graha.key && $0["house"] == "\(house)" }?.passage("text", "Lal Kitab, as given by AstroSage")
    }
    public func star(_ index: Int) -> Row { stars[index] }
    public func starText(_ index: Int) -> Passage? { stars[index].passage("text", Self.jataka) }
    public func sign(_ index: Int) -> Row { signs[index] }
    public func moonText(_ index: Int) -> Passage? { signs[index].passage("moon", Self.jataka, verse: "moonVerse") }
    public func risingText(_ index: Int) -> Passage? { signs[index].passage("rising", Self.phala, verse: "risingVerse") }
    public func combination(_ key: String) -> (name: String, passage: Passage)? {
        guard let row = combinations.first(where: { $0["id"] == key }), let name = row["name"] else { return nil }
        let book = ["P": Self.phala, "B": Self.bphs, "J": Self.jataka][row["book"] ?? ""] ?? "Not in the books read"
        return row.passage("text", book).map { (name, $0) }
    }
    /// What the period of `graha` promises when it is well placed, and when it is not.
    public func period(_ graha: Graha) -> (strong: Passage, weak: Passage)? {
        guard let row = periods.first(where: { $0["planet"] == graha.key }), let a = row.passage("strong", Self.bphs), let b = row.passage("weak", Self.bphs) else { return nil }
        return (a, b)
    }

    /// What a planet stands for, Phaladeepika chapter 2.
    public static func stands(for graha: Graha) -> String {
        switch graha {
        case .sun: return "Father, the self, courage and authority"
        case .moon: return "Mother, peace of mind, water and fame"
        case .mars: return "Strength, brothers and sisters, land and daring"
        case .mercury: return "Learning, speech, the arts and friends"
        case .jupiter: return "Knowledge, children, teaching and faith"
        case .venus: return "Marriage, comfort, music, poetry and beauty"
        case .saturn: return "Hard work, steadiness, service and debts"
        case .rahu: return "Dark places and many-coloured cloth"
        case .ketu: return "Clay pots, patched cloth and the mother's father"
        }
    }

    /// Houses from the birth Moon where a slow planet's passage is called good, Phaladeepika 26.2-8.
    public static func passesWell(_ graha: Graha, _ house: Int) -> Bool {
        let good: [Graha: Set<Int>] = [.sun: [3, 6, 10, 11], .moon: [1, 3, 6, 7, 10, 11], .mars: [3, 6, 11], .mercury: [2, 4, 6, 8, 10, 11], .jupiter: [2, 5, 7, 9, 11],
                                       .venus: [1, 2, 3, 4, 5, 8, 9, 11, 12], .saturn: [3, 6, 11], .rahu: [3, 6, 10, 11], .ketu: [3, 6, 10, 11]]
        return good[graha]!.contains(house)
    }
}

extension Graha {
    public var key: String { english.lowercased() }
}
