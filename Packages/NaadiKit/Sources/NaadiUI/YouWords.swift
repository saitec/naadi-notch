//
//  YouWords.swift
//  NaadiUI
//
//  Everything about the person and the app: birth details, where they are, how
//  the chart is drawn, the notch, the extras, and where the words come from.
//

import NaadiKit
import SwiftUI

struct YouWords: View {
    @ObservedObject var store: NaadiStore
    let app: HomeWindow.AppSide
    let go: (Spot) -> Void
    @State private var refused = false

    var body: some View {
        let words = store.tradition, note = Binding(get: { store.morningNote }, set: { on in Task { refused = await !store.setMorningNote(on) } })
        Top(title: store.birth.map { $0.name.isEmpty ? "You" : $0.name } ?? "You")
        if let birth = store.birth {
            RoomWay("birthday.cake.fill", "Birth details", birthLine(birth), .birth)
            if store.reading != nil { Way("calendar", "The day you were born", "How the almanac described it") { go(.birthday) } }
        } else { RoomWay("birthday.cake.fill", "Add your birthday", "It stays on this Mac", .birth) }
        Block("Where you are now", whereLine) {
            VStack(alignment: .leading, spacing: 8) { PlaceField(label: "Your city", place: $store.place, fallback: store.birth?.place, icon: "mappin.and.ellipse") }.controlSize(.large)
        }
        Block("How your chart is drawn") {
            HStack(spacing: 16) {
                ForEach([ChartStyle.north, .south], id: \.self) { style in
                    Pick(title: style == .south ? "South Indian" : "North Indian", picked: store.chartStyle == style) { store.pick(style) } picture: { sample(style) }
                }
            }
        }
        Block("Names and dates") {
            HStack(spacing: 16) {
                ForEach([(Tradition.english, "English"), (.tamil, "Tamil"), (.hindi, "Hindi")], id: \.1) { one in
                    Pick(title: one.1, picked: words == one.0) { store.use(one.0) } picture: { date(in: one.0) }
                }
            }
        }
        Block("The app") {
            VStack(alignment: .leading, spacing: 0) {
                Flip("sunrise.fill", "A note at sunrise", refused ? "macOS is blocking notifications. Allow them in System Settings." : "One line, as your day begins", note)
                Way("macbook", "The notch", "Which screen, and how it opens") { go(.notch) }
                Way("square.grid.2x2.fill", "Extras", "Music, AirPlay, battery and more. All off until you ask") { go(.extras) }
                RoomWay("scope", "The sky, measured", store.ayanamsa.label, .stars)
                ForEach(app.offers) { RoomWay($0.icon, $0.title, "\($0.line) \($0.price)", .offer($0.id)) }
            }
        }
        Block("About") {
            VStack(alignment: .leading, spacing: 0) {
                RoomWay("book.fill", "Why this exists", "Old sky, new astronomy", .science)
                RoomWay("play.fill", "Show me round", "What the app can do", .tour(.day))
                Way("books.vertical.fill", "Sources", "Every book the words come from") { go(.sources) }
                Way("power", "Quit Naadi Notch", "Version \(app.version)", leads: false, act: app.quit)
            }
        }
    }

    private func sample(_ style: ChartStyle) -> some View {
        let reading = store.reading ?? NotchTour.example
        return KundliChart(style: style, first: reading?.chart.lagnaSign ?? 0, hasLagna: reading?.chart.lagnaSign != nil, places: Graha.allCases.compactMap { g in reading.map { (g, Int($0.chart.longitudes[g]! / 30)) } }, dots: true)
            .frame(width: 144, height: 144).padding(16).frame(maxWidth: .infinity).background(Ink.wash).allowsHitTesting(false)
    }

    /// Today's date, the way each calendar writes it.
    private func date(in words: Tradition) -> some View {
        VStack(spacing: 4) {
            if let p = (store.reading ?? NotchTour.example)?.panchang {
                let at = max(store.now, p.sunrise)
                Word(words.star(Panchang.current(p.nakshatras, at: at).index), 24)
                Text(words.dateLine(p, at: at)).type(.note).foregroundStyle(Ink.soft).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8)
            }
        }
        .environment(\.tradition, words).padding(.horizontal, 8).frame(maxWidth: .infinity).frame(height: 96).background(Ink.wash)
    }

    private var whereLine: String {
        if let place = store.todayPlace, place.timeZone.secondsFromGMT() != TimeZone.current.secondsFromGMT() { return "Your Mac's clock is in another time zone. Times here follow \(place.name)." }
        return "Your day starts at sunrise here. Update it when you travel."
    }

    private func birthLine(_ birth: BirthDetails) -> String {
        let day = Calendar(identifier: .gregorian).date(from: DateComponents(year: birth.year, month: birth.month, day: birth.day, hour: birth.hour, minute: birth.minute)) ?? Date()
        return day.formatted(date: .long, time: birth.timeKnown ? .shortened : .omitted) + ", " + birth.place.name
    }
}

