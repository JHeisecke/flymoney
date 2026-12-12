//
//  RecurringSeriesModel.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-12-12.
//

import Foundation
import SwiftData

@Model
final class RecurringSeriesModel {
	@Attribute(.unique) var id: UUID
	var originExpenseID: UUID
	var titleID: UUID
	var amountMinorUnits: Int
	var currencyCode: String
	var frequency: String
	var nextDate: Date
	var anchorDay: Int
	var status: String

	init(_ series: RecurringSeries) {
		id = series.id; originExpenseID = series.originExpenseID; titleID = series.titleID
		amountMinorUnits = series.amount.minorUnits; currencyCode = series.amount.currencyCode
		frequency = series.frequency.rawValue; nextDate = series.nextDate
		anchorDay = series.anchorDay; status = series.status.rawValue
	}
	func entity() -> RecurringSeries? {
		guard let frequency = RecurrenceFrequency(rawValue: frequency), let status = RecurringSeries.Status(rawValue: status) else { return nil }
		return RecurringSeries(id: id, originExpenseID: originExpenseID, titleID: titleID,
			amount: Money(minorUnits: amountMinorUnits, currencyCode: currencyCode), frequency: frequency,
			nextDate: nextDate, anchorDay: anchorDay, status: status)
	}
}
