import ActivityKit
import WidgetKit
import SwiftUI
// Include this file and the identical StriderRunAttributes declaration in a Widget Extension target.
struct StriderRunAttributes: ActivityAttributes {
 struct ContentState: Codable, Hashable { var text: String }
}
@main
struct StriderLiveActivity: Widget {
 var body: some WidgetConfiguration {
  ActivityConfiguration(for: StriderRunAttributes.self) { context in
   VStack(alignment: .leading, spacing: 8) {
    Text("Strider — Corrida em andamento").font(.headline).foregroundColor(.green)
    Text(context.state.text).font(.caption).foregroundColor(.white)
   }.padding().activityBackgroundTint(Color(red:0.07,green:0.07,blue:0.08))
    .widgetURL(URL(string:"strider://run"))
  } dynamicIsland: { context in
   DynamicIsland {
    DynamicIslandExpandedRegion(.center) { Text(context.state.text).font(.caption) }
   } compactLeading: { Image(systemName:"figure.run").foregroundColor(.green) }
     compactTrailing: { Text("Strider") } minimal: { Image(systemName:"figure.run") }
  }
 }
}
