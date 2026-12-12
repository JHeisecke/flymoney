//
//  RecurringSeriesRepository.swift
//  flymoney
//

import Foundation

protocol RecurringSeriesRepository: Sendable {
	func all() async throws -> [RecurringSeries]
	func save(_ series: RecurringSeries) async throws
}
