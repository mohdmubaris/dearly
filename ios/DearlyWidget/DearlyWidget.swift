import SwiftUI
import WidgetKit

nonisolated struct Snapshot {
  var names = ""
  var days = ""
  var daysLabel = ""
  var since = ""
  var nextTitle = ""
  var nextWhen = ""
  var nextDate = ""
  var note = ""
  var noteFrom = ""
  var mood = ""
  var accent = ""
  var accent2 = ""

  static let appGroup = "group.app.dearly.dearly"
  static let fallback = "Open Dearly to get started"

  static let placeholder = Snapshot(
    names: "Sam & Alex",
    days: "412",
    daysLabel: "days together",
    since: "Since 14 Feb 2025",
    nextTitle: "Our anniversary",
    nextWhen: "in 12 days",
    nextDate: "14 Feb 2027",
    note: "Dinner at ours tonight. I am cooking.",
    noteFrom: "From Alex",
    mood: "Happy",
    accent: "#E8365D",
    accent2: "#FF8F70")

  static func load() -> Snapshot {
    let defaults = UserDefaults(suiteName: appGroup)
    func text(_ key: String) -> String {
      (defaults?.string(forKey: key) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
    return Snapshot(
      names: text("names"),
      days: text("days"),
      daysLabel: text("days_label"),
      since: text("since"),
      nextTitle: text("next_title"),
      nextWhen: text("next_when"),
      nextDate: text("next_date"),
      note: text("note"),
      noteFrom: text("note_from"),
      mood: text("mood"),
      accent: text("accent"),
      accent2: text("accent2"))
  }

  static func link(_ path: String) -> URL {
    URL(string: "dearly://\(path)?homeWidget")!
  }

  private static func color(_ hex: String) -> Color? {
    guard hex.count == 7, hex.hasPrefix("#"), let value = Int(hex.dropFirst(), radix: 16) else {
      return nil
    }
    return Color(
      red: Double((value >> 16) & 0xFF) / 255,
      green: Double((value >> 8) & 0xFF) / 255,
      blue: Double(value & 0xFF) / 255)
  }

  var primary: Color {
    Snapshot.color(accent) ?? Color(red: 232.0 / 255, green: 54.0 / 255, blue: 93.0 / 255)
  }

  var secondary: Color {
    if let parsed = Snapshot.color(accent2) {
      return parsed
    }
    return accent.isEmpty ? Color(red: 1.0, green: 143.0 / 255, blue: 112.0 / 255) : primary
  }

  var started: Bool { !names.isEmpty }

  var title: String { names.isEmpty ? "Dearly" : names }

  var togetherMessage: String { daysLabel.isEmpty ? Snapshot.fallback : daysLabel }

  var togetherLine: String {
    if days.isEmpty {
      return togetherMessage
    }
    return daysLabel.isEmpty ? days : "\(days) \(daysLabel)"
  }

  var nextMessage: String {
    started ? "Add a special day in Dearly to see it here" : Snapshot.fallback
  }

  var nextLine: String {
    if nextTitle.isEmpty {
      return "No special day yet"
    }
    return nextWhen.isEmpty ? nextTitle : "\(nextTitle) \(nextWhen)"
  }

  var noteMessage: String {
    started ? "Pin a note in Dearly to see it here" : Snapshot.fallback
  }
}

nonisolated struct DearlyEntry: TimelineEntry {
  let date: Date
  let snapshot: Snapshot
}

nonisolated struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> DearlyEntry {
    DearlyEntry(date: Date(), snapshot: Snapshot.placeholder)
  }

  func getSnapshot(in context: Context, completion: @escaping (DearlyEntry) -> Void) {
    let snapshot = context.isPreview ? Snapshot.placeholder : Snapshot.load()
    completion(DearlyEntry(date: Date(), snapshot: snapshot))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<DearlyEntry>) -> Void) {
    let now = Date()
    let entry = DearlyEntry(date: now, snapshot: Snapshot.load())
    let tomorrow = Calendar.current.startOfDay(for: now.addingTimeInterval(86_400)).addingTimeInterval(60)
    completion(Timeline(entries: [entry], policy: .after(tomorrow)))
  }
}

struct WidgetCaption: View {
  let text: String
  let color: Color

  var body: some View {
    Label(text, systemImage: "heart.fill")
      .font(.system(size: 11, weight: .heavy))
      .foregroundStyle(color)
      .lineLimit(1)
  }
}

