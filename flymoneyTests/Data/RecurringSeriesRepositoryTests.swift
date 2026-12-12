//
//  RecurringSeriesRepositoryTests.swift
//  flymoneyTests
//
//  Created by Javier Heisecke on 2026-12-12.
//

import Foundation
import Testing
@testable import flymoney

@Suite("Recurring series persistence", .tags(.persistence))
struct RecurringSeriesRepositoryTests {
	@Test("Editing or deleting the originating expense preserves the series and other expenses")
	func independentSeries() async throws {
		let container = try TestSupport.makeContainer()
		let expenses = SwiftDataExpenseRepository(modelContainer: container)
		let series = SwiftDataRecurringSeriesRepository(modelContainer: container)
		let title = UUID()
		var first = Expense(amount: Money(minorUnits: 100, currencyCode: "USD"), titleID: title, date: .now, isRecurring: true)
		first.newSeriesFrequency = .monthly
		let other = Expense(amount: Money(minorUnits: 200, currencyCode: "USD"), titleID: title, date: .now, isRecurring: true)
		try await expenses.add(first)
		try await expenses.add(other)
		var stored = try #require(await series.all().first)
		#expect(stored.originExpenseID == first.id)
		stored.amount = Money(minorUnits: 999, currencyCode: "EUR")
		stored.status = .paused
		try await series.save(stored)
		first.amount = Money(minorUnits: 300, currencyCode: "USD")
		first.newSeriesFrequency = nil
		try await expenses.update(first)
		try await expenses.delete(id: first.id)
		let reader = SwiftDataRecurringSeriesRepository(modelContainer: container)
		let saved = try #require(await reader.all().first)
		#expect(saved.amount == Money(minorUnits: 999, currencyCode: "EUR"))
		#expect(saved.status == .paused)
		#expect(try await expenses.recurringExpenses().map(\.id) == [other.id])
	}
	@Test("A payment retains its chosen series without changing either series")
	func linkedPayment() async throws {
		let container = try TestSupport.makeContainer()
		let expenses = SwiftDataExpenseRepository(modelContainer: container)
		let repository = SwiftDataRecurringSeriesRepository(modelContainer: container)
		let title = UUID(), now = Date()
		let first = RecurringSeries(originExpenseID: UUID(), titleID: title, amount: Money(minorUnits: 100, currencyCode: "USD"), frequency: .weekly, nextDate: now, anchorDay: 1)
		let second = RecurringSeries(originExpenseID: UUID(), titleID: title, amount: first.amount, frequency: .monthly, nextDate: now, anchorDay: 1)
		try await repository.save(first); try await repository.save(second)
		var payment = Expense(amount: first.amount, titleID: title, date: now, isRecurring: true)
		payment.recurringSeriesID = second.id
		try await expenses.add(payment)
		#expect(try await expenses.recurringSeriesID(forExpenseID: payment.id) == second.id)
		#expect(try await repository.find(id: second.id, originExpenseID: payment.id)?.id == second.id)
		#expect(try await repository.all().count == 2)
		#expect(try await repository.find(id: second.id, originExpenseID: payment.id)?.nextDate == now)
	}
	@Test("A legacy expense cannot be converted twice")
	func conversionIsIdempotent() async throws {
		let container = try TestSupport.makeContainer()
		let repository = SwiftDataRecurringSeriesRepository(modelContainer: container)
		let origin = UUID()
		let first = RecurringSeries(originExpenseID: origin, titleID: UUID(), amount: Money(minorUnits: 100, currencyCode: "USD"), frequency: .monthly, nextDate: .now, anchorDay: 1)
		try await repository.save(first)
		var second = first
		second.id = UUID()
		await #expect(throws: RecurringSeriesError.self) { try await repository.save(second) }
		#expect(try await repository.all().count == 1)
	}
	@Test("Deleting a category deletes its series while retaining unrelated series")
	func deletingCategory() async throws {
		let container = try TestSupport.makeContainer()
		let titles = SwiftDataExpenseTitleRepository(modelContainer: container, defaultCurrencyCode: "USD")
		let repository = SwiftDataRecurringSeriesRepository(modelContainer: container)
		let title = ExpenseTitle(name: "Rent")
		try await titles.upsert(title)
		let one = RecurringSeries(originExpenseID: UUID(), titleID: title.id, amount: Money(minorUnits: 100, currencyCode: "USD"), frequency: .monthly, nextDate: .now, anchorDay: 1)
		let other = RecurringSeries(originExpenseID: UUID(), titleID: UUID(), amount: one.amount, frequency: .weekly, nextDate: .now, anchorDay: 1)
		try await repository.save(one)
		try await repository.save(other)
		try await titles.delete(id: title.id)
		let reader = SwiftDataRecurringSeriesRepository(modelContainer: container)
		#expect(try await reader.all().map(\.id) == [other.id])
	}

	@Test("Adding recurrence while editing an expense saves both changes")
	func recurrenceOnEdit() async throws {
		let container = try TestSupport.makeContainer()
		let expenses = SwiftDataExpenseRepository(modelContainer: container)
		let reader = SwiftDataRecurringSeriesRepository(modelContainer: container)
		var expense = Expense(amount: Money(minorUnits: 100, currencyCode: "USD"), titleID: UUID(), date: .now)
		try await expenses.add(expense)
		expense.amount = Money(minorUnits: 250, currencyCode: "USD")
		expense.isRecurring = true
		expense.newSeriesFrequency = .fortnightly
		try await expenses.update(expense)
		let saved = try #require(await reader.all().first)
		#expect(saved.originExpenseID == expense.id)
		#expect(saved.frequency == .fortnightly)
		#expect(saved.amount == expense.amount)
		#expect(try await expenses.recurringExpenses().first?.amount == expense.amount)
	}

}
