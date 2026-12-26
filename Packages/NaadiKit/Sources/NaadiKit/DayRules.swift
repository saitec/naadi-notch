//
//  DayRules.swift
//  NaadiKit
//
//  What a Tamil daily sheet and a Hindi panchang print beside the five limbs.
//  Tables were read from open copies of published almanacs; docs/sources.md says
//  which, and where they disagree.
//

import Foundation

/// One line a calendar prints for the day: its own word, plain English, and why.
public struct DayNote: Hashable, Sendable, Identifiable {
    public enum Tone: Sendable { case good, plain, care }
    public let word: String
    public let latin: String
    public let english: String
    public let why: String
    public let tone: Tone
    public var id: String { latin }
}

/// An eighth of the day or night in the Gowri panchangam.
public struct GowriPart: Hashable, Sendable {
    public let word: String
    public let english: String
    public let isGood: Bool
    public let window: TimeWindow
}

extension Panchang {
    /// Notes in force at `date`, the ones to act on first.
    public func notes(_ tradition: Tradition, at date: Date) -> [DayNote] {
        let star = Panchang.current(nakshatras, at: date).index
        if tradition == .tamil { return tamilNotes(star) }
        let notes = hindiNotes(star, at: date)
        // In English the note says what to do, and keeps its old name for the hover.
        return tradition.isPlain ? notes.map { DayNote(word: $0.english, latin: $0.latin, english: $0.english, why: $0.why, tone: $0.tone) } : notes
    }

    private func tamilNotes(_ star: Int) -> [DayNote] {
        var out: [DayNote] = []
        // TTD Tirukanitha Panchangam 2022-23. Weekday and star, Ashvini first.
        let table = ["SPSSSSSSSMSAASSMMMASAAMSSAA", "SSMAASASSMSSSPAMSSSSMASSMSS", "SSSASMSSSSSASSSMSSASPSSMMAS", "MSASSSSSSSAAMSSSSSMAASPSASM",
                     "ASMMMMAASASMSSASSPSSSSSMSSS", "ASSMSSSMMMSSASSSSMAPSMSSSSA", "SSAASSSSMASMMMASSSSSSSSAMSP"]
        let why = "\(Tradition.tamil.weekdayLatin(weekday)) with \(Tradition.tamil.starLatin(star))"
        switch Array(table[weekday])[star] {
        case "A": out.append(.init(word: "அமிர்த யோகம்", latin: "Amirtha yogam", english: "Good to begin", why: why, tone: .good))
        case "S": out.append(.init(word: "சித்த யோகம்", latin: "Siddha yogam", english: "Good to begin", why: why, tone: .good))
        case "M": out.append(.init(word: "மரண யோகம்", latin: "Marana yogam", english: "Don't begin", why: why, tone: .care))
        default: out.append(.init(word: "பிரபலாரிஷ்ட யோகம்", latin: "Prabalarishta yogam", english: "Don't begin", why: why, tone: .care))
        }
        if let tamil, Self.karinaal[tamil.month].contains(tamil.day) {
            out.append(.init(word: "கரிநாள்", latin: "Karinaal", english: "Not for happy events", why: "\(tamil.monthLatin) \(tamil.day) is a fixed dark day", tone: .care))
        }
        let foods = [("வெல்லம்", "jaggery"), ("தயிர்", "curd"), ("பால்", "milk"), ("பால்", "milk"), ("தைலம்", "oil"), ("வெல்லம்", "jaggery"), ("தயிர்", "curd")]
        out.append(.init(word: "\(Tradition.tamil.direction(shool)) சூலம்", latin: "Soolam, \(shool)", english: "Not \(shool) today", why: "If you must, take \(foods[weekday].1) (\(foods[weekday].0)) first", tone: .plain))
        if [3, 5, 7, 11, 20, 21, 22, 23, 25].contains(star) { out.append(.init(word: "மேல் நோக்கு", latin: "Mel nokku", english: "Looks up", why: "For building up, planting and raising", tone: .plain)) }
        else if [1, 2, 8, 9, 10, 15, 18, 19, 24].contains(star) { out.append(.init(word: "கீழ் நோக்கு", latin: "Keezh nokku", english: "Looks down", why: "For wells, foundations and digging", tone: .plain)) }
        else { out.append(.init(word: "சம நோக்கு", latin: "Sama nokku", english: "Looks level", why: "For travel, vehicles and trade", tone: .plain)) }
        return out
    }

