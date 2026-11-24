import SwiftUI

enum GlassTheme {
  // Command-bar palette: an opaque dark-slate field with a whisper of top
  // lift, not translucent glass. WidgetKit can't show the wallpaper through
  // it anyway, so an opaque surface is the right call (see WIDGET_NOTES.md).
  static let panelFill = Color(red: 0.102, green: 0.114, blue: 0.137)
  static let panelGlowTop = Color.white.opacity(0.05)
  static let panelGlowMid = Color.white.opacity(0.012)
  static let panelGlowBottom = Color.clear
  static let panelStroke = Color.white.opacity(0.08)
  static let panelInnerStroke = Color.white.opacity(0.03)
  static let title = Color.white.opacity(0.96)
  static let primaryText = Color.white.opacity(0.92)
  static let secondaryText = Color.white.opacity(0.72)
  static let tertiaryText = Color.white.opacity(0.56)
  static let divider = Color.white.opacity(0.10)
  static let ringTrack = Color.white.opacity(0.18)
  static let textShadow = Color.black.opacity(0.35)
}

struct GlassPanelBackground: View {
  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 22, style: .continuous)
        .fill(GlassTheme.panelFill)
      LinearGradient(
        colors: [GlassTheme.panelGlowTop, GlassTheme.panelGlowMid, GlassTheme.panelGlowBottom],
        startPoint: .top,
        endPoint: .bottom
      )
      RoundedRectangle(cornerRadius: 22, style: .continuous)
        .stroke(GlassTheme.panelStroke, lineWidth: 0.8)
      RoundedRectangle(cornerRadius: 22, style: .continuous)
        .stroke(GlassTheme.panelInnerStroke, lineWidth: 0.5)
        .padding(1)
    }
    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
  }
}

// Semicircle zone arc. The centre and radius come from UsageGauge so the arc,
// ticks, labels and marker share one geometry.
struct GaugeArc: Shape {
  let start: Double
  let end: Double
  let center: CGPoint
  let radius: CGFloat

  func path(in rect: CGRect) -> Path {
    var path = Path()
    path.addArc(
      center: center, radius: radius,
      startAngle: .degrees(start), endAngle: .degrees(end),
      clockwise: false)
    return path
  }
}

// Short radial scale marks outside the arc.
struct GaugeTicks: Shape {
  let center: CGPoint
  let radius: CGFloat
  let values: [Double]
  let length: CGFloat

  func path(in rect: CGRect) -> Path {
    var path = Path()
    for value in values {
      let angle = (180 + 180 * value / 100) * Double.pi / 180
      let inner = CGPoint(
        x: center.x + (radius + 2) * cos(angle),
        y: center.y + (radius + 2) * sin(angle))
      let outer = CGPoint(
        x: center.x + (radius + 2 + length) * cos(angle),
        y: center.y + (radius + 2 + length) * sin(angle))
      path.move(to: inner)
      path.addLine(to: outer)
    }
    return path
  }
}

struct DialNeedle: Shape {
  let percentage: Double
  let center: CGPoint
  let radius: CGFloat

  func path(in rect: CGRect) -> Path {
    let clamped = min(max(percentage, 0), 100)
    let angle = (180 + 180 * clamped / 100) * Double.pi / 180
    let tip = CGPoint(
      x: center.x + radius * cos(angle),
      y: center.y + radius * sin(angle))
    var path = Path()
    path.move(to: center)
    path.addLine(to: tip)
    return path
  }
}

// Severity colour for the secondary meter. Blue below 75, amber 75 to 89, red
// 90 and up.
func usageRingColor(for pct: Double) -> Color {
  if pct >= 90 { return Color(red: 1, green: 0.32, blue: 0.36) }
  if pct >= 75 { return Color(red: 0.96, green: 0.76, blue: 0.31) }
  return Color(red: 0.35, green: 0.62, blue: 0.98)
}

private let amberZone = Color(red: 0.96, green: 0.76, blue: 0.31)
private let redZone = Color(red: 1, green: 0.32, blue: 0.36)

enum GaugeState {
  case normal
  case stale
  case unavailable
}

// Semicircle with a fixed severity track, numeric scale marks, and a marker
// dot at the value. The percentage is not printed; the marks are the readout,
// which saves the line the number used to take.
struct UsageGauge: View {
  let percentage: Double
  var width: CGFloat = 72
  var lineWidth: CGFloat = 5
  var state: GaugeState = .normal

  private var radius: CGFloat { width / 2 - lineWidth / 2 }
  private var frameWidth: CGFloat { width + 12 }
  private var frameHeight: CGFloat { width / 2 + 24 }
  private var center: CGPoint { CGPoint(x: frameWidth / 2, y: frameHeight - 14) }
  private var clamped: Double { min(max(percentage, 0), 100) }

