//
//  PhoneNumberService.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 11/25/26.
//

import Foundation
import PhoneNumberKit

@MainActor
final class PhoneNumberService {

    static let shared = PhoneNumberService()

    private let utility = PhoneNumberUtility()

    private init() {}

    func countryCode(from phoneNumber: String) -> String? {

        guard phoneNumber.hasPrefix("+"),
              let parsedNumber = try? utility.parse(phoneNumber),
              let region = utility.getRegionCode(of: parsedNumber)
        else {
            return nil
        }

        return region
    }

    func countryName(from phoneNumber: String) -> String? {

        guard let region = countryCode(from: phoneNumber) else {
            return nil
        }

        return Locale(identifier: "en_US")
            .localizedString(forRegionCode: region)
    }

    func normalizedNumber(from phoneNumber: String) -> String? {

        guard phoneNumber.hasPrefix("+"),
              let parsedNumber = try? utility.parse(phoneNumber)
        else {
            return nil
        }

        return utility.format(parsedNumber, toType: .e164)
    }
    
    func dialingCode(for region: String) -> String? {

        guard let code = utility.countryCode(for: region) else {
            return nil
        }

        return "+\(code)"
    }

    func normalizedNumber(
        from phoneNumber: String,
        region: String
    ) -> String? {

        guard let parsedNumber = try? utility.parse(
            phoneNumber,
            withRegion: region
        ) else {
            return nil
        }

        return utility.format(parsedNumber, toType: .e164)
    }
}