/// A line with a switch at its end.
struct Flip: View {
    let icon: String
    let title: String
    let line: String
    @Binding var isOn: Bool
    init(_ icon: String, _ title: String, _ line: String, _ isOn: Binding<Bool>) { (self.icon, self.title, self.line) = (icon, title, line); _isOn = isOn }
    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 16) {
                Image(systemName: icon).type(.lead, .semibold).frame(width: 32)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).type(.lead, .semibold)
                    if !line.isEmpty { Text(line.hasSuffix(".") ? String(line.dropLast()) : line).type(.body).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true) }
                }
                Spacer(minLength: 8)
            }
        }
        .toggleStyle(.switch).tint(Ink.good).padding(.vertical, 8).frame(minHeight: 48)
    }
}

// MARK: - The notch

struct NotchWords: View {
    @ObservedObject var store: NaadiStore
    let options: NotchOptions
    let go: (Spot) -> Void

    var body: some View {
        Top(title: "The notch", line: options.opensOnHover.wrappedValue ? "Point at it. What you change here shows up straight away." : "Click it. What you change here shows up straight away.")
        Flip("moon.fill", "Moon and number", "Beside the closed notch: tonight's Moon and today's lucky number. In a bad hour, a red ring", $store.showWhenClosed)
        Flip("cursorarrow.rays", "Open when I point at it", "Or click it, or swipe down with two fingers", options.opensOnHover)
        if options.opensOnHover.wrappedValue {
            Picker("How soon", selection: options.delay) { Text("At once").tag(0.05); Text("Short wait").tag(0.12); Text("Longer wait").tag(0.4) }.pickerStyle(.segmented).type(.body).controlSize(.large).padding(.leading, 48).padding(.vertical, 8)
        }
        Flip("power", "Start at login", "There when your Mac is", options.atLogin)
        Flip("menubar.rectangle", "Moon in the menu bar", "A second way in", options.inMenuBar)
        Flip("rectangle.inset.filled", "Stay in full screen", "Otherwise it steps aside for films and games", options.inFullScreen)
        Block("Which screen", options.screens.count == 1 ? "Plug in another and it shows up here." : "Press the one it should live on.") {
            ScreenMap(options: options).frame(maxWidth: .infinity)
            if options.screens.count > 1 { Flip("display.2", "Every screen", "", options.everywhere) }
        }
        Block("On a screen without a notch", options.look.wrappedValue.line + ".") {
            HStack(spacing: 8) {
                ForEach(NoNotchLook.allCases) { look in Pick(title: look.title, picked: options.look.wrappedValue == look) { options.look.wrappedValue = look } picture: { LookPicture(look: look) } }
            }
        }
        if !options.more.isEmpty { Block("Finer controls") { VStack(spacing: 0) { ForEach(options.more, id: \.0) { one in Way(one.1, one.0, act: one.2) } } } }
    }
}

struct ExtraWords: View {
    let extras: [Extra]
    let go: (Spot) -> Void
    var body: some View {
        Top(title: "Extras", line: "All off until you ask, and doing nothing while they are.")
        ForEach(extras) { extra in
            let on = extra.isOn.wrappedValue
            Flip(extra.icon, extra.title, !on && extra.asks != nil ? "\(extra.line) \(extra.asks!)." : extra.line, extra.isOn)
            if on, let adjust = extra.adjust { Button("Adjust", action: adjust).buttonStyle(Quiet()).accessibilityLabel("Adjust \(extra.title)").padding(.leading, 48).padding(.bottom, 8) }
        }
    }
}

// MARK: - The day of birth

struct BirthdayWords: View {
    let chart: BirthChart
    let ayanamsa: Ayanamsa
    let go: (Spot) -> Void
    @State private var day: Panchang?
    @Environment(\.tradition) private var words

