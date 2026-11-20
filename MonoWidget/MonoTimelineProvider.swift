import SwiftUI
import WidgetKit

struct MonoEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct MonoTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> MonoEntry {
        MonoEntry(date: .now, snapshot: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (MonoEntry) -> Void) {
        let stored = WidgetSnapshotStore.load()
        // The gallery shows sample numbers until the app has written real ones.
        let snapshot = stored.map { $0.current(at: .now, calendar: .current) } ?? (context.isPreview ? .preview : .empty(at: .now))
        completion(MonoEntry(date: .now, snapshot: snapshot))
    }

    /// An entry now and one at midnight: the chart's "today" moves and a new month starts at zero.
    func getTimeline(in context: Context, completion: @escaping (Timeline<MonoEntry>) -> Void) {
        let now = Date.now
        let calendar = Calendar.autoupdatingCurrent
        let midnight = calendar.nextDate(after: now, matching: DateComponents(hour: 0, minute: 0), matchingPolicy: .nextTime)
            ?? now.addingTimeInterval(3600)
        let stored = WidgetSnapshotStore.load()
        let entries = [now, midnight].map { date in
            MonoEntry(date: date, snapshot: stored?.current(at: date, calendar: calendar) ?? .empty(at: date))
        }
        completion(Timeline(entries: entries, policy: .after(midnight)))
    }
}
