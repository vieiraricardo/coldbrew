import SwiftUI

struct MenuBarStatusView: View {
    @Bindable var store: ColdBrewStore
    let isPopoverOpen: Bool

    var body: some View {
        HStack(spacing: 6) {
            ColdBrewSwirlIcon(
                size: 13,
                uniformBlades: true,
                primaryColor: ColdBrewTheme.textPrimary,
                bladeColor: ColdBrewTheme.accentCool
            )

            Text(store.statusBarTempText)
                .font(ColdBrewFont.mono(11, weight: .medium))
                .tracking(-0.22)
                .foregroundStyle(ColdBrewTheme.textPrimary)

            if store.awakeManager.isActive {
                Circle()
                    .fill(ColdBrewTheme.accentBrew)
                    .frame(width: 4, height: 4)
            }

            Text(store.statusBarRPMText)
                .font(ColdBrewFont.mono(11))
                .tracking(-0.22)
                .foregroundStyle(ColdBrewTheme.textPrimary.opacity(0.72))
        }
        .padding(.horizontal, 9)
        .frame(height: 22)
        .background {
            if isPopoverOpen {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.white.opacity(0.13))
                    .overlay {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                    }
            }
        }
        .environment(\.colorScheme, .dark)
        .fixedSize()
    }
}
