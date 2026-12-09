import AppIntents
import SwiftUI
import WidgetKit

#if canImport(UIKit)
  import UIKit
#elseif canImport(AppKit)
  import AppKit
#endif

nonisolated struct RGB: Sendable {
  let r: Double
  let g: Double
  let b: Double

  init(_ hex: Int) {
    r = Double((hex >> 16) & 0xFF) / 255
    g = Double((hex >> 8) & 0xFF) / 255
    b = Double(hex & 0xFF) / 255
  }

  init(r: Double, g: Double, b: Double) {
    self.r = r
    self.g = g
    self.b = b
  }

  static func parse(_ hex: String) -> RGB? {
    guard hex.count == 7, hex.hasPrefix("#"), let value = Int(hex.dropFirst(), radix: 16) else {
      return nil
    }
    return RGB(value)
  }

  func mix(_ other: RGB, _ t: Double) -> RGB {
    RGB(r: r + (other.r - r) * t, g: g + (other.g - g) * t, b: b + (other.b - b) * t)
  }

  var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: 1) }
}

nonisolated enum Palette {
  static let wineTop = RGB(0x2E1724).color
  static let wineBottom = RGB(0x130A10).color
  static let text = RGB(0xFFF4F7).color
  static let muted = RGB(0xC3AEB9).color
  static let purpleStart = RGB(0x7357EE).color
  static let purpleEnd = RGB(0x5A3EDC).color
  static let rose = RGB(0xE8365D)
  static let coral = RGB(0xFF8F70)
  static let white = RGB(0xFFFFFF)
}

