//
//  SwiftDataRecurringSeriesRepository.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-12-12.
//

import Foundation
import SwiftData

@ModelActor
actor SwiftDataRecurringSeriesRepository: RecurringSeriesRepository {
	func all() async throws -> [RecurringSeries] {
		try modelContext.fetch(FetchDescriptor<RecurringSeriesModel>()).compactMap { $0.entity() }
	}
	func active(titleID: UUID) async throws -> [RecurringSeries] {
		let status = RecurringSeries.Status.active.rawValue
		return try modelContext.fetch(FetchDescriptor<RecurringSeriesModel>(predicate: #Predicate { $0.titleID == titleID && $0.status == status })).compactMap { $0.entity() }
	}
	func find(id: UUID?, originExpenseID: UUID) async throws -> RecurringSeries? {
		var origin = FetchDescriptor<RecurringSeriesModel>(predicate: #Predicate { $0.originExpenseID == originExpenseID })
		origin.fetchLimit = 1
		if let value = try modelContext.fetch(origin).first { return value.entity() }
		guard let id else { return nil }
		var descriptor = FetchDescriptor<RecurringSeriesModel>(predicate: #Predicate { $0.id == id })
		descriptor.fetchLimit = 1
		return try modelContext.fetch(descriptor).first?.entity()
	}
	func contains(originExpenseID: UUID) async throws -> Bool {
		var descriptor = FetchDescriptor<RecurringSeriesModel>(predicate: #Predicate { $0.originExpenseID == originExpenseID })
		descriptor.fetchLimit = 1
		return try !modelContext.fetch(descriptor).isEmpty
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