    private func hindiNotes(_ star: Int, at date: Date) -> [DayNote] {
        var out: [DayNote] = []
        let day = "\(Tradition.weekdays[weekday]) with \(Names.nakshatras[star])"
        if star == 7, weekday == 0 { out.append(.init(word: "रवि पुष्य", latin: "Ravi Pushya", english: "Good to begin", why: day, tone: .good)) }
        else if star == 7, weekday == 4 { out.append(.init(word: "गुरु पुष्य", latin: "Guru Pushya", english: "Good to begin", why: day, tone: .good)) }
        else if [12, 4, 0, 16, 7, 26, 3][weekday] == star { out.append(.init(word: "अमृत सिद्धि", latin: "Amrit Siddhi", english: "Good to begin", why: day, tone: .good)) }
        else if Self.sarvartha[weekday].contains(star) { out.append(.init(word: "सर्वार्थ सिद्धि", latin: "Sarvartha Siddhi", english: "Good to begin", why: day, tone: .good)) }
        let karana = Panchang.current(karanas, at: date)
        if (1...56).contains(karana.index), karana.index % 7 == 0 { out.append(.init(word: "भद्रा", latin: "Bhadra", english: "Don't begin", why: "The karana is Vishti", tone: .care)) }
        if let moon = try? Ephemeris(ayanamsa: .lahiri).longitude(.moon, date), moon >= 300 { out.append(.init(word: "पंचक", latin: "Panchak", english: "Don't store fuel or go south", why: "The Moon is in Aquarius or Pisces", tone: .care)) }
        if [0, 8, 9, 17, 18, 26].contains(star) { out.append(.init(word: "गण्डमूल", latin: "Gand Mool", english: "A tender star", why: "The Moon is in \(Names.nakshatras[star])", tone: .plain)) }
        out.append(.init(word: "\(Tradition.hindi.direction(shool)) दिशा शूल", latin: "Disha Shool, \(shool)", english: "Not \(shool) today", why: "\(Tradition.weekdays[weekday])'s direction to avoid", tone: .plain))
        return out
    }

    /// The direction to avoid: soolam in Tamil, disha shool in Hindi. The same in both.
    public var shool: String { ["west", "east", "north", "north", "south", "west", "east"][weekday] }

    /// Eight parts of the day, then eight of the night.
    public var gowri: [GowriPart] {
        let words: [Character: (String, String, Bool)] = [
            "A": ("அமிர்தம்", "Nectar", true), "U": ("உத்தி", "Effort", true), "L": ("லாபம்", "Gain", true), "D": ("தனம்", "Wealth", true), "S": ("சுகம்", "Comfort", true),
            "R": ("ரோகம்", "Illness", false), "T": ("சோரம்", "Theft", false), "V": ("விஷம்", "Poison", false)]
        let day = ["UARLDSTV", "AVRLDSTU", "RLDSTUVA", "LDSTVUAR", "DSTUAVRL", "STUVARLD", "TUVARLDS"][weekday]
        let night = ["DSTVUARL", "STUAVRLD", "TUVARLDS", "UARLDSTV", "AVRLDSTU", "RLDSTUVA", "LDSTUVAT"][weekday]
        func parts(_ row: String, _ from: Date, _ to: Date) -> [GowriPart] {
            let step = to.timeIntervalSince(from) / 8
            return row.enumerated().map { i, key in
                let w = words[key]!
                return GowriPart(word: w.0, english: w.1, isGood: w.2, window: .init(start: from + step * Double(i), end: from + step * Double(i + 1)))
            }
        }
        return parts(day, sunrise, sunset) + parts(night, sunset, nextSunrise)
    }

    static let karinaal = [[6, 15], [7, 16, 17], [1, 6], [2, 10, 20], [2, 9, 28], [16, 29], [6, 20], [1, 10, 17], [6, 9, 11], [1, 2, 3, 11, 17], [15, 16, 17], [6, 15, 19]]
    static let sarvartha: [Set<Int>] = [[0, 7, 11, 12, 18, 20, 25], [3, 4, 7, 16, 21], [0, 2, 8, 25], [2, 3, 4, 12, 16], [0, 6, 7, 16, 26], [0, 6, 16, 21, 26], [3, 14, 21]]
}
