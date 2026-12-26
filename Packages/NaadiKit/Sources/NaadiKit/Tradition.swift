//
//  Tradition.swift
//  NaadiKit
//
//  The same sky in plain English, or read the Tamil way or the Hindi way: names,
//  script, calendar and the shape of the chart. English is the default. Index order matches Names.swift.
//

import Foundation

public enum ChartStyle: String, Codable, CaseIterable, Sendable { case south, north }

public enum Tradition: String, Codable, CaseIterable, Sendable, Identifiable {
    case english, tamil, hindi
    public var id: String { rawValue }

    /// Its own name, in its own script.
    public var native: String { ["English", "தமிழ்", "हिन्दी"][index] }
    private var index: Int { Self.allCases.firstIndex(of: self)! }
    /// True when the big words are already the plain ones.
    public var isPlain: Bool { self == .english }
    public var english: String { ["English", "Tamil", "Hindi"][index] }
    public var chart: ChartStyle { self == .hindi ? .north : .south }

    public func graha(_ graha: Graha) -> String {
        isPlain ? graha.english : (self == .tamil ? ["சூரியன்", "சந்திரன்", "செவ்வாய்", "புதன்", "குரு", "சுக்கிரன்", "சனி", "ராகு", "கேது"]
            : ["सूर्य", "चन्द्र", "मंगल", "बुध", "गुरु", "शुक्र", "शनि", "राहु", "केतु"])[graha.rawValue]
    }

    /// The short forms printed inside a chart.
    public func letter(_ graha: Graha) -> String {
        isPlain ? ["Su", "Mo", "Ma", "Me", "Ju", "Ve", "Sa", "Ra", "Ke"][graha.rawValue] : (self == .tamil ? ["சூ", "சந்", "செ", "பு", "கு", "சு", "சனி", "ரா", "கே"]
            : ["सू", "चं", "मं", "बु", "गु", "शु", "श", "रा", "के"])[graha.rawValue]
    }
    public var lagnaLetter: String { ["Up", "ல", "ल"][index] }
    public var lagna: String { ["Rising", "லக்னம்", "लग्न"][index] }

    public func sign(_ index: Int) -> String { isPlain ? Names.signsEnglish[index] : (self == .tamil ? Self.signsTamil : Names.signsDevanagari)[index] }
    public func star(_ index: Int) -> String { isPlain ? Names.nakshatras[index] : (self == .tamil ? Self.starsTamil : Names.nakshatrasDevanagari)[index] }
    public func starLatin(_ index: Int) -> String { (self == .tamil ? Self.starsTamilLatin : Names.nakshatras)[index] }
    public func signLatin(_ index: Int) -> String { isPlain ? Names.signsEnglish[index] : (self == .tamil ? Self.signsTamilLatin : Names.signs)[index] }

    public func tithi(_ index: Int) -> String {
        if isPlain { return index == 14 ? "Full Moon" : index == 29 ? "New Moon" : "Day \(index % 15 + 1)" }
        let names = self == .tamil ? Self.tithisTamil : Self.tithisHindi
        return index == 29 ? names[15] : names[index % 15]
    }
    public func tithiLatin(_ index: Int) -> String {
        guard self == .tamil else { return isPlain ? tithi(index) : Names.tithi(index) }
        return index == 29 ? "Amavasai" : ["Prathamai", "Dwithiyai", "Thiruthiyai", "Chathurthi", "Panchami", "Sashti", "Sapthami", "Ashtami",
                                           "Navami", "Dasami", "Ekadasi", "Dwadasi", "Thirayodasi", "Chathurdasi", "Pournami"][index % 15]
    }
    public func paksha(_ tithi: Int) -> String {
        isPlain ? (tithi < 15 ? "Growing Moon" : "Fading Moon") : self == .tamil ? (tithi < 15 ? "வளர்பிறை" : "தேய்பிறை") : (tithi < 15 ? "शुक्ल पक्ष" : "कृष्ण पक्ष")
    }
    public func pakshaLatin(_ tithi: Int) -> String {
        isPlain ? paksha(tithi) : self == .tamil ? (tithi < 15 ? "Valarpirai" : "Theipirai") : (tithi < 15 ? "Shukla Paksha" : "Krishna Paksha")
    }

    public func yoga(_ index: Int) -> String { isPlain ? Names.yogas[index] : (self == .tamil ? Self.yogasTamil : Self.yogasHindi)[index] }

    public func karana(_ index: Int) -> String {
        if isPlain { return Names.karana(index) }
        let moving = self == .tamil ? ["பவம்", "பாலவம்", "கௌலவம்", "தைதிலம்", "கரசை", "வனிசை", "விஷ்டி"] : ["बव", "बालव", "कौलव", "तैतिल", "गर", "वणिज", "विष्टि"]
        let fixed = self == .tamil ? ["கிம்ஸ்துக்னம்", "சகுனி", "சதுஷ்பாதம்", "நாகவம்"] : ["किंस्तुघ्न", "शकुनि", "चतुष्पद", "नाग"]
        switch index {
        case 0: return fixed[0]
        case 57...59: return fixed[index - 56]
        default: return moving[(index - 1) % 7]
        }
    }

