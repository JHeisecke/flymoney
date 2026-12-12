//
//  AppAssembly.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-06-26.
//

import StatementParsing
import StatementParsingPDFKit
import SwiftData
import SwiftUI

@MainActor
final class AppAssembly {
	let onboardingSeen = OnboardingSeenStore()
	private let container: ModelContainer
	private let currencyProvider: CurrencyProvider
	private let expenseRepo: ExpenseRepository
	private let titleRepo: ExpenseTitleRepository
	private let titleLimitRepo: TitleLimitRepository
	private let titleAliasRepo: TitleAliasRepository
	private let budgetUseCases: any BudgetUseCases
	private let savedBudgetUseCases: any SavedBudgetUseCases
	private let statementImportWriter: StatementImportWriter

	private let statementExtractor: StatementTextExtracting
	private let statementKindDetector: StatementKindDetector
	private let statementProfileMatcher: StatementProfileMatcher
	private let statementProfileRepository: StatementProfileRepository
	private let statementRowParser: StatementRowParser

	init() throws {
		container = try SwiftDataStack.makeContainer()
		let provider = LocaleCurrencyProvider()
		currencyProvider = provider
		expenseRepo = SwiftDataExpenseRepository(
			modelContainer: container
		)
		titleRepo = SwiftDataExpenseTitleRepository(
			modelContainer: container, defaultCurrencyCode: provider.defaultCurrencyCode
		)
		titleLimitRepo = SwiftDataTitleLimitRepository(
			modelContainer: container, defaultCurrencyCode: provider.defaultCurrencyCode
		)
		titleAliasRepo = SwiftDataTitleAliasRepository(modelContainer: container)
		statementImportWriter = SwiftDataStatementImportWriter(modelContainer: container)
		budgetUseCases = BudgetUseCasesImpl(
			repository: SwiftDataBudgetRepository(
				modelContainer: container, currencyCode: provider.defaultCurrencyCode),
			templates: BundledBudgetTemplateRepository())

		savedBudgetUseCases = SavedBudgetUseCasesImpl(
            repository: SwiftDataSavedBudgetRepository(modelContainer: container),
            titles: titleRepo, limits: titleLimitRepo, currencyProvider: provider,
            budgets: budgetUseCases, templates: BundledBudgetTemplateRepository())

        statementExtractor = PDFKitStatementTextExtractor()
		statementKindDetector = DefaultStatementKindDetector()
		statementProfileMatcher = DefaultStatementProfileMatcher()
		statementProfileRepository = BundledStatementProfileRepository()
		statementRowParser = DefaultStatementRowParser()
	}

	func makeAddExpenseUseCase() -> any AddExpenseUseCase {
		AddExpenseUseCaseImpl(expenses: expenseRepo, titles: titleRepo)
	}

	func makeFetchExpensesForMonthUseCase() -> any FetchExpensesForMonthUseCase {
		FetchExpensesForMonthUseCaseImpl(expenses: expenseRepo)
	}

	func makeRemainingBudgetUseCase() -> any RemainingBudgetUseCase {
		RemainingBudgetUseCaseImpl(expenses: expenseRepo, limits: titleLimitRepo)
	}

	func makeSearchExpenseTitlesUseCase() -> any SearchExpenseTitlesUseCase {
		SearchExpenseTitlesUseCaseImpl(titles: titleRepo)
	}

	func makeUpsertExpenseTitleUseCase() -> any UpsertExpenseTitleUseCase {
		UpsertExpenseTitleUseCaseImpl(titles: titleRepo)
	}

	func makeDeleteExpenseUseCase() -> any DeleteExpenseUseCase {
		DeleteExpenseUseCaseImpl(expenses: expenseRepo)
	}

	func makeUpdateExpenseUseCase() -> any UpdateExpenseUseCase {
		UpdateExpenseUseCaseImpl(expenses: expenseRepo, titles: titleRepo)
	}

	func makeExportMonthUseCase() -> any ExportMonthUseCase {
		ExportMonthUseCaseImpl(
			expenses: expenseRepo, titles: titleRepo, limits: titleLimitRepo,
			currencyProvider: currencyProvider)
	}

	func makeFetchExpenseTitlesUseCase() -> any FetchExpenseTitlesUseCase {
		FetchExpenseTitlesUseCaseImpl(titles: titleRepo)
	}

