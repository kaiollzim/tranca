import SwiftUI

/// Dias da semana + hora de início e fim.
struct ScheduleEditor: View {
    @Binding var schedule: Schedule
    /// Dias em cima e horas embaixo (pra caber num popover estreito).
    var stacked = false

    private var order: [(Int, String)] { L.weekdayLetters() }

    var body: some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16)) : AnyLayout(HStackLayout(spacing: 14))
        layout {
            HStack(spacing: 6) {
                ForEach(order, id: \.0) { day, letter in
                    let on = schedule.weekdays.contains(day)
                    Button {
                        if on { schedule.weekdays.remove(day) } else { schedule.weekdays.insert(day) }
                    } label: {
                        Text(letter).font(.ui(12, .semibold))
                            .foregroundStyle(on ? Theme.distractionInk : Theme.muted)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(on ? Theme.distraction : Theme.chip))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L.weekdayName(day))
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            HStack(spacing: 8) {
                TimeStepper(minute: $schedule.startMinute, label: L.t("sched.start.a11y"))
                Text(L.t("sched.until")).font(.ui(13)).foregroundStyle(Theme.text2)
                TimeStepper(minute: $schedule.endMinute, label: L.t("sched.end.a11y"))
            }
        }
        .animation(Theme.spring, value: schedule)
    }
}

struct TimeStepper: View {
    @Binding var minute: Int
    /// Nome lido pelo VoiceOver ("Das", "Até"…), pra diferenciar início e fim.
    var label: String = ""

    private var text: String { String(format: "%02d:%02d", minute / 60, minute % 60) }

    var body: some View {
        HStack(spacing: 0) {
            Button { step(-30) } label: { Icon(.chevronLeft, size: 12).frame(width: 28, height: 34) }
                .buttonStyle(.plain).foregroundStyle(Theme.muted).hoverHighlight(radius: 8)
            Text(text)
                .font(.ui(13)).monospacedDigit().frame(width: 46)
                .contentTransition(.numericText())
            Button { step(30) } label: { Icon(.chevronRight, size: 12).frame(width: 28, height: 34) }
                .buttonStyle(.plain).foregroundStyle(Theme.muted).hoverHighlight(radius: 8)
        }
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.chip))
        .animation(Theme.spring, value: minute)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(text)
        .accessibilityAdjustableAction { dir in
            switch dir {
            case .increment: step(30)
            case .decrement: step(-30)
            @unknown default: break
            }
        }
    }

    private func step(_ delta: Int) { minute = (minute + delta + 1440) % 1440 }
}

struct QuotaPicker: View {
    @Binding var minutes: Int
    static let options = [0, 5, 10, 20, 30]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Self.options, id: \.self) { m in
                Chip(label: m == 0 ? L.t("common.none") : L.minutes(m), selected: minutes == m, height: 30) { minutes = m }
            }
        }
    }
}
