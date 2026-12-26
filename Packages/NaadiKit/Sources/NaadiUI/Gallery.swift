//
//  Gallery.swift
//  NaadiUI
//
//  The window: one large picture on the left, in its planet's light. On the right,
//  on plain dark, every place across the top and what is in it below. Arrow keys, two fingers or a click move it. The
//  light on the wall is the chosen thing's own planet.
//

import NaadiKit
import SwiftUI

struct Gallery: View {
    @Binding var page: SettingsPage
    let light: Graha
    let items: (SettingsPage) -> [BarItem]
    /// Where each place was left.
    @State private var spots: [SettingsPage: Int] = [:]
    /// The picture on show. It waits for the keys to rest, so holding one down costs nothing.
    @State private var shown: String?
    @State private var way: CGFloat = 0
    @FocusState private var hasKeys: Bool
    @Environment(\.isBehind) private var isBehind
    @Environment(\.naadiStill) private var still
    @Environment(\.menuRow) private var row
    @Environment(\.openRoom) private var open
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let items = self.items(page), at = min(spots[page] ?? 0, items.count - 1), item = items[at], seen = items.first { $0.id == shown } ?? item
        GeometryReader { geo in
            // Colour on the left, words on the right. Nothing to read ever lies on the bright part.
            let split = (geo.size.width * 0.46).rounded(), size = BarSize.window, tall = geo.size.height
            let card = CGRect(x: 16, y: 16, width: split - 16, height: tall - 32), stage = CGRect(x: 40, y: 64, width: split - 64, height: tall - 104)
            let left = split + 24, wide = geo.size.width - split - 48, slot: CGFloat = 200
            ZStack(alignment: .topLeading) {
                Ink.slab
                Backdrop(graha: seen.tint ?? light, place: CGPoint(x: page.rawValue, y: at))
                    .clipShape(.corner(Corner.large)).frame(width: card.width, height: card.height).offset(x: card.minX, y: card.minY)
                VStack(spacing: 16) {
                    Fit(ideal: Stage.size) {
                        ZStack { seen.stage().frame(width: Stage.size.width, height: Stage.size.height).id(seen.group ?? seen.id).transition(.opacity) }
                            .animation(reduceMotion ? nil : Glide.fade, value: seen.id)
                    }
                    button(seen, stage).frame(height: 40)
                }
                .frame(width: stage.width, height: stage.height).offset(x: stage.minX, y: stage.minY)
                BarRow(page: Binding(get: { page }, set: { turn(to: $0) }), width: wide).offset(x: left, y: 24)
                Text(page.title).type(.lead, .semibold).foregroundStyle(.white.opacity(0.64)).frame(height: 24).offset(x: left + 16, y: 116).opacity(at == 0 ? 1 : 0)
                    .animation(reduceMotion ? nil : Glide.fade, value: at).accessibilityHidden(true)
                RoundedRectangle.corner(Corner.large).fill(Ink.wash).frame(width: wide, height: 96).offset(x: left, y: slot - 48).allowsHitTesting(false)
                FocusPill().frame(width: size.pill.width, height: size.pill.height).offset(x: left + 16, y: slot - size.pill.height / 2)
                BarColumn(items: items, at: at, size: size, slot: slot, height: tall - 72) { i in i == at ? act(item, stage) : go(to: i) }
                    .frame(width: wide - 16)
                    .modifier(Arrival(from: way)).id(page)
                    .offset(x: left + 16)
                keys.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(24)
            }
            .background { Wheel(isOn: !isBehind) { across, down in across != 0 ? turn(by: across) : go(to: at + down) } }
            .focusable().focused($hasKeys).focusEffectDisabled()
            .onKeyPress { press in
                guard !isBehind else { return .ignored }
                switch press.key {
                case .leftArrow: turn(by: -1)
                case .rightArrow: turn(by: 1)
                case .upArrow: go(to: at - 1)
                case .downArrow: go(to: at + 1)
                case .home: go(to: 0)
                case .end: go(to: items.count - 1)
                case .return, .space: act(item, stage)
                default: return .ignored
                }
                return .handled
            }
        }
        .foregroundStyle(.white)
        .onAppear {
            hasKeys = true
            if row > 0 { spots[page] = row }
        }
        .onChange(of: isBehind) { _, behind in if !behind { hasKeys = true } }
        .task(id: item.id) {
            if !still, items.contains(where: { $0.id == shown }) { guard (try? await Task.sleep(for: .milliseconds(70))) != nil else { return } }
            shown = item.id
        }
    }

    // MARK: Moving

    private func go(to next: Int) {
        let next = min(max(next, 0), items(page).count - 1)
        hasKeys = true
        if next != spots[page] ?? 0 { spots[page] = next }
    }

    private func turn(by: Int) { if let next = SettingsPage(rawValue: page.rawValue + by.signum()) { turn(to: next) } }
    private func turn(to next: SettingsPage) {
        hasKeys = true
        guard next != page else { return }
        way = next.rawValue > page.rawValue ? 24 : -24
        page = next
    }

    private func act(_ item: BarItem, _ stage: CGRect) {
        switch item.act {
        case .none: break
        case .run(_, let run): run()
        case .room(_, let room): open(room, stage)
        case .flip(let on): withAnimation(Glide.quick) { on.wrappedValue.toggle() }
        }
    }

    // MARK: Round it

    @ViewBuilder private func button(_ item: BarItem, _ stage: CGRect) -> some View {
        switch item.act {
        case .none, .flip: Color.clear
        case .run(let name, _), .room(let name, _): Button(name) { act(item, stage) }.buttonStyle(Quiet(main: true))
        }
    }

    private var keys: some View {
        HStack(spacing: 16) {
            hint(["arrow.left", "arrow.right"], "Places")
            hint(["arrow.up", "arrow.down"], "Choose")
            hint(["return"], "Open")
        }
        .type(.note, .semibold).foregroundStyle(.white.opacity(0.8)).allowsHitTesting(false).accessibilityHidden(true)
    }
    private func hint(_ icons: [String], _ name: String) -> some View {
        HStack(spacing: 4) {
            ForEach(icons, id: \.self) { Image(systemName: $0).type(.caption, .bold).frame(width: 24, height: 24).background(.white.opacity(0.16), in: .rect(cornerRadius: 8, style: .continuous)) }
            Text(name).padding(.leading, 4)
        }
    }
}

