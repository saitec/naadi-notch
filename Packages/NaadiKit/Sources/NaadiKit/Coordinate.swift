//
//  Coordinate.swift
//  NaadiKit
//

import Foundation

public enum Coordinate {
    /// Reads a latitude and longitude the way people paste them: "12.97, 77.59",
    /// "12.97 N 77.59 E", "12°58'18\"N 77°35'40\"E", or a full Google Maps link.
    public static func parse(_ text: String) -> (latitude: Double, longitude: Double)? {
        for pattern in [#"!3d(-?\d+\.\d+)!4d(-?\d+\.\d+)"#, #"@(-?\d+\.\d+),(-?\d+\.\d+)"#, #"[?&](?:q|ll|query|center)=(?:loc:)?(-?\d+\.\d+)(?:,|%2C)\+?(-?\d+\.\d+)"#] {
            if let m = groups(pattern, text), let a = m[0].flatMap(Double.init), let b = m[1].flatMap(Double.init) { return valid(a, b) }
        }
        let one = #"([+-]?\d+(?:\.\d+)?)\s*[°º]?\s*(?:(\d+(?:\.\d+)?)\s*['′’])?\s*(?:(\d+(?:\.\d+)?)\s*(?:["″”]|''))?\s*([NSEW])?"#
        guard let m = groups("^\\s*\\(?\\s*" + one + "\\s*[,;\\s]\\s*" + one + "\\s*\\)?\\s*$", text) else { return nil }
        func value(_ i: Int) -> Double? {
            guard let whole = m[i].flatMap(Double.init) else { return nil }
            let part = (m[i + 1].flatMap(Double.init) ?? 0) / 60 + (m[i + 2].flatMap(Double.init) ?? 0) / 3600
            let size = abs(whole) + part, side = m[i + 3]?.uppercased()
            return m[i]!.hasPrefix("-") || side == "S" || side == "W" ? -size : size
        }
        guard let a = value(0), let b = value(4) else { return nil }
        let first = m[3]?.uppercased(), second = m[7]?.uppercased()
        if let first, "EW".contains(first) {
            // Longitude came first.
            return second.map { "NS".contains($0) } == true ? valid(b, a) : nil
        }
        if let second, "NS".contains(second) { return nil }
        return valid(a, b)
    }

    private static func valid(_ latitude: Double, _ longitude: Double) -> (latitude: Double, longitude: Double)? {
        abs(latitude) <= 90 && abs(longitude) <= 180 ? (latitude, longitude) : nil
    }

    private static func groups(_ pattern: String, _ text: String) -> [String?]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (1..<match.numberOfRanges).map { Range(match.range(at: $0), in: text).map { String(text[$0]) } }
    }
}
