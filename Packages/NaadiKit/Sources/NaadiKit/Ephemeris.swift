//
//  Ephemeris.swift
//  NaadiKit
//
//  The only file that talks to Swiss Ephemeris. Everything above it works in
//  sidereal degrees and `Date`.
//

import CSwissEph
import Foundation

public enum NaadiError: LocalizedError, Equatable {
    case ephemeris(String)
    case noSunrise
    case dateOutOfRange

    public var errorDescription: String? {
        switch self {
        case .ephemeris(let message): return "Could not read the ephemeris: \(message)"
        case .noSunrise: return "The Sun does not rise and set here on this date, so there is no panchang day."
        case .dateOutOfRange: return "Dates must be between 1800 and 2399."
        }
    }
}

public enum Ayanamsa: String, Codable, CaseIterable, Sendable, Identifiable {
    case lahiri, trueChitra, krishnamurti, raman
    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .lahiri: return "Lahiri (Chitrapaksha)"
        case .trueChitra: return "True Chitra"
        case .krishnamurti: return "Krishnamurti"
        case .raman: return "Raman"
        }
    }

    var code: Int32 {
        switch self {
        case .lahiri: return SE_SIDM_LAHIRI
        case .trueChitra: return SE_SIDM_TRUE_CITRA
        case .krishnamurti: return SE_SIDM_KRISHNAMURTI
        case .raman: return SE_SIDM_RAMAN
        }
    }
}

public struct Place: Codable, Hashable, Sendable {
    public var name: String
    public var latitude: Double
    public var longitude: Double
    public var timeZoneID: String

    public init(name: String, latitude: Double, longitude: Double, timeZoneID: String) {
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.timeZoneID = timeZoneID
    }

    public var timeZone: TimeZone { TimeZone(identifier: timeZoneID) ?? .current }

    public var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}

public enum Graha: Int, CaseIterable, Codable, Sendable {
    case sun, moon, mars, mercury, jupiter, venus, saturn, rahu, ketu
}

func wrap(_ value: Double, _ modulus: Double) -> Double {
    let r = value.truncatingRemainder(dividingBy: modulus)
    return r < 0 ? r + modulus : r
}

/// Swiss Ephemeris keeps process-wide state (file handles, sidereal mode), so
/// every call goes through one lock.
struct Ephemeris: Sendable {
    let ayanamsa: Ayanamsa

    private static let lock = NSRecursiveLock()
    nonisolated(unsafe) private static var pathSet = false
    static let range = 2_378_500.0...2_597_000.0  // about 1800 to 2398

    static func julianDay(_ date: Date) -> Double { date.timeIntervalSince1970 / 86400 + 2_440_587.5 }
    static func date(_ jd: Double) -> Date { Date(timeIntervalSince1970: (jd - 2_440_587.5) * 86400) }

    private func locked<T>(_ body: () throws -> T) rethrows -> T {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        if !Self.pathSet {
            swe_set_ephe_path(EphemerisFiles.directory)
            Self.pathSet = true
        }
        swe_set_sid_mode(ayanamsa.code, 0, 0)
        return try body()
    }

    /// Geocentric apparent sidereal longitude and daily speed, in degrees.
    func position(_ graha: Graha, _ date: Date) throws -> (longitude: Double, speed: Double) {
        let jd = Self.julianDay(date)
        guard Self.range.contains(jd) else { throw NaadiError.dateOutOfRange }
        let body: Int32
        switch graha {
        case .sun: body = SE_SUN
        case .moon: body = SE_MOON
        case .mars: body = SE_MARS
        case .mercury: body = SE_MERCURY
        case .jupiter: body = SE_JUPITER
        case .venus: body = SE_VENUS
        case .saturn: body = SE_SATURN
        case .rahu, .ketu: body = SE_MEAN_NODE
        }
        return try locked {
            var out = [Double](repeating: 0, count: 6)
            var err = [CChar](repeating: 0, count: 256)
            let flag = swe_calc_ut(jd, body, SEFLG_SWIEPH | SEFLG_SIDEREAL | SEFLG_SPEED, &out, &err)
            // A missing data file makes the library fall back silently to a
            // coarser model. Treat that as a failure rather than hide it.
            guard flag >= 0, body == SE_MEAN_NODE || flag & SEFLG_SWIEPH != 0 else {
                throw NaadiError.ephemeris(String(cString: err))
            }
            return (graha == .ketu ? wrap(out[0] + 180, 360) : out[0], out[3])
        }
    }

    func longitude(_ graha: Graha, _ date: Date) throws -> Double { try position(graha, date).longitude }

    /// Sidereal ascendant.
    func ascendant(_ date: Date, _ place: Place) throws -> Double {
        try locked {
            var cusps = [Double](repeating: 0, count: 37)
            var ascmc = [Double](repeating: 0, count: 10)
            guard swe_houses_ex(Self.julianDay(date), SEFLG_SIDEREAL, place.latitude, place.longitude,
                                Int32(UInt8(ascii: "W")), &cusps, &ascmc) >= 0
            else { throw NaadiError.ephemeris("no ascendant") }
            return ascmc[0]
        }
    }