    init(chart: BirthChart, ayanamsa: Ayanamsa, go: @escaping (Spot) -> Void) {
        (self.chart, self.ayanamsa, self.go) = (chart, ayanamsa, go)
        let birth = chart.details
        _day = State(initialValue: birth.timeKnown ? try? Panchang.containing(birth.instant(), at: birth.place, ayanamsa: ayanamsa) : try? Panchang(on: birth.instant(), at: birth.place, ayanamsa: ayanamsa))
    }

    var body: some View {
        if let day {
            let known = chart.details.timeKnown, at = known ? chart.details.instant() : day.sunrise, clock = Clock(day)
            Top(title: "It was a \(Tradition.english.weekday(day.weekday))", line: "Hindu days begin at sunrise. This is how the almanac described yours. The raised tile holds your Moon.")
            Arrive { DayArc(day: day, at: known ? at : nil, progress: $0) }.frame(height: 176).padding(.bottom, 24)
            Facts([("Sunrise", clock.time(day.sunrise)), ("Sunset", clock.time(day.sunset)), known ? ("You", clock.time(at)) : nil, ("Season", ["Vasanta": "Spring", "Grishma": "Summer", "Varsha": "The rains", "Sharad": "Autumn", "Hemanta": "Early winter", "Shishira": "Deep winter"][day.lunar.ritu] ?? day.lunar.ritu)])
            Block("The almanac that minute", known ? "How far through each one you were born." : "Your birth time is unknown, so this is at sunrise.") {
                limb("Moon day", day.tithis, at) { "\(words.pakshaLatin($0)), \(words.isPlain ? words.tithiLatin($0).lowercased() : words.tithiLatin($0))" }
                limb("Star", day.nakshatras, at, words.starLatin)
                limb("Yoga", day.yogas, at) { Names.yogas[$0] }
                limb("Karana", day.karanas, at, Names.karana)
            }
            Block("In the calendars") {
                Facts([("Tamil", day.tamil.map { "\($0.monthLatin) \($0.day)" } ?? ""), ("Hindi", day.lunar.purnimantaName)])
                Say("\(day.tamil.map { "The Tamil one follows the Sun: \($0.yearLatin) year. " } ?? "")The Hindi one follows the Moon: Vikram \(String(day.lunar.vikram)), Shaka \(String(day.lunar.shaka)).")
            }
            Block("What people say of such a day") {
                ForEach(day.notes(words, at: at)) { note in
                    HStack(alignment: .firstTextBaseline, spacing: 16) {
                        Circle().fill(note.tone.colour).frame(width: 8, height: 8)
                        VStack(alignment: .leading, spacing: 4) { Text(note.word.replacingOccurrences(of: " today", with: "")).type(.lead, .semibold); Say(note.why + ".") }
                    }
                }
            }
        } else { Top(title: "The day you were born", line: "That date couldn't be worked out.") }
    }

