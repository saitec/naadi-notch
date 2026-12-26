//
//  AboutPage.swift
//  NaadiUI
//
//  Why this exists, told with the science: what in a panchangam is astronomy, how
//  good the old numbers were, what tests of astrology found, and what a daily page
//  is still good for. Every claim carries its source. See docs/sources.md.
//

import NaadiKit
import SwiftUI

struct AboutPage: View {
    @ObservedObject var store: NaadiStore
    let version: String

    var body: some View {
        VStack(alignment: .leading, spacing: 112) {
            opening
            part("The sky is a clock with one very bright hand.",
                 "The Moon comes back to the same stars every 27.3 days. So people cut its path into 27 parts and named each one. Tonight it is in \(starName).",
                 cite: ["Lunar month"]) { StarRing(angle: moonPlace).frame(height: 330) }
            part("Five limbs make a day.",
                 "Panchangam means five limbs. All five come from two things you can see: where the Sun is, and where the Moon is.",
                 cite: ["Tithi"]) { limbs }
            part("The old numbers were astonishing.",
                 "In 499 CE Aryabhata taught that the Earth turns, and that the stars only seem to move, like a riverbank seen from a boat. His figures give one turn of the Earth almost exactly.",
                 cite: ["Aryabhatiya"]) { turn }
            part("One man, some shells and an eclipse.",
                 "In 1825 a calendar maker in Pondicherry worked out a lunar eclipse from memorised tables, moving shells on the ground. His start came within about four minutes of the European calculation. The middle was off by 23 and the end by 52.",
                 cite: ["Warren 1825"]) { shells }
            part("Now the honest part.",
                 "The timings are astronomy. The meanings are tradition, and tests don't support them as prediction. In 2009, 27 Indian astrologers each sorted 40 horoscopes into two groups. Guessing gets 20 right. They averaged 17.",
                 cite: ["Narlikar 2009", "Carlson 1985"]) { test }
            part("So why look at it every day?",
                 "Because it makes you look up, stop for a minute and plan. That part has some evidence behind it, though none of these studies tested this app.",
                 cite: ["Wang 2021", "Burns 2021", "Frattaroli 2006"]) { reasons }
            part("Does the Moon change how you sleep?",
                 "Nobody has settled it. One study found people slept 46 to 58 minutes less at one point in the lunar month. Another recorded 2,125 people and found no real difference.",
                 cite: ["Casiraghi 2021", "Haba-Rubio 2015"]) { sleep }
            closing
        }
    }

    // MARK: Parts

