//
//  RecurringSeries.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-12-12.
//

import Foundation

enum RecurrenceFrequency: String, CaseIterable, Codable, Sendable, Identifiable {
	case weekly, fortnightly, monthly, yearly
	var id: String { rawValue }

	func next(after date: Date, anchorDay: Int, calendar: Calendar = .current) -> Date {
		switch self {
		case .weekly: return calendar.date(byAdding: .day, value: 7, to: date) ?? date
		case .fortnightly: return calendar.date(byAdding: .day, value: 14, to: date) ?? date
		case .monthly, .yearly:
			let unit: Calendar.Component = self == .monthly ? .month : .year
			var parts = calendar.dateComponents([.era, .year, .month, .hour, .minute, .second], from: date)
			parts.day = 1
			guard let first = calendar.date(from: parts), let target = calendar.date(byAdding: unit, value: 1, to: first),
				let days = calendar.range(of: .day, in: .month, for: target) else { return date }
			return calendar.date(bySetting: .day, value: min(anchorDay, days.count), of: target) ?? target
		}
	}
}

struct RecurringSeries: Identifiable, Sendable {
	var id: UUID = UUID()
	var originExpenseID: UUID
	var titleID: UUID
	var amount: Money
	var frequency: RecurrenceFrequency
	var nextDate: Date
	var anchorDay: Int
	var status: Status = .active
	enum Status: String, Sendable { case active, paused, finished }
}

