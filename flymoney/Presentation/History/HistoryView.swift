//
//  HistoryView.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-06-27.
//

import SwiftUI

struct HistoryView: View {
	@State private var viewModel: HistoryViewModel
	@State private var guides: GuideCoordinator
	@State private var sharingRole: SharingRole?
	@State private var showsRecurringExpenses = false
	@State private var showsRecurringTip = false
	@Environment(\.haptics) private var haptics
	let assembly: AppAssembly
	let isVisible: Bool

	init(viewModel: HistoryViewModel, assembly: AppAssembly, isVisible: Bool = true) {
		self.viewModel = viewModel
		self.assembly = assembly
		_guides = State(initialValue: GuideCoordinator(seen: assembly.onboardingSeen))
		self.isVisible = isVisible
	}

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			header
				.padding(.horizontal, Theme.Spacing.xxl)
				.padding(.top, Theme.Spacing.s18)
			MonthHeaderView(
				month: viewModel.month,
				calendar: viewModel.calendar,
				onPrevious: { viewModel.previousMonth() },
				onNext: { viewModel.nextMonth() }
			)
			.padding(.horizontal, Theme.Spacing.xxl)
			.padding(.top, Theme.Spacing.md)
			HistoryHeroView(total: viewModel.totalSpent, titleCount: viewModel.titleCount)
				.padding(.horizontal, Theme.Spacing.xxl)
				.padding(.top, Theme.Spacing.s14)
			content
				.padding(.top, Theme.Spacing.s18)
		}
		.background(Theme.Colors.surface)
		.modifier(GuidePresentation(coordinator: guides))
		.task(id: isVisible) {
			guard isVisible else { showsRecurringTip = false; return }
			await viewModel.load()
			guard !Task.isCancelled, !assembly.onboardingSeen.recurringHistoryTipSeen,
				(try? await assembly.hasSavedRecurringExpense()) == true else { return }
			showsRecurringTip = true
		}
		.onChange(of: viewModel.month) { _, _ in
			Task { await viewModel.load() }
		}
		.onChange(of: viewModel.loadError) { _, error in
			if error != nil { haptics.error() }
		}
		.alert(
			"Error",
			isPresented: errorAlertBinding,
			actions: { Button(String(localized: "OK"), role: .cancel) {} },
			message: { Text(viewModel.loadError ?? "") }
		)
		.sheet(item: $sharingRole, onDismiss: { Task { await viewModel.load() } }) { role in
			SharingSheetHost(assembly: assembly, role: role)
				.presentationDetents([.large])
		}
		.sheet(isPresented: $showsRecurringExpenses) {
			RecurringExpensesView(viewModel: assembly.makeRecurringExpensesViewModel())
		}
		.sheet(item: $viewModel.editor) { model in
			ExpenseEditView(
				model: model,
				assembly: assembly,
				onSave: { await viewModel.save(model) },
				onCancel: { viewModel.editor = nil }
			)
			.presentationDragIndicator(.visible)
		}
	}

	private var header: some View {
		HStack {
			Text(String(localized: "History"))
				.font(Theme.Typography.display27)
				.tracking(-0.5)
				.foregroundStyle(Theme.Colors.ink)
			Spacer(minLength: 0)
			if showsRecurringTip {
				Text("Recurring expenses")
					.font(Theme.Typography.body13).lineLimit(1).minimumScaleFactor(0.7)
					.padding(8).background(Theme.Colors.card)
					.clipShape(.rect(cornerRadius: Theme.Radius.md)).shadow(Theme.Shadow.subtle)
					.allowsHitTesting(false)
					.onAppear { assembly.onboardingSeen.recurringHistoryTipSeen = true }
			}
			Button {
				showsRecurringTip = false
				showsRecurringExpenses = true
			} label: {
				Label("View recurring expenses", systemImage: "arrow.clockwise")
					.labelStyle(.iconOnly)
					.foregroundStyle(Theme.Colors.ink)
					.frame(minWidth: 44, minHeight: 44)
					.contentShape(.rect)
			}
			.buttonStyle(.hapticPlain)

			Menu {
				Button("Share this month", systemImage: "qrcode") {
					let month = viewModel.month
					guides.request(.shareBudget) { sharingRole = .send(month: month) }
				}
				Button("Receive budget", systemImage: "qrcode.viewfinder") { guides.request(.receiveBudget) { sharingRole = .receive } }
			} label: {
				Label("Share month", systemImage: "square.and.arrow.up")
			}
			.labelStyle(.iconOnly)

		}
	}

	@ViewBuilder private var content: some View {
		if viewModel.sections.isEmpty && !viewModel.isLoading {
			EmptyMonthState()
		} else {
			List {
				ForEach(viewModel.sections) { section in
					Section {
						ForEach(section.rows) { row in
							Button {
								viewModel.beginEdit(row)
							} label: {
								ExpenseRowView(row: row)
							}
							.buttonStyle(.hapticPlain)
							.accessibilityHint(
								Text(String(localized: "Edits this expense."))
							)
							.expenseListRowStyle()
						}
						.onDelete { offsets in
							for offset in offsets {
								let rowID = section.rows[offset].id
								Task { await viewModel.delete(rowID: rowID) }
							}
						}
					} header: {
						DaySectionHeader(label: sectionHeader(for: section.day))
					}
				}
			}
			.listStyle(.plain)
			.scrollIndicators(.hidden)
		}
	}

	private func sectionHeader(for day: Date) -> String {
		let cal = viewModel.calendar
		if cal.isDateInToday(day) { return String(localized: "Today") }
		if cal.isDateInYesterday(day) { return String(localized: "Yesterday") }
		return day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
	}

	private var errorAlertBinding: Binding<Bool> {
		Binding(
			get: { viewModel.loadError != nil },
			set: { if !$0 { viewModel.loadError = nil } }
		)
	}
}

private struct EmptyMonthState: View {
	var body: some View {
		ContentUnavailableView {
			Label {
				Text(String(localized: "No expenses this month"))
					.font(Theme.Typography.title17)
			} icon: {
				Image(systemName: "tray")
					.foregroundStyle(Theme.Colors.accent)
			}
		} description: {
			Text(String(localized: "Add an expense from the Add tab to get started."))
				.font(Theme.Typography.body14)
				.foregroundStyle(Theme.Colors.inkQuaternary)
		}
	}
}
