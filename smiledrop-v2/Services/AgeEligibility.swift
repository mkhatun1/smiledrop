//
//  AgeEligibility.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 11/26/26.
//

import Foundation

enum AgeEligibility {

    static let minimumAge = 13

    static func age(from dateOfBirth: Date) -> Int {
        Calendar(identifier: .gregorian).dateComponents(
            [.year],
            from: dateOfBirth,
            to: Date()
        ).year ?? 0
    }

    static func isEligible(_ dateOfBirth: Date) -> Bool {
        let userAge = age(from: dateOfBirth)

        return dateOfBirth <= Date() &&
            userAge >= minimumAge &&
            userAge <= 120
    }

    static func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()

        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"

        return formatter.string(from: date)
    }
}