	func makeDeleteExpenseTitleUseCase() -> any DeleteExpenseTitleUseCase {
		DeleteExpenseTitleUseCaseImpl(
			titles: titleRepo, expenses: expenseRepo, limits: titleLimitRepo, aliases: titleAliasRepo)
	}

	func makeSetTitleLimitUseCase() -> any SetTitleLimitUseCase {
		SetTitleLimitUseCaseImpl(limits: titleLimitRepo)
	}

	func makeFetchEffectiveLimitsUseCase() -> any FetchEffectiveLimitsUseCase {
		FetchEffectiveLimitsUseCaseImpl(limits: titleLimitRepo)
	}

	func makeAllTitlesManagementViewModel(
		month: CalendarMonth = CalendarMonth.containing(.now, using: .current)
	) -> AllTitlesManagementViewModel {
		AllTitlesManagementViewModel(
			fetchTitles: makeFetchExpenseTitlesUseCase(),
			deleteTitle: makeDeleteExpenseTitleUseCase(),
			deleteExpense: makeDeleteExpenseUseCase(),
			expenses: expenseRepo,
			upsertTitle: makeUpsertExpenseTitleUseCase(),
			setTitleLimit: makeSetTitleLimitUseCase(),
			fetchLimits: makeFetchEffectiveLimitsUseCase(),
			fetchExpenses: makeFetchExpensesForMonthUseCase(),
			currencyCode: currencyProvider.defaultCurrencyCode,
			month: month)
	}

	func makeTitlesViewModel() -> TitlesViewModel {
		TitlesViewModel(
			fetchTitles: makeFetchExpenseTitlesUseCase(),
			upsertTitle: makeUpsertExpenseTitleUseCase(),
			deleteTitle: makeDeleteExpenseTitleUseCase(),
			deleteExpense: makeDeleteExpenseUseCase(),
			fetchExpenses: makeFetchExpensesForMonthUseCase(),
			fetchLimits: makeFetchEffectiveLimitsUseCase(),
			setTitleLimit: makeSetTitleLimitUseCase(),
			currencyCode: currencyProvider.defaultCurrencyCode)
	}

	func makeAddExpenseViewModel() -> AddExpenseViewModel {
		AddExpenseViewModel(
			addExpense: makeAddExpenseUseCase(),
			hasExpenses: HasExpensesUseCaseImpl(expenses: expenseRepo),
			searchTitles: makeSearchExpenseTitlesUseCase(),
			remainingBudget: makeRemainingBudgetUseCase(),
			fetchLimits: makeFetchEffectiveLimitsUseCase(),
			currencyCode: currencyProvider.defaultCurrencyCode,
			seriesUseCases: recurringSeries(), seen: onboardingSeen)
	}

	func makeHistoryViewModel() -> HistoryViewModel {
		HistoryViewModel(
			fetchExpenses: makeFetchExpensesForMonthUseCase(),
			fetchTitles: makeFetchExpenseTitlesUseCase(),
			deleteExpense: makeDeleteExpenseUseCase(),
			updateExpense: makeUpdateExpenseUseCase(),
			searchTitles: makeSearchExpenseTitlesUseCase(),
			fetchLimits: makeFetchEffectiveLimitsUseCase(),
			currencyCode: currencyProvider.defaultCurrencyCode)
	}

	func hasSavedRecurringExpense() async throws -> Bool {
		try await expenseRepo.hasRecurringExpenses()
	}

	func recurringSeries() -> any RecurringSeriesUseCases {
		RecurringSeriesUseCasesImpl(repository: SwiftDataRecurringSeriesRepository(modelContainer: container))
	}

	func series(forExpenseID id: UUID) async throws -> RecurringSeries? {
		let seriesID = try await expenseRepo.recurringSeriesID(forExpenseID: id)
		let repository = SwiftDataRecurringSeriesRepository(modelContainer: container)
		return try await repository.find(id: seriesID, originExpenseID: id)
	}

	func hasRecurringSeries(originExpenseID: UUID) async throws -> Bool {
		let useCases = RecurringSeriesUseCasesImpl(repository: SwiftDataRecurringSeriesRepository(modelContainer: container))
		return try await useCases.contains(originExpenseID: originExpenseID)
	}

