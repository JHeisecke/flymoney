//
//  AddExpenseViewModel.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-06-27.
//

import Foundation
import Observation

@MainActor
@Observable
final class AddExpenseViewModel {
	var form: AddExpenseFormModel
	private(set) var isSaving = false
	var saveError: String?
    var showPrivateBudgets = false
    var showMinesweeper = false
	private(set) var didJustSave = false
	private(set) var showFirstExpenseHelp = false
	private(set) var didSaveGuidedExpense = false

	private(set) var suggestions: [ExpenseTitle] = []
	private(set) var selectedTitleID: UUID?
	private var selectedTitleName: String?
	private(set) var budget: MonthSummary?
	private(set) var activeSeries: [RecurringSeries] = []
	var selectedSeriesID: UUID?
	private(set) var isLoadingSeries = false
	private(set) var isResolvingTitle = false
	private var seriesGeneration = 0
	private(set) var seriesLoadFailed = false
	private let seriesUseCases: (any RecurringSeriesUseCases)?
	private(set) var limitsByTitleID: [UUID: Money] = [:]

	private let addExpense: any AddExpenseUseCase
	private let hasExpenses: any HasExpensesUseCase
	private let seen: OnboardingSeenStore
	private var eligibilityGeneration = 0
	private let searchTitles: any SearchExpenseTitlesUseCase
	private let remainingBudget: any RemainingBudgetUseCase
	private let fetchLimits: any FetchEffectiveLimitsUseCase
	private let calendar: Calendar
	private let searchDebounce: Duration
	private var searchTask: Task<Void, Never>?

	init(addExpense: any AddExpenseUseCase,
		 hasExpenses: any HasExpensesUseCase,
		 searchTitles: any SearchExpenseTitlesUseCase,
		 remainingBudget: any RemainingBudgetUseCase,
		 fetchLimits: any FetchEffectiveLimitsUseCase,
		 currencyCode: String,
		 seriesUseCases: (any RecurringSeriesUseCases)? = nil,
		 seen: OnboardingSeenStore? = nil,
		 calendar: Calendar = .current,
		 defaults: UserDefaults = .standard,
		 onboardingKey: String = "firstExpenseHelpCompleted",
		 searchDebounce: Duration = .milliseconds(200)) {
		self.seen = seen ?? OnboardingSeenStore(defaults: defaults, firstExpenseKey: onboardingKey)
		self.seriesUseCases = seriesUseCases
		self.addExpense = addExpense
		self.hasExpenses = hasExpenses
		self.searchTitles = searchTitles
		self.remainingBudget = remainingBudget
		self.fetchLimits = fetchLimits
		self.calendar = calendar
		self.searchDebounce = searchDebounce
		self.form = AddExpenseFormModel(currencyCode: currencyCode)
	}

	func refreshFirstExpenseHelp() async {
		eligibilityGeneration += 1
		let generation = eligibilityGeneration
		guard !seen.firstExpenseCompleted else {
			showFirstExpenseHelp = false
			return
		}
		do {
			let exists = try await hasExpenses.execute()
			guard generation == eligibilityGeneration, !seen.firstExpenseCompleted else { return }
			if exists {
				finishFirstExpenseHelp()
			} else {
				showFirstExpenseHelp = true
			}
		} catch {
			// Keep the form available; a later refresh can retry.
		}
	}

	func finishFirstExpenseHelp() {
		eligibilityGeneration += 1
		seen.firstExpenseCompleted = true
		showFirstExpenseHelp = false
	}

	func search(_ query: String) {
		searchTask?.cancel()
		isResolvingTitle = true
		let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
		if selectedTitleID != nil && selectedTitleName?.compare(trimmed, options: [.caseInsensitive, .diacriticInsensitive], range: nil, locale: .current) != .orderedSame {
			selectedTitleName = nil
			seriesGeneration += 1; isLoadingSeries = false; seriesLoadFailed = false
			selectedTitleID = nil; activeSeries = []; selectedSeriesID = nil; budget = nil
		}
		guard !trimmed.isEmpty else {
			isResolvingTitle = false
			suggestions = []
			selectedTitleID = nil
			activeSeries = []; selectedSeriesID = nil; seriesLoadFailed = false
			budget = nil
			limitsByTitleID = [:]
			return
		}
		searchTask = Task { [searchDebounce, trimmed] in
			try? await Task.sleep(for: searchDebounce)
			guard !Task.isCancelled else { return }
			await performSearch(trimmed)
			if !Task.isCancelled { isResolvingTitle = false }
		}
	}

	private func performSearch(_ query: String) async {
		async let limitsTask = fetchLimits.execute(currentMonth)
		do {
			let fetched = try await searchTitles.execute(query: query)
            guard !Task.isCancelled else { return }
            suggestions = fetched
		} catch {
			suggestions = []
		}
		let limits = (try? await limitsTask) ?? [:]
        guard !Task.isCancelled else { return }
        limitsByTitleID = limits
		await updateBinding(forText: query)
	}

	func select(_ title: ExpenseTitle) async {
		form.titleName = title.name
		suggestions = []
		selectedTitleID = title.id
		selectedTitleName = title.name
		await loadSeries(for: title.id)
		await loadBudget(for: title.id)
	}