// MARK: - What is in each place

extension SettingsPages {
    func items(_ page: SettingsPage) -> [BarItem] {
        switch page {
        case .home: return store.reading.map(today) ?? welcome
        case .planets: return store.analysis.map(chart) ?? [begin]
        case .report: return store.analysis.map(chapters) ?? [begin]
        case .awards: return medals
        case .discover: return explore
        case .notch: return notchItems
        case .extras: return extraItems
        case .you: return you
        }
    }

    // MARK: Nobody yet

    private var begin: BarItem {
        BarItem("begin", .symbol("birthday.cake.fill"), "Add your birthday", store.errorText ?? "It stays on this Mac.", tint: .moon, act: .room("Add your birthday", .birth)) {
            Plate(title: "Your sky starts with a birthday.", line: "Add yours, and a new reading waits in the notch every morning.") { Sphere(elongation: 70, stars: false).frame(width: 328, height: 328) }
        }
    }
    private var welcome: [BarItem] { [begin, tour(.day), science] }

    // MARK: Today

    private func today(_ reading: DayReading) -> [BarItem] {
        let words = store.tradition, now = store.now, p = reading.panchang, clock = Clock(p), moment = Moment(reading, at: now), skips = reading.skips(at: now)
        var out = [
            BarItem("day", .moon(p.elongation(at: now)), reading.headline, words.dateLine(p, at: now)) { DayStage(reading: reading, now: now) },
            BarItem("now", .symbol(moment.symbol), "\(moment.word) until \(clock.time(moment.until))", moment.said) {
                DayDial(reading: reading, now: now, size: 400, line: 20) {
                    VStack(spacing: 0) {
                        Text(moment.word).type(.giant, .bold)
                        Text("\(TacticalPage.span(moment.until.timeIntervalSince(now))) left").type(.heading, .semibold).monospacedDigit().foregroundStyle(.white.opacity(0.8))
                    }
                }
            },
            BarItem("wear", .colours(reading.colours), "Wear \(reading.colours.prefix(2).map { $0.name.lowercased() }.joined(separator: " or "))", "Your numbers are \(reading.numbers.map(String.init).joined(separator: ", ")).") {
                Orbs(colours: reading.colours, numbers: reading.numbers, size: 200)
            },
        ]
        if !skips.isEmpty {
            out.append(BarItem("skip", .symbol("hand.raised.fill"), "What to skip", skips.prefix(3).map(\.short).joined(separator: ", ")) { SkipStage(cautions: skips, clock: clock) })
        }
        out.append(BarItem("star", .symbol("star.fill"), words.star(Panchang.current(p.nakshatras, at: now).index), "The Moon's star until \(clock.time(Panchang.current(p.nakshatras, at: now).end)).", tint: .moon) { Limbs(reading: reading, now: now, size: 104) })
        out.append(BarItem("week", .symbol("calendar"), "Your next seven days", "Out of a hundred, from the sky ahead.") { WeekStage(store: store, today: reading) })
        if let period = reading.dashas.first {
            out.append(BarItem("period", .planet(period.lord), "Your \(period.lord.english) years", "Where you are in life.", tint: period.lord, act: .run("See your life", { read(.life) })) { PeriodStage(period: period, now: now) })
        }
        if let houses = store.analysis?.houses {
            out.append(BarItem("life", .symbol("circle.grid.3x3.fill"), "Parts of your life", "Where your chart gives the most help.", act: .run("Read about each", { read(.houses) })) { LifeStage(houses: houses) })
        }
        return out
    }

