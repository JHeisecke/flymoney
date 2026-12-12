//
//  RecurringExpensesView.swift
//  flymoney
//

import SwiftUI

struct RecurringExpensesView: View {
	@Environment(\.dismiss) private var dismiss
	@State private var viewModel: RecurringExpensesViewModel
	@State private var loadAttempt = 0
	@State private var selected: RecurringSeries?
	@State private var convertingLegacy = false
	@State private var conversionDate: Date?

	init(viewModel: RecurringExpensesViewModel) { _viewModel = State(initialValue: viewModel) }

	var body: some View {
		NavigationStack {
			Group {
				switch viewModel.phase {
				case .loading: ProgressView()
				case .failed:
					ContentUnavailableView { Label("Couldn’t load recurring expenses", systemImage: "exclamationmark.circle") } actions: {
						Button("Try again") { loadAttempt += 1 }
					}
				case .loaded(let sections):
					if sections.isEmpty && viewModel.series.isEmpty {
						ContentUnavailableView("No recurring expenses yet", systemImage: "arrow.clockwise")
					} else {
						List {
							ForEach([RecurringSeries.Status.active, .paused, .finished], id: \.self) { status in
								let items = viewModel.series.filter { $0.status == status }
								if !items.isEmpty {
									Section(statusLabel(status)) {
										ForEach(items) { item in
											Button { convertingLegacy = false; conversionDate = nil; selected = item } label: {
												VStack(alignment: .leading, spacing: 4) {
													HStack { Text(viewModel.titleNames[item.titleID] ?? String(localized: Lexicon.untitled)); Spacer(); Text(item.amount.formatted()) }
													Text(item.frequency.label).foregroundStyle(Theme.Colors.textSubtle)
													Text(item.nextDate, format: .dateTime.day().month().year()).foregroundStyle(Theme.Colors.textSubtle)
												}.frame(maxWidth: .infinity, alignment: .leading)
											}.foregroundStyle(Theme.Colors.inkSecondary)
										}
									}
								}
							}
							if !sections.isEmpty {
								Section("Without frequency") {
									ForEach(sections) { section in
										ForEach(section.rows) { row in
											Button {
												convertingLegacy = true
												conversionDate = row.date
												let day = Calendar.current.component(.day, from: row.date)
												selected = RecurringSeries(originExpenseID: row.id, titleID: row.titleID, amount: row.amount,
													frequency: .monthly, nextDate: RecurrenceFrequency.monthly.next(after: row.date, anchorDay: day), anchorDay: day)
											} label: { ExpenseRowView(row: row, showsRecordedDate: true) }
											.accessibilityHint("Set up a recurring series")
										}
									}
								}
							}
						}.scrollContentBackground(.hidden)
					}
				}
			}.frame(maxWidth: .infinity, maxHeight: .infinity).background(Theme.Colors.surface)
			.navigationTitle("Recurring expenses").navigationBarTitleDisplayMode(.inline)
			.toolbar { ToolbarItem(placement: .topBarTrailing) { SheetCloseButton { dismiss() } } }
		}
		.task(id: loadAttempt) { await viewModel.load() }
		.sheet(item: $selected) { series in
			RecurringSeriesEditor(series: series, originDate: conversionDate, title: viewModel.titleNames[series.titleID] ?? "") { value in
				try await viewModel.save(value)
			}
		}
	}
	private func statusLabel(_ status: RecurringSeries.Status) -> String {
		switch status {
		case .active: String(localized: "Active")
		case .paused: String(localized: "Paused")
		case .finished: String(localized: "Finished")
		}
	}
}

private struct RecurringSeriesEditor: View {
	@Environment(\.dismiss) private var dismiss
	@State private var series: RecurringSeries
	@State private var amount: Decimal
	@State private var error = false
	@State private var saving = false
	@State private var userChangedDate = false
	@State private var calculatedDate: Date?
	let title: String
	let originDate: Date?
	private var isNew: Bool { originDate != nil }
	let save: (RecurringSeries) async throws -> Void
	init(series: RecurringSeries, originDate: Date?, title: String, save: @escaping (RecurringSeries) async throws -> Void) {
		_series = State(initialValue: series); _amount = State(initialValue: series.amount.majorUnits)
		self.title = title; self.originDate = originDate; self.save = save
	}
	var body: some View {
		NavigationStack {
			Form {
				Section(title) {
					TextField("Amount", value: $amount, format: .number).keyboardType(.decimalPad)
					Picker("Frequency", selection: $series.frequency) {
						ForEach(RecurrenceFrequency.allCases) { Text($0.label).tag($0) }
					}
					.onChange(of: series.frequency) { _, frequency in
						guard let originDate, !userChangedDate else { return }
						let date = frequency.next(after: originDate, anchorDay: series.anchorDay)
						calculatedDate = date
						series.nextDate = date
					}
					DatePicker("Next date", selection: $series.nextDate, displayedComponents: .date)
						.onChange(of: series.nextDate) { _, date in
							if calculatedDate == date { calculatedDate = nil; return }
							userChangedDate = true
							series.anchorDay = Calendar.current.component(.day, from: date)
						}
				}
				if !isNew && series.status != .finished {
					Section {
						if series.status == .active {
							Button { series.status = .paused } label: { actionLabel("Pause") }
						} else {
							Button { series.status = .active } label: { actionLabel("Resume") }
						}
						Button(role: .destructive) { series.status = .finished } label: { actionLabel("Finish series") }
					}
				}
				if error { Text("Couldn’t save. Try again.").foregroundStyle(.red) }
			}
			.navigationTitle(isNew ? Text("Create series") : Text("Edit recurrence")).navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
				ToolbarItem(placement: .topBarTrailing) { Button { Task { await persist() } } label: { Text(isNew ? String(localized: "Create series") : String(localized: "Save")) }.disabled(amount <= 0 || saving) }
			}
		}
	}
	private func actionLabel(_ text: LocalizedStringKey) -> some View {
		Text(text).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(.rect)
	}
	private func persist() async {
		saving = true; defer { saving = false }
		series.amount = Money(majorUnits: amount, currencyCode: series.amount.currencyCode)
		do { try await save(series); dismiss() } catch { self.error = true }
	}
}
