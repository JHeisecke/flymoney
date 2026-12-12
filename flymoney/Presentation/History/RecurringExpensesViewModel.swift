//
//  RecurringExpensesViewModel.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-11-07.
//

import Foundation
import Observation

@MainActor
@Observable
final class RecurringExpensesViewModel {
	struct MonthSection: Identifiable {
		let id: CalendarMonth
		let start: Date
		let rows: [HistoryRow]
	}

	enum Phase {
		case loading
		case loaded([MonthSection])
		case failed
	}

	private(set) var phase = Phase.loading
	private(set) var series: [RecurringSeries] = []
	private(set) var titleNames: [UUID: String] = [:]
	private let seriesUseCases: any RecurringSeriesUseCases
	private let fetchExpenses: any FetchRecurringExpensesUseCase
	private let fetchTitles: any FetchExpenseTitlesUseCase
	private let calendar: Calendar

	init(
		fetchExpenses: any FetchRecurringExpensesUseCase,
		fetchTitles: any FetchExpenseTitlesUseCase,
		seriesUseCases: any RecurringSeriesUseCases,
		calendar: Calendar = .current
	) {
		self.fetchExpenses = fetchExpenses
		self.fetchTitles = fetchTitles
		self.seriesUseCases = seriesUseCases
		self.calendar = calendar
	}

	func save(_ value: RecurringSeries) async throws {
		try await seriesUseCases.save(value)
		await load()
	}

	func load() async {
		phase = .loading
		do {
			let titles = try await fetchTitles.execute()
			let fetchedExpenses = try await fetchExpenses.execute()
			guard !Task.isCancelled else { return }

			let titlesByID = Dictionary(uniqueKeysWithValues: titles.map { ($0.id, $0.name) })
			titleNames = titlesByID
			series = try await seriesUseCases.all().sorted { $0.nextDate < $1.nextDate }
			let linkedIDs = Set(series.map(\.originExpenseID))
			let expenses = fetchedExpenses.filter { !linkedIDs.contains($0.id) && $0.recurringSeriesID == nil }
			let grouped = Dictionary(grouping: expenses) { CalendarMonth.containing($0.date, using: calendar) }
			let sections = grouped.sorted { $0.key.key > $1.key.key }.map { month, expenses in
				let rows = expenses.map { expense in
					HistoryRow(
						id: expense.id,
						titleID: expense.titleID,
						titleName: titlesByID[expense.titleID] ?? String(localized: Lexicon.untitled),
						amount: expense.amount,
						date: expense.date,
						detail: expense.detail,
						isRecurring: expense.isRecurring
					)
				}
				return MonthSection(id: month, start: month.interval(using: calendar).start, rows: rows)
			}
			phase = .loaded(sections)
		} catch {
			guard !Task.isCancelled else { return }
			phase = .failed
		}
	}
}
