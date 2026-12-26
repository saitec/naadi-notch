//
//  Houses.swift
//  NaadiKit
//
//  The twelve houses in everyday words. Meanings follow the Brihat Parashara
//  Hora Shastra's chapter on the houses.
//

import Foundation

public struct HouseName: Sendable {
    public let title: String
    public let short: String
    public let icon: String
    public let covers: String
    public let tamil: String
    public let hindi: String

    public func native(_ tradition: Tradition) -> String { tradition.isPlain ? short : tradition == .tamil ? tamil : hindi }

    public static let all: [HouseName] = [
        .init(title: "Body and nature", short: "Self", icon: "person.fill", covers: "Your body, your nature and how you come across.", tamil: "லக்னம்", hindi: "तनु"),
        .init(title: "Money and speech", short: "Money", icon: "banknote.fill", covers: "What you keep, what you eat, family and the way you speak.", tamil: "தனம்", hindi: "धन"),
        .init(title: "Courage and siblings", short: "Courage", icon: "flame.fill", covers: "Nerve, effort, short trips, and brothers and sisters.", tamil: "சகோதரம்", hindi: "सहज"),
        .init(title: "Home and comfort", short: "Home", icon: "house.fill", covers: "Your mother, your house, vehicles and peace of mind.", tamil: "சுகம்", hindi: "सुख"),
        .init(title: "Ideas and children", short: "Ideas", icon: "lightbulb.fill", covers: "Learning, invention, children and the merit you were born with.", tamil: "புத்திரம்", hindi: "पुत्र"),
        .init(title: "Obstacles and service", short: "Obstacles", icon: "shield.fill", covers: "Rivals, debts, daily work and how you deal with trouble.", tamil: "ருணம்", hindi: "रिपु"),
        .init(title: "Partnership", short: "Partners", icon: "person.2.fill", covers: "Marriage, business partners and the people across the table.", tamil: "களத்திரம்", hindi: "जाया"),
        .init(title: "Change and depth", short: "Change", icon: "arrow.triangle.2.circlepath", covers: "Sudden turns, hidden things, research and what you inherit.", tamil: "ஆயுள்", hindi: "रन्ध्र"),
        .init(title: "Luck and teachers", short: "Luck", icon: "graduationcap.fill", covers: "Fortune, your father, teachers, belief and long journeys.", tamil: "பாக்கியம்", hindi: "भाग्य"),
        .init(title: "Work and standing", short: "Work", icon: "briefcase.fill", covers: "What you do, how you are seen and who you answer to.", tamil: "ஜீவனம்", hindi: "कर्म"),
        .init(title: "Gains and friends", short: "Gains", icon: "person.3.fill", covers: "Income, wishes that come true, elder siblings and friends.", tamil: "லாபம்", hindi: "लाभ"),
        .init(title: "Rest and letting go", short: "Rest", icon: "moon.zzz.fill", covers: "Spending, sleep, solitude, far places and release.", tamil: "விரயம்", hindi: "व्यय"),
    ]
}