    enum Event { case rise, set }

    /// Next rise or set after `date`: upper limb on the horizon with standard
    /// refraction, the convention used by the published drik panchangs.
    func next(_ event: Event, of graha: Graha, after date: Date, at place: Place) -> Date? {
        locked {
            var geo = [place.longitude, place.latitude, 0]
            var t = 0.0
            var err = [CChar](repeating: 0, count: 256)
            let result = swe_rise_trans(Self.julianDay(date), graha == .sun ? SE_SUN : SE_MOON, nil, SEFLG_SWIEPH,
                                        event == .rise ? SE_CALC_RISE : SE_CALC_SET, &geo, 1013.25, 10, &t, &err)
            return result == 0 ? Self.date(t) : nil
        }
    }

    // MARK: - Limbs

    /// A quantity that climbs steadily through whole numbers and wraps at `count`.
    struct Limb {
        let count: Int
        let meanDays: Double
        let value: (Ephemeris, Date) throws -> Double

        static let tithi = Limb(count: 30, meanDays: 0.98435) { e, t in
            wrap(try e.longitude(.moon, t) - e.longitude(.sun, t), 360) / 12
        }
        static let karana = Limb(count: 60, meanDays: 0.49218) { e, t in
            wrap(try e.longitude(.moon, t) - e.longitude(.sun, t), 360) / 6
        }
        static let nakshatra = Limb(count: 27, meanDays: 1.01190) { e, t in
            try e.longitude(.moon, t) * 27 / 360
        }
        static let yoga = Limb(count: 27, meanDays: 0.94150) { e, t in
            wrap(try e.longitude(.moon, t) + e.longitude(.sun, t), 360) * 27 / 360
        }
        static let moonSign = Limb(count: 12, meanDays: 2.27680) { e, t in try e.longitude(.moon, t) / 30 }
        static let sunSign = Limb(count: 12, meanDays: 30.4381) { e, t in try e.longitude(.sun, t) / 30 }
    }

    /// The instant nearest to `guess` at which `limb` reaches `target`.
    func crossing(_ limb: Limb, _ target: Int, near guess: Date) throws -> Date {
        let n = Double(limb.count)
        var t = guess
        for _ in 0..<40 {
            let gap = wrap(Double(target) - (try limb.value(self, t)) + n / 2, n) - n / 2
            let step = gap * limb.meanDays * 86400
            t += step
            if abs(step) < 0.01 { break }
        }
        return t
    }

    /// The span of `limb` in force at `date`.
    func span(_ limb: Limb, at date: Date) throws -> Span {
        let v = try limb.value(self, date)
        let index = Int(v) % limb.count
        let day = limb.meanDays * 86400
        let into = v - v.rounded(.down)
        return Span(index: index,
                    start: try crossing(limb, index, near: date - into * day),
                    end: try crossing(limb, index + 1, near: date + (1 - into) * day))
    }

    /// Every span touching `from ..< to`, in order.
    func spans(_ limb: Limb, from: Date, to: Date) throws -> [Span] {
        var out = [try span(limb, at: from)]
        while let last = out.last, last.end < to {
            out.append(try span(limb, at: last.end + 1))
        }
        return out
    }
}

/// One tithi, nakshatra, yoga, karana or sign, with its exact start and end.
public struct Span: Hashable, Sendable {
    public let index: Int
    public let start: Date
    public let end: Date
}

public struct TimeWindow: Hashable, Sendable {
    public let start: Date
    public let end: Date
    public init(start: Date, end: Date) {
        self.start = start
        self.end = end
    }
    public func contains(_ date: Date) -> Bool { date >= start && date < end }
}

enum EphemerisFiles {
    /// `Bundle.module` traps when the bundle is absent, and its generated lookup
    /// misses Contents/Resources in a hand-assembled app, so look there first.
    static let directory: String = {
        let name = "NaadiKit_NaadiKit.bundle"
        let roots = [Bundle.main.resourceURL, Bundle.main.bundleURL].compactMap { $0 }
        for root in roots {
            let bundle = root.appendingPathComponent(name)
            for sub in ["", "Contents/Resources"] {
                let dir = bundle.appendingPathComponent(sub)
                if FileManager.default.fileExists(atPath: dir.appendingPathComponent("sepl_18.se1").path) { return dir.path }
            }
        }
        return Bundle.module.url(forResource: "sepl_18", withExtension: "se1")?.deletingLastPathComponent().path ?? ""
    }()
}

public enum MoonPhase {
    /// Sun to Moon angle in degrees: 0 is new, 180 is full.
    public static func angle(at date: Date) -> Double {
        let sky = Ephemeris(ayanamsa: .lahiri)
        guard let moon = try? sky.longitude(.moon, date), let sun = try? sky.longitude(.sun, date) else { return 0 }
        return wrap(moon - sun, 360)
    }

    /// Where the Moon stands among the stars, 0 to 360 degrees.
    public static func place(at date: Date, _ ayanamsa: Ayanamsa) -> Double {
        (try? Ephemeris(ayanamsa: ayanamsa).longitude(.moon, date)) ?? 0
    }
}