    private func part(_ title: String, _ line: String, cite: [String], @ViewBuilder picture: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.system(size: 36, weight: .bold)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            Text(line).font(.system(size: 18)).lineSpacing(4).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 14)
            picture().frame(maxWidth: .infinity).padding(.top, 36)
            HStack(spacing: 8) {
                ForEach(cite, id: \.self) { name in
                    if let url = Self.sources.first(where: { $0.0 == name })?.2 {
                        Link(destination: URL(string: url)!) { Label(name, systemImage: "arrow.up.right").labelStyle(Trailing()).font(.system(size: 12, weight: .medium)).padding(.horizontal, 11).padding(.vertical, 6).background(Ink.wash, in: Capsule()) }.foregroundStyle(Ink.soft)
                    }
                }
            }
            .padding(.top, 26)
        }
    }

    private var opening: some View {
        VStack(alignment: .leading, spacing: 0) {
            Sphere(elongation: store.reading?.panchang.elongation(at: store.now) ?? 80).frame(height: 300).frame(maxWidth: .infinity)
            Word(SettingsPage.about.word(store.tradition), 96).padding(.top, 10)
            Text("Before there were clocks, there was this.").font(.system(size: 40, weight: .bold)).fixedSize(horizontal: false, vertical: true)
            Text("For more than two thousand years people in India have read the day off the sky. This app does it again each morning, with modern astronomy, and tells you plainly which parts are science.")
                .font(.system(size: 19)).lineSpacing(4).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 14)
        }
    }

    private var limbs: some View {
        VStack(spacing: 10) {
            ForEach([("Vara", "The weekday", "Counted from sunrise, not midnight"), ("Tithi", "The Moon's lead", "Every 12 degrees it pulls ahead of the Sun"), ("Nakshatra", "The Moon's address", "Which of the 27 star parts it is in"),
                     ("Yoga", "Sun plus Moon", "Their two places added together, in 27 parts"), ("Karana", "Half a tithi", "Every 6 degrees of lead")], id: \.0) { limb in
                HStack(spacing: 18) {
                    Text(limb.0).font(.system(size: 20, weight: .bold)).frame(width: 118, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(limb.1).font(.system(size: 15, weight: .semibold))
                        Text(limb.2).font(.system(size: 14)).foregroundStyle(Ink.soft)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 22).frame(minHeight: 68).background(Ink.wash, in: .rect(cornerRadius: 22, style: .continuous))
            }
        }
    }

    private var turn: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach([("Aryabhata, 499 CE", "23:56:04.1", Ink.accent), ("Measured today", "23:56:04.09", Ink.soft)], id: \.0) { row in
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.0).font(.system(size: 14, weight: .medium)).foregroundStyle(Ink.soft)
                    Text(row.1).font(.system(size: 60, weight: .bold)).monospacedDigit().foregroundStyle(row.2).minimumScaleFactor(0.6).lineLimit(1)
                }
            }
            Text("One turn of the Earth against the stars, in hours, minutes and seconds.").font(.system(size: 14)).foregroundStyle(Ink.soft)
        }
        .padding(28).frame(maxWidth: .infinity, alignment: .leading).background(Ink.wash, in: .rect(cornerRadius: 28, style: .continuous))
    }

    private var shells: some View {
        HStack(spacing: 0) {
            ForEach([("Start", 4), ("Middle", 23), ("End", 52)], id: \.0) { row in
                VStack(spacing: 8) {
                    ZStack {
                        Circle().fill(Color(red: 0.62, green: 0.36, blue: 0.29)).frame(width: 78, height: 78).bloom(Color(red: 0.62, green: 0.36, blue: 0.29), 12, 0.6)
                        Circle().fill(Ink.page).frame(width: 84, height: 84).offset(x: row.0 == "Start" ? -62 : row.0 == "End" ? 62 : 0).opacity(row.0 == "Middle" ? 0.55 : 1)
                    }
                    .frame(width: 80, height: 80).clipShape(Circle())
                    Text("\(row.1) min").font(.system(size: 26, weight: .bold)).padding(.top, 8)
                    Text(row.0).font(.system(size: 14)).foregroundStyle(Ink.soft)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 30).background(Ink.wash, in: .rect(cornerRadius: 28, style: .continuous))
    }

    private var test: some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach([("Astrologers", 17, Ink.bad), ("Tossing a coin", 20, Ink.words)], id: \.0) { row in
                VStack(alignment: .leading, spacing: 18) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 8), spacing: 8) {
                        ForEach(0..<40, id: \.self) { i in Circle().fill(i < row.1 ? row.2 : .white.opacity(0.12)).aspectRatio(1, contentMode: .fit) }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(row.1) of 40").font(.system(size: 26, weight: .bold))
                        Text(row.0).font(.system(size: 14)).foregroundStyle(Ink.soft)
                    }
                }
                .padding(24).frame(maxWidth: .infinity).background(Ink.wash, in: .rect(cornerRadius: 28, style: .continuous))
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Astrologers 17 of 40, a coin 20 of 40")
    }

    private var reasons: some View {
        VStack(spacing: 10) {
            ForEach([("checklist", "Deciding when", "If-then plans helped people reach goals a little more often, across 21 studies."),
                     ("sunrise.fill", "Morning light", "In 400,000 adults, more time outdoors by day went with easier mornings. A link, not proof."),
                     ("pencil.line", "A minute to reflect", "Writing about your feelings helps a little on average, across 146 studies.")], id: \.0) { row in
                HStack(spacing: 20) {
                    Image(systemName: row.0).font(.system(size: 24, weight: .medium)).foregroundStyle(Ink.accent).frame(width: 40)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(row.1).font(.system(size: 18, weight: .bold))
                        Text(row.2).font(.system(size: 15)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(22).background(Ink.wash, in: .rect(cornerRadius: 24, style: .continuous))
            }
        }
    }

    private var sleep: some View {
        HStack(spacing: 0) {
            ForEach([0.0, 45, 90, 135, 180, 225, 270, 315], id: \.self) { angle in
                MoonDisc(elongation: angle).frame(width: 44, height: 44).frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 30).padding(.horizontal, 14).background(Ink.wash, in: .rect(cornerRadius: 28, style: .continuous))
    }

    private var closing: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Read it like an old friend's advice.").font(.system(size: 36, weight: .bold)).fixedSize(horizontal: false, vertical: true)
            Text("Listen, smile, then decide for yourself. Never use it for health, money or legal choices.").font(.system(size: 18)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 14)
            Text("Sources").font(.system(size: 20, weight: .bold)).padding(.top, 72).padding(.bottom, 14)
            VStack(alignment: .leading, spacing: 11) {
                ForEach(Self.sources, id: \.0) { source in
                    Link(destination: URL(string: source.2)!) {
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Text(source.0).font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.words).frame(width: 128, alignment: .leading)
                            Text(source.1).font(.system(size: 13)).foregroundStyle(Ink.soft).multilineTextAlignment(.leading)
                        }
                    }
                }
            }
            Text("Most of the medical papers were read as abstracts, and Carlson's test through later papers about it.").font(.system(size: 13)).foregroundStyle(Ink.soft).padding(.top, 16)
            VStack(alignment: .leading, spacing: 10) {
                Text("Naadi Notch \(version)").font(.system(size: 15, weight: .semibold))
                Text("Free and open. The notch is built on Boring Notch by The Boring Team. The astronomy is Swiss Ephemeris by Astrodienst.").font(.system(size: 14)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 18) {
                    Link("Source code", destination: URL(string: "https://github.com/saitec/naadi-notch")!)
                    Link("Boring Notch", destination: URL(string: "https://github.com/TheBoredTeam/boring.notch")!)
                    Link("Swiss Ephemeris", destination: URL(string: "https://www.astro.com/swisseph/")!)
                }
                .font(.system(size: 14, weight: .semibold)).padding(.top, 4)
            }
            .padding(24).frame(maxWidth: .infinity, alignment: .leading).background(Ink.wash, in: .rect(cornerRadius: 26, style: .continuous)).padding(.top, 56)
        }
    }

    // MARK: Facts

    private var moonPlace: Double { MoonPhase.place(at: store.now, store.ayanamsa) }
    private var starName: String { store.tradition.starLatin(Int(moonPlace / (360 / 27)) % 27) }

    static let sources: [(String, String, String)] = [
        ("Lunar month", "Lunar month, Wikipedia. The Moon's return to the stars, 27.32 days", "https://en.wikipedia.org/wiki/Lunar_month"),
        ("Tithi", "Tithi, Wikipedia. Twelve degrees of lead over the Sun", "https://en.wikipedia.org/wiki/Tithi"),
        ("Aryabhatiya", "W. E. Clark's translation, 1930. The turning Earth and the boat", "https://archive.org/details/in.ernet.dli.2015.61416"),
        ("Warren 1825", "John Warren, Kala Sankalita, Madras. The eclipse worked out with shells", "https://archive.org/details/KalaSankalita"),
        ("Narlikar 2009", "A statistical test of astrology, Current Science 96(5). They scored 17.25 of 40 on average", "https://archive.org/details/narlikar-statisticaltestastrology-2009-removed-1-1"),
        ("Carlson 1985", "A double-blind test of astrology, Nature 318. No better than chance. One later re-analysis disputes it", "https://en.wikipedia.org/wiki/Astrology_and_science"),
        ("Wang 2021", "If-then planning and goals, Frontiers in Psychology 12", "https://europepmc.org/article/MED/34054628"),
        ("Burns 2021", "Time in outdoor light, Journal of Affective Disorders", "https://europepmc.org/article/MED/34488088"),
        ("Frattaroli 2006", "Expressive disclosure, Psychological Bulletin 132(6)", "https://europepmc.org/article/MED/17073523"),
        ("Casiraghi 2021", "Moonstruck sleep, Science Advances 7(5)", "https://europepmc.org/article/PMC/PMC7840136"),
        ("Haba-Rubio 2015", "Bad sleep? Don't blame the moon!, Sleep Medicine 16(11)", "https://europepmc.org/article/MED/26498230"),
    ]
}

