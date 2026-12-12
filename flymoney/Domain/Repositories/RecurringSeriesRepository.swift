//
//  RecurringSeriesRepository.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-12-12.
//

import Foundation

protocol RecurringSeriesRepository: Sendable {
	func all() async throws -> [RecurringSeries]
	func active(titleID: UUID) async throws -> [RecurringSeries]
	func find(id: UUID?, originExpenseID: UUID) async throws -> RecurringSeries?
	func contains(originExpenseID: UUID) async throws -> Bool
	func save(_ series: RecurringSeries) async throws
}

extension RecurringSeriesRepository {
	func active(titleID: UUID) async throws -> [RecurringSeries] { try await all().filter { $0.titleID == titleID && $0.status == .active } }
	func find(id: UUID?, originExpenseID: UUID) async throws -> RecurringSeries? { try await all().first { $0.id == id || $0.originExpenseID == originExpenseID } }
}
