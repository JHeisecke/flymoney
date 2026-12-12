//
//  TitleEditorView.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-06-27.
//

import SwiftUI

struct TitleEditorView: View {
	@Bindable var viewModel: TitleEditorViewModel
	@Environment(\.haptics) private var haptics
	let assembly: AppAssembly
	let onSave: @MainActor () async -> Void
	let onCancel: @MainActor () -> Void
	let onExpenseDeleted: @MainActor () async -> Void

	@State private var limitText: String = ""
	@State private var editingSeries: SeriesSelection?
	@State private var seriesLookupFailed = false
	@State private var pendingExpenseDeletion: HistoryRow?
	private let locale: Locale = .current

	private var model: TitleEditorModel { viewModel.form }

	private var formatter: AmountFormatter {
		AmountFormatter(currencyCode: model.currencyCode, locale: locale)
	}

	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(spacing: Theme.Spacing.s18) {
					VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
						Text(String(localized: "Name"))
							.font(Theme.Typography.caption12)
							.foregroundStyle(Theme.Colors.textSubtle)
						TextField(String(localized: "Name"), text: $viewModel.form.name)
							.font(Theme.Typography.body17)
							.tint(Theme.Colors.accent)
							.textFieldStyle(.plain)
							.padding(.horizontal, Theme.Spacing.lg)
							.frame(height: 56)
							.background(Theme.Colors.card)
							.clipShape(.rect(cornerRadius: Theme.Radius.md))
							.overlay {
								RoundedRectangle(cornerRadius: Theme.Radius.md)
									.stroke(Theme.Colors.accent, lineWidth: 1.5)
							}
							.shadow(Theme.Shadow.subtle)
						if let nameError = model.nameError {
							Text(nameError)
								.font(Theme.Typography.body13)
								.foregroundStyle(Theme.Colors.danger)
						}
					}

					VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
						Text("\(String(localized: "Monthly limit")) (\(model.monthLabel()))")
							.font(Theme.Typography.caption12)
							.foregroundStyle(Theme.Colors.textSubtle)
						TextField(String(localized: "Monthly limit"), text: $limitText)
							.keyboardType(.decimalPad)
							.onChange(of: limitText) { oldValue, newValue in
								let result = formatter.format(newValue, previousText: oldValue)
								limitText = result.display
								model.limitDecimal = result.value
							}
							.font(Theme.Typography.body17)
							.tint(Theme.Colors.accent)
							.textFieldStyle(.plain)
							.padding(.horizontal, Theme.Spacing.lg)
							.frame(height: 56)
							.background(Theme.Colors.card)
							.clipShape(.rect(cornerRadius: Theme.Radius.md))
							.overlay {
								RoundedRectangle(cornerRadius: Theme.Radius.md)
									.stroke(Theme.Colors.accent, lineWidth: 1.5)
							}
							.shadow(Theme.Shadow.subtle)
					}

					if model.isEditing {
						if let limit = viewModel.limit, let spent = viewModel.spent {
							BudgetSummaryView(spent: spent, limit: limit)
						}

						if !viewModel.rows.isEmpty {
							VStack(spacing: 0) {
								ForEach(viewModel.rows) { row in
									HStack(spacing: 0) {
										ExpenseRowView(row: row, prioritizeTitle: false, showsRecordedDate: true)
										if row.isRecurring {
											Button { Task {
												do {
													if let series = try await assembly.series(forExpenseID: row.id) {
														editingSeries = SeriesSelection(series: series, originDate: nil)
													} else {
														let day = Calendar.current.component(.day, from: row.date)
																												editingSeries = SeriesSelection(series: RecurringSeries(originExpenseID: row.id, titleID: row.titleID, amount: row.amount, frequency: .monthly, nextDate: RecurrenceFrequency.monthly.next(after: row.date, anchorDay: day), anchorDay: day), originDate: row.date)
													}
												}
												catch { seriesLookupFailed = true }
											} } label: { Label("Edit recurrence", systemImage: "arrow.clockwise").labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44) }
										}
										Button {
											pendingExpenseDeletion = row
										} label: {
											Label("Delete expense", systemImage: "trash")
												.labelStyle(.iconOnly)
												.foregroundStyle(Theme.Colors.danger)
												.frame(minWidth: 44, minHeight: 44)
												.contentShape(.rect)
										}
										.buttonStyle(.hapticPlain)
										.disabled(viewModel.isDeletingExpense)
										.padding(.trailing, Theme.Spacing.sm)
									}
								}
							}
							.background(Theme.Colors.card)
							.clipShape(.rect(cornerRadius: Theme.Radius.md))
						} else {
							Text(String(localized: "No expenses this month"))
								.font(Theme.Typography.body14)
								.foregroundStyle(Theme.Colors.textSubtle)
						}

						if let error = viewModel.expenseDeleteError {
							Text(error)
								.font(Theme.Typography.body14)
								.foregroundStyle(Theme.Colors.danger)
						}
					}

					if let saveError = model.saveError {
						Text(saveError)
							.font(Theme.Typography.body14)
							.foregroundStyle(Theme.Colors.danger)
					}

					SaveButton(
						title: "Save",
						isLoading: false,
						isDisabled: model.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
							Task { await onSave() }
						}
				}
				.padding(.horizontal, Theme.Spacing.xxl)
				.padding(.top, Theme.Spacing.lg)
			}
			.background(Theme.Colors.surface)
			.dismissKeyboardOnTap()
			.navigationTitle(Text(model.isEditing ? Lexicon.editTerm : Lexicon.newTerm))
			.toolbar {
				ToolbarItem(placement: .topBarTrailing) {
					Button {
						onCancel()
					} label: {
						Image(systemName: "xmark")
							.foregroundStyle(Theme.Colors.textSubtle)
					}
					.buttonStyle(.hapticPlain)
					.accessibilityLabel(String(localized: "Cancel"))
				}
			}
			.tint(Theme.Colors.accent)
			.alert("Delete this expense?", isPresented: expenseDeletionPresented, presenting: pendingExpenseDeletion) { row in
				Button("Delete", role: .destructive) {
					Task {
						if await viewModel.delete(rowID: row.id) { await onExpenseDeleted() }
					}
				}
				Button("Cancel", role: .cancel) {}
			} message: { row in
				Text(verbatim: "\(row.amount.formatted()) · \(row.date.formatted(date: .abbreviated, time: .shortened))")
			}
		}
		.sheet(item: $editingSeries) { selection in
			RecurringSeriesEditor(series: selection.series, originDate: selection.originDate, title: model.name) { value in try await assembly.recurringSeries().save(value) }
		}
		.alert("Couldn’t check recurrence. Try again.", isPresented: $seriesLookupFailed) { Button("OK", role: .cancel) {} }
		.task { await viewModel.load() }
		.onChange(of: model.saveError) { _, error in
			if error != nil { haptics.error() }
		}
		.onChange(of: viewModel.expenseDeleteError) { _, error in
			if error != nil { haptics.error() }
		}
		.onAppear { syncLimitFromDecimal() }
	}

	private var expenseDeletionPresented: Binding<Bool> {
		Binding(
			get: { pendingExpenseDeletion != nil },
			set: { if !$0 { pendingExpenseDeletion = nil } }
		)
	}

	private func syncLimitFromDecimal() {
		if model.limitDecimal > 0 {
			limitText = Money(majorUnits: model.limitDecimal, currencyCode: model.currencyCode)
				.formattedNumber(locale: locale)
		} else {
			limitText = ""
		}
	}
}
