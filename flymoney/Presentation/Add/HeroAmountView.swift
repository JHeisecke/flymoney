//
//  HeroAmountView.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-06-27.
//

import SwiftUI

struct HeroAmountView: View {
	@Bindable var form: AddExpenseFormModel
	let currencySymbol: String

	@FocusState private var isFocused: Bool
	@State private var selection: TextSelection?
	@State private var amountText: String = ""
	@State private var contentWidth: CGFloat = 0
	@State private var containerWidth: CGFloat = 0

	private let locale: Locale = .current

	private var formatter: AmountFormatter {
		AmountFormatter(currencyCode: form.currencyCode, locale: locale)
	}

	var body: some View {
		VStack(spacing: Theme.Spacing.xl) {
			// The overlay keeps the editor's intrinsic width out of the form's
			// layout. This hidden digit reserves a Dynamic Type-aware height.
			Text("0")
				.font(Theme.Typography.display66)
				.hidden()
				.accessibilityHidden(true)
				.frame(maxWidth: .infinity)
				.onGeometryChange(for: CGFloat.self) { proxy in
					proxy.size.width
				} action: { width in
					containerWidth = width
				}
				.overlay {
					amountGroup
						.scaleEffect(scale, anchor: .center)
				}
			Rectangle()
				.fill(Theme.Colors.accent)
				.frame(width: 52, height: 3)
				.clipShape(.rect(cornerRadius: Theme.Radius.xxs))
		}
		.frame(maxWidth: .infinity)
		.background {
			Color.clear
				.contentShape(.rect)
				.onTapGesture { isFocused = true }
		}
		.onAppear { syncFromDecimal() }
		.onChange(of: form.amountDecimal) { _, _ in
			if !isFocused { syncFromDecimal() }
		}
	}

	private var amountGroup: some View {
		HStack(alignment: .top, spacing: 2) {
			Text(currencySymbol)
				.font(Theme.Typography.display32)
				.foregroundStyle(Theme.Colors.inkQuaternary)
			TextField("0", text: $amountText, selection: $selection)
				.accessibilityLabel(Text("Amount"))
				.font(Theme.Typography.display66)
				.foregroundStyle(form.amountDecimal > 0 ? Theme.Colors.ink : Theme.Colors.inkQuaternary)
				.tint(Theme.Colors.accent)
				.keyboardType(.decimalPad)
				.focused($isFocused)
				.simultaneousGesture(TapGesture(count: 2).onEnded {
					guard !amountText.isEmpty else { return }
					isFocused = true
					selection = TextSelection(range: amountText.startIndex..<amountText.endIndex)
				})
				.textFieldStyle(.plain)
				.multilineTextAlignment(.center)
				.lineLimit(1)
				.monospacedDigit()
				.tracking(-1.5)
				.fixedSize(horizontal: true, vertical: false)
				.onChange(of: amountText) { oldValue, newValue in
					let result = formatter.format(newValue, previousText: oldValue)
					form.amountDecimal = result.value
					let grouping = locale.groupingSeparator ?? ","
					if newValue.replacing(grouping, with: "") != result.display.replacing(grouping, with: "") {
						applyDisplay(result.display, to: newValue)
					}
				}
				.task(id: amountText) {
					let input = amountText
					let display = formatter.format(input).display
					guard display != input else { return }
					// Coalesce grouping changes during a burst of keyboard events.
					do { try await Task.sleep(for: .milliseconds(120)) } catch { return }
					guard input == amountText else { return }
					applyDisplay(display, to: input)
				}
		}
		.fixedSize()
		.onGeometryChange(for: CGFloat.self) { proxy in
			proxy.size.width
		} action: { width in
			contentWidth = width
		}
	}

	private var scale: CGFloat {
		guard contentWidth > 0, containerWidth > 0 else { return 1 }
		return min(1, containerWidth / contentWidth)
	}

	private func applyDisplay(_ display: String, to input: String) {
		let updatedSelection = selection.flatMap {
			formatter.selection($0, in: input, formatted: display)
		}
		selection = nil
		amountText = display
		if let updatedSelection { selection = updatedSelection }
	}

	private func syncFromDecimal() {
		selection = nil
		if form.amountDecimal > 0 {
			amountText = Money(majorUnits: form.amountDecimal, currencyCode: form.currencyCode)
				.formattedNumber(locale: locale)
		} else {
			amountText = ""
		}
	}
}

extension AmountFormatter {
	/// Grouping marks may move as the user edits. Anchor each selection endpoint
	/// to the editable digits and decimal separator preceding it.
	func selection(_ selection: TextSelection, in input: String, formatted: String) -> TextSelection? {
		guard case let .selection(range) = selection.indices else { return nil }
		let separator = locale.decimalSeparator ?? "."

		func position(_ index: String.Index) -> String.Index {
			let prefix = input.prefix(upTo: min(index, input.endIndex))
			// Formatting the prefix also normalizes leading zeros and clamps decimals.
			let significant = format(String(prefix)).display.filter { $0.isNumber || String($0) == separator }
			var position = formatted.startIndex
			var remaining = significant.count
			while remaining > 0, position < formatted.endIndex {
				let character = formatted[position]
				if character.isNumber || String(character) == separator { remaining -= 1 }
				formatted.formIndex(after: &position)
			}
			return position
		}

		let start = position(range.lowerBound)
		let end = max(start, position(range.upperBound))
		return start == end ? TextSelection(insertionPoint: start) : TextSelection(range: start..<end)
	}
}