    private func limb(_ name: String, _ spans: [Span], _ at: Date, _ word: (Int) -> String) -> some View {
        let span = Panchang.current(spans, at: at)
        return VStack(alignment: .leading, spacing: 8) {
            HStack { Text(name).type(.body).foregroundStyle(Ink.soft); Spacer(); Text(word(span.index)).type(.lead, .semibold) }
            Meter(value: at.timeIntervalSince(span.start) / span.end.timeIntervalSince(span.start), colour: .white)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Sunrise to sunrise, the Sun's height through it, and the minute you arrived.
private struct DayArc: View {
    let day: Panchang
    let at: Date?
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            let whole = day.nextSunrise.timeIntervalSince(day.sunrise), set = day.sunset.timeIntervalSince(day.sunrise) / whole, middle = geo.size.height * 0.62
            let y = { (x: Double) -> CGFloat in x < set ? middle - sin(x / set * .pi) * middle * 0.86 : middle + sin((x - set) / (1 - set) * .pi) * geo.size.height * 0.30 }
            ZStack(alignment: .topLeading) {
                Path { p in p.move(to: CGPoint(x: 0, y: middle)); p.addLine(to: CGPoint(x: geo.size.width, y: middle)) }.stroke(Ink.line, lineWidth: 1)
                Path { p in p.addLines((0...100).map { CGPoint(x: 4 + (geo.size.width - 8) * set * Double($0) / 100, y: y(set * Double($0) / 100)) }) }.trim(from: 0, to: progress).stroke(Color(nsColor: .systemYellow), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                Path { p in p.addLines((0...100).map { let x = set + (1 - set) * Double($0) / 100; return CGPoint(x: 4 + (geo.size.width - 8) * x, y: y(x)) }) }.trim(from: 0, to: progress).stroke(Color(nsColor: .systemIndigo), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                if let at {
                    let x = min(max(at.timeIntervalSince(day.sunrise) / whole, 0), 1), up = x < set
                    SmallSphere(graha: up ? .sun : .moon, elongation: day.elongation(at: at), size: 48).position(x: geo.size.width * x, y: y(x)).opacity(progress)
                    Text("You").type(.body, .bold).position(x: geo.size.width * x, y: y(x) + (up ? 38 : -38)).opacity(progress)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Sources

struct SourceWords: View {
    let go: (Spot) -> Void
    var body: some View {
        Top(title: "Where all this comes from", line: "The positions are astronomy. The meanings are tradition, and there is no scientific evidence that they predict a life.")
        ForEach(Self.books, id: \.0) { book in
            Link(destination: URL(string: book.3)!) {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(book.0).type(.lead, .semibold).foregroundStyle(Ink.words)
                        Text(book.2).type(.body).foregroundStyle(Ink.words)
                        Text(book.1).type(.body).foregroundStyle(Ink.soft)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right").type(.note, .bold).foregroundStyle(Ink.soft).padding(.top, 4)
                }
                .multilineTextAlignment(.leading).padding(.vertical, 8).contentShape(Rectangle())
            }
            .buttonStyle(Press(card: true))
        }
        points("How the words were made", ["Each line is a short paraphrase of a verse, written for this app. Nothing is made up by an AI while you read.",
                                           "The English translations were read, not the Sanskrit, and from scans that have errors."])
        points("What was left out", ["Lines about death, lifespan, illness, caste, sex, crime and a partner's character. Wherever that happened, the source line says “shortened”. “From memory” marks a line written from general knowledge of a book, not checked against its page.",
                                     "Paid rituals and health remedies. Stones are listed, never advised.",
                                     "Saravali. No readable English copy was found."])
        points("Where the books disagree", ["Gajakesari: Phaladeepika asks only for Jupiter in an angle from the Moon, and this app follows it. Parashara adds more conditions.",
                                            "Kemadruma: Parashara cancels it more easily than Phaladeepika.",
                                            "Rahu and Ketu: their strong and weak signs differ from book to book, so they get no strength shape.",
                                            "Kala Sarpa: much feared today, but not found in any of the old books read here."])
    }

    private func points(_ title: String, _ list: [String]) -> some View { Block(title) { ForEach(list, id: \.self) { Say($0, .lead) } } }

    static let books: [(String, String, String, String)] = [
        ("Phaladeepika", "Mantreswara. Translated by V. Subrahmanya Sastri, 1950", "Planets in houses, combinations, rising signs, transits, stones", "https://archive.org/details/Phaladeepika2ndEd.1950ByVSubrahmanyaSastri"),
        ("Brihat Parashara Hora Shastra", "English text after R. Santhanam", "House rulers, life periods, dignities, the sixteen charts", "https://archive.org/details/ParasharaHoraSastra"),
        ("Brihat Jataka", "Varahamihira, 6th century. Translated by V. Subrahmanya Sastri, and N. Chidambaram Iyer, 1885", "Birth stars, Moon signs, planetary friendships, ashtakavarga", "https://archive.org/details/BrihatJataka2ndEd.ByVSubrahmanyaSastri"),
        ("Brihat Samhita", "Varahamihira. Translated by N. Chidambaram Iyer, 1884", "Deities of the stars", "https://archive.org/details/b29353130"),
        ("Jataka Parijata", "Vaidyanatha. Translated by V. Subrahmanya Sastri", "Second opinions on combinations", "https://archive.org/details/JatakaParijataVolIOfIIByVSubrahmanyaSastri"),
        ("Lal Kitab", "Five Urdu books, 1939 to 1952, usually credited to Roop Chand Joshi. Read in AstroSage's English version", "The Lal Kitab lines", "https://en.wikipedia.org/wiki/Lal_Kitab"),
        ("Surya Siddhanta", "Translated by E. Burgess", "How near the Sun hides a planet", "https://archive.org/details/dli.bengal.10689.17955"),
        ("Day tables", "TTD Tirukanitha Panchangam 2022, Muhurta Chintamani and Drik Panchang, all read through open copies", "Amirtha yogam, soolam, nokku, Choghadiya, Siddhi yogas", "https://github.com/saitec/naadi-notch/blob/main/docs/sources.md"),
        ("Swiss Ephemeris", "Astrodienst, built on NASA JPL data", "Every position in this app", "https://www.astro.com/swisseph/"),
    ]
}