struct WidgetMessage: View {
  let text: String

  var body: some View {
    Text(text)
      .font(.system(size: 14, weight: .medium))
      .foregroundStyle(.secondary)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

struct TogetherView: View {
  @Environment(\.widgetFamily) private var family
  let entry: DearlyEntry

  private var lockScreen: Bool {
    #if os(iOS)
      return family == .accessoryCircular || family == .accessoryRectangular || family == .accessoryInline
    #else
      return false
    #endif
  }

  var body: some View {
    let s = entry.snapshot
    content(s)
      .widgetURL(Snapshot.link("home"))
      .containerBackground(for: .widget) {
        if lockScreen {
          Color.clear
        } else {
          LinearGradient(colors: [s.primary, s.secondary], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
      }
  }

  @ViewBuilder private func content(_ s: Snapshot) -> some View {
    #if os(iOS)
      switch family {
      case .accessoryCircular: circular(s)
      case .accessoryRectangular: rectangular(s)
      case .accessoryInline: Label(s.togetherLine, systemImage: "heart.fill")
      default: home(s)
      }
    #else
      home(s)
    #endif
  }

  private func home(_ s: Snapshot) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 6) {
        Text(s.title)
          .font(.system(size: 13, weight: .semibold))
          .lineLimit(1)
        Spacer(minLength: 0)
        Image(systemName: "heart.fill")
          .font(.system(size: 13, weight: .semibold))
      }
      Spacer(minLength: 4)
      if s.days.isEmpty {
        Text(s.togetherMessage)
          .font(.system(size: 15, weight: .semibold))
          .lineLimit(3)
      } else if family == .systemMedium {
        HStack(alignment: .lastTextBaseline, spacing: 10) {
          count(s, size: 56)
          VStack(alignment: .leading, spacing: 1) {
            details(s)
          }
          Spacer(minLength: 0)
        }
      } else {
        count(s, size: 46)
        details(s)
      }
    }
    .foregroundStyle(.white)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  private func count(_ s: Snapshot, size: CGFloat) -> some View {
    Text(s.days)
      .font(.system(size: size, weight: .regular, design: .serif))
      .lineLimit(1)
      .minimumScaleFactor(0.5)
  }

  @ViewBuilder private func details(_ s: Snapshot) -> some View {
    Text(s.daysLabel)
      .font(.system(size: 13, weight: .semibold))
      .lineLimit(1)
    if !s.since.isEmpty {
      Text(s.since)
        .font(.system(size: 11, weight: .medium))
        .opacity(0.85)
        .lineLimit(1)
    }
  }

  #if os(iOS)
    private func circular(_ s: Snapshot) -> some View {
      ZStack {
        AccessoryWidgetBackground()
        if s.days.isEmpty {
          Image(systemName: "heart.fill")
            .font(.system(size: 22, weight: .semibold))
        } else {
          VStack(spacing: 0) {
            Image(systemName: "heart.fill")
              .font(.system(size: 9, weight: .bold))
            Text(s.days)
              .font(.system(size: 17, weight: .bold, design: .rounded))
              .lineLimit(1)
              .minimumScaleFactor(0.5)
              .widgetAccentable()
          }
          .padding(.horizontal, 6)
        }
      }
    }

    private func rectangular(_ s: Snapshot) -> some View {
      VStack(alignment: .leading, spacing: 1) {
        Label(s.title, systemImage: "heart.fill")
          .font(.system(size: 13, weight: .semibold))
          .lineLimit(1)
        Text(s.togetherLine)
          .font(.system(size: 15, weight: .bold))
          .lineLimit(1)
          .minimumScaleFactor(0.7)
          .widgetAccentable()
        if !s.days.isEmpty && !s.since.isEmpty {
          Text(s.since)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  #endif
}

struct NextDayView: View {
  @Environment(\.widgetFamily) private var family
  let entry: DearlyEntry

  private var lockScreen: Bool {
    #if os(iOS)
      return family == .accessoryRectangular || family == .accessoryInline
    #else
      return false
    #endif
  }

  var body: some View {
    content(entry.snapshot)
      .widgetURL(Snapshot.link("days"))
      .containerBackground(for: .widget) {
        if lockScreen {
          Color.clear
        } else {
          Rectangle().fill(.background)
        }
      }
  }

  @ViewBuilder private func content(_ s: Snapshot) -> some View {
    #if os(iOS)
      switch family {
      case .accessoryRectangular: rectangular(s)
      case .accessoryInline: Label(s.nextLine, systemImage: "calendar")
      default: home(s)
      }
    #else
      home(s)
    #endif
  }

  private func home(_ s: Snapshot) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      WidgetCaption(text: "NEXT UP", color: s.primary)
      if s.nextTitle.isEmpty {
        WidgetMessage(text: s.nextMessage)
      } else if family == .systemMedium {
        HStack(alignment: .center, spacing: 12) {
          VStack(alignment: .leading, spacing: 2) {
            Text(s.nextTitle)
              .font(.system(size: 18, weight: .bold))
              .lineLimit(2)
            if !s.nextDate.isEmpty {
              Text(s.nextDate)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
          }
          Spacer(minLength: 0)
          countdown(s, size: 32)
        }
        .frame(maxHeight: .infinity)
      } else {
        Text(s.nextTitle)
          .font(.system(size: 16, weight: .bold))
          .lineLimit(2)
          .padding(.top, 4)
        Spacer(minLength: 2)
        countdown(s, size: 28)
        if !s.nextDate.isEmpty {
          Text(s.nextDate)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  private func countdown(_ s: Snapshot, size: CGFloat) -> some View {
    Text(s.nextWhen)
      .font(.system(size: size, weight: .regular, design: .serif))
      .foregroundStyle(s.primary)
      .lineLimit(1)
      .minimumScaleFactor(0.5)
  }

  #if os(iOS)
    private func rectangular(_ s: Snapshot) -> some View {
      VStack(alignment: .leading, spacing: 1) {
        Label(s.nextTitle.isEmpty ? "Next up" : s.nextTitle, systemImage: "calendar")
          .font(.system(size: 13, weight: .semibold))
          .lineLimit(1)
        Text(s.nextTitle.isEmpty ? "No special day yet" : s.nextWhen)
          .font(.system(size: 15, weight: .bold))
          .lineLimit(1)
          .minimumScaleFactor(0.7)
          .widgetAccentable()
        if !s.nextTitle.isEmpty && !s.nextDate.isEmpty {
          Text(s.nextDate)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  #endif
}

struct NoteView: View {
  @Environment(\.widgetFamily) private var family
  let entry: DearlyEntry

  var body: some View {
    let s = entry.snapshot
    let wide = family == .systemMedium
    VStack(alignment: .leading, spacing: 2) {
      WidgetCaption(text: "LOVE NOTE", color: s.primary)
      if s.note.isEmpty {
        WidgetMessage(text: s.noteMessage)
      } else {
        Text(s.note)
          .font(.system(size: wide ? 16 : 14, weight: .medium))
          .lineLimit(wide ? 3 : 4)
          .padding(.top, 4)
          .privacySensitive()
        Spacer(minLength: 2)
        if !s.noteFrom.isEmpty {
          Text(s.noteFrom)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(s.primary)
            .lineLimit(1)
        }
        if !s.mood.isEmpty {
          Text(s.mood)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .widgetURL(Snapshot.link("notes"))
    .containerBackground(for: .widget) {
      Rectangle().fill(.background)
    }
  }
}

struct DearlyTogetherWidget: Widget {
  let kind = "DearlyTogether"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: Provider()) { entry in
      TogetherView(entry: entry)
    }
    .configurationDisplayName("Together")
    .description("Your days together, with both your names.")
    .supportedFamilies(Self.families)
  }

  private static var families: [WidgetFamily] {
    #if os(iOS)
      return [.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline]
    #else
      return [.systemSmall, .systemMedium]
    #endif
  }
}

struct DearlyNextDayWidget: Widget {
  let kind = "DearlyNextDay"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: Provider()) { entry in
      NextDayView(entry: entry)
    }
    .configurationDisplayName("Next day")
    .description("Your next special day and how long until it.")
    .supportedFamilies(Self.families)
  }

  private static var families: [WidgetFamily] {
    #if os(iOS)
      return [.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline]
    #else
      return [.systemSmall, .systemMedium]
    #endif
  }
}

struct DearlyNoteWidget: Widget {
  let kind = "DearlyNote"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: Provider()) { entry in
      NoteView(entry: entry)
    }
    .configurationDisplayName("Love note")
    .description("Your pinned note, who it is from and how your partner feels.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

@main
struct DearlyWidgetBundle: WidgetBundle {
  var body: some Widget {
    DearlyTogetherWidget()
    DearlyNextDayWidget()
    DearlyNoteWidget()
  }
}
