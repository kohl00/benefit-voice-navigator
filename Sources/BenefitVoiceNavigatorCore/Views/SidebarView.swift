import SwiftUI

struct SidebarView: View {
    @ObservedObject var store: NavigatorStore

    var body: some View {
        List {
            Section {
                ForEach(store.members) { member in
                    let triage = store.routedCallTriage(for: member)
                    let badge = store.routedCallQueueBadge(for: member)
                    Button {
                        store.selectMember(member.id)
                    } label: {
                        SidebarMemberRow(
                            member: member,
                            triage: triage,
                            badge: badge,
                            isSelected: store.selectedMemberID == member.id
                        )
                    }
                    .buttonStyle(.plain)
                        .contentShape(Rectangle())
                        .listRowBackground(
                            RoundedRectangle(cornerRadius: 7)
                                .fill(store.selectedMemberID == member.id ? Color.accentColor.opacity(0.16) : Color.clear)
                                .padding(.vertical, 1)
                        )
                    .contextMenu {
                        if badge.isClosed {
                            Button("Reopen Routed Call") {
                                store.reopenRoutedCall(member.id)
                            }
                        } else {
                            Button("Select Member") {
                                store.selectMember(member.id)
                            }
                        }
                    }
                }
            } header: {
                SidebarSectionHeader(
                    title: "Routed Calls",
                    detail: store.routedCallQueueProgressSummary
                )
            }

            Section("Procedures") {
                ForEach(store.procedures) { procedure in
                    Button {
                        store.selectProcedure(procedure.code)
                    } label: {
                        SidebarProcedureRow(
                            procedure: procedure,
                            isSelected: store.selectedProcedureCode == procedure.code
                        )
                    }
                    .buttonStyle(.plain)
                        .contentShape(Rectangle())
                        .listRowBackground(
                            RoundedRectangle(cornerRadius: 7)
                                .fill(store.selectedProcedureCode == procedure.code ? Color.accentColor.opacity(0.16) : Color.clear)
                                .padding(.vertical, 1)
                        )
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("Benefit Queue")
    }
}

private struct SidebarSectionHeader: View {
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
            Spacer(minLength: 8)
            Text(detail)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

private struct SidebarMemberRow: View {
    let member: MemberProfile
    let triage: RoutedCallTriage
    let badge: RoutedCallQueueBadge
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Image(systemName: badge.isClosed ? badge.systemImage : "phone.connection")
                    .foregroundStyle(iconColor)
                    .frame(width: 16)
                Text(member.displayName)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                Spacer()
                TriageStatusBadge(badge: badge, status: triage.coverageStatus)
            }
            Text("CPT \(triage.serviceCode) · \(member.callReason)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var iconColor: Color {
        if badge.isClosed { return .green }
        return isSelected ? Color.accentColor : .secondary
    }
}

private struct TriageStatusBadge: View {
    let badge: RoutedCallQueueBadge
    let status: CoverageStatus?

    var body: some View {
        Text(badge.title)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.12)))
            .lineLimit(1)
    }

    private var color: Color {
        if badge.isClosed { return .green }
        switch status {
        case .covered: return .green
        case .conditional: return .orange
        case .excluded: return .red
        case .needsReview: return .purple
        case nil: return .secondary
        }
    }
}

private struct SidebarProcedureRow: View {
    let procedure: Procedure
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "cross.case")
                .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                .frame(width: 16)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(procedure.codeSystem) \(procedure.code)")
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                Text(procedure.name)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
