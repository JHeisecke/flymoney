//
//  AddExpenseView.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-06-27.
//

import SwiftUI

struct AddExpenseView: View {
	@State private var viewModel: AddExpenseViewModel
	@State private var showSuggestions = false
	@State private var editingSeries: RecurringSeries?
	@State private var guides: GuideCoordinator
	@Environment(\.haptics) private var haptics
	let assembly: AppAssembly
	/// `RootView` owns the single import-sheet presentation site (shared with
	/// the share-extension drain), so this view only requests it.
	var onImportRequested: (() -> Void)?

	init(
		viewModel: AddExpenseViewModel, assembly: AppAssembly,
		onImportRequested: (() -> Void)? = nil
	) {
		_viewModel = State(initialValue: viewModel)
		self.assembly = assembly
		_guides = State(initialValue: GuideCoordinator(seen: assembly.onboardingSeen))
		self.onImportRequested = onImportRequested
	}

	var body: some View {
		GeometryReader { geometry in
			ScrollView {
				formContent
					.frame(maxWidth: .infinity, minHeight: geometry.size.height, alignment: .top)
					.background { Color.clear.dismissKeyboardOnTap() }
			}
			.clipped()
		}
		.background(Theme.Colors.surface)
		.sheet(item: $editingSeries) { series in
			ExistingSeriesFrequencyView(series: series) { frequency in
				await viewModel.updateFrequency(frequency, for: series.id)
			}
			.presentationDetents([.medium, .large])
			.presentationDragIndicator(.visible)
		}
		.modifier(GuidePresentation(coordinator: guides))
        .sheet(isPresented: $viewModel.showPrivateBudgets) {
            assembly.makePrivateBudgetView {
                Task { await viewModel.refreshAfterExternalChange() }
            }
        }
        .fullScreenCover(isPresented: $viewModel.showMinesweeper) {
            assembly.makeMinesweeperView(expenseModel: viewModel)
        }
		.simultaneousGesture(TapGesture().onEnded { showSuggestions = false })
		.task { await viewModel.refreshFirstExpenseHelp() }
		.onChange(of: viewModel.didJustSave) { _, isTrue in
			if isTrue {
				haptics.success()
				AccessibilityNotification.Announcement(viewModel.didSaveGuidedExpense
					? String(localized: "Expense saved. You can see it in History.")
					: String(localized: "Saved")).post()
				Task {
					try? await Task.sleep(for: .seconds(2))
					viewModel.clearSavedFlag()
				}
			}
		}
		.onChange(of: viewModel.saveError) { _, error in
			if error != nil { haptics.error() }
		}
	}

