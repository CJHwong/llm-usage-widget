import WidgetKit
import SwiftUI

// Two medium widgets, no runtime toggle: the widget you add in Notification
// Center decides what is shown. "Ollama" is the single-provider mode, one gauge
// per window. "Ollama + ChatGPT + Claude" is the three-provider row, one
// primary gauge per provider plus a compact meter for the short window.
//
// Both render cached usage from the shared App Group container; the host pushes
// updates via WidgetCenter.reloadAllTimelines. The 300s timeline policy is only
// a fallback for when the host hasn't pushed recently.

struct UsageEntry: TimelineEntry {
  let date: Date
  let usage: UsageData?
}

struct UsageProvider: TimelineProvider {
  func placeholder(in context: Context) -> UsageEntry {
    UsageEntry(date: Date(), usage: nil)
  }

  func getSnapshot(in context: Context, completion: @escaping (UsageEntry) -> Void) {
    completion(currentEntry())
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<UsageEntry>) -> Void) {
    let next = Date().addingTimeInterval(300)
    completion(Timeline(entries: [currentEntry()], policy: .after(next)))
  }

  private func currentEntry() -> UsageEntry {
    UsageEntry(date: Date(), usage: UsageDataStore.readUsage())
  }
}

@main
struct OllamaGaugeBundle: WidgetBundle {
  var body: some Widget {
    OllamaWidget()
    OllamaChatGPTWidget()
  }
}

struct OllamaWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: WidgetKinds.ollama, provider: UsageProvider()) { entry in
      PanelView(entry: entry, showChatGPT: false)
        .containerBackground(for: .widget) { GlassPanelBackground() }
        .widgetURL(URL(string: "https://ollama.com/settings"))
    }
    .contentMarginsDisabled()
    .configurationDisplayName("Ollama")
    .description("Ollama session and 7-day usage.")
    .supportedFamilies([.systemMedium])
  }
}

struct OllamaChatGPTWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: WidgetKinds.ollamaChatGPT, provider: UsageProvider()) { entry in
      PanelView(entry: entry, showChatGPT: true)
        .containerBackground(for: .widget) { GlassPanelBackground() }
        .widgetURL(URL(string: "https://ollama.com/settings"))
    }
    .contentMarginsDisabled()
    .configurationDisplayName("Ollama + ChatGPT + Claude")
    .description("All three providers in one row.")
    .supportedFamilies([.systemMedium])
  }
}

struct PanelView: View {
  let entry: UsageEntry
  let showChatGPT: Bool

  private var o: OllamaData? { entry.usage?.ollama }
  private var c: ChatGPTData? { entry.usage?.chatgpt }
  private var cl: ClaudeData? { entry.usage?.claude }

  var body: some View {
    VStack(spacing: 4) {
      header
      if entry.usage == nil {
        Text("No data yet")
          .font(.system(size: 12))
          .foregroundColor(GlassTheme.secondaryText)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else if showChatGPT {
        compactRow
      } else {
        singleRow
      }
    }
    .padding(.horizontal, 16)
    .padding(.top, 8)
    .padding(.bottom, 12)
  }

  private var header: some View {
    HStack {
      Spacer()
      if let last = entry.usage?.headerUpdatedText(includeBrowserProviders: showChatGPT) {
        Text("Updated \(last)")
          .font(.system(size: 8.5))
          .foregroundColor(GlassTheme.secondaryText)
          .monospacedDigit()
          .lineLimit(1)
      }
    }
    .padding(.bottom, 3)
  }

  private var compactRow: some View {
    HStack(alignment: .top, spacing: 8) {
      ollamaCell
      browserCell(
        title: "ChatGPT", status: entry.usage?.chatGPTDisplayStatus ?? .off,
        meters: c?.meters, issue: entry.usage?.chatgptIssue)
      browserCell(
        title: "Claude", status: entry.usage?.claudeDisplayStatus ?? .off,
        meters: cl?.meters, issue: entry.usage?.claudeIssue)
    }
    .frame(maxHeight: .infinity)
  }

  @ViewBuilder private var ollamaCell: some View {
    switch entry.usage?.ollamaDisplayStatus ?? .unavailable {
    case .on:
      if let o {
        CompactProviderCell(title: "Ollama", meters: o.meters)
      } else {
        CompactProviderCell(title: "Ollama", meters: nil, message: "No data")
      }
    case .stale:
      if let o {
        CompactProviderCell(title: "Ollama", meters: o.meters, stale: true)
      } else {
        CompactProviderCell(title: "Ollama", meters: nil, message: "Not updating")
      }
    case .unavailable:
      CompactProviderCell(title: "Ollama", meters: nil, message: "Sign in")
    }
  }

  @ViewBuilder private func browserCell(
    title: String, status: ProviderStatus, meters: ProviderMeters?, issue: String?
  ) -> some View {
    switch status {
    case .on:
      if let meters {
        CompactProviderCell(title: title, meters: meters)
      } else {
        CompactProviderCell(title: title, meters: nil, message: "No data")
      }
    case .stale:
      if let meters {
        CompactProviderCell(title: title, meters: meters, stale: true)
      } else {
        CompactProviderCell(title: title, meters: nil, message: "Not updating")
      }
    case .off:
      CompactProviderCell(title: title, meters: nil, message: "Off")
    case .unavailable:
      CompactProviderCell(
        title: title, meters: nil,
        message: issue == nil ? "Sign in" : "Not updating")
    }
  }

  @ViewBuilder private var singleRow: some View {
    if let o, entry.usage?.ollamaDisplayStatus != .unavailable {
      HStack(alignment: .center, spacing: 16) {
        if let session = o.meters.secondary {
          SingleGaugeModule(
            window: "5-hour", meter: session,
            stale: entry.usage?.ollamaDisplayStatus == .stale)
        }
        SingleGaugeModule(
          window: "7-day", meter: o.meters.primary,
          stale: entry.usage?.ollamaDisplayStatus == .stale)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    } else {
      Text("Sign in to Ollama")
        .font(.system(size: 12))
        .foregroundColor(GlassTheme.secondaryText)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
}
