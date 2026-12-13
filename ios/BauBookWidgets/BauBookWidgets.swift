import WidgetKit
import SwiftUI
import UIKit

private let group = "group.it.baubook.app.widgets"
private let fallbackPanel = Color(red: 0.98, green: 0.96, blue: 0.91)
private let fallbackInk = Color(red: 0.32, green: 0.16, blue: 0.11)
private let fallbackAccent = Color(red: 0.09, green: 0.42, blue: 0.73)
private let fallbackSecondary = Color(red: 0.87, green: 0.95, blue: 0.99)

private struct Snapshot {
    let raw: [String: Any]
    init(raw: [String: Any]) { self.raw = raw }
    init(empty: Bool = false) {
        if empty { raw = [:]; return }
        let value = UserDefaults(suiteName: group)?.string(forKey: "snapshot") ?? "{}"
        raw = (try? JSONSerialization.jsonObject(with: Data(value.utf8))) as? [String: Any] ?? [:]
    }
    var enabled: Bool { raw["enabled"] as? Bool ?? false }
    var details: Bool { raw["details"] as? Bool ?? false }
    var selected: String? { raw["selectedId"] as? String }
    func active(_ date: Date) -> Bool {
        enabled && (raw["expires"] as? Double ?? 0) > date.timeIntervalSince1970 * 1000
    }
    func label(_ key: String, _ fallback: String) -> String {
        (raw["labels"] as? [String: String])?[key] ?? fallback
    }
    func color(_ key: String, _ fallback: Color) -> Color {
        guard let number = (raw["colors"] as? [String: NSNumber])?[key] else { return fallback }
        let value = number.uint32Value
        return Color(red: Double((value >> 16) & 255) / 255, green: Double((value >> 8) & 255) / 255, blue: Double(value & 255) / 255)
    }
    func section(_ kind: Kind, date: Date) -> [String: Any] {
        if kind == .therapy {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.dateFormat = "yyyy-MM-dd"
            return (raw["therapyDays"] as? [String: [String: Any]])?[formatter.string(from: date)] ?? [:]
        }
        return raw[kind.rawValue] as? [String: Any] ?? [:]
    }

    static func preview(at date: Date) -> Snapshot {
        func text(_ key: String) -> String {
            NSLocalizedString("preview_" + key, comment: "")
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        let day = formatter.string(from: date)
        let labels = Dictionary(uniqueKeysWithValues:
            ["weight", "meal", "expense", "note", "refresh", "privacy"].map { ($0, text($0)) })
        let rows: [[String: String]] = [
            ["title": "Milo", "subtitle": text("first")],
            ["title": "Luna", "subtitle": text("second")],
        ]
        return Snapshot(raw: [
            "enabled": true,
            "expires": date.addingTimeInterval(86400).timeIntervalSince1970 * 1000,
            "details": true,
            "labels": labels,
            "deadlines": ["summary": text("deadlines"), "rows": rows],
            "animals": ["summary": text("animals"), "rows": rows],
            "therapyDays": [day: ["summary": text("therapy"), "rows": rows]],
        ])
    }
}

private enum Kind: String {
    case deadlines, therapy, animals, quick
    var title: String { NSLocalizedString("widget_" + rawValue, comment: "") }
    var families: [WidgetFamily] {
        switch self {
        case .deadlines: return [.systemSmall, .systemMedium]
        case .therapy: return [.systemMedium, .systemLarge]
        case .animals: return [.systemSmall, .systemMedium, .systemLarge]
        case .quick: return [.systemMedium]
        }
    }
}

private struct BauEntry: TimelineEntry {
    let date: Date
    let snapshot: Snapshot
}

private struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> BauEntry {
        let now = Date()
        return BauEntry(date: now, snapshot: Snapshot.preview(at: now))
    }
    func getSnapshot(in context: Context, completion: @escaping (BauEntry) -> Void) { completion(context.isPreview ? placeholder(in: context) : BauEntry(date: Date(), snapshot: Snapshot())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<BauEntry>) -> Void) {
        let now = Date()
        let snapshot = Snapshot()
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: now)
        let future = (1...7).compactMap { calendar.date(byAdding: .day, value: $0, to: midnight) }
        let dates = [now] + future
        completion(Timeline(entries: dates.map { BauEntry(date: $0, snapshot: snapshot) }, policy: .after(now.addingTimeInterval(1800))))
    }
}

private func destination(_ action: String, _ animal: String?) -> URL {
    var parts = URLComponents()
    parts.scheme = "baubook-widget"
    parts.host = "open"
    parts.path = "/" + action
    if let animal = animal { parts.queryItems = [URLQueryItem(name: "animal", value: animal)] }
    return parts.url!
}

private struct BauView: View {
    let entry: BauEntry
    let kind: Kind
    @Environment(\.widgetFamily) private var family
    var snapshot: Snapshot { entry.snapshot }
    var panel: Color { snapshot.color("panel", fallbackPanel) }
    var ink: Color { snapshot.color("panelInk", fallbackInk) }
    var active: Bool { snapshot.active(entry.date) }
    var route: String { active && kind != .quick ? kind.rawValue : "settings" }
    var limit: Int { family == .systemSmall ? 1 : family == .systemMedium ? 2 : 3 }

