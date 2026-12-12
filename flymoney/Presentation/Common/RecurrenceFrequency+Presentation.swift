//
//  RecurrenceFrequency+Presentation.swift
//  flymoney
//

import Foundation

extension RecurrenceFrequency {
	var label: String {
		switch self {
		case .weekly: String(localized: "Every week")
		case .fortnightly: String(localized: "Every 2 weeks")
		case .monthly: String(localized: "Every month")
		case .yearly: String(localized: "Every year")
		}
	}

}