    // MARK: The chart

    private func chart(_ analysis: ChartAnalysis) -> [BarItem] {
        let words = store.tradition, birth = analysis.chart, gap = birth.longitudes[.moon]! - birth.longitudes[.sun]!, elongation = gap < 0 ? gap + 360 : gap
        let anatomy = depth.map { Anatomy(analysis, $0, now: store.now) }
        let pieces = Dictionary(uniqueKeysWithValues: (anatomy?.pieces ?? []).map { ($0.kind, $0) })
        var out = [
            BarItem("chart", .symbol("square.split.diagonal.2x2.fill"), birth.lagnaSign.map { "\(words.sign($0)) rising" } ?? "Your chart", "The sky at the minute you were born.", act: .run("Take it apart", { read(.anatomy) })) {
                KundliChart(style: store.chartStyle, first: analysis.first, hasLagna: !analysis.countsFromMoon, places: analysis.placements.map { ($0.graha, $0.sign) }).frame(width: 400, height: 400)
            },
        ]
        for place in analysis.placements {
            let where_ = place.house > 0 ? HouseName.all[place.house - 1].title : ""
            out.append(BarItem(place.graha.english, .planet(place.graha), "\(words.graha(place.graha)) in \(words.sign(place.sign))", where_, tint: place.graha, act: .run("Why we say this", { read(.anatomy) })) {
                PlanetStage(place: place, elongation: elongation, piece: pieces[.planet(place.graha)], strength: anatomy?.strength[place.graha])
            })
        }
        guard let anatomy, let depth else { return out }
        let rest: [(Anatomy.Piece.Kind, String, String, String, Graha)] = [
            (.strength, "chart.bar.fill", "Who is strongest", "Seven planets, weighed.", .sun), (.glances, "eye.fill", "Who looks at whom", "Planets that watch each other.", .venus),
            (.signs, "sunrise.fill", "Your rising sign", "What was coming up in the east.", .sun), (.stars, "star.fill", "Your birth star", "One of 27, and its quarter.", .moon),
            (.houses, "chart.pie.fill", "Twelve parts of life", "Longer where there is more help.", .jupiter), (.clock, "clock.fill", "Your life's clock", "Nine turns in 120 years.", .saturn),
        ]
        for (kind, icon, title, line, light) in rest {
            guard let piece = pieces[kind] else { continue }
            out.append(BarItem(title, .symbol(icon), title, line, tint: light, act: .run("Read more", { read(.anatomy) })) {
                Plate(title: piece.title, line: piece.life) { Arrive { AnatomyFigure(kind: kind, analysis: analysis, anatomy: anatomy, depth: depth, now: store.now, progress: $0) }.frame(width: 408, height: Stage.picture) }
            })
        }
        return out
    }

