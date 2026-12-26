//
//  Names.swift
//  NaadiKit
//
//  Fixed tables. Order matters everywhere: the index is the calculation.
//

import Foundation

public enum Names {
    public static let weekdays = ["Ravivara", "Somavara", "Mangalavara", "Budhavara", "Guruvara", "Shukravara", "Shanivara"]
    public static let weekdayLords: [Graha] = [.sun, .moon, .mars, .mercury, .jupiter, .venus, .saturn]

    static let tithiNames = ["Pratipada", "Dwitiya", "Tritiya", "Chaturthi", "Panchami", "Shashthi", "Saptami", "Ashtami",
                             "Navami", "Dashami", "Ekadashi", "Dwadashi", "Trayodashi", "Chaturdashi"]
    public static func tithi(_ index: Int) -> String {
        index == 14 ? "Purnima" : index == 29 ? "Amavasya" : tithiNames[index % 15]
    }
    public static func paksha(_ tithi: Int) -> String { tithi < 15 ? "Shukla" : "Krishna" }

    public static let nakshatras = [
        "Ashwini", "Bharani", "Krittika", "Rohini", "Mrigashira", "Ardra", "Punarvasu", "Pushya", "Ashlesha",
        "Magha", "Purva Phalguni", "Uttara Phalguni", "Hasta", "Chitra", "Swati", "Vishakha", "Anuradha", "Jyeshtha",
        "Mula", "Purva Ashadha", "Uttara Ashadha", "Shravana", "Dhanishta", "Shatabhisha", "Purva Bhadrapada",
        "Uttara Bhadrapada", "Revati",
    ]

    /// The same names in Devanagari, same order.
    public static let nakshatrasDevanagari = [
        "अश्विनी", "भरणी", "कृत्तिका", "रोहिणी", "मृगशिरा", "आर्द्रा", "पुनर्वसु", "पुष्य", "आश्लेषा",
        "मघा", "पूर्वा फाल्गुनी", "उत्तरा फाल्गुनी", "हस्त", "चित्रा", "स्वाति", "विशाखा", "अनुराधा", "ज्येष्ठा",
        "मूल", "पूर्वाषाढ़ा", "उत्तराषाढ़ा", "श्रवण", "धनिष्ठा", "शतभिषा", "पूर्वा भाद्रपद",
        "उत्तरा भाद्रपद", "रेवती",
    ]
    public static let signsDevanagari = ["मेष", "वृषभ", "मिथुन", "कर्क", "सिंह", "कन्या", "तुला", "वृश्चिक", "धनु", "मकर", "कुम्भ", "मीन"]
    public static func grahaDevanagari(_ graha: Graha) -> String {
        ["सूर्य", "चन्द्र", "मंगल", "बुध", "गुरु", "शुक्र", "शनि", "राहु", "केतु"][graha.rawValue]
    }
    /// The letters a printed kundli uses.
    public static func letter(_ graha: Graha) -> String {
        switch graha {
        case .sun: return "सू"
        case .moon: return "चं"
        case .mars: return "मं"
        case .mercury: return "बु"
        case .jupiter: return "गु"
        case .venus: return "शु"
        case .saturn: return "श"
        case .rahu: return "रा"
        case .ketu: return "के"
        }
    }

    public static let yogas = [
        "Vishkambha", "Priti", "Ayushman", "Saubhagya", "Shobhana", "Atiganda", "Sukarma", "Dhriti", "Shula", "Ganda",
        "Vriddhi", "Dhruva", "Vyaghata", "Harshana", "Vajra", "Siddhi", "Vyatipata", "Variyana", "Parigha", "Shiva",
        "Siddha", "Sadhya", "Shubha", "Shukla", "Brahma", "Indra", "Vaidhriti",
    ]
    static let harshYogas: Set<Int> = [0, 5, 8, 9, 12, 14, 16, 18, 26]

    /// 60 half-tithis, counted from the start of Shukla Pratipada.
    public static func karana(_ index: Int) -> String {
        switch index {
        case 0: return "Kimstughna"
        case 57: return "Shakuni"
        case 58: return "Chatushpada"
        case 59: return "Naga"
        default: return ["Bava", "Balava", "Kaulava", "Taitila", "Gara", "Vanija", "Vishti"][(index - 1) % 7]
        }
    }
    static func karanaIsVishti(_ index: Int) -> Bool { (1...56).contains(index) && index % 7 == 0 }

    public static let signs = ["Mesha", "Vrishabha", "Mithuna", "Karka", "Simha", "Kanya",
                               "Tula", "Vrishchika", "Dhanu", "Makara", "Kumbha", "Meena"]
    public static let signsEnglish = ["Aries", "Taurus", "Gemini", "Cancer", "Leo", "Virgo",
                                      "Libra", "Scorpio", "Sagittarius", "Capricorn", "Aquarius", "Pisces"]
    public static let signLords: [Graha] = [.mars, .venus, .mercury, .moon, .sun, .mercury,
                                     .venus, .mars, .jupiter, .saturn, .saturn, .jupiter]

