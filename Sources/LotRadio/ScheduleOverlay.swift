import LotRadioCore
import SwiftUI

/// Schedule slides over the picture. Playback is left alone.
struct ScheduleOverlay: View {
    @EnvironmentObject private var model: AppModel
    var onClose: () -> Void

    var body: some View {
        let rows = ScheduleBoardListing.today(in: model.schedule, at: Date())
        let note = ScheduleBoardListing.timeZoneNote()
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Schedule")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .focusable(false)
                .foregroundStyle(Theme.text)
                .accessibilityLabel("Close schedule")
                .accessibilityIdentifier("schedule-close")
            }
            Text(note)
                .font(.system(size: 11))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
                .accessibilityIdentifier("schedule-tz-label")
                .accessibilityLabel(note)
            if let error = model.scheduleError, model.schedule.isEmpty {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.onAir)
                    .fixedSize(horizontal: false, vertical: true)
            } else if rows.isEmpty {
                Text("No shows on the schedule right now.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(rows) { row in
                        ScheduleRow(show: row.show, role: row.role, accent: Theme.accentColor(for: model.settings.accentTheme))
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.background)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("schedule-panel")
    }
}