	private var formContent: some View {
		VStack(spacing: 0) {
			EyebrowLabel(text: "New expense", tracking: 2.16)
				.frame(maxWidth: .infinity)
				.multilineTextAlignment(.center)
				.padding(.top, Theme.Spacing.sm)
				.padding(.bottom, Theme.Spacing.s26)
				.overlay(alignment: .trailing) { importButton }

			HeroAmountView(
				form: viewModel.form,
                currencySymbol: Theme.Currency.symbol(for: viewModel.form.currencyCode)
            )

			Spacer().frame(height: 40)

			TitleAutocompleteField(
				titleName: $viewModel.form.titleName,
				showSuggestions: $showSuggestions,
				suggestions: viewModel.suggestions,
				selectedID: viewModel.selectedTitleID,
				selectedSummary: viewModel.budget,
				limitsByTitleID: viewModel.limitsByTitleID,
				assembly: assembly,
				onQueryChange: { viewModel.search($0) },
				onSelect: { await viewModel.select($0) })
				.zIndex(1)

			if let titleError = viewModel.form.titleError {
				Text(titleError)
					.font(Theme.Typography.body13)
					.foregroundStyle(Theme.Colors.danger)
					.padding(.top, Theme.Spacing.xs)
			}

			if viewModel.showFirstExpenseHelp {
				FirstExpenseHelpCard(onDismiss: viewModel.finishFirstExpenseHelp)
				.padding(.top, Theme.Spacing.s14)
			}

			ExpenseNoteField(text: $viewModel.form.detail)
				.padding(.top, Theme.Spacing.s14)

			Group {
				if viewModel.activeSeries.isEmpty && !viewModel.seriesLoadFailed {
					DateChipView(date: $viewModel.form.date, isRecurring: $viewModel.form.isRecurring, frequency: $viewModel.form.recurrenceFrequency)
				} else {
					HStack {
						DateChipView(date: $viewModel.form.date)
						if let selected = viewModel.activeSeries.first(where: { $0.id == viewModel.selectedSeriesID }) {
							Button { editingSeries = selected } label: {
								Label(selected.frequency.label, systemImage: "arrow.clockwise")
									.font(Theme.Typography.body14).foregroundStyle(Theme.Colors.accent)
									.padding(.horizontal, Theme.Spacing.s14).frame(minHeight: 44)
									.background(Theme.Colors.accentTint).clipShape(.rect(cornerRadius: Theme.Radius.pillSm))
							}
						}
						if viewModel.activeSeries.count > 1 {
							Menu {
								ForEach(viewModel.activeSeries) { series in
									Button { viewModel.selectedSeriesID = series.id } label: { seriesOption(series) }
								}
							} label: {
								Label("Choose a series", systemImage: "arrow.clockwise")
									.font(Theme.Typography.body14).foregroundStyle(Theme.Colors.accent)
									.padding(.horizontal, Theme.Spacing.s14).frame(minHeight: 44)
									.background(Theme.Colors.accentTint).clipShape(.rect(cornerRadius: Theme.Radius.pillSm))
							}
						} else if viewModel.seriesLoadFailed, let titleID = viewModel.selectedTitleID {
							Button("Try again") { Task { await viewModel.loadSeries(for: titleID) } }
						}
					}
				}
			}
			.padding(.top, Theme.Spacing.s18)

			Spacer()

			SaveButton(
				title: "Save expense",
				isLoading: viewModel.isSaving,
				isDisabled: !viewModel.form.canSave || viewModel.isLoadingSeries || viewModel.isResolvingTitle || (viewModel.activeSeries.count > 1 && viewModel.selectedSeriesID == nil)) {
					showSuggestions = false
					Task { await viewModel.save() }
				}
				.padding(.bottom, Theme.Spacing.xxl)

			if viewModel.didJustSave { savedToast }
			if let saveError = viewModel.saveError { errorToast(saveError) }
		}
		.padding(.horizontal, Theme.Spacing.xxl)
	}

	private func seriesOption(_ series: RecurringSeries) -> some View {
		Text(verbatim: "\(series.frequency.label), \(series.amount.formatted()), \(series.nextDate.formatted(date: .abbreviated, time: .omitted))")
	}

	/// Overlaid on the eyebrow row, whose intrinsic height is shorter than a
	/// 44×44 tap target — `.contentShape(.rect)` lets the button's tappable
	/// area extend beyond its visible glyph rather than shrinking the target.
	private var importButton: some View {
		Button(String(localized: "Import statement"), systemImage: "doc.badge.plus") {
			guides.request(.statement) { onImportRequested?() }
		}
		.labelStyle(.iconOnly)
		.font(Theme.Typography.title17)
		.foregroundStyle(Theme.Colors.accent)
		.frame(width: 44, height: 44)
		.contentShape(.rect)
		.buttonStyle(.hapticPlain)
	}

	private var savedToast: some View {
		Label(viewModel.didSaveGuidedExpense
			? String(localized: "Expense saved. You can see it in History.")
			: String(localized: "Saved"), systemImage: "checkmark.circle.fill")
			.font(Theme.Typography.body14)
			.foregroundStyle(Theme.Colors.success)
	}

	private func errorToast(_ msg: String) -> some View {
		Text(msg)
			.font(Theme.Typography.body14)
			.foregroundStyle(Theme.Colors.danger)
	}
}
