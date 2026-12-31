// Hallmark · Tamanina streak widget · existing Tamanina visual system
import SwiftUI
import WidgetKit

/// What the app last knew about the streak. Dates are yyyy-MM-dd.
struct StreakState: Decodable {
    let length: Int
    /// The last day the streak survives without new worship.
    let aliveUntil: String
    let days: [String]
    let excused: [String]

    static let empty = StreakState(length: 0, aliveUntil: "", days: [], excused: [])

    static func load() -> StreakState {
        guard let data = UserDefaults(suiteName: sharedGroup)?
            .string(forKey: "worship_widget_streak")?.data(using: .utf8),
            let state = try? JSONDecoder().decode(StreakState.self, from: data) else { return .empty }
        return state
    }

    static func preview(now: Date) -> StreakState {
        let days = (0..<30).compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: now) }.map(key)
        return StreakState(length: 30, aliveUntil: days[0], days: days, excused: [])
    }

    /// The app counts days by the phone's own Gregorian calendar.
    static func key(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}

private struct StreakEntry: TimelineEntry {
    let date: Date
    let state: StreakState
    let arabic: Bool

    var today: String { StreakState.key(date) }
    var done: Bool { state.days.contains(today) }
    var length: Int { today <= state.aliveUntil ? state.length : 0 }

    var unit: String {
        guard arabic else { return length == 1 ? "day" : "days" }
        if length == 2 { return "يومان" }
        switch length % 100 {
        case 3...10: return "أيام"
        case 11...: return "يومًا"
        default: return "يوم"
        }
    }

    var message: String {
        if done { return arabic ? "نورك مضيء اليوم" : "Your light is burning" }
        if length > 0 { return arabic ? "حافظ على نورك اليوم" : "Keep your light burning" }
        return arabic ? "ابدأ ثباتك اليوم" : "Start your streak today"
    }

    /// This week, from Saturday in Arabic and Sunday in English, as in the app.
    var week: [Date] {
        let calendar = Calendar(identifier: .gregorian)
        let first = arabic ? 7 : 1
        let back = (calendar.component(.weekday, from: date) - first + 7) % 7
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0 - back, to: date) }
    }
}

private struct StreakProvider: TimelineProvider {
    func placeholder(in context: Context) -> StreakEntry { preview() }

    func getSnapshot(in context: Context, completion: @escaping (StreakEntry) -> Void) {
        completion(context.isPreview ? preview() : entry(Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StreakEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        // The widget rolls over at midnight without the app.
        let midnights = (1...3).compactMap {
            calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: now))
        }
        let policy: TimelineReloadPolicy = midnights.last.map { .after($0) } ?? .atEnd
        completion(Timeline(entries: ([now] + midnights).map(entry), policy: policy))
    }

    private func entry(_ date: Date) -> StreakEntry {
        StreakEntry(date: date, state: .load(), arabic: Snapshot.load().arabic)
    }

    private func preview() -> StreakEntry {
        let now = Date()
        return StreakEntry(date: now, state: .preview(now: now), arabic: Snapshot.load().arabic)
    }
}

/// The same flame the app draws, in a unit square.
private struct FlameShape: Shape {
    func path(in rect: CGRect) -> Path {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }
        var path = Path()
        path.move(to: at(0.56, 0))
        path.addCurve(to: at(1, 0.66), control1: at(0.6, 0.22), control2: at(1, 0.36))
        path.addCurve(to: at(0.5, 1), control1: at(1, 0.86), control2: at(0.78, 1))
        path.addCurve(to: at(0, 0.64), control1: at(0.22, 1), control2: at(0, 0.86))
        path.addCurve(to: at(0.2, 0.28), control1: at(0, 0.48), control2: at(0.1, 0.38))
        path.addCurve(to: at(0.34, 0.45), control1: at(0.22, 0.38), control2: at(0.27, 0.43))
        path.addCurve(to: at(0.56, 0), control1: at(0.32, 0.28), control2: at(0.4, 0.1))
        path.closeSubpath()
        return path
    }
}