    var body: some View {
        let accent = snapshot.color("accent", fallbackAccent)
        let secondary = snapshot.color("secondaryPanel", fallbackSecondary)
        let secondaryInk = snapshot.color("secondaryInk", fallbackInk)
        let content = VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 6) {
                Text(snapshot.label(kind.rawValue, kind.title)).font(.system(size: 14, weight: .heavy)).lineLimit(2)
                Spacer(minLength: 0)
                Image("muffin_" + kind.rawValue).resizable().scaledToFit().frame(width: 44, height: 38).accessibilityLabel("Muffin")
            }
            RoundedRectangle(cornerRadius: 2).fill(accent).frame(width: 24, height: 3)
            if !active {
                Text(snapshot.label(snapshot.enabled || snapshot.raw["enabled"] == nil ? "refresh" : "locked", "BauBook Plus")).font(.caption)
            } else if kind == .quick {
                let keys = ["weight", "meal", "expense", "note"]
                ForEach(0..<2) { row in
                    HStack(spacing: 5) {
                        ForEach(0..<2) { col in
                            let key = keys[row * 2 + col]
                            let symbols = ["scalemass", "fork.knife", "eurosign", "note.text"]
                            Link(destination: destination(key, snapshot.selected)) {
                                HStack(spacing: 4) {
                                    Image(systemName: symbols[row * 2 + col]).accessibilityHidden(true)
                                    Text(snapshot.label(key, key)).lineLimit(2)
                                }
                                    .font(.system(size: 12, weight: .semibold))
                                    .multilineTextAlignment(.center)
                                    .frame(maxWidth: .infinity, minHeight: 26)
                                    .foregroundColor(snapshot.color("accentInk", .white))
                                    .padding(4)
                                    .background(LinearGradient(colors: [accent, accent.opacity(0.75)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(Color.white, lineWidth: 1.5))
                            }
                        }
                    }
                }
            } else {
                let section = snapshot.section(kind, date: entry.date)
                Text(section["summary"] as? String ?? snapshot.label("refresh", "BauBook")).font(.system(size: 12, weight: .semibold)).lineLimit(2).padding(.top, 1)
                if snapshot.details {
                    let rows = Array(((section["rows"] as? [[String: Any]]) ?? []).prefix(limit))
                    ForEach(rows.indices, id: \.self) { index in
                        let row = rows[index]
                        let item = HStack(spacing: 6) {
                            Circle().fill(accent).frame(width: 5, height: 5)
                            if let encoded = row["photo"] as? String, let data = Data(base64Encoded: encoded), let photo = UIImage(data: data) {
                                Image(uiImage: photo).resizable().scaledToFill().frame(width: 29, height: 29).clipShape(Circle())
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(row["title"] as? String ?? "").font(.system(size: 12, weight: .bold)).lineLimit(1)
                                Text(row["subtitle"] as? String ?? "").font(.system(size: 10.5)).opacity(0.7).lineLimit(2)
                            }
                            Spacer(minLength: 0)
                        }
                        .foregroundColor(secondaryInk)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(secondary)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                        if family == .systemSmall { item } else {
                            Link(destination: destination(kind.rawValue, row["id"] as? String)) { item }
                        }
                    }
                } else {
                    Text(snapshot.label("privacy", "Details hidden")).font(.caption2)
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundColor(ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(13)
        .widgetURL(destination(route, snapshot.selected))
        // Stile dell'app: pannello chiaro, bordo bianco e cucitura tratteggiata.
        let card = content
            .overlay(RoundedRectangle(cornerRadius: 26).stroke(Color.white, lineWidth: 2))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(accent.opacity(0.85), style: StrokeStyle(lineWidth: 1.4, dash: [4, 3]))
                    .padding(7)
            )
        if #available(iOSApplicationExtension 17.0, *) {
            card.containerBackground(for: .widget) { panel }
        } else {
            card.background(panel)
        }
    }
}

private protocol WidgetKind { static var kind: Kind { get } }
private enum DeadlineKind: WidgetKind { static let kind = Kind.deadlines }
private enum TherapyKind: WidgetKind { static let kind = Kind.therapy }
private enum AnimalsKind: WidgetKind { static let kind = Kind.animals }
private enum QuickKind: WidgetKind { static let kind = Kind.quick }

private struct BauWidget<K: WidgetKind>: Widget {
    init() {}
    private var kind: Kind { K.kind }
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "BauBook_" + kind.rawValue, provider: Provider()) { entry in
            BauView(entry: entry, kind: kind)
        }
        .configurationDisplayName(kind.title)
        .description(kind.title)
        .supportedFamilies(kind.families)
        .contentMarginsDisabled()
    }
}

@main
struct BauBookWidgetBundle: WidgetBundle {
    var body: some Widget {
        BauWidget<DeadlineKind>()
        BauWidget<TherapyKind>()
        BauWidget<AnimalsKind>()
        BauWidget<QuickKind>()
    }
}
