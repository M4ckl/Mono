import SwiftUI
import WidgetKit

/// The month's spending: small = total of all blocks or one block; medium adds a chart and needs / extra / wants;
/// large shows 2–3 blocks laid out like medium. Tapping opens the app's expense entry. Data comes from `WidgetSnapshot`.
/// Amounts, block names and charts are `privacySensitive`, so a locked device (StandBy, lock screen) redacts them.
struct MonoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshot.kind, provider: MonoTimelineProvider()) { entry in
            MonoWidgetView(entry: entry)
                // Outside the view, so its own `@ScaledMetric` sizes are capped too.
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .configurationDisplayName("Mono")
        .description("This month's spending. Tap to add an expense.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