    public func weekday(_ index: Int) -> String {
        isPlain ? Self.weekdays[index] : (self == .tamil ? ["ஞாயிறு", "திங்கள்", "செவ்வாய்", "புதன்", "வியாழன்", "வெள்ளி", "சனி"]
            : ["रविवार", "सोमवार", "मंगलवार", "बुधवार", "गुरुवार", "शुक्रवार", "शनिवार"])[index]
    }
    public func weekdayLatin(_ index: Int) -> String {
        isPlain ? Self.weekdays[index] : (self == .tamil ? ["Nyayiru", "Thingal", "Sevvai", "Budhan", "Viyazhan", "Velli", "Sani"] : Names.weekdays)[index]
    }

    static let weekdays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    public func direction(_ english: String) -> String {
        if isPlain { return english.prefix(1).uppercased() + english.dropFirst() }
        let i = ["east", "south", "west", "north"].firstIndex(of: english) ?? 0
        return (self == .tamil ? ["கிழக்கு", "தெற்கு", "மேற்கு", "வடக்கு"] : ["पूर्व", "दक्षिण", "पश्चिम", "उत्तर"])[i]
    }

    // MARK: Tables

    static let starsTamil = ["அசுவினி", "பரணி", "கார்த்திகை", "ரோகிணி", "மிருகசீரிடம்", "திருவாதிரை", "புனர்பூசம்", "பூசம்", "ஆயில்யம்",
                             "மகம்", "பூரம்", "உத்திரம்", "அஸ்தம்", "சித்திரை", "சுவாதி", "விசாகம்", "அனுஷம்", "கேட்டை",
                             "மூலம்", "பூராடம்", "உத்திராடம்", "திருவோணம்", "அவிட்டம்", "சதயம்", "பூரட்டாதி", "உத்திரட்டாதி", "ரேவதி"]
    static let starsTamilLatin = ["Aswini", "Bharani", "Karthigai", "Rohini", "Mirugasirisham", "Thiruvathirai", "Punarpoosam", "Poosam", "Ayilyam",
                                  "Magam", "Pooram", "Uthiram", "Hastham", "Chithirai", "Swathi", "Visagam", "Anusham", "Kettai",
                                  "Moolam", "Pooradam", "Uthiradam", "Thiruvonam", "Avittam", "Sathayam", "Poorattathi", "Uthirattathi", "Revathi"]
    static let signsTamil = ["மேஷம்", "ரிஷபம்", "மிதுனம்", "கடகம்", "சிம்மம்", "கன்னி", "துலாம்", "விருச்சிகம்", "தனுசு", "மகரம்", "கும்பம்", "மீனம்"]
    static let signsTamilLatin = ["Mesham", "Rishabam", "Mithunam", "Kadagam", "Simmam", "Kanni", "Thulam", "Viruchigam", "Dhanusu", "Magaram", "Kumbam", "Meenam"]
    static let tithisTamil = ["பிரதமை", "துவிதியை", "திருதியை", "சதுர்த்தி", "பஞ்சமி", "சஷ்டி", "சப்தமி", "அஷ்டமி", "நவமி", "தசமி", "ஏகாதசி", "துவாதசி", "திரயோதசி", "சதுர்த்தசி", "பௌர்ணமி", "அமாவாசை"]
    static let tithisHindi = ["प्रतिपदा", "द्वितीया", "तृतीया", "चतुर्थी", "पंचमी", "षष्ठी", "सप्तमी", "अष्टमी", "नवमी", "दशमी", "एकादशी", "द्वादशी", "त्रयोदशी", "चतुर्दशी", "पूर्णिमा", "अमावस्या"]
    static let yogasTamil = ["விஷ்கம்பம்", "பிரீதி", "ஆயுஷ்மான்", "சௌபாக்கியம்", "சோபனம்", "அதிகண்டம்", "சுகர்மம்", "திருதி", "சூலம்", "கண்டம்", "விருத்தி", "துருவம்", "வியாகாதம்", "ஹர்ஷணம்",
                             "வஜ்ரம்", "சித்தி", "வியதீபாதம்", "வரியான்", "பரிகம்", "சிவம்", "சித்தம்", "சாத்தியம்", "சுபம்", "சுக்லம்", "பிரம்மம்", "இந்திரம்", "வைதிருதி"]
    static let yogasHindi = ["विष्कम्भ", "प्रीति", "आयुष्मान", "सौभाग्य", "शोभन", "अतिगण्ड", "सुकर्मा", "धृति", "शूल", "गण्ड", "वृद्धि", "ध्रुव", "व्याघात", "हर्षण",
                             "वज्र", "सिद्धि", "व्यतीपात", "वरीयान", "परिघ", "शिव", "सिद्ध", "साध्य", "शुभ", "शुक्ल", "ब्रह्म", "इन्द्र", "वैधृति"]

