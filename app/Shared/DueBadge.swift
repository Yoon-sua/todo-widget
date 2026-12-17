import SwiftUI
import TodoCore

/// D-day 배지. 앱·위젯 공통.
struct DueBadge: View {
    let due: Day?
    let today: Day

    var body: some View {
        let status = DueStatus(due: due, today: today)
        if let text = status.badge {
            Text(text)
                .font(.caption2.weight(.semibold).monospacedDigit())
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(color(status).opacity(0.15), in: Capsule())
                .foregroundStyle(color(status))
        }
    }

    private func color(_ s: DueStatus) -> Color {
        switch s {
        case .overdue: return .red
        case .today: return .orange
        case .soon: return .yellow
        case .later, .none: return .secondary
        }
    }
}
