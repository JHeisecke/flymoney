//
//  SwiftDataRecurringSeriesRepository.swift
//  flymoney
//

import Foundation
import SwiftData

@ModelActor
actor SwiftDataRecurringSeriesRepository: RecurringSeriesRepository {
	func all() async throws -> [RecurringSeries] {
		try modelContext.fetch(FetchDescriptor<RecurringSeriesModel>()).compactMap { $0.entity() }
	}
	func save(_ series: RecurringSeries) async throws {
		let id = series.id
		let descriptor = FetchDescriptor<RecurringSeriesModel>(predicate: #Predicate { $0.id == id })
		if let model = try modelContext.fetch(descriptor).first {
			model.titleID = series.titleID; model.amountMinorUnits = series.amount.minorUnits
			model.currencyCode = series.amount.currencyCode; model.frequency = series.frequency.rawValue
			model.nextDate = series.nextDate; model.anchorDay = series.anchorDay; model.status = series.status.rawValue
		} else {
			let originID = series.originExpenseID
			let existing = FetchDescriptor<RecurringSeriesModel>(predicate: #Predicate { $0.originExpenseID == originID })
			guard try modelContext.fetch(existing).isEmpty else { throw RecurringSeriesError.alreadyConfigured }
			modelContext.insert(RecurringSeriesModel(series))
		}
		do { try modelContext.save() } catch { modelContext.rollback(); throw error }
	}
}

enum RecurringSeriesError: Error { case alreadyConfigured }