	func makeRecurringExpensesViewModel() -> RecurringExpensesViewModel {
		RecurringExpensesViewModel(
			fetchExpenses: FetchRecurringExpensesUseCaseImpl(expenses: expenseRepo),
			fetchTitles: makeFetchExpenseTitlesUseCase(),
			seriesUseCases: RecurringSeriesUseCasesImpl(repository: SwiftDataRecurringSeriesRepository(modelContainer: container)))
	}

	func makeParseStatementUseCase() -> any ParseStatementUseCase {
		ParseStatementUseCaseImpl(
			extractor: statementExtractor,
			kindDetector: statementKindDetector,
			profileMatcher: statementProfileMatcher,
			profileRepository: statementProfileRepository,
			rowParser: statementRowParser,
			expenses: expenseRepo,
			titles: titleRepo,
			aliases: titleAliasRepo,
			currencyProvider: currencyProvider
		)
	}

	func makeCommitStatementImportUseCase() -> any CommitStatementImportUseCase {
		CommitStatementImportUseCaseImpl(writer: statementImportWriter, currencyProvider: currencyProvider)
	}

	func makeImportStatementViewModel() -> ImportStatementViewModel {
		ImportStatementViewModel(
			parseStatement: makeParseStatementUseCase(),
			commitStatementImport: makeCommitStatementImportUseCase(),
			fetchTitles: makeFetchExpenseTitlesUseCase(),
			profileRepository: statementProfileRepository,
			fetchLimits: makeFetchEffectiveLimitsUseCase()
		)
	}

	func makeImportSharedMonthUseCase() -> any ImportSharedMonthUseCase {
		ImportSharedMonthUseCaseImpl()
	}

	func makeMergeTitlesUseCase() -> any MergeTitlesUseCase {
		MergeTitlesUseCaseImpl()
	}

	func makeSharingTransport() -> BLEQRSharingTransport {
		BLEQRSharingTransport()
	}

	func makeBudgetTemplateViewModel() -> BudgetTemplateViewModel {
		let defaults = UserDefaults.standard
		let profileKey = "selectedBudgetTemplateProfile"
		let profile = defaults.string(forKey: profileKey).flatMap(BudgetProfile.init(rawValue:)) ?? .javier
		return BudgetTemplateViewModel(
			useCases: budgetUseCases, profile: profile,
			onProfileChange: { defaults.set($0.rawValue, forKey: profileKey) })
	}

	func makeSharingViewModel(role: SharingRole) -> SharingViewModel {
		let transport = makeSharingTransport()
		return SharingViewModel(
			role: role,
			exportMonth: makeExportMonthUseCase(),
			importShared: makeImportSharedMonthUseCase(),
			mergeTitles: makeMergeTitlesUseCase(),
			fetchTitles: makeFetchExpenseTitlesUseCase(),
			addExpense: makeAddExpenseUseCase(),
			upsertTitle: makeUpsertExpenseTitleUseCase(),
			setTitleLimit: makeSetTitleLimitUseCase(),
			fetchLimits: makeFetchEffectiveLimitsUseCase(),
			transport: transport, budgetUseCases: budgetUseCases, savedBudgetUseCases: savedBudgetUseCases)
	}

    func makePrivateBudgetView(onApplied: @escaping () -> Void) -> some View {
        PrivateBudgetView(model: PrivateBudgetViewModel(useCases: savedBudgetUseCases),
            assembly: self, onApplied: onApplied)
    }

    func makeMinesweeperView(expenseModel: AddExpenseViewModel) -> some View {
        MinesweeperView(model: MinesweeperViewModel(), expenseModel: expenseModel)
    }

    func makeSavedBudgetLibraryView(month: CalendarMonth,
        onApplied: @escaping (CalendarMonth) -> Void) -> some View {
        SavedBudgetLibraryView(model: SavedBudgetLibraryViewModel(
            useCases: savedBudgetUseCases, currencyCode: currencyProvider.defaultCurrencyCode,
            month: month), assembly: self, onApplied: onApplied)
    }

    func makeSavedBudgetLoadView(budget: SavedBudget, month: CalendarMonth,
        onApplied: @escaping (CalendarMonth) -> Void) -> some View {
        SavedBudgetLoadView(model: SavedBudgetLoadViewModel(budget: budget, month: month,
            useCases: savedBudgetUseCases, budgets: budgetUseCases), onApplied: onApplied)
    }

	func makeRootView() -> some View {
		RootView(assembly: self)
	}
}