	private func updateBinding(forText text: String) async {
		if let match = suggestions.first(where: {
			$0.name.compare(text, options: [.caseInsensitive, .diacriticInsensitive], range: nil, locale: .current) == .orderedSame
		}) {
			selectedTitleID = match.id
			selectedTitleName = match.name
			await loadSeries(for: match.id)
			await loadBudget(for: match.id)
		} else {
			selectedTitleID = nil
			activeSeries = []; selectedSeriesID = nil; seriesLoadFailed = false
			budget = nil
		}
	}

	func loadSeries(for titleID: UUID) async {
		guard let seriesUseCases else { return }
		seriesGeneration += 1
		let generation = seriesGeneration
		isLoadingSeries = true
		defer { if generation == seriesGeneration { isLoadingSeries = false } }
		let previousSelection = selectedSeriesID
		activeSeries = []; selectedSeriesID = nil; seriesLoadFailed = false
		do {
			let values = try await seriesUseCases.active(titleID: titleID)
			guard generation == seriesGeneration, selectedTitleID == titleID, !Task.isCancelled else { return }
			activeSeries = values.sorted { $0.nextDate < $1.nextDate }
			if let previousSelection, values.contains(where: { $0.id == previousSelection }) { selectedSeriesID = previousSelection }
			else if values.count == 1 { selectedSeriesID = values[0].id }
		} catch { if generation == seriesGeneration && selectedTitleID == titleID { seriesLoadFailed = true } }
	}

	func updateFrequency(_ frequency: RecurrenceFrequency, for id: UUID) async -> Bool {
		guard let seriesUseCases, var series = activeSeries.first(where: { $0.id == id }) else { return false }
		series.frequency = frequency
		do {
			try await seriesUseCases.save(series)
			if let index = activeSeries.firstIndex(where: { $0.id == id }) { activeSeries[index] = series }
			return true
		} catch {
			return false
		}
	}

	private func loadBudget(for titleID: UUID) async {
		let summary = try? await remainingBudget.execute(titleID: titleID, month: currentMonth)
        guard selectedTitleID == titleID, !Task.isCancelled else { return }
        budget = summary
	}

	private var currentMonth: CalendarMonth {
		CalendarMonth.containing(.now, using: calendar)
	}

	func save() async {
        guard !isSaving, !isLoadingSeries, !isResolvingTitle, !showPrivateBudgets, !showMinesweeper,
			activeSeries.count <= 1 || selectedSeriesID != nil else { return }
        switch EasterEggDestination.resolve(amount: form.amountDecimal, category: form.titleName) {
        case .privateBudgets:
            searchTask?.cancel()
            form.reset()
            suggestions = []
            selectedTitleID = nil
            budget = nil
            limitsByTitleID = [:]
            saveError = nil
            didJustSave = false
            showPrivateBudgets = true
            return
        case .minesweeper:
            guard form.canSave else { return }
            searchTask?.cancel()
            suggestions = []
            saveError = nil
            didJustSave = false
            didSaveGuidedExpense = false
            showMinesweeper = true
            return
        case nil:
            break
        }
        await persistExpense()
    }

    func saveMinesweeperExpense() async {
        guard showMinesweeper, !isSaving else { return }
        await persistExpense()
        if didJustSave { showMinesweeper = false }
    }

    private func persistExpense() async {
		guard let clean = form.validated() else { return }
		isSaving = true
		defer { isSaving = false }
		saveError = nil
		do {
			if let selectedSeriesID, activeSeries.contains(where: { $0.id == selectedSeriesID }) {
				_ = try await addExpense.execute(amount: clean.amount, titleName: clean.titleName, date: clean.date, detail: clean.detail, seriesID: selectedSeriesID)
			} else {
				_ = try await addExpense.execute(
					amount: clean.amount, titleName: clean.titleName, date: clean.date, detail: clean.detail, frequency: activeSeries.isEmpty && !seriesLoadFailed && form.isRecurring ? form.recurrenceFrequency : nil)
			}
			didSaveGuidedExpense = showFirstExpenseHelp
			finishFirstExpenseHelp()
			searchTask?.cancel()
			form.reset()
			suggestions = []
			selectedTitleID = nil
			activeSeries = []; selectedSeriesID = nil; seriesLoadFailed = false
			budget = nil
			limitsByTitleID = [:]
			didJustSave = true
		} catch {
			saveError = String(localized: "Couldn\u{2019}t save. Try again.")
		}
	}

	func clearSavedFlag() {
		didJustSave = false
	}

	/// Re-fetches the currently-shown budget/limits without disturbing the
	/// in-progress form — for when something outside this screen (a statement
	/// import) may have changed a title's spend.
	func refreshAfterExternalChange() async {
		await refreshFirstExpenseHelp()
		if let selectedTitleID {
			await loadSeries(for: selectedTitleID)
			await loadBudget(for: selectedTitleID)
		}
		limitsByTitleID = (try? await fetchLimits.execute(currentMonth)) ?? [:]
	}
}