  var body: some View {
    ZStack {
      zones.opacity(state == .stale ? 0.45 : 1)
      GaugeTicks(center: center, radius: radius, values: minorValues, length: 2)
        .stroke(GlassTheme.tertiaryText, lineWidth: 0.8)
        .opacity(state == .stale ? 0.45 : 1)
      GaugeTicks(center: center, radius: radius, values: majorValues, length: 4)
        .stroke(GlassTheme.secondaryText, lineWidth: 1.2)
        .opacity(state == .stale ? 0.45 : 1)
      labels
      if state == .unavailable {
        Text("—")
          .font(.system(size: width * 0.28, weight: .semibold))
          .foregroundColor(GlassTheme.primaryText)
          .position(x: center.x, y: center.y - radius / 2)
      } else {
        DialNeedle(percentage: percentage, center: center, radius: radius)
          .stroke(
            GlassTheme.primaryText,
            style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
          .opacity(state == .stale ? 0.45 : 1)
        Circle()
          .fill(GlassTheme.primaryText)
          .frame(width: 4.5, height: 4.5)
          .position(center)
          .opacity(state == .stale ? 0.45 : 1)
      }
    }
    .overlay(alignment: .topTrailing) {
      if state == .stale {
        Circle().fill(Color.orange).frame(width: 6, height: 6)
      }
    }
    .frame(width: frameWidth, height: frameHeight)
    .accessibilityLabel("Usage")
    .accessibilityValue(
      state == .unavailable ? "Unavailable" : "\(Int(clamped.rounded())) percent")
  }

  private var zones: some View {
    ZStack {
      GaugeArc(start: 180, end: 315, center: center, radius: radius)
        .stroke(
          GlassTheme.ringTrack,
          style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
      GaugeArc(start: 315, end: 342, center: center, radius: radius)
        .stroke(amberZone, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
      GaugeArc(start: 342, end: 360, center: center, radius: radius)
        .stroke(redZone, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
    }
  }

  private var majorValues: [Double] { [0, 25, 50, 75, 100] }
  // Every 10 percent, skipping the numbered marks. Every 5 percent read as a
  // picket fence at this size.
  private var minorValues: [Double] { [10, 20, 30, 40, 60, 70, 80, 90] }

  private var labels: some View {
    ForEach(labelPoints, id: \.value) { item in
      Text("\(item.value)")
        .font(.system(size: 7, weight: .medium))
        .foregroundColor(GlassTheme.secondaryText)
        .position(item.point)
    }
  }

  private struct ScaleMark {
    let value: Int
    let point: CGPoint
  }

  private var labelPoints: [ScaleMark] {
    let r = radius + 8
    let bottom = center.y + 10
    return [
      ScaleMark(value: 0, point: CGPoint(x: center.x - radius + 2, y: bottom)),
      ScaleMark(
        value: 25, point: CGPoint(x: center.x - r * 0.707, y: center.y - r * 0.707)),
      ScaleMark(value: 50, point: CGPoint(x: center.x, y: center.y - r)),
      ScaleMark(
        value: 75, point: CGPoint(x: center.x + r * 0.707, y: center.y - r * 0.707)),
      ScaleMark(value: 100, point: CGPoint(x: center.x + radius - 2, y: bottom)),
    ]
  }
}

// Secondary quota: a compact label, percent, and 3pt bar. Only the critical
// percent takes a colour; the bar always carries the severity colour.
struct SecondaryQuotaBar: View {
  let meter: UsageMeter

  private let barWidth: CGFloat = 90
  private var header: String {
    meter.compactReset.isEmpty ? meter.meterLabel : "\(meter.meterLabel) (\(meter.compactReset))"
  }
  private var fillWidth: CGFloat {
    let clamped = min(max(meter.pct, 0), 100)
    return clamped > 0 ? max(barWidth * clamped / 100, 2) : 0
  }
  private var percentColor: Color {
    meter.pct >= 90 ? usageRingColor(for: meter.pct) : GlassTheme.primaryText
  }

  var body: some View {
    VStack(spacing: 2) {
      HStack(spacing: 3) {
        Text(header)
          .font(.system(size: 10.5, weight: .medium))
          .foregroundColor(GlassTheme.secondaryText)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
        Spacer(minLength: 1)
        Text("\(Int(meter.pct))%")
          .font(.system(size: 10.5, weight: .semibold))
          .foregroundColor(percentColor)
          .monospacedDigit()
      }
      .frame(width: barWidth)
      ZStack(alignment: .leading) {
        Capsule().fill(GlassTheme.ringTrack).frame(width: barWidth, height: 3)
        Capsule().fill(usageRingColor(for: meter.pct)).frame(width: fillWidth, height: 3)
      }
    }
  }
}

// One provider column in the multi-provider widget: gauge, provider name,
// reset, then the optional secondary quota.
struct CompactProviderCell: View {
  let title: String
  let meters: ProviderMeters?
  var message: String = ""
  var stale: Bool = false

  var body: some View {
    VStack(spacing: 2) {
      if let meters {
        UsageGauge(percentage: meters.primary.pct, state: stale ? .stale : .normal)
        HStack(spacing: 4) {
          Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(GlassTheme.primaryText)
          Text("\(Int(meters.primary.pct))%")
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(GlassTheme.primaryText)
            .monospacedDigit()
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        Text(meters.primary.remainingLabel)
          .font(.system(size: 10, weight: .medium))
          .foregroundColor(GlassTheme.secondaryText)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
        if let secondary = meters.secondary {
          SecondaryQuotaBar(meter: secondary)
        }
      } else {
        UsageGauge(percentage: 0, state: .unavailable)
        Text(title).font(.system(size: 12, weight: .semibold)).foregroundColor(
          GlassTheme.primaryText)
        Text(message)
          .font(.system(size: 9.5))
          .foregroundColor(GlassTheme.secondaryText)
          .lineLimit(2)
          .multilineTextAlignment(.center)
        Spacer(minLength: 0)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
  }
}

// One window in the single-provider widget: gauge on the left, the window name
// and remaining time on the right.
struct SingleGaugeModule: View {
  let window: String
  let meter: UsageMeter
  var stale: Bool = false

  var body: some View {
    HStack(spacing: 6) {
      UsageGauge(percentage: meter.pct, state: stale ? .stale : .normal)
      VStack(alignment: .leading, spacing: 3) {
        Text(window).font(.system(size: 13, weight: .semibold)).foregroundColor(
          GlassTheme.primaryText)
        Text(meter.remainingLabel)
          .font(.system(size: 10, weight: .medium))
          .foregroundColor(GlassTheme.secondaryText)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
      Spacer(minLength: 0)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}