    // MARK: The report

    private func chapters(_ analysis: ChartAnalysis) -> [BarItem] {
        [BarItem("whole", .symbol("books.vertical.fill"), "The whole report", "\(ReportChapter.allCases.count) chapters. Every line says where it comes from.", act: .run("Open the report", { read(.opening) })) {
            PageFan(analysis: analysis, now: store.now, side: 160, spread: true)
        }] + ReportChapter.shelf.map { one in
            BarItem(one.title, .symbol(one.icon), one.title, one.hook, tint: one.light, act: .run("Open", { read(one) })) {
                ChapterPicture(chapter: one, analysis: analysis, now: store.now, award: awards.first { $0.id == "star" }).frame(maxHeight: .infinity)
            }
        }
    }

    // MARK: Awards

    private var medals: [BarItem] {
        if store.birth == nil { return [begin] }
        if awards.isEmpty { return [BarItem("wait", .symbol("medal.fill"), "Striking your medals", "From your own chart.") { ProgressView().controlSize(.large) }] }
        return awards.map { one in
            BarItem("award " + one.id, .medal(one), one.title, one.stamp(store.now), tint: one.graha, act: .room("Pick it up", .award(one.id))) {
                Plate(title: one.standing(store.now), line: one.line) { SmallMedal(award: one, size: 320).floats() }
            }
        }
    }

    // MARK: Explore

    private func tour(_ stop: TourStop) -> BarItem {
        let light: Graha = [.moon, .rahu, .sun, .jupiter, .mercury, .venus, .sun][stop.rawValue % 7]
        return BarItem("tour \(stop.rawValue)", .symbol(stop.icon), stop.title, stop.headline, tint: light, act: .room("Show me", .tour(stop))) {
            Plate(title: stop.headline, line: stop.line) { StopPicture(stop: stop, store: store) }
        }
    }

    private var science: BarItem {
        BarItem("science", .symbol("book.pages.fill"), "Why this exists", "Old sky, new astronomy.", tint: .saturn, act: .room("Read it", .science)) {
            Plate(title: "Old sky, new astronomy.", line: "Where it comes from, and what science has and hasn't found.") { SmallSphere(graha: .saturn, size: 320) }
        }
    }

    private var explore: [BarItem] {
        TourStop.allCases.map(tour) + [science,
            BarItem("accuracy", .symbol("scope"), "How close it gets", "7 seconds from NASA JPL, at most.", tint: .mercury, act: .room("See how", .stars)) {
                Plate(title: "Within 7 seconds of NASA JPL", line: "The largest gap we found. 21 of 21 almanac days matched.") { Text("7s").font(.system(size: 200, weight: .bold, design: .rounded)) } // drawn
            },
        ] + offers.map { offer in
            BarItem("offer " + offer.id, .symbol(offer.icon), offer.title, offer.line, act: .room("Take a look", .offer(offer.id))) {
                Plate(title: offer.title, line: offer.price) { Lamp(icon: offer.icon, colour: Ink.accent, isOn: true, size: 160) }
            }
        }
    }

    // MARK: The notch