/// The words first, the little arrow after.
private struct Trailing: LabelStyle {
    func makeBody(configuration: Configuration) -> some View { HStack(spacing: 5) { configuration.title; configuration.icon.imageScale(.small) } }
}

/// The 27 star parts around the Earth, with the Moon where it is now.
private struct StarRing: View {
    let angle: Double

    var body: some View {
        GeometryReader { area in
            let r = min(area.size.width, area.size.height) / 2 - 24, middle = CGPoint(x: area.size.width / 2, y: area.size.height / 2)
            let here = Int(angle / (360 / 27)) % 27
            ZStack {
                ForEach(0..<27, id: \.self) { i in
                    Circle().trim(from: Double(i) / 27 + 0.004, to: Double(i + 1) / 27 - 0.004)
                        .stroke(i == here ? Ink.accent : .white.opacity(0.17), style: StrokeStyle(lineWidth: i == here ? 7 : 4, lineCap: .round))
                        .frame(width: 2 * r, height: 2 * r).bloom(Ink.accent, 9, i == here ? 0.9 : 0)
                }
                .scaleEffect(y: -1)     // longitude runs anticlockwise
                Circle().fill(Color(red: 0.35, green: 0.52, blue: 0.68)).frame(width: 26, height: 26).bloom(Color(red: 0.35, green: 0.52, blue: 0.68), 10, 0.8)
                SmallSphere(graha: .moon, size: 50).offset(x: cos(angle * .pi / 180) * (r - 42), y: -sin(angle * .pi / 180) * (r - 42))
            }
            .position(middle)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("The Moon in one of 27 star parts")
    }
}
