//
//  RecurrenceFrequency+Presentation.swift
//  flymoney
//
//  Created by Javier Heisecke on 2026-12-12.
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
