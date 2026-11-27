import SwiftUI

struct MenuBarStatusView: View {
    @Bindable var store: ColdBrewStore
    let isPopoverOpen: Bool
    var previewAwakeDot: Bool = false

    var body: some View {
        HStack(spacing: 6) {
            ColdBrewSwirlIcon(
                size: 13,
                uniformBlades: true,
                primaryColor: ColdBrewTheme.textPrimary,
                bladeColor: ColdBrewTheme.accentCool
            )

            if store.preferences.showMenuBarTemperature {
                Text(store.statusBarTempText)
                    .font(ColdBrewFont.mono(11, weight: .medium))
                    .tracking(-0.22)
                    .foregroundStyle(ColdBrewTheme.textPrimary)
                    .contentTransition(.numericText())
                    .animation(.easeOut(duration: 0.20), value: store.statusBarTempText)
            }

            if (store.awakeManager.isActive || previewAwakeDot) && store.preferences.showMenuBarAwakeDot {
                Circle()
                    .fill(ColdBrewTheme.accentBrew)
                    .frame(width: 4, height: 4)
                    .transition(.scale.combined(with: .opacity))
            }

            if store.preferences.showMenuBarRPM {
                Text(store.statusBarRPMText)
                    .font(ColdBrewFont.mono(11))
                    .tracking(-0.22)
                    .foregroundStyle(ColdBrewTheme.textPrimary.opacity(0.72))
                    .contentTransition(.numericText())
                    .animation(.easeOut(duration: 0.20), value: store.statusBarRPMText)
            }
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
        .animation(.easeOut(duration: 0.16), value: isPopoverOpen)
        .environment(\.colorScheme, .dark)
        .fixedSize()
    }
}
