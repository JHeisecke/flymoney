//
//  ExpenseRowView.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-06-27.
//

import SwiftUI

struct ExpenseRowView: View {
	let row: HistoryRow
    let prioritizeTitle: Bool
	private let showsRecordedDate: Bool

    init(row: HistoryRow, prioritizeTitle: Bool = true, showsRecordedDate: Bool = false) {
        self.row = row
        self.prioritizeTitle = prioritizeTitle
		self.showsRecordedDate = showsRecordedDate
    }

	var body: some View {
		ExpenseListRow(
			title: prioritizeTitle ? row.titleName : row.detail ?? row.titleName,
			subtitle: showsRecordedDate
				? row.date.formatted(.dateTime.day().month(.abbreviated))
				: row.date.formatted(date: .omitted, time: .shortened),
			detail: prioritizeTitle ? row.detail : nil,
			amount: row.amount
		)
	}
}

struct ExpenseListRow: View {
	let title: String
	let subtitle: String
	let detail: String?
	let amount: Money

	var body: some View {
		HStack(alignment: .center) {
			VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(title)
					.font(Theme.Typography.body16)
					.foregroundStyle(Theme.Colors.ink)
				Text(subtitle)
					.font(Theme.Typography.caption12)
					.foregroundStyle(Theme.Colors.inkTertiary)
				if let detail, !detail.isEmpty {
					Text(detail)
						.font(Theme.Typography.caption12)
						.foregroundStyle(Theme.Colors.inkTertiary)
						.lineLimit(1)
						.truncationMode(.tail)
				}
			}
			Spacer()
			Text(amount.formatted())
				.font(Theme.Typography.title16)
                .foregroundStyle(amount.minorUnits < 0 ? Theme.Colors.success : Theme.Colors.ink)
				.monospacedDigit()
		}
		.padding(.vertical, Theme.Spacing.s14)
		.padding(.horizontal, Theme.Spacing.xxl)
		.background(Theme.Colors.card)
	}
}

extension View {
	func expenseListRowStyle() -> some View {
		self
			.listRowInsets(EdgeInsets())
			.listRowSeparator(.visible, edges: .bottom)
			.listRowSeparatorTint(Theme.Colors.borderDivider)
			.listRowBackground(Theme.Colors.card)
	}
}