nonisolated struct Snapshot: Sendable {
  var values: [String: String]

  static let appGroup = "group.app.dearly.dearly"
  static let fallback = "Open Ourly to get started"

  static let keys = [
    "ready", "names", "partner", "days", "days_label", "since", "days_progress", "days_goal",
    "next_title", "next_when", "next_date", "next_days", "note", "note_from",
    "mood", "mood_id", "mood_line", "mood_when", "mood_color",
    "love_hint", "love_ready", "love_status", "love_note",
    "question", "question_state", "question_status",
    "chat_unread", "chat_from", "chat_last", "chat_when",
    "listen_title", "listen_artist", "listen_state",
    "memory_caption", "memory_title", "memory_when", "memory_photo",
    "accent", "accent2",
  ]

  static let placeholder = Snapshot(values: [
    "ready": "1",
    "names": "Sam & Maya",
    "partner": "Maya",
    "days": "1,412",
    "days_label": "days together",
    "since": "Since 14 February 2023",
    "days_progress": "80",
    "days_goal": "72 days to 4 years",
    "next_title": "Picnic by the lake",
    "next_when": "In 12 days",
    "next_date": "17 December 2026",
    "next_days": "12",
    "note": "Counting down to Saturday. Bring the blanket.",
    "note_from": "From Maya",
    "mood": "Missing you",
    "mood_id": "missing",
    "mood_line": "Maya, missing you",
    "mood_when": "Today, 09:12",
    "mood_color": "#B48CF0",
    "love_hint": "Tap to send Maya a little love",
    "love_ready": "1",
    "question": "What small thing made you smile this week?",
    "question_state": "Maya answered. Yours unlocks it.",
    "question_status": "partner",
    "chat_unread": "2",
    "chat_from": "Maya",
    "chat_last": "Home by seven. Shall we cook together tonight?",
    "chat_when": "Today, 17:42",
    "listen_title": "Golden Hour",
    "listen_artist": "JVKE",
    "listen_state": "Listening together now",
    "memory_caption": "On this day",
    "memory_title": "First trip to the coast",
    "memory_when": "2 years ago today",
    "accent": "#E8365D",
    "accent2": "#FF8F70",
  ])

  static func load() -> Snapshot {
    guard let defaults = UserDefaults(suiteName: appGroup) else {
      return Snapshot(values: [:])
    }
    var values: [String: String] = [:]
    for key in keys {
      values[key] = (defaults.string(forKey: key) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
    return Snapshot(values: values)
  }

  static func link(_ path: String) -> URL {
    URL(string: "dearly://\(path)?homeWidget")!
  }

  subscript(_ key: String) -> String { values[key] ?? "" }

  var accentRGB: RGB { RGB.parse(self["accent"]) ?? Palette.rose }

  var primary: Color { accentRGB.color }

  var secondary: Color {
    if let parsed = RGB.parse(self["accent2"]) {
      return parsed.color
    }
    return self["accent"].isEmpty ? Palette.coral.color : primary
  }

  var soft: Color { accentRGB.mix(Palette.white, 0.35).color }

  var started: Bool {
    let ready = self["ready"]
    return ready.isEmpty ? !self["names"].isEmpty : ready == "1"
  }

  var title: String { self["names"].isEmpty ? "Ourly" : self["names"] }

  func empty(_ message: String) -> String { started ? message : Snapshot.fallback }

  var progress: Double? {
    guard let value = Double(self["days_progress"]) else { return nil }
    return min(max(value / 100, 0), 1)
  }

  var togetherMessage: String { self["days_label"].isEmpty ? Snapshot.fallback : self["days_label"] }

  var togetherLine: String {
    let days = self["days"]
    if days.isEmpty {
      return togetherMessage
    }
    return self["days_label"].isEmpty ? days : "\(days) \(self["days_label"])"
  }

  var nextLine: String {
    let title = self["next_title"]
    if title.isEmpty {
      return "No special day yet"
    }
    let when = self["next_when"]
    return when.isEmpty ? title : "\(title), \(when.lowercased())"
  }

  var nextCount: (value: String, unit: String) {
    guard let days = Int(self["next_days"]), !self["next_title"].isEmpty else { return ("", "") }
    if days <= 0 {
      return ("Today", "")
    }
    return ("\(days)", days == 1 ? "day" : "days")
  }

  var moodRGB: RGB { RGB.parse(self["mood_color"]) ?? MoodFace.base(self["mood_id"]) }

  var unread: Int { Int(self["chat_unread"]) ?? 0 }

  var unreadLine: String {
    let count = unread
    if count == 0 {
      return "No new messages"
    }
    let from = self["chat_from"]
    let noun = count == 1 ? "new message" : "new messages"
    return from.isEmpty ? "\(count) \(noun)" : "\(count) \(noun) from \(from)"
  }

  var loveReady: Bool { started && self["love_ready"] == "1" }

  var loveLine: String {
    let status = self["love_status"]
    let note = self["love_note"]
    if !status.isEmpty {
      return note.isEmpty ? status : "\(status) · \(note)"
    }
    let hint = self["love_hint"]
    return hint.isEmpty ? Snapshot.fallback : hint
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

nonisolated enum MemoryPhoto {
  static func load(_ path: String) -> Image? {
    guard !path.isEmpty else { return nil }
    var candidates = [path]
    if let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Snapshot.appGroup) {
      candidates.append(container.appendingPathComponent("home_widget/memory_photo.png").path)
    }
    for candidate in candidates where FileManager.default.fileExists(atPath: candidate) {
      #if canImport(UIKit)
        if let image = UIImage(contentsOfFile: candidate) {
          return Image(uiImage: image)
        }
      #elseif canImport(AppKit)
        if let image = NSImage(contentsOfFile: candidate) {
          return Image(nsImage: image)
        }
      #endif
    }
    return nil
  }
}

#if os(iOS)
  nonisolated enum LoveQueue {
    static let status = ["heart": "Heart sent", "hug": "Hug sent", "kiss": "Kiss sent", "thinking": "Thought sent"]

    static func add(_ kind: String) {
      guard let label = status[kind], let defaults = UserDefaults(suiteName: Snapshot.appGroup) else {
        return
      }
      var queue: [[String: String]] = []
      if let raw = defaults.string(forKey: "pending_pings"),
        let data = raw.data(using: .utf8),
        let decoded = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]]
      {
        queue = decoded.compactMap { entry -> [String: String]? in
          guard let type = entry["type"] as? String else { return nil }
          return ["type": type, "at": entry["at"] as? String ?? ""]
        }
      }
      let formatter = ISO8601DateFormatter()
      formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
      queue.append(["type": kind, "at": formatter.string(from: Date())])
      if let data = try? JSONSerialization.data(withJSONObject: queue),
        let text = String(data: data, encoding: .utf8)
      {
        defaults.set(text, forKey: "pending_pings")
      }
      let partner = (defaults.string(forKey: "partner") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
      defaults.set(label, forKey: "love_status")
      defaults.set(
        partner.isEmpty ? "Sends when Ourly next syncs" : "\(partner) gets it when Ourly next syncs",
        forKey: "love_note")
    }
  }

  nonisolated struct SendLoveIntent: AppIntent {
    static let title: LocalizedStringResource = "Send love"

    @Parameter(title: "Kind")
    var kind: String

    init() {}

    init(kind: String) {
      self.kind = kind
    }

    func perform() async throws -> some IntentResult {
      LoveQueue.add(kind)
      return .result()
    }
  }
#endif

struct MoodFace: View {
  let mood: String
  var plain = false

  var body: some View {
    let mood = self.mood
    let plain = self.plain
    Canvas { context, size in
      MoodFace.draw(in: &context, size: size, mood: mood, plain: plain)
    }
    .aspectRatio(1, contentMode: .fit)
  }

  nonisolated static func base(_ mood: String) -> RGB {
    switch mood {
    case "loved": return RGB(0xFF6FB8)
    case "happy": return RGB(0xFFC93C)
    case "calm": return RGB(0x4FCB8E)
    case "excited": return RGB(0xFF9045)
    case "missing": return RGB(0xB48CF0)
    case "tired": return RGB(0x8A90E0)
    case "stressed": return RGB(0xF2605C)
    default: return RGB(0x55AAF2)
    }
  }

  nonisolated static func draw(in context: inout GraphicsContext, size: CGSize, mood: String, plain: Bool) {
    let r = min(size.width, size.height) / 2
    let cx = size.width / 2
    let cy = size.height / 2
    let base = MoodFace.base(mood)
    let ink: Color = plain ? .white : base.mix(RGB(0x1A1426), 0.78).color

    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
      CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h)
    }

    func arc(_ rect: CGRect, _ start: Double, _ sweep: Double, closed: Bool = false) -> Path {
      var unit = Path()
      if closed {
        unit.move(to: .zero)
      }
      unit.addArc(
        center: .zero, radius: 1, startAngle: .degrees(start), endAngle: .degrees(start + sweep), clockwise: false)
      if closed {
        unit.closeSubpath()
      }
      let transform = CGAffineTransform(translationX: rect.midX, y: rect.midY)
        .scaledBy(x: rect.width / 2, y: rect.height / 2)
      return unit.applying(transform)
    }

    if plain {
      context.fill(Path(ellipseIn: box(cx, cy, r * 1.8, r * 1.8)), with: .color(.white.opacity(0.22)))
    } else {
      context.drawLayer { layer in
        layer.addFilter(.blur(radius: r * 0.26))
        layer.fill(
          Path(ellipseIn: box(cx, cy + r * 0.12, r * 1.72, r * 1.72)), with: .color(base.color.opacity(0.45)))
      }
      let bodyRadius = r * 0.9
      let gradient = Gradient(stops: [
        Gradient.Stop(color: base.mix(RGB(0x000000), 0.16).color, location: 0),
        Gradient.Stop(color: base.color, location: 0.36),
        Gradient.Stop(color: base.mix(Palette.white, 0.5).color, location: 0.78),
        Gradient.Stop(color: base.mix(Palette.white, 0.72).color, location: 1),
      ])
      context.fill(
        Path(ellipseIn: box(cx, cy, bodyRadius * 2, bodyRadius * 2)),
        with: .radialGradient(
          gradient, center: CGPoint(x: cx, y: cy + 0.42 * bodyRadius), startRadius: 0, endRadius: 0.98 * bodyRadius))
      context.drawLayer { layer in
        layer.addFilter(.blur(radius: r * 0.14))
        layer.fill(
          Path(ellipseIn: box(cx - r * 0.28, cy - r * 0.48, r * 0.72, r * 0.38)), with: .color(.white.opacity(0.55)))
      }
      context.drawLayer { layer in
        layer.addFilter(.blur(radius: r * 0.08))
        layer.stroke(
          arc(box(cx, cy, r * 1.52, r * 1.52), 39.6, 100.8),
          with: .color(.white.opacity(0.62)),
          style: StrokeStyle(lineWidth: r * 0.12, lineCap: .round))
      }
    }

    let lx = cx - r * 0.32
    let rx = cx + r * 0.32
    let ey = cy - r * 0.18
    let mx = cx
    let my = cy + r * 0.22

    func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
      Path(ellipseIn: box(x, y, r * w * 2, r * h * 2))
    }

    func dome(_ x: CGFloat) -> Path {
      arc(box(x, ey + r * 0.05, r * 0.32, r * 0.3), 180, 180, closed: true)
    }

    func sleepy(_ x: CGFloat) -> Path {
      arc(box(x, ey - r * 0.04, r * 0.3, r * 0.22), 8.6, 162.8)
    }

    func smile(_ width: CGFloat, _ depth: CGFloat) -> Path {
      arc(box(mx, my - r * 0.1, r * width, r * depth), 20.05, 139.9)
    }

    func frown(_ width: CGFloat) -> Path {
      arc(box(mx, my + r * 0.12, r * width, r * 0.3), 205.8, 128.4)
    }

    func segment(_ a: CGPoint, _ b: CGPoint) -> Path {
      var path = Path()
      path.move(to: a)
      path.addLine(to: b)
      return path
    }

    func heart(_ x: CGFloat) -> Path {
      let s = r * 0.2
      var path = Path()
      path.move(to: CGPoint(x: x, y: ey + s * 0.9))
      path.addCurve(
        to: CGPoint(x: x, y: ey - s * 0.4),
        control1: CGPoint(x: x - s * 1.4, y: ey - s * 0.1),
        control2: CGPoint(x: x - s * 0.7, y: ey - s * 1.2))
      path.addCurve(
        to: CGPoint(x: x, y: ey + s * 0.9),
        control1: CGPoint(x: x + s * 0.7, y: ey - s * 1.2),
        control2: CGPoint(x: x + s * 1.4, y: ey - s * 0.1))
      path.closeSubpath()
      return path
    }

    func brows(_ worried: Bool) -> [Path] {
      let dy = -r * 0.36
      let tilt = worried ? r * 0.08 : -r * 0.08
      return [
        segment(CGPoint(x: lx - r * 0.13, y: ey + dy + tilt), CGPoint(x: lx + r * 0.12, y: ey + dy - tilt)),
        segment(CGPoint(x: rx - r * 0.12, y: ey + dy - tilt), CGPoint(x: rx + r * 0.13, y: ey + dy + tilt)),
      ]
    }

    func sparkle(_ x: CGFloat) -> Path {
      Path(ellipseIn: box(x - r * 0.04, ey - r * 0.08, r * 0.1, r * 0.1))
    }

    var fills: [Path] = []
    var lines: [Path] = []
    var extras: [(Path, Color)] = []

    switch mood {
    case "loved":
      fills += [heart(lx), heart(rx)]
      lines.append(smile(0.5, 0.36))
    case "happy":
      fills += [dome(lx), dome(rx)]
      lines.append(smile(0.62, 0.5))
    case "calm":
      lines += [sleepy(lx), sleepy(rx), smile(0.36, 0.26)]
    case "excited":
      fills += [
        oval(lx, ey, 0.15, 0.2), oval(rx, ey, 0.15, 0.2),
        arc(box(mx, my - r * 0.06, r * 0.56, r * 0.46), 0, 180, closed: true),
      ]
      if !plain {
        extras.append((sparkle(lx), Color.white))
        extras.append((sparkle(rx), Color.white))
      }
    case "missing":
      fills += [oval(lx, ey, 0.13, 0.18), oval(rx, ey, 0.13, 0.18)]
      lines += brows(true)
      lines.append(frown(0.3))
      if !plain {
        extras.append((Path(ellipseIn: box(rx + r * 0.1, ey + r * 0.3, r * 0.12, r * 0.18)), RGB(0x8FD3FF).color))
      }
    case "tired":
      lines += [
        segment(CGPoint(x: lx - r * 0.13, y: ey), CGPoint(x: lx + r * 0.13, y: ey)),
        segment(CGPoint(x: rx - r * 0.13, y: ey), CGPoint(x: rx + r * 0.13, y: ey)),
      ]
      fills.append(Path(ellipseIn: box(mx, my - r * 0.02, r * 0.18, r * 0.22)))
    case "stressed":
      fills += [oval(lx, ey, 0.12, 0.17), oval(rx, ey, 0.12, 0.17)]
      lines += brows(false)
      var wave = Path()
      wave.move(to: CGPoint(x: mx - r * 0.3, y: my))
      for i in 0..<4 {
        let x = mx - r * 0.3 + r * 0.15 * CGFloat(i + 1)
        wave.addLine(to: CGPoint(x: x, y: my + (i % 2 == 0 ? -r * 0.07 : r * 0.07)))
      }
      lines.append(wave)
    default:
      fills += [oval(lx, ey, 0.13, 0.18), oval(rx, ey, 0.13, 0.18)]
      lines.append(frown(0.42))
    }

    let stroke = StrokeStyle(lineWidth: r * 0.1, lineCap: .round, lineJoin: .round)
    for path in fills {
      context.fill(path, with: .color(ink))
    }
    for path in lines {
      context.stroke(path, with: .color(ink), style: stroke)
    }
    for (path, color) in extras {
      context.fill(path, with: .color(color))
    }
  }
}