    private var notchItems: [BarItem] {
        let options = notch, delays: [(Double, String)] = [(0.05, "Now"), (0.12, "Quick"), (0.4, "Pause")], delay = options.delay.wrappedValue
        func preview() -> some View { Fit(ideal: CGSize(width: 704, height: 248)) { NotchStage(store: store, options: options) }.frame(width: Stage.size.width, height: 176) }
        func toggle(_ id: String, _ icon: String, _ title: String, _ line: String, _ on: Binding<Bool>) -> BarItem {
            BarItem(id, .symbol(icon), title, line, act: .flip(on), group: "preview") { preview() }
        }
        var out = [
            BarItem("try", .symbol("macbook"), "Try the notch", options.opensOnHover.wrappedValue ? "Point at it. What you change here shows up straight away." : "Click it. What you change here shows up straight away.", group: "preview") { preview() },
            toggle("closed", "moon.fill", "Moon and number", "Beside the notch while it's closed.", $store.showWhenClosed),
            toggle("hover", "cursorarrow.rays", "Open when I point at it", "Or click it, or swipe down with two fingers.", options.opensOnHover),
        ]
        if options.opensOnHover.wrappedValue {
            out.append(BarItem("delay", .symbol("timer"), "How soon: \(delays.first { $0.0 == delay }?.1.lowercased() ?? "quick")", "How long you point before it opens.") {
                VStack(spacing: 48) {
                    preview()
                    GlassTabs(delays.map(\.0), picked: options.delay, height: 40) { one in Text(delays.first { $0.0 == one }!.1) }
                }
            })
        }
        out += [
            toggle("login", "power", "Start at login", "There when your Mac is.", options.atLogin),
            toggle("menubar", "menubar.rectangle", "Moon in the menu bar", "A second way in.", options.inMenuBar),
            toggle("full", "rectangle.inset.filled", "Stay in full screen", "Otherwise it steps aside for films and games.", options.inFullScreen),
            BarItem("screen", .symbol("display.2"), "Which screen", options.screens.count == 1 ? "Plug in another and it shows up here." : "Press the one it should live on.") {
                VStack(spacing: 32) {
                    ScreenMap(options: options)
                    if options.screens.count > 1 { Toggle("Every screen", isOn: options.everywhere).toggleStyle(.switch).type(.lead, .medium) }
                }
            },
            BarItem("look", .symbol("capsule.fill"), "Without a notch", options.look.wrappedValue.line + ".") {
                HStack(spacing: 16) {
                    ForEach(NoNotchLook.allCases) { look in Pick(title: look.title, picked: options.look.wrappedValue == look) { options.look.wrappedValue = look } picture: { LookPicture(look: look) } }
                }
            },
        ]
        return out + options.more.map { one in
            BarItem("more " + one.0, .symbol(one.1), one.0, "Finer controls.", act: .run("Open", one.2)) { Lamp(icon: one.1, colour: .white.opacity(0.24), isOn: true, size: 200) }
        }
    }

    // MARK: Extras

    private var extraItems: [BarItem] {
        let lit = extras.filter { $0.isOn.wrappedValue }.map(\.icon)
        return extras.map { extra in
            let on = extra.isOn.wrappedValue
            return BarItem("extra " + extra.id, .symbol(extra.icon), extra.title, !on && extra.asks != nil ? "\(extra.line) \(extra.asks!)." : extra.line, act: .flip(extra.isOn)) {
                VStack(spacing: 40) {
                    Lamp(icon: extra.icon, colour: .white.opacity(0.32), isOn: on, size: 160)
                    NotchPreview(icons: lit).frame(width: 464)
                    if on, let adjust = extra.adjust { Button("Adjust", systemImage: "slider.horizontal.3", action: adjust).buttonStyle(Quiet()).accessibilityLabel("Adjust \(extra.title)") }
                }
            }
        }
    }

    // MARK: You

