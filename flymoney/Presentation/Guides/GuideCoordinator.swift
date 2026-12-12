//
//  GuideCoordinator.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-11-07.
//

import SwiftUI

@MainActor
final class OnboardingSeenStore {
	private let defaults: UserDefaults
	private let firstExpenseKey: String
	init(defaults: UserDefaults = .standard, firstExpenseKey: String = "firstExpenseHelpCompleted") { self.defaults = defaults; self.firstExpenseKey = firstExpenseKey }
	var firstExpenseCompleted: Bool {
		get { defaults.bool(forKey: firstExpenseKey) }
		set { defaults.set(newValue, forKey: firstExpenseKey) }
	}
	var recurringHistoryTipSeen: Bool {
		get { defaults.bool(forKey: "recurringHistoryTipSeen") }
		set { defaults.set(newValue, forKey: "recurringHistoryTipSeen") }
	}
	func hasSeen(_ guide: Guide) -> Bool {
		defaults.bool(forKey: "guide.seen.\(guide.rawValue)") ||
		(guide == .recurringList && recurringHistoryTipSeen) ||
		(guide == .recurringExpense && (defaults.bool(forKey: "hasSeenRecurringExpenseExplanation") || defaults.integer(forKey: "recurringExpenseExplanationCount") > 0))
	}
	func markSeen(_ guide: Guide) { defaults.set(true, forKey: "guide.seen.\(guide.rawValue)") }
}

@MainActor @Observable
final class GuideCoordinator {
	private let seen: OnboardingSeenStore
	var presented: Guide?
	private var continuation: (() -> Void)?
	private var shouldContinue = false
	init(defaults: UserDefaults = .standard) { self.seen = OnboardingSeenStore(defaults: defaults) }
	init(seen: OnboardingSeenStore) { self.seen = seen }

	func request(_ guide: Guide, action: @escaping () -> Void) {
		guard presented == nil, continuation == nil else { return }
		if hasSeen(guide) {
			action()
			return
		}
		continuation = action
		shouldContinue = false
		presented = guide
	}

	func hasSeen(_ guide: Guide) -> Bool { seen.hasSeen(guide) }
	func appeared(_ guide: Guide) { seen.markSeen(guide) }

	func proceed() {
		guard presented != nil, !shouldContinue else { return }
		shouldContinue = true
		presented = nil
	}

	func dismiss() {
		presented = nil
	}


	func didDismiss() {
		let action = shouldContinue ? continuation : nil
		continuation = nil
		shouldContinue = false
		action?()
	}
}
