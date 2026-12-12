//
//  DateChipView.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-06-27.
//

import SwiftUI

struct DateChipView: View {
	@Binding var date: Date
	var isRecurring: Binding<Bool>? = nil
	var frequency: Binding<RecurrenceFrequency>? = nil

	@State private var isPickerPresented = false

	var body: some View {
		HStack(spacing: Theme.Spacing.md) {
			Button {
				isPickerPresented = true
			} label: {
				HStack(spacing: Theme.Spacing.sm) {
					Image(systemName: "calendar")
						.font(Theme.Typography.body13)
						.foregroundStyle(Theme.Colors.textSubtle)
					Text(label)
						.font(Theme.Typography.body14)
						.foregroundStyle(Theme.Colors.inkSecondary)
				}
				.padding(.horizontal, Theme.Spacing.s14)
				.frame(height: 38)
				.background(Theme.Colors.card)
				.clipShape(.rect(cornerRadius: Theme.Radius.pillSm))
				.overlay {
					RoundedRectangle(cornerRadius: Theme.Radius.pillSm)
						.stroke(Theme.Colors.borderSubtle, lineWidth: 1)
				}
			}
			.buttonStyle(.hapticPlain)
			.frame(minHeight: 44)

			if let isRecurring {
				RecurrenceChipButton(isRecurring: isRecurring, frequency: frequency, date: date)
			}
		}
		.popover(isPresented: $isPickerPresented, attachmentAnchor: .point(.bottom)) {
            DatePicker(
                String(localized: "Date"),
                selection: $date,
                in: ...Date.distantFuture,
                displayedComponents: .date
            )
            .datePickerStyle(.graphical)
            .frame(minWidth: 320)
            .padding(Theme.Spacing.lg)
            .presentationCompactAdaptation(.popover)
		}
	}

	private var label: String {
		let cal = Calendar.current
		if cal.isDateInToday(date) { return String(localized: "Today") }
		if cal.isDateInYesterday(date) { return String(localized: "Yesterday") }
		return date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
	}
}

private struct RecurrenceChipButton: View {
	@Binding var isRecurring: Bool
	var frequency: Binding<RecurrenceFrequency>?
	let date: Date
	@State private var showingSettings = false

	var body: some View {
		Button {
			if !isRecurring { frequency?.wrappedValue = .monthly; isRecurring = true }
			else if frequency != nil { showingSettings = true }
			else { isRecurring = false }
		} label: {
			HStack(spacing: Theme.Spacing.sm) {
				Image(systemName: "arrow.clockwise").font(.title2)
				if isRecurring, let frequency { Text(frequency.wrappedValue.label).font(Theme.Typography.body14) }
			}
			.foregroundStyle(isRecurring ? Theme.Colors.accent : Theme.Colors.textSubtle)
			.padding(.horizontal, isRecurring && frequency != nil ? Theme.Spacing.s14 : 10)
			.frame(minWidth: 44, minHeight: 38)
			.background(isRecurring ? Theme.Colors.accentTint : Theme.Colors.card)
			.clipShape(.rect(cornerRadius: Theme.Radius.pillSm))
			.overlay { RoundedRectangle(cornerRadius: Theme.Radius.pillSm).stroke(isRecurring ? Theme.Colors.accent : Theme.Colors.borderSubtle, lineWidth: 1) }
			.frame(minHeight: 44)
			.contentShape(.rect)
		}
		.buttonStyle(.hapticPlain)
		.accessibilityLabel("Recurring expense")
		.accessibilityValue(isRecurring ? (frequency?.wrappedValue.label ?? String(localized: "On")) : String(localized: "Off"))
		.accessibilityAddTraits(isRecurring ? .isSelected : [])
		.sheet(isPresented: $showingSettings) {
			if let frequency {
				RecurrenceSettingsView(frequency: frequency, date: date) { isRecurring = false; showingSettings = false }
					.presentationDetents([.medium, .large])
					.presentationDragIndicator(.visible)
			}
		}
	}
}

struct RecurrenceSettingsView: View {
	@Environment(\.dismiss) private var dismiss
	@Binding var frequency: RecurrenceFrequency
	let date: Date
	let remove: () -> Void
	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(alignment: .leading, spacing: Theme.Spacing.md) {
					Text("Frequency").font(Theme.Typography.body14).foregroundStyle(Theme.Colors.textSubtle)
					FrequencyChoices(frequency: frequency) { frequency = $0 }
					HStack { Text("Next date"); Spacer(); Text(frequency.next(after: date, anchorDay: Calendar.current.component(.day, from: date)).formatted(date: .abbreviated, time: .omitted)) }
						.font(Theme.Typography.body14).padding(Theme.Spacing.s14).background(Theme.Colors.card).clipShape(.rect(cornerRadius: Theme.Radius.pillSm))
					Button(role: .destructive, action: remove) { Text("Remove repetition").frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(.rect) }.padding(.horizontal, Theme.Spacing.s14)
				}.padding(Theme.Spacing.lg)
			}.background(Theme.Colors.surface)
			.navigationTitle("Repetition").navigationBarTitleDisplayMode(.inline)
			.toolbar { ToolbarItem(placement: .topBarTrailing) { SheetCloseButton { dismiss() } } }
		}
	}
}

private struct FrequencyChoices: View {
	let frequency: RecurrenceFrequency
	let select: (RecurrenceFrequency) -> Void

	var body: some View {
		VStack(spacing: 0) {
			ForEach(RecurrenceFrequency.allCases) { option in
				Button { select(option) } label: {
					HStack {
						Text(option.label).font(Theme.Typography.body14)
						Spacer()
						if option == frequency { Image(systemName: "checkmark").foregroundStyle(Theme.Colors.accent) }
					}
					.padding(Theme.Spacing.s14).frame(minHeight: 44).contentShape(.rect)
				}
				.foregroundStyle(option == frequency ? Theme.Colors.accent : Theme.Colors.inkSecondary)
				.accessibilityAddTraits(option == frequency ? .isSelected : [])
			}
		}.background(Theme.Colors.card).clipShape(.rect(cornerRadius: Theme.Radius.pillSm))
	}
}

struct ExistingSeriesFrequencyView: View {
	@Environment(\.dismiss) private var dismiss
	let series: RecurringSeries
	let save: (RecurrenceFrequency) async -> Bool
	@State private var isSaving = false
	@State private var failed = false

	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(alignment: .leading, spacing: Theme.Spacing.md) {
					Text("Frequency").font(Theme.Typography.body14).foregroundStyle(Theme.Colors.textSubtle)
					FrequencyChoices(frequency: series.frequency) { frequency in
						guard !isSaving else { return }
						isSaving = true
						failed = false
						Task {
							if await save(frequency) { dismiss() } else { failed = true }
							isSaving = false
						}
					}.disabled(isSaving)
					if failed { Text("Couldn’t save. Try again.").foregroundStyle(Theme.Colors.danger) }
				}.padding(Theme.Spacing.lg)
			}.background(Theme.Colors.surface)
			.navigationTitle("Repetition").navigationBarTitleDisplayMode(.inline)
			.toolbar { ToolbarItem(placement: .topBarTrailing) { SheetCloseButton { dismiss() } } }
		}
	}
}