    public static let months = ["Chaitra", "Vaishakha", "Jyeshtha", "Ashadha", "Shravana", "Bhadrapada",
                                "Ashwina", "Kartika", "Margashirsha", "Pausha", "Magha", "Phalguna"]
    static let ritus = ["Vasanta", "Grishma", "Varsha", "Sharad", "Hemanta", "Shishira"]

    static let samvatsaras = [
        "Prabhava", "Vibhava", "Shukla", "Pramoda", "Prajapati", "Angirasa", "Shrimukha", "Bhava", "Yuva", "Dhata",
        "Ishvara", "Bahudhanya", "Pramathi", "Vikrama", "Vrisha", "Chitrabhanu", "Subhanu", "Tarana", "Parthiva", "Vyaya",
        "Sarvajit", "Sarvadhari", "Virodhi", "Vikriti", "Khara", "Nandana", "Vijaya", "Jaya", "Manmatha", "Durmukha",
        "Hemalamba", "Vilamba", "Vikari", "Sharvari", "Plava", "Shubhakrit", "Shobhakrit", "Krodhi", "Vishvavasu", "Parabhava",
        "Plavanga", "Kilaka", "Saumya", "Sadharana", "Virodhikrit", "Paridhavi", "Pramadi", "Ananda", "Rakshasa", "Nala",
        "Pingala", "Kalayukta", "Siddharthi", "Raudra", "Durmati", "Dundubhi", "Rudhirodgari", "Raktaksha", "Krodhana", "Akshaya",
    ]

    /// Ghati, out of the nakshatra's 60, at which each four-ghati window opens.
    static let varjyamGhati = [50, 24, 30, 40, 14, 21, 30, 20, 32, 30, 20, 18, 21, 20, 14, 14, 10, 14, 56, 24, 20, 10, 10, 18, 16, 24, 30]
    static let amritGhati = [42, 48, 54, 52, 38, 35, 54, 44, 56, 54, 44, 42, 45, 44, 38, 38, 34, 38, 44, 48, 44, 34, 34, 42, 40, 48, 54]

    /// Vimshottari order, repeating three times across the 27 nakshatras.
    public static let dashaOrder: [Graha] = [.ketu, .venus, .sun, .moon, .mars, .rahu, .jupiter, .saturn, .mercury]
    public static func nakshatraLord(_ index: Int) -> Graha { dashaOrder[index % 9] }

    public static let taras = ["Janma", "Sampat", "Vipat", "Kshema", "Pratyari", "Sadhaka", "Naidhana", "Mitra", "Parama Mitra"]
}

public struct DayColour: Hashable, Sendable {
    public let name: String
    /// 0xRRGGBB. The dark-mode system colours Apple uses, so a colour looks like its name.
    public let hex: UInt32
}

extension Graha {
    public var name: String {
        ["Surya", "Chandra", "Mangala", "Budha", "Guru", "Shukra", "Shani", "Rahu", "Ketu"][rawValue]
    }
    public var english: String {
        ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"][rawValue]
    }
    public var number: Int { [1, 2, 9, 5, 3, 6, 8, 4, 7][rawValue] }
    public var colour: DayColour {
        [
            DayColour(name: "Saffron", hex: 0xFF9F0A), DayColour(name: "White", hex: 0xF2F2F7),
            DayColour(name: "Red", hex: 0xFF453A), DayColour(name: "Green", hex: 0x30D158),
            DayColour(name: "Yellow", hex: 0xFFD60A), DayColour(name: "Pink", hex: 0xFF375F),
            DayColour(name: "Blue", hex: 0x0A84FF), DayColour(name: "Grey", hex: 0x98989D),
            DayColour(name: "Brown", hex: 0xAC8E68),
        ][rawValue]
    }

    /// Natural friendships from the Brihat Parashara Hora Shastra.
    /// Rahu and Ketu are not in the classical table and follow Saturn and Mars.
    var enemies: Set<Graha> {
        switch self {
        case .sun: return [.venus, .saturn]
        case .moon: return []
        case .mars, .ketu: return [.mercury]
        case .mercury: return [.moon]
        case .jupiter: return [.mercury, .venus]
        case .venus: return [.sun, .moon]
        case .saturn, .rahu: return [.sun, .moon, .mars]
        }
    }

    /// Houses from the natal Moon in which this graha's transit is favourable.
    var goodHouses: Set<Int> {
        switch self {
        case .sun: return [3, 6, 10, 11]
        case .moon: return [1, 3, 6, 7, 10, 11]
        case .mars, .saturn: return [3, 6, 11]
        case .mercury: return [2, 4, 6, 8, 10, 11]
        case .jupiter: return [2, 5, 7, 9, 11]
        case .venus: return [1, 2, 3, 4, 5, 8, 9, 11, 12]
        case .rahu, .ketu: return [3, 6, 10, 11]
        }
    }
}
