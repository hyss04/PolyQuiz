//
//  Toast.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 29/11/2026.
//

import SwiftUI

enum ToastStyle {
    case info
    case success
    case warning
    case error

    var color: Color {
        switch self {
        case .info: return Theme.navy
        case .success: return Theme.success
        case .warning: return Theme.warning
        case .error: return Theme.danger
        }
    }

    var icon: String {
        switch self {
        case .info: return "info.circle.fill"
        case .success: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        }
    }
}

struct ToastBanner: View {
    let message: String
    var style: ToastStyle = .info

    var body: some View {
        HStack(spacing: Theme.Spacing.sm) {
            Image(systemName: style.icon)
                .foregroundStyle(style.color)

            Text(message)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, Theme.Spacing.md)
        .padding(.vertical, Theme.Spacing.sm)
        .pqCard(fill: Theme.surface, shadow: false)
    }
}
