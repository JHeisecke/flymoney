//
//  RecurringSeriesUseCases.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-12-12.
//

import Foundation

protocol RecurringSeriesUseCases: Sendable {
	func all() async throws -> [RecurringSeries]
	func active(titleID: UUID) async throws -> [RecurringSeries]
	func contains(originExpenseID: UUID) async throws -> Bool
	func save(_ series: RecurringSeries) async throws
}

extension RecurringSeriesUseCases {
	func active(titleID: UUID) async throws -> [RecurringSeries] { try await all().filter { $0.titleID == titleID && $0.status == .active } }
}

struct RecurringSeriesUseCasesImpl: RecurringSeriesUseCases {
	let repository: any RecurringSeriesRepository
	func active(titleID: UUID) async throws -> [RecurringSeries] { try await repository.active(titleID: titleID) }
	func all() async throws -> [RecurringSeries] { try await repository.all() }
	func contains(originExpenseID: UUID) async throws -> Bool { try await repository.contains(originExpenseID: originExpenseID) }
	func save(_ series: RecurringSeries) async throws { try await repository.save(series) }
}
