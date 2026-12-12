//
//  AddExpenseFormModel.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-06-27.
//

import Foundation
import Observation

@MainActor
@Observable
final class AddExpenseFormModel {
	var amountDecimal: Decimal = 0
	var titleName: String = ""
	var date: Date = Date()
	var detail: String = ""
	var isRecurring = false
	var recurrenceFrequency: RecurrenceFrequency = .monthly

	var amountError: String?
	var titleError: String?

	let currencyCode: String

	init(currencyCode: String) {
		self.currencyCode = currencyCode
	}

	var canSave: Bool {
		amountDecimal > 0 &&
		!titleName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
	}

	func validated() -> (amount: Money, titleName: String, date: Date, detail: String?)? {
		amountError = nil
		titleError = nil

		let trimmedTitle = titleName.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmedTitle.isEmpty else {
			titleError = String(localized: Lexicon.enterTerm)
			return nil
		}
		guard amountDecimal > 0 else {
			amountError = String(localized: "Enter an amount.")
			return nil
		}
		let amount = Money(majorUnits: amountDecimal, currencyCode: currencyCode)
		let trimmedDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines)
		return (amount, trimmedTitle, date, trimmedDetail.isEmpty ? nil : trimmedDetail)
	}

	func reset() {
		amountDecimal = 0
		titleName = ""
		date = Date()
		detail = ""
		isRecurring = false
		recurrenceFrequency = .monthly
		amountError = nil
		titleError = nil
	}
}
