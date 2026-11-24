//
//  AppearanceSettingsView.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 11/24/26.
//

import SwiftUI

struct AppearanceSettingsView: View {

    @AppStorage("appAppearance")
    private var appAppearance: AppAppearance = .system

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {

                Text("Choose your preferred appearance.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                VStack(spacing: 0) {
                    ForEach(AppAppearance.allCases) { appearance in

                        Button {
                            appAppearance = appearance
                        } label: {
                            HStack(spacing: 14) {

                                Image(systemName: appearance.icon)
                                    .foregroundStyle(.blue)
                                    .frame(width: 26)

                                Text(appearance.rawValue)
                                    .foregroundStyle(.primary)

                                Spacer()

                                if appAppearance == appearance {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.blue)
                                } else {
                                    Image(systemName: "circle")
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding()
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if appearance != AppAppearance.allCases.last {
                            Divider()
                        }
                    }
                }
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                Text("System Default automatically follows your device's appearance settings.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .background(Color.blue.opacity(0.06))
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
    }
}