    private var you: [BarItem] {
        let words = store.tradition, reading = store.reading ?? NotchTour.example
        let note = Binding(get: { store.morningNote }, set: { on in Task { noteRefused = await !store.setMorningNote(on) } })
        var out: [BarItem] = [begin]
        if let chart = store.reading?.chart {
            out = [BarItem("birth", .symbol("person.crop.circle.fill"), store.birth.map { $0.name.isEmpty ? "Your birth details" : $0.name } ?? "", birthLine(chart.details), tint: .moon, act: .room("Change birth details", .birth)) {
                Plate(title: "\(words.isPlain ? words.star(chart.nakshatra) : words.starLatin(chart.nakshatra)) is your birth star", line: "Moon in \(words.signLatin(chart.moonSign))\(chart.lagnaSign.map { ", \(words.signLatin($0)) rising" } ?? "")") {
                    Sphere(elongation: (chart.longitudes[.moon]! - chart.longitudes[.sun]! + 360).truncatingRemainder(dividingBy: 360), stars: false).frame(width: 328, height: 328)
                }
            }]
        }
        out += [
            BarItem("place", .symbol("mappin.and.ellipse"), store.todayPlace?.name ?? "Where you are", "Your day starts at sunrise here.", tint: .mercury) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Where are you now?").type(.title, .bold)
                    Text(whereLine).type(.body).foregroundStyle(.white.opacity(0.8)).fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 8) { PlaceField(label: "City", place: $store.place, fallback: store.birth?.place) }.controlSize(.large).padding(.top, 8)
                }
                .pane(32).fixedSize(horizontal: false, vertical: true)
            },
            BarItem("note", .symbol("sunrise.fill"), "A note at sunrise", noteRefused ? "macOS is blocking notifications. Allow them in System Settings." : "One line, as your day begins.", tint: .sun, act: .flip(note)) {
                SunriseNote(reading: reading).scaleEffect(1.24).opacity(store.morningNote ? 1 : 0.64)
            },
            BarItem("words", .symbol("character.book.closed.fill"), "Names and dates", "Which calendar the notch speaks.") {
                VStack(spacing: 24) {
                    ForEach([(Tradition.english, "English"), (.tamil, "Tamil panchangam"), (.hindi, "Hindi panchang")], id: \.1) { one in
                        Pick(title: one.1, picked: words == one.0) { store.use(one.0) } picture: { date(in: one.0) }
                    }
                }
                .frame(width: 344)
            },
            BarItem("style", .symbol("square.split.diagonal.2x2.fill"), "How your chart is drawn", store.chartStyle == .south ? "South Indian." : "North Indian.") {
                HStack(spacing: 24) {
                    ForEach([ChartStyle.south, .north], id: \.self) { style in
                        Pick(title: style == .south ? "South Indian" : "North Indian", picked: store.chartStyle == style) { store.chartStyle = style } picture: {
                            KundliChart(style: style, first: reading?.chart.lagnaSign ?? 0, hasLagna: reading?.chart.lagnaSign != nil, places: Graha.allCases.compactMap { g in reading.map { (g, Int($0.chart.longitudes[g]! / 30)) } })
                                .frame(width: 184, height: 184).padding(16).background(.black.opacity(0.24)).allowsHitTesting(false)
                        }
                    }
                }
            },
            BarItem("sky", .symbol("scope"), "The sky, measured", store.ayanamsa.label, tint: .rahu, act: .room("Change it", .stars)) {
                Plate(title: store.ayanamsa.label, line: "Change it if your family's almanac disagrees by a day.") { SmallSphere(graha: .rahu, size: 280) }
            },
            BarItem("quit", .symbol("power"), "Quit Naadi Notch", "Version \(version)", act: .run("Quit", quit)) { Lamp(icon: "power", colour: .white.opacity(0.24), isOn: true, size: 200) },
        ]
        return out
    }

    /// Today's date, the way each calendar writes it.
    private func date(in words: Tradition) -> some View {
        VStack(spacing: 4) {
            if let p = (store.reading ?? NotchTour.example)?.panchang {
                let at = max(store.now, p.sunrise)
                Word(words.star(Panchang.current(p.nakshatras, at: at).index), 34)
                Text(words.dateLine(p, at: at)).type(.note).foregroundStyle(.white.opacity(0.8)).lineLimit(1).minimumScaleFactor(0.6)
            }
        }
        .environment(\.tradition, words).padding(.horizontal, 16).frame(maxWidth: .infinity).frame(height: 88).background(.black.opacity(0.24))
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
