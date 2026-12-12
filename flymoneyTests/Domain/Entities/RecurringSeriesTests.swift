//
//  RecurringSeriesTests.swift
//  flymoneyTests
//
//  Created by Javier Heisecke on 2026-12-12.
//

import Foundation
import Testing
@testable import flymoney

@Suite("Recurrence calendar", .tags(.entity))
struct RecurringSeriesTests {
	private var calendar: Calendar {
		var value = Calendar(identifier: .gregorian)
		value.timeZone = TimeZone(secondsFromGMT: 0)!
		return value
	}
	private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
		calendar.date(from: DateComponents(year: year, month: month, day: day))!
	}
	@Test("Monthly dates clamp short months while retaining the anchor")
	func monthlyAnchor() {
		let february = RecurrenceFrequency.monthly.next(after: date(2025, 1, 31), anchorDay: 31, calendar: calendar)
		#expect(february == date(2025, 2, 28))
		#expect(RecurrenceFrequency.monthly.next(after: february, anchorDay: 31, calendar: calendar) == date(2025, 3, 31))
		#expect(RecurrenceFrequency.monthly.next(after: date(2024, 1, 31), anchorDay: 31, calendar: calendar) == date(2024, 2, 29))
	}
	@Test("Fixed weekly intervals advance by calendar days")
	func weeklyIntervals() {
		#expect(RecurrenceFrequency.weekly.next(after: date(2025, 1, 31), anchorDay: 31, calendar: calendar) == date(2025, 2, 7))
		#expect(RecurrenceFrequency.fortnightly.next(after: date(2025, 1, 31), anchorDay: 31, calendar: calendar) == date(2025, 2, 14))
	}
	@Test("Annual recurrence clamps leap day")
	func leapDay() {
		#expect(RecurrenceFrequency.yearly.next(after: date(2024, 2, 29), anchorDay: 29, calendar: calendar) == date(2025, 2, 28))
	}
}