private struct ArchShape: Shape {
    func path(in rect: CGRect) -> Path {
        let spring = rect.minY + rect.height * 0.44
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: spring))
        path.addCurve(
            to: CGPoint(x: rect.midX, y: rect.minY),
            control1: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.2),
            control2: CGPoint(x: rect.minX + rect.width * 0.34, y: rect.minY + rect.height * 0.12)
        )
        path.addCurve(
            to: CGPoint(x: rect.maxX, y: spring),
            control1: CGPoint(x: rect.maxX - rect.width * 0.34, y: rect.minY + rect.height * 0.12),
            control2: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.2)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct StreakNiche: View {
    let lit: Bool
    let width: CGFloat

    var body: some View {
        ZStack(alignment: .bottom) {
            ArchShape().stroke(lit ? WidgetStyle.gold : WidgetStyle.secondary, lineWidth: 1.4)
            ArchShape().stroke((lit ? WidgetStyle.gold : WidgetStyle.secondary).opacity(0.4), lineWidth: 0.8)
                .padding(width * 0.055)
            ZStack(alignment: .bottom) {
                FlameShape().fill(
                    lit
                        ? LinearGradient(
                            colors: [Color(red: 1, green: 0.84, blue: 0.57), WidgetStyle.gold,
                                     Color(red: 0.88, green: 0.54, blue: 0.24)],
                            startPoint: .top, endPoint: .bottom)
                        : LinearGradient(colors: [WidgetStyle.secondary.opacity(0.7), WidgetStyle.secondary.opacity(0.3)],
                                         startPoint: .top, endPoint: .bottom)
                )
                FlameShape().fill(Color(red: 1, green: 0.95, blue: 0.8).opacity(lit ? 0.92 : 0.2))
                    .frame(width: width * 0.21, height: width * 0.29)
                    .padding(.bottom, width * 0.025)
            }
            .frame(width: width * 0.46, height: width * 0.62)
            .padding(.bottom, width * 0.16)
            .worshipAccent()
        }
        .frame(width: width, height: width * 1.18)
        .accessibilityHidden(true)
    }
}

private struct StreakCard: View {
    @Environment(\.widgetFamily) private var family
    let entry: StreakEntry

    var body: some View {
        content
            .foregroundStyle(WidgetStyle.ink)
            .environment(\.layoutDirection, entry.arabic ? .rightToLeft : .leftToRight)
            .widgetURL(URL(string: "tamanina://open/streak"))
            .widgetSurface(plain: family.isAccessory)
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .systemMedium:
            HStack(spacing: 16) {
                StreakNiche(lit: entry.done, width: 74)
                VStack(spacing: 4) {
                    count(size: 34)
                    message
                    week.padding(.top, 6)
                }
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .systemSmall:
            VStack(spacing: 3) {
                StreakNiche(lit: entry.done, width: 54).padding(.bottom, 3)
                count(size: 29)
                message
            }
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        default:
            VStack(spacing: 0) {
                FlameShape().fill().frame(width: 14, height: 18).worshipAccent()
                Text(verbatim: String(entry.length))
                    .font(.system(size: 19, weight: .bold).monospacedDigit())
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(entry.length) \(entry.unit)")
        }
    }

    private func count(size: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(verbatim: String(entry.length))
                .font(.system(size: size, weight: .bold).monospacedDigit())
                .foregroundStyle(WidgetStyle.gold)
                .worshipAccent()
            Text(entry.unit).font(.system(size: 15, weight: .semibold))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .combine)
    }

    private var message: some View {
        Text(entry.message)
            .font(.system(size: 12))
            .foregroundStyle(WidgetStyle.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    private var week: some View {
        HStack(spacing: 0) {
            ForEach(entry.week, id: \.self) { day in
                let key = StreakState.key(day)
                VStack(spacing: 3) {
                    Text(name(of: day))
                        .font(.system(size: 9, weight: key == entry.today ? .bold : .medium))
                        .foregroundStyle(key == entry.today ? WidgetStyle.ink : WidgetStyle.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    mark(key)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(name(of: day))
                .accessibilityAddTraits(entry.state.days.contains(key) ? .isSelected : [])
            }
        }
    }

    @ViewBuilder private func mark(_ key: String) -> some View {
        if entry.state.days.contains(key) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 18))
                .foregroundStyle(WidgetStyle.gold)
                .worshipAccent()
        } else if key == entry.today {
            Circle().stroke(WidgetStyle.gold, lineWidth: 1.4).frame(width: 17, height: 17)
        } else {
            Circle().fill(WidgetStyle.secondary.opacity(0.18)).frame(width: 18, height: 18)
                .overlay {
                    if entry.state.excused.contains(key) {
                        Capsule().fill(WidgetStyle.secondary).frame(width: 7, height: 1.6)
                    }
                }
        }
    }

    private func name(of day: Date) -> String {
        guard entry.arabic else { return day.formatted(.dateTime.weekday(.abbreviated).locale(Locale(identifier: "en"))) }
        let names = ["أحد", "إثنين", "ثلاثاء", "أربعاء", "خميس", "جمعة", "سبت"]
        return names[Calendar(identifier: .gregorian).component(.weekday, from: day) - 1]
    }
}

struct StreakWidget: Widget {
    private var families: [WidgetFamily] {
        guard #available(iOS 16.0, iOSApplicationExtension 16.0, *) else { return [.systemSmall, .systemMedium] }
        return [.systemSmall, .systemMedium, .accessoryCircular]
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TamaninaStreak", provider: StreakProvider()) { StreakCard(entry: $0) }
            .configurationDisplayName(Text(verbatim: Snapshot.load().arabic ? "ثباتي" : "My streak"))
            .supportedFamilies(families)
            .useCustomMargins()
    }
}
