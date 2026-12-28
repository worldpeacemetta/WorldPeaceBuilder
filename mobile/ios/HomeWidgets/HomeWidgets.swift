import AppIntents
import CoreText
import SwiftUI
import UIKit
import WidgetKit

enum WidgetAppearance: String, AppEnum {
    case system, light, dark

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Appearance"
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .system: "System", .light: "Light", .dark: "Dark",
    ]
}

struct AppearanceIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Widget appearance"

    @Parameter(title: "Appearance", default: .system)
    var appearance: WidgetAppearance
}

struct WidgetEntry: TimelineEntry {
    let date: Date
    let appearance: WidgetAppearance
    let french: Bool
    let values: [String: Any]?

    func amount(_ key: String) -> Double {
        guard let value = (values?[key] as? NSNumber)?.doubleValue, value.isFinite else { return 0 }
        return value
    }

    var mode: String { values?["mode"] as? String ?? "" }
}

struct FoodTimeline: AppIntentTimelineProvider {
    private let defaults = UserDefaults(suiteName: "group.com.worldpeacemetta.macrotracker.widgets")

    private var french: Bool {
        (defaults?.string(forKey: "language") ?? Locale.current.language.languageCode?.identifier) == "fr"
    }

    func placeholder(in context: Context) -> WidgetEntry {
        WidgetEntry(date: .now, appearance: .system, french: french, values: [
            "mode": "Maintenance", "kcal": 1480, "kcalGoal": 2000,
            "protein": 82, "proteinGoal": 110, "carbs": 160, "carbsGoal": 230,
            "fat": 52, "fatGoal": 65,
        ])
    }

    func snapshot(for configuration: AppearanceIntent, in context: Context) async -> WidgetEntry {
        if context.isPreview { return placeholder(in: context) }
        return entry(on: .now, appearance: configuration.appearance)
    }

    func timeline(for configuration: AppearanceIntent, in context: Context) async -> Timeline<WidgetEntry> {
        let now = Date()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let next = calendar.date(byAdding: .day, value: 1, to: today) ?? now.addingTimeInterval(3600)
        return Timeline(entries: [
            entry(on: now, appearance: configuration.appearance),
            entry(on: next, appearance: configuration.appearance),
        ], policy: .after(next))
    }

    private func entry(on date: Date, appearance: WidgetAppearance) -> WidgetEntry {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        let snapshot = defaults?.dictionary(forKey: "snapshot")
        let current = snapshot?["date"] as? String == formatter.string(from: date)
        return WidgetEntry(date: date, appearance: appearance, french: french, values: current ? snapshot : nil)
    }
}

private struct WidgetPalette {
    let dark: Bool
    var ink: Color { color(0x30271f, 0xf5e7d7) }
    var muted: Color { color(0x69594c, 0xd0b6a1) }
    var accent: Color { color(0xa93625, 0xf39579) }
    var onAccent: Color { color(0xffffff, 0x35170f) }
    var track: Color { color(0xe6d7c3, 0x594337) }
    var rim: Color { color(0xfffaf0, 0xffd9c3).opacity(dark ? 0.4 : 220 / 255.0) }
    var protein: Color { color(0x536846, 0xb2cc97) }
    var carbs: Color { color(0x863d54, 0xf0a9bf) }
    var fat: Color { color(0x99571f, 0xe3ae69) }

    var glass: some View {
        LinearGradient(stops: [
            .init(color: color(0xfef8ed, 0x685049).opacity(dark ? 202 / 255.0 : 192 / 255.0), location: 0),
            .init(color: color(0xf9ede0, 0x3c2c29).opacity(dark ? 190 / 255.0 : 107 / 255.0), location: 0.44),
            .init(color: color(0xfdf6eb, 0x4c332b).opacity(dark ? 195 / 255.0 : 160 / 255.0), location: 1),
        ], startPoint: .top, endPoint: .bottom)
    }

    private func color(_ light: UInt32, _ night: UInt32) -> Color {
        let rgb = dark ? night : light
        return Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
                     blue: Double(rgb & 255) / 255)
    }
}

struct FoodWidgetView: View {
    @Environment(\.colorScheme) private var colorScheme
    let entry: WidgetEntry
    let energy: Bool

    private var palette: WidgetPalette {
        WidgetPalette(dark: entry.appearance == .dark ||
            (entry.appearance == .system && colorScheme == .dark))
    }

    private static let registeredFont: Void = {
        guard let url = Bundle.main.url(forResource: "InstrumentSerif-Regular", withExtension: "ttf") else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }()

    private func display(_ size: CGFloat) -> Font {
        _ = Self.registeredFont
        return .custom("InstrumentSerif-Regular", fixedSize: size)
    }