extension WidgetFamily {
  var isAccessory: Bool {
    #if os(iOS)
      switch self {
      case .accessoryCircular, .accessoryRectangular, .accessoryInline: return true
      default: return false
      }
    #else
      return false
    #endif
  }
}

struct WineBackground: View {
  let glow: Color

  var body: some View {
    ZStack {
      LinearGradient(colors: [Palette.wineTop, Palette.wineBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
      RadialGradient(
        colors: [glow.opacity(0.5), glow.opacity(0)],
        center: UnitPoint(x: 0.92, y: 0),
        startRadius: 0,
        endRadius: 190)
    }
  }
}

struct PurpleBackground: View {
  var body: some View {
    ZStack {
      LinearGradient(
        colors: [Palette.purpleStart, Palette.purpleEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
      RadialGradient(
        colors: [Color.white.opacity(0.24), Color.white.opacity(0)],
        center: UnitPoint(x: 0.1, y: 0),
        startRadius: 0,
        endRadius: 170)
    }
  }
}

struct Caption: View {
  let text: String
  let symbol: String
  let color: Color

  var body: some View {
    HStack(spacing: 5) {
      Image(systemName: symbol)
        .font(.system(size: 10, weight: .bold))
      Text(text.uppercased())
        .font(.system(size: 10.5, weight: .heavy))
        .kerning(0.8)
        .lineLimit(1)
    }
    .foregroundStyle(color)
  }
}

struct Message: View {
  let text: String

  var body: some View {
    Text(text)
      .font(.system(size: 14, weight: .semibold))
      .foregroundStyle(Palette.text.opacity(0.92))
      .lineLimit(4)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
  }
}

struct Muted: View {
  let text: String
  var size: CGFloat = 11

  var body: some View {
    Text(text)
      .font(.system(size: size, weight: .medium))
      .foregroundStyle(Palette.muted)
      .lineLimit(1)
  }
}

struct ProgressLine: View {
  let value: Double

  var body: some View {
    GeometryReader { proxy in
      ZStack(alignment: .leading) {
        Capsule().fill(Color.white.opacity(0.22))
        Capsule().fill(Color.white).frame(width: max(4, proxy.size.width * value))
      }
    }
    .frame(height: 4)
  }
}

extension View {
  func wine(glow: Color, link: String) -> some View {
    frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .foregroundStyle(Palette.text)
      .widgetURL(Snapshot.link(link))
      .containerBackground(for: .widget) {
        WineBackground(glow: glow)
      }
  }

  func lockScreen(link: String) -> some View {
    widgetURL(Snapshot.link(link))
      .containerBackground(for: .widget) {
        Color.clear
      }
  }
}

struct TogetherView: View {
  @Environment(\.widgetFamily) private var family
  let entry: DearlyEntry

  var body: some View {
    let s = entry.snapshot
    if family.isAccessory {
      lock(s).lockScreen(link: "home")
    } else {
      home(s)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(.white)
        .widgetURL(Snapshot.link("home"))
        .containerBackground(for: .widget) {
          PurpleBackground()
        }
    }
  }

  private func home(_ s: Snapshot) -> some View {
    let wide = family == .systemMedium
    return VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 6) {
        Text(s.title)
          .font(.system(size: 12, weight: .bold))
          .opacity(0.9)
          .lineLimit(1)
        Spacer(minLength: 0)
        Image(systemName: "heart.fill")
          .font(.system(size: 12, weight: .bold))
      }
      Spacer(minLength: 4)
      if s["days"].isEmpty {
        Text(s.togetherMessage)
          .font(.system(size: 15, weight: .bold))
          .lineLimit(3)
      } else if wide {
        HStack(alignment: .lastTextBaseline, spacing: 12) {
          count(s, size: 58)
          VStack(alignment: .leading, spacing: 1) {
            Text(s["days_label"])
              .font(.system(size: 14, weight: .bold))
              .lineLimit(1)
            if !s["since"].isEmpty {
              Text(s["since"])
                .font(.system(size: 11, weight: .medium))
                .opacity(0.85)
                .lineLimit(1)
            }
          }
          Spacer(minLength: 0)
        }
        goal(s)
      } else {
        count(s, size: 46)
        Text(s["days_label"])
          .font(.system(size: 13, weight: .bold))
          .lineLimit(1)
        goal(s)
      }
    }
  }

  private func count(_ s: Snapshot, size: CGFloat) -> some View {
    Text(s["days"])
      .font(.system(size: size, weight: .bold, design: .serif))
      .lineLimit(1)
      .minimumScaleFactor(0.4)
  }

  @ViewBuilder private func goal(_ s: Snapshot) -> some View {
    if let progress = s.progress {
      ProgressLine(value: progress)
        .padding(.top, 8)
      if !s["days_goal"].isEmpty {
        Text(s["days_goal"])
          .font(.system(size: 10, weight: .semibold))
          .opacity(0.82)
          .lineLimit(1)
          .padding(.top, 4)
      }
    }
  }

  @ViewBuilder private func lock(_ s: Snapshot) -> some View {
    #if os(iOS)
      switch family {
      case .accessoryCircular:
        if s["days"].isEmpty {
          ZStack {
            AccessoryWidgetBackground()
            Image(systemName: "heart.fill")
              .font(.system(size: 22, weight: .semibold))
          }
        } else {
          Gauge(value: s.progress ?? 0) {
            Image(systemName: "heart.fill")
          } currentValueLabel: {
            Text(s["days"])
              .minimumScaleFactor(0.5)
          }
          .gaugeStyle(.accessoryCircular)
          .widgetAccentable()
        }
      case .accessoryRectangular:
        VStack(alignment: .leading, spacing: 1) {
          Label(s.title, systemImage: "heart.fill")
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
          Text(s.togetherLine)
            .font(.system(size: 15, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .widgetAccentable()
          if !s["days"].isEmpty && !s["days_goal"].isEmpty {
            Text(s["days_goal"])
              .font(.system(size: 12, weight: .medium))
              .foregroundStyle(.secondary)
              .lineLimit(1)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      default:
        Label(s.togetherLine, systemImage: "heart.fill")
      }
    #else
      EmptyView()
    #endif
  }
}

struct NextDayView: View {
  @Environment(\.widgetFamily) private var family
  let entry: DearlyEntry

  var body: some View {
    let s = entry.snapshot
    if family.isAccessory {
      lock(s).lockScreen(link: "days")
    } else {
      home(s).wine(glow: s.primary, link: "days")
    }
  }

  @ViewBuilder private func home(_ s: Snapshot) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Caption(text: "Next up", symbol: "calendar", color: s.soft)
      if s["next_title"].isEmpty {
        Message(text: s.empty("Add a special day in Ourly to see it here"))
      } else if family == .systemMedium {
        HStack(alignment: .center, spacing: 12) {
          VStack(alignment: .leading, spacing: 3) {
            Text(s["next_title"])
              .font(.system(size: 18, weight: .bold))
              .lineLimit(2)
            if !s["next_date"].isEmpty {
              Muted(text: s["next_date"], size: 13)
            }
          }
          Spacer(minLength: 0)
          countdown(s, size: 34)
        }
        .frame(maxHeight: .infinity)
      } else {
        Text(s["next_title"])
          .font(.system(size: 16, weight: .bold))
          .lineLimit(2)
          .padding(.top, 4)
        Spacer(minLength: 2)
        countdown(s, size: 28)
        if !s["next_date"].isEmpty {
          Muted(text: s["next_date"], size: 12)
        }
      }
    }
  }

  private func countdown(_ s: Snapshot, size: CGFloat) -> some View {
    Text(s["next_when"])
      .font(.system(size: size, weight: .bold, design: .serif))
      .foregroundStyle(s.soft)
      .lineLimit(1)
      .minimumScaleFactor(0.5)
  }

  @ViewBuilder private func lock(_ s: Snapshot) -> some View {
    #if os(iOS)
      switch family {
      case .accessoryCircular:
        ZStack {
          AccessoryWidgetBackground()
          VStack(spacing: 0) {
            Image(systemName: "calendar")
              .font(.system(size: 10, weight: .bold))
            if !s.nextCount.value.isEmpty {
              Text(s.nextCount.value)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .widgetAccentable()
              if !s.nextCount.unit.isEmpty {
                Text(s.nextCount.unit)
                  .font(.system(size: 9, weight: .semibold))
              }
            }
          }
          .padding(4)
        }
      case .accessoryRectangular:
        VStack(alignment: .leading, spacing: 1) {
          Label(s["next_title"].isEmpty ? "Next up" : s["next_title"], systemImage: "calendar")
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
          Text(s["next_title"].isEmpty ? "No special day yet" : s["next_when"])
            .font(.system(size: 15, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .widgetAccentable()
          if !s["next_title"].isEmpty && !s["next_date"].isEmpty {
            Text(s["next_date"])
              .font(.system(size: 12, weight: .medium))
              .foregroundStyle(.secondary)
              .lineLimit(1)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      default:
        Label(s.nextLine, systemImage: "calendar")
      }
    #else
      EmptyView()
    #endif
  }
}

struct NoteView: View {
  @Environment(\.widgetFamily) private var family
  let entry: DearlyEntry

  var body: some View {
    let s = entry.snapshot
    let wide = family == .systemMedium
    VStack(alignment: .leading, spacing: 2) {
      Caption(text: "Love note", symbol: "heart.text.square.fill", color: s.soft)
      if s["note"].isEmpty {
        Message(text: s.empty("Pin a note in Ourly to see it here"))
      } else {
        Text(s["note"])
          .font(.system(size: wide ? 16 : 15, weight: .medium, design: .serif))
          .lineLimit(wide ? 3 : 4)
          .padding(.top, 4)
          .privacySensitive()
        Spacer(minLength: 2)
        if !s["note_from"].isEmpty {
          Text(s["note_from"])
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(s.soft)
            .lineLimit(1)
        }
        if !s["mood_line"].isEmpty {
          Muted(text: s["mood_line"])
        }
      }
    }
    .wine(glow: s.primary, link: "notes")
  }
}

struct MoodView: View {
  @Environment(\.widgetFamily) private var family
  let entry: DearlyEntry

  var body: some View {
    let s = entry.snapshot
    if family.isAccessory {
      lock(s).lockScreen(link: "mood")
    } else {
      home(s).wine(glow: s["mood_id"].isEmpty ? s.primary : s.moodRGB.color, link: "mood")
    }
  }

  @ViewBuilder private func home(_ s: Snapshot) -> some View {
    if s["mood_id"].isEmpty {
      VStack(alignment: .leading, spacing: 2) {
        Caption(text: "Mood", symbol: "face.smiling", color: s.soft)
        Message(text: s.empty("No mood shared yet"))
      }
    } else if family == .systemMedium {
      HStack(spacing: 14) {
        MoodFace(mood: s["mood_id"])
          .frame(maxWidth: 104, maxHeight: .infinity)
        VStack(alignment: .leading, spacing: 3) {
          Caption(text: "Mood", symbol: "face.smiling", color: s.soft)
          Spacer(minLength: 0)
          Text(s["mood_line"])
            .font(.system(size: 18, weight: .bold))
            .lineLimit(2)
          if !s["mood_when"].isEmpty {
            Muted(text: s["mood_when"])
          }
        }
        Spacer(minLength: 0)
      }
    } else {
      VStack(spacing: 4) {
        Caption(text: "Mood", symbol: "face.smiling", color: s.soft)
          .frame(maxWidth: .infinity, alignment: .leading)
        MoodFace(mood: s["mood_id"])
          .frame(maxWidth: .infinity, maxHeight: .infinity)
        Text(s["mood_line"])
          .font(.system(size: 14, weight: .bold))
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
    }
  }

  @ViewBuilder private func lock(_ s: Snapshot) -> some View {
    #if os(iOS)
      switch family {
      case .accessoryCircular:
        ZStack {
          AccessoryWidgetBackground()
          if s["mood_id"].isEmpty {
            Image(systemName: "face.smiling")
              .font(.system(size: 22, weight: .semibold))
          } else {
            MoodFace(mood: s["mood_id"], plain: true)
              .padding(5)
          }
        }
      case .accessoryRectangular:
        HStack(spacing: 8) {
          if !s["mood_id"].isEmpty {
            MoodFace(mood: s["mood_id"], plain: true)
              .frame(width: 40, height: 40)
          }
          VStack(alignment: .leading, spacing: 1) {
            Text(s["partner"].isEmpty ? "Mood" : s["partner"])
              .font(.system(size: 13, weight: .semibold))
              .lineLimit(1)
            Text(s["mood"].isEmpty ? "No mood yet" : s["mood"])
              .font(.system(size: 15, weight: .bold))
              .lineLimit(1)
              .minimumScaleFactor(0.7)
              .widgetAccentable()
            if !s["mood_when"].isEmpty {
              Text(s["mood_when"])
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
          }
          Spacer(minLength: 0)
        }
      default:
        Label(s["mood_line"].isEmpty ? "No mood yet" : s["mood_line"], systemImage: "face.smiling")
      }
    #else
      EmptyView()
    #endif
  }
}

#if os(iOS)
  nonisolated struct LoveChip: Hashable, Sendable {
    let kind: String
    let label: String
    let symbol: String

    static let all = [
      LoveChip(kind: "heart", label: "Heart", symbol: "heart.fill"),
      LoveChip(kind: "hug", label: "Hug", symbol: "figure.2.arms.open"),
      LoveChip(kind: "kiss", label: "Kiss", symbol: "mouth.fill"),
      LoveChip(kind: "thinking", label: "Thinking", symbol: "ellipsis.bubble.fill"),
    ]
  }

  struct ChipFace: View {
    let chip: LoveChip
    let color: Color

    var body: some View {
      VStack(spacing: 3) {
        Image(systemName: chip.symbol)
          .font(.system(size: 17, weight: .bold))
          .foregroundStyle(color)
        Text(chip.label)
          .font(.system(size: 10, weight: .bold))
          .foregroundStyle(Palette.text)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(
        RoundedRectangle(cornerRadius: 16, style: .continuous)
          .fill(Color.white.opacity(0.1))
          .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
              .stroke(Color.white.opacity(0.15), lineWidth: 1))
      )
      .accessibilityLabel(chip.label)
    }
  }

  struct LoveView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DearlyEntry

    var body: some View {
      let s = entry.snapshot
      let chips = LoveChip.all
      VStack(alignment: .leading, spacing: 7) {
        Caption(text: "Send love", symbol: "heart.fill", color: s.soft)
        if family == .systemMedium {
          HStack(spacing: 8) {
            ForEach(chips, id: \.self) { chip in
              button(chip, s)
            }
          }
        } else {
          VStack(spacing: 6) {
            HStack(spacing: 6) {
              button(chips[0], s)
              button(chips[1], s)
            }
            HStack(spacing: 6) {
              button(chips[2], s)
              button(chips[3], s)
            }
          }
        }
        Text(s.loveLine)
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(s["love_status"].isEmpty ? Palette.muted : s.soft)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
      .wine(glow: s.primary, link: "love")
    }

    @ViewBuilder private func button(_ chip: LoveChip, _ s: Snapshot) -> some View {
      if s.loveReady {
        Button(intent: SendLoveIntent(kind: chip.kind)) {
          ChipFace(chip: chip, color: s.soft)
        }
        .buttonStyle(.plain)
      } else {
        ChipFace(chip: chip, color: s.soft)
      }
    }
  }
#endif

struct QuestionView: View {
  @Environment(\.widgetFamily) private var family
  let entry: DearlyEntry

  var body: some View {
    let s = entry.snapshot
    let status = s["question_status"]
    let highlight = status == "partner" || status == "both"
    VStack(alignment: .leading, spacing: 2) {
      Caption(text: "Today's question", symbol: "questionmark.bubble.fill", color: s.soft)
      if s["question"].isEmpty {
        Message(text: s.empty("Open Ourly to see today's question"))
      } else {
        Text(s["question"])
          .font(.system(size: family == .systemMedium ? 17 : 15, weight: .bold, design: .serif))
          .lineLimit(family == .systemMedium ? 3 : 4)
          .minimumScaleFactor(0.85)
          .padding(.top, 5)
        Spacer(minLength: 4)
        if !s["question_state"].isEmpty {
          HStack(spacing: 6) {
            if highlight {
              Circle()
                .fill(s.soft)
                .frame(width: 6, height: 6)
            }
            Text(s["question_state"])
              .font(.system(size: 11, weight: .semibold))
              .foregroundStyle(highlight ? s.soft : Palette.muted)
              .lineLimit(2)
          }
        }
      }
    }
    .wine(glow: s.primary, link: "question")
  }
}

struct ChatView: View {
  @Environment(\.widgetFamily) private var family
  let entry: DearlyEntry

  var body: some View {
    let s = entry.snapshot
    if family.isAccessory {
      lock(s).lockScreen(link: "chat")
    } else {
      home(s).wine(glow: s.primary, link: "chat")
    }
  }

  private func home(_ s: Snapshot) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: 6) {
        Caption(text: "Chat", symbol: "bubble.left.fill", color: s.soft)
        Spacer(minLength: 0)
        if s.unread > 0 {
          Text(s.unread > 99 ? "99+" : "\(s.unread)")
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .frame(minWidth: 20, minHeight: 20)
            .background(Capsule().fill(s.primary))
        }
      }
      if s["chat_last"].isEmpty {
        Message(text: s.empty("No messages yet"))
      } else {
        Spacer(minLength: 4)
        if !s["chat_from"].isEmpty {
          Text(s["chat_from"])
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(s.soft)
            .lineLimit(1)
        }
        Text(s["chat_last"])
          .font(.system(size: 14, weight: .medium))
          .lineLimit(family == .systemMedium ? 2 : 3)
          .privacySensitive()
        if !s["chat_when"].isEmpty {
          Muted(text: s["chat_when"])
            .padding(.top, 2)
        }
      }
    }
  }

  @ViewBuilder private func lock(_ s: Snapshot) -> some View {
    #if os(iOS)
      switch family {
      case .accessoryCircular:
        ZStack {
          AccessoryWidgetBackground()
          VStack(spacing: 0) {
            Image(systemName: "bubble.left.fill")
              .font(.system(size: 11, weight: .bold))
            Text("\(s.unread)")
              .font(.system(size: 19, weight: .bold, design: .rounded))
              .lineLimit(1)
              .minimumScaleFactor(0.5)
              .widgetAccentable()
          }
          .padding(4)
        }
      case .accessoryRectangular:
        VStack(alignment: .leading, spacing: 1) {
          Label(s.unreadLine, systemImage: "bubble.left.fill")
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
            .widgetAccentable()
          if !s["chat_last"].isEmpty {
            Text(s["chat_last"])
              .font(.system(size: 13, weight: .medium))
              .lineLimit(2)
              .privacySensitive()
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      default:
        Label(s.unreadLine, systemImage: "bubble.left.fill")
      }
    #else
      EmptyView()
    #endif
  }
}

struct ListenView: View {
  @Environment(\.widgetFamily) private var family
  let entry: DearlyEntry

  var body: some View {
    let s = entry.snapshot
    let empty = s["listen_title"].isEmpty && s["listen_state"].isEmpty
    VStack(alignment: .leading, spacing: 2) {
      Caption(text: "Listen together", symbol: "music.note", color: s.soft)
      if empty {
        Message(text: s.empty("Start a song in Ourly to listen together"))
      } else {
        Spacer(minLength: 4)
        HStack(spacing: 10) {
          ZStack {
            Circle().fill(s.primary.opacity(0.4))
            Image(systemName: "music.note")
              .font(.system(size: 17, weight: .bold))
              .foregroundStyle(.white)
          }
          .frame(width: 40, height: 40)
          VStack(alignment: .leading, spacing: 1) {
            Text(s["listen_title"].isEmpty ? "A song" : s["listen_title"])
              .font(.system(size: 14, weight: .bold))
              .lineLimit(2)
            if !s["listen_artist"].isEmpty {
              Muted(text: s["listen_artist"])
            }
          }
          Spacer(minLength: 0)
        }
        if !s["listen_state"].isEmpty {
          Text(s["listen_state"])
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(s.soft)
            .lineLimit(2)
            .padding(.top, 6)
        }
      }
    }
    .wine(glow: s.primary, link: "listen")
  }
}

struct MemoryView: View {
  @Environment(\.widgetFamily) private var family
  let entry: DearlyEntry

  var body: some View {
    let s = entry.snapshot
    let photo = s["memory_title"].isEmpty ? nil : MemoryPhoto.load(s["memory_photo"])
    let caption = s["memory_caption"].isEmpty ? "A memory" : s["memory_caption"]
    VStack(alignment: .leading, spacing: 2) {
      Caption(text: caption, symbol: "photo.fill", color: photo == nil ? s.soft : .white)
      if s["memory_title"].isEmpty {
        Message(text: s.empty("Add a moment with a photo to see it here"))
      } else {
        Spacer(minLength: 4)
        Text(s["memory_title"])
          .font(.system(size: 15, weight: .bold))
          .foregroundStyle(.white)
          .lineLimit(2)
          .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
        if !s["memory_when"].isEmpty {
          Text(s["memory_when"])
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(photo == nil ? s.soft : Color.white.opacity(0.88))
            .lineLimit(1)
            .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .foregroundStyle(Palette.text)
    .widgetURL(Snapshot.link("moments"))
    .containerBackground(for: .widget) {
      if let photo {
        ZStack {
          photo
            .resizable()
            .scaledToFill()
          LinearGradient(
            colors: [Color.black.opacity(0.25), Color.black.opacity(0), Color.black.opacity(0.78)],
            startPoint: .top,
            endPoint: .bottom)
        }
      } else {
        WineBackground(glow: s.primary)
      }
    }
  }
}

nonisolated enum Families {
  static var home: [WidgetFamily] { [.systemSmall, .systemMedium] }

  static var withLockScreen: [WidgetFamily] {
    #if os(iOS)
      return [.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline]
    #else
      return [.systemSmall, .systemMedium]
    #endif
  }
}

struct DearlyTogetherWidget: Widget {
  let kind = "DearlyTogether"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: Provider()) { entry in
      TogetherView(entry: entry)
    }
    .configurationDisplayName("Days together")
    .description("How many days you two have been together, and the next anniversary.")
    .supportedFamilies(Families.withLockScreen)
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
    .supportedFamilies(Families.withLockScreen)
  }
}

struct DearlyNoteWidget: Widget {
  let kind = "DearlyNote"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: Provider()) { entry in
      NoteView(entry: entry)
    }
    .configurationDisplayName("Love note")
    .description("Your pinned note and who it is from.")
    .supportedFamilies(Families.home)
  }
}

struct DearlyMoodWidget: Widget {
  let kind = "DearlyMood"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: Provider()) { entry in
      MoodView(entry: entry)
    }
    .configurationDisplayName("Partner mood")
    .description("How your partner feels right now.")
    .supportedFamilies(Families.withLockScreen)
  }
}

#if os(iOS)
  struct DearlyLoveWidget: Widget {
    let kind = "DearlyLove"

    var body: some WidgetConfiguration {
      StaticConfiguration(kind: kind, provider: Provider()) { entry in
        LoveView(entry: entry)
      }
      .configurationDisplayName("Send love")
      .description("Send a heart, a hug, a kiss or a thought in one tap.")
      .supportedFamilies(Families.home)
    }
  }
#endif

struct DearlyQuestionWidget: Widget {
  let kind = "DearlyQuestion"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: Provider()) { entry in
      QuestionView(entry: entry)
    }
    .configurationDisplayName("Today's question")
    .description("Today's question and whether you two have answered.")
    .supportedFamilies(Families.home)
  }
}

struct DearlyChatWidget: Widget {
  let kind = "DearlyChat"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: Provider()) { entry in
      ChatView(entry: entry)
    }
    .configurationDisplayName("Chat")
    .description("Unread messages and the latest one.")
    .supportedFamilies(Families.withLockScreen)
  }
}

struct DearlyListenWidget: Widget {
  let kind = "DearlyListen"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: Provider()) { entry in
      ListenView(entry: entry)
    }
    .configurationDisplayName("Listening together")
    .description("The song you two are listening to.")
    .supportedFamilies(Families.home)
  }
}

struct DearlyMemoryWidget: Widget {
  let kind = "DearlyMemory"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: Provider()) { entry in
      MemoryView(entry: entry)
    }
    .configurationDisplayName("On this day")
    .description("A moment from this day in past years, or one from your story.")
    .supportedFamilies(Families.home)
  }
}

@main
struct DearlyWidgetBundle: WidgetBundle {
  var body: some Widget {
    DearlyTogetherWidget()
    DearlyNextDayWidget()
    DearlyNoteWidget()
    DearlyMoodWidget()
    #if os(iOS)
      DearlyLoveWidget()
    #endif
    DearlyQuestionWidget()
    DearlyChatWidget()
    DearlyListenWidget()
    DearlyMemoryWidget()
  }
}
