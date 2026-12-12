//
//  RecurringSeriesUseCases.swift
//  flymoney
//

import Foundation

protocol RecurringSeriesUseCases: Sendable {
	func all() async throws -> [RecurringSeries]
	func save(_ series: RecurringSeries) async throws
}

struct RecurringSeriesUseCasesImpl: RecurringSeriesUseCases {
	let repository: any RecurringSeriesRepository
	func all() async throws -> [RecurringSeries] { try await repository.all() }
	func save(_ series: RecurringSeries) async throws { try await repository.save(series) }
}
