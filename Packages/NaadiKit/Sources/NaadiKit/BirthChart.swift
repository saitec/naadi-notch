//
//  BirthChart.swift
//  NaadiKit
//

import Foundation

public struct BirthDetails: Codable, Hashable, Sendable {
    public var name: String
    public var year: Int
    public var month: Int
    public var day: Int
    public var hour: Int
    public var minute: Int
    /// When false the time is ignored: noon is used and the lagna is left out.
    public var timeKnown: Bool
    public var place: Place

    public init(name: String = "", year: Int, month: Int, day: Int, hour: Int = 12, minute: Int = 0,
                timeKnown: Bool = true, place: Place) {
        self.name = name
        self.year = year
        self.month = month
        self.day = day
        self.hour = hour
        self.minute = minute
        self.timeKnown = timeKnown
        self.place = place
    }

    /// Clock time at the birthplace, using the UTC offset in force there then.
    public func instant(hour: Int? = nil, minute: Int? = nil) -> Date {
        place.calendar.date(from: DateComponents(
            year: year, month: month, day: day,
            hour: hour ?? (timeKnown ? self.hour : 12), minute: minute ?? (timeKnown ? self.minute : 0)))!
    }

    /// Birth day reduced to one digit.
    public var birthNumber: Int { Self.reduce(day) }
    /// Whole birth date reduced to one digit.
    public var destinyNumber: Int { Self.reduce(String(year * 10000 + month * 100 + day).compactMap(\.wholeNumberValue).reduce(0, +)) }

    static func reduce(_ n: Int) -> Int { n <= 0 ? 0 : (n - 1) % 9 + 1 }
}

public struct Dasha: Hashable, Sendable {
    public let lord: Graha
    public let window: TimeWindow
}

public struct BirthChart: Sendable {
    public let details: BirthDetails
    public let longitudes: [Graha: Double]
    public let retrograde: Set<Graha>
    /// Sidereal ascendant, nil when the birth time is unknown.
    public let ascendant: Double?
    /// Nakshatras the Moon passed through on the birth date. More than one only
    /// when the time is unknown and the day straddles a change.
    public let possibleNakshatras: [Int]
    /// Same idea for the Moon sign.
    public let possibleMoonSigns: [Int]

    public var moonSign: Int { Int(longitudes[.moon]! / 30) }
    public var sunSign: Int { Int(longitudes[.sun]! / 30) }
    public var lagnaSign: Int? { ascendant.map { Int($0 / 30) } }
    public var nakshatra: Int { Int(longitudes[.moon]! * 27 / 360) }
    public var pada: Int { Int(longitudes[.moon]! * 108 / 360) % 4 + 1 }
    public var isMoonCertain: Bool { possibleNakshatras.count == 1 && possibleMoonSigns.count == 1 }

    public init(_ details: BirthDetails, ayanamsa: Ayanamsa = .lahiri) throws {
        let eph = Ephemeris(ayanamsa: ayanamsa)
        let birth = details.instant()
        self.details = details
        var longitudes: [Graha: Double] = [:]
        var retrograde: Set<Graha> = []
        for graha in Graha.allCases {
            let p = try eph.position(graha, birth)
            longitudes[graha] = p.longitude
            if p.speed < 0, graha != .rahu, graha != .ketu { retrograde.insert(graha) }
        }
        self.longitudes = longitudes
        self.retrograde = retrograde
        if details.timeKnown {
            ascendant = try eph.ascendant(birth, details.place)
            possibleNakshatras = [Int(longitudes[.moon]! * 27 / 360)]
            possibleMoonSigns = [Int(longitudes[.moon]! / 30)]
        } else {
            ascendant = nil
            let from = details.instant(hour: 0, minute: 0), to = details.instant(hour: 23, minute: 59)
            possibleNakshatras = try eph.spans(.nakshatra, from: from, to: to).map(\.index)
            possibleMoonSigns = try eph.spans(.moonSign, from: from, to: to).map(\.index)
        }
    }

    // MARK: - Vimshottari

    static let dashaYears: [Graha: Double] = [.ketu: 7, .venus: 20, .sun: 6, .moon: 10, .mars: 7,
                                              .rahu: 18, .jupiter: 16, .saturn: 19, .mercury: 17]
    static let year = 365.25 * 86400

    /// Maha, antar and pratyantar dasha running at `date`.
    public func dashas(at date: Date) -> [Dasha] {
        let position = longitudes[.moon]! * 27 / 360
        let order = Names.dashaOrder
        var index = Int(position) % 9
        var start = details.instant() - (position - position.rounded(.down)) * Self.dashaYears[order[index]]! * Self.year
        guard date >= start else { return [] }
        // The cycle is 120 years; loop it so any date resolves.
        while start + Self.dashaYears[order[index]]! * Self.year <= date {
            start += Self.dashaYears[order[index]]! * Self.year
            index = (index + 1) % 9
        }
        var length = Self.dashaYears[order[index]]! * Self.year
        var out = [Dasha(lord: order[index], window: TimeWindow(start: start, end: start + length))]
        for _ in 0..<2 {
            var sub = index
            var subLength = length * Self.dashaYears[order[sub]]! / 120
            for _ in 0..<8 where start + subLength <= date {
                start += subLength
                sub = (sub + 1) % 9
                subLength = length * Self.dashaYears[order[sub]]! / 120
            }
            index = sub
            length = subLength
            out.append(Dasha(lord: order[index], window: TimeWindow(start: start, end: start + length)))
        }
        return out
    }
}