    var body: some View {
        Group {
            if energy { energyCard } else { shortcut }
        }
        .foregroundStyle(palette.ink)
        .padding(.horizontal, 14)
        .padding(.vertical, energy ? 11 : 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .containerBackground(for: .widget) {
            palette.glass.overlay { ContainerRelativeShape().stroke(palette.rim, lineWidth: 1) }
        }
        .widgetURL(URL(string: energy ? "atable-widget://energy" : "atable-widget://log"))
    }

    private var shortcut: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(palette.onAccent)
                    .frame(width: 38, height: 38)
                    .background(palette.accent, in: Circle())
                Spacer()
                if let path = Bundle.main.path(forResource: "onboarding-logo", ofType: "png"),
                   let logo = UIImage(contentsOfFile: path) {
                    Image(uiImage: logo)
                        .resizable()
                        .frame(width: 32, height: 32)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
            Spacer(minLength: 4)
            Text(entry.french ? "Enregistrer\nun aliment" : "Log food")
                .font(display(29))
                .lineSpacing(-4)
                .minimumScaleFactor(0.75)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.french ? "Enregistrer un aliment" : "Log food")
    }

    private var energyCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(entry.french ? "Énergie du jour" : "Daily energy")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.muted)
                Spacer()
                if !entry.mode.isEmpty { modePill }
            }.frame(height: 17)
            if entry.values != nil {
                let calories = entry.amount("kcal")
                let goal = entry.amount("kcalGoal")
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text(number(calories)).font(display(41)).minimumScaleFactor(0.70)
                    Text(goal > 0 ? "\(entry.french ? "sur" : "of") \(number(goal)) kcal" : "kcal")
                        .font(.system(size: 10)).foregroundStyle(palette.muted)
                    Spacer(minLength: 4)
                    if goal > 0 {
                        Text(remaining(goal.rounded() - calories.rounded()))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(palette.accent)
                            .minimumScaleFactor(0.7)
                    }
                }.frame(height: 39)
                bar(calories, goal, palette.accent)
                macro(entry.french ? "Protéines" : "Protein", "protein", palette.protein)
                macro(entry.french ? "Glucides" : "Carbs", "carbs", palette.carbs)
                macro(entry.french ? "Lipides" : "Fat", "fat", palette.fat)
            } else {
                Spacer()
                Text(entry.french ? "Ouvrir À Table pour actualiser" : "Open À Table to refresh")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private var modePill: some View {
        let mode = entry.mode
        let presentation: (symbol: String, tint: Color, frenchLabel: String)
        switch mode {
        case "Train Day": presentation = ("dumbbell", palette.protein, "Entraînement")
        case "Rest Day": presentation = ("bed.double", palette.accent, "Repos")
        case "Bulking": presentation = ("flame", palette.fat, "Prise de masse")
        case "Cutting": presentation = ("leaf", palette.fat, "Sèche")
        default: presentation = ("scalemass", palette.muted, mode)
        }
        let tint = presentation.tint
        return Label(entry.french ? presentation.frenchLabel : mode, systemImage: presentation.symbol)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(tint.opacity(0.15), in: Capsule())
            .overlay { Capsule().strokeBorder(tint.opacity(0.5)) }
    }

    private func macro(_ label: String, _ key: String, _ color: Color) -> some View {
        let value = entry.amount(key)
        let goal = entry.amount(key + "Goal")
        return HStack(spacing: 7) {
            Text(label).frame(width: 57, alignment: .leading)
            bar(value, goal, color)
            Text(goal > 0 ? "\(number(value)) / \(number(goal)) g" : "\(number(value)) g")
                .fontWeight(.semibold)
                .frame(width: 69, alignment: .trailing)
                .minimumScaleFactor(0.7)
        }.font(.system(size: 11)).frame(height: 12)
    }

    private func bar(_ value: Double, _ goal: Double, _ color: Color) -> some View {
        let fraction = goal > 0 ? min(max(value / goal, 0), 1) : 0
        return GeometryReader { proxy in
            Capsule().fill(palette.track).overlay(alignment: .leading) {
                Capsule().fill(color).frame(width: proxy.size.width * CGFloat(fraction))
            }
        }.frame(height: 4).accessibilityHidden(true)
    }

    private func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0))
            .locale(Locale(identifier: entry.french ? "fr_FR" : "en_US")))
    }

    private func remaining(_ value: Double) -> String {
        let rounded = value.rounded()
        if rounded == 0 { return entry.french ? "Objectif atteint" : "Goal reached" }
        let count = number(abs(rounded))
        if rounded > 0 { return count + (entry.french ? " kcal restantes" : " kcal remaining") }
        return count + (entry.french ? " kcal en plus" : " kcal above goal")
    }
}

struct LogFoodWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "LogFood", intent: AppearanceIntent.self, provider: FoodTimeline()) {
            FoodWidgetView(entry: $0, energy: false)
        }
        .configurationDisplayName("Log food")
        .description("Open À Table to log a food.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct DailyEnergyWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "DailyEnergy", intent: AppearanceIntent.self, provider: FoodTimeline()) {
            FoodWidgetView(entry: $0, energy: true)
        }
        .configurationDisplayName("Daily energy")
        .description("See today's calories, macros and setup mode.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

@main
struct AtTableWidgets: WidgetBundle {
    var body: some Widget {
        LogFoodWidget()
        DailyEnergyWidget()
    }
}