    /// Tamil solar months from Chithirai, when the Sun enters Aries.
    public static let monthsTamil = ["சித்திரை", "வைகாசி", "ஆனி", "ஆடி", "ஆவணி", "புரட்டாசி", "ஐப்பசி", "கார்த்திகை", "மார்கழி", "தை", "மாசி", "பங்குனி"]
    public static let monthsTamilLatin = ["Chithirai", "Vaikasi", "Aani", "Aadi", "Aavani", "Purattasi", "Aippasi", "Karthigai", "Margazhi", "Thai", "Maasi", "Panguni"]
    /// Lunar months from Chaitra.
    public static let monthsHindi = ["चैत्र", "वैशाख", "ज्येष्ठ", "आषाढ़", "श्रावण", "भाद्रपद", "आश्विन", "कार्तिक", "मार्गशीर्ष", "पौष", "माघ", "फाल्गुन"]
}

// MARK: - The Tamil date

/// The Tamil calendar follows the Sun. A month opens on the day the Sun enters a
/// sign, if it does so before sunset, and otherwise on the next day.
public struct TamilDate: Hashable, Sendable {
    /// 0 = Chithirai.
    public let month: Int
    public let day: Int
    /// 0 to 59, 0 = Prabhava. Changes on 1 Chithirai.
    public let year: Int

    public var monthName: String { Tradition.monthsTamil[month] }
    public var monthLatin: String { Tradition.monthsTamilLatin[month] }
    public var yearLatin: String { Names.samvatsaras[year] }
    public var yearName: String { Self.years[year] }

    init(_ sun: SunTimes, _ eph: Ephemeris) throws {
        // The sign held at this day's sunset is this day's month.
        let entry = try eph.span(.sunSign, at: sun.set)
        month = entry.index
        var opened = sun.place.calendar.startOfDay(for: entry.start)
        // Entered after sunset: that day still belonged to the old month.
        if let first = try? SunTimes(on: entry.start, at: sun.place, eph), entry.start > first.set {
            opened = sun.place.calendar.date(byAdding: .day, value: 1, to: opened)!
        }
        day = sun.place.calendar.dateComponents([.day], from: opened, to: sun.midnight).day! + 1
        let civil = sun.place.calendar.dateComponents([.year, .month], from: sun.midnight)
        // January to mid April still belongs to the year that opened last April.
        let opening = civil.year! - (civil.month! <= 4 && month >= 8 ? 1 : 0)
        year = ((opening - 1987) % 60 + 60) % 60
    }

    static let years = ["பிரபவ", "விபவ", "சுக்ல", "பிரமோதூத", "பிரசோற்பத்தி", "ஆங்கீரச", "ஸ்ரீமுக", "பவ", "யுவ", "தாது", "ஈஸ்வர", "வெகுதானிய", "பிரமாதி", "விக்கிரம", "விஷு",
                        "சித்திரபானு", "சுபானு", "தாரண", "பார்த்திப", "விய", "சர்வசித்து", "சர்வதாரி", "விரோதி", "விக்ருதி", "கர", "நந்தன", "விஜய", "ஜய", "மன்மத", "துன்முகி",
                        "ஹேவிளம்பி", "விளம்பி", "விகாரி", "சார்வரி", "பிலவ", "சுபகிருது", "சோபகிருது", "குரோதி", "விசுவாவசு", "பராபவ", "பிலவங்க", "கீலக", "சௌமிய", "சாதாரண", "விரோதகிருது",
                        "பரிதாபி", "பிரமாதீச", "ஆனந்த", "ராட்சச", "நள", "பிங்கள", "காளயுக்தி", "சித்தார்த்தி", "ரௌத்திரி", "துன்மதி", "துந்துபி", "ருத்ரோத்காரி", "ரக்தாட்சி", "குரோதன", "அட்சய"]
}

extension Tradition {
    /// Today in the calendar people keep: "மார்கழி 10 · தேய்பிறை துவிதியை" or "मार्गशीर्ष कृष्ण पक्ष द्वितीया".
    public func dateLine(_ p: Panchang, at date: Date) -> String {
        let tithi = Panchang.current(p.tithis, at: date).index
        switch self {
        case .english: return [14, 29].contains(tithi) ? self.tithi(tithi) : "\(paksha(tithi)), day \(tithi % 15 + 1)"
        case .tamil: return (p.tamil.map { "\($0.monthName) \($0.day) · " } ?? "") + "\(paksha(tithi)) \(self.tithi(tithi))"
        case .hindi: return "\(p.lunar.isAdhika ? "अधिक " : "")\(Self.monthsHindi[p.lunar.purnimantaMonth]) · \(paksha(tithi)) \(self.tithi(tithi))"
        }
    }
    public func dateLineLatin(_ p: Panchang, at date: Date) -> String {
        let tithi = Panchang.current(p.tithis, at: date).index
        switch self {
        case .english: return dateLine(p, at: date)
        case .tamil: return (p.tamil.map { "\($0.monthLatin) \($0.day), " } ?? "") + "\(pakshaLatin(tithi)) \(tithiLatin(tithi))"
        case .hindi: return "\(p.lunar.purnimantaName), \(pakshaLatin(tithi)) \(tithiLatin(tithi)), Vikram Samvat \(p.lunar.vikram)"
        }
    }
}
