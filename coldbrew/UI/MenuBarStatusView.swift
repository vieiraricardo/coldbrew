import SwiftUI

struct MenuBarStatusView: View {
    @Bindable var store: ColdBrewStore
    let isPopoverOpen: Bool
    var previewAwakeDot: Bool = false

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)

        HStack(spacing: 6) {
            ColdBrewSwirlIcon(
                size: 13,
                uniformBlades: true,
                primaryColor: palette.swirlPrimary,
                bladeColor: palette.swirlBlade
            )

            if store.preferences.showMenuBarTemperature {
                Text(store.statusBarTempText)
                    .font(ColdBrewFont.mono(11, weight: .medium))
                    .tracking(-0.22)
                    .foregroundStyle(palette.textPrimary)
                    .contentTransition(.numericText())
                    .animation(.easeOut(duration: 0.20), value: store.statusBarTempText)
            }

            if (store.awakeManager.isActive || previewAwakeDot) && store.preferences.showMenuBarAwakeDot {
                Circle()
                    .fill(palette.accentBrew)
                    .frame(width: 4, height: 4)
                    .transition(.scale.combined(with: .opacity))
            }

            if store.preferences.showMenuBarRPM {
                Text(store.statusBarRPMText)
                    .font(ColdBrewFont.mono(11))
                    .tracking(-0.22)
                    .foregroundStyle(palette.textPrimary.opacity(0.72))
                    .contentTransition(.numericText())
                    .animation(.easeOut(duration: 0.20), value: store.statusBarRPMText)
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 22)
        .background {
            if isPopoverOpen {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(palette.menuBarActivePillFill)
                    .overlay {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(palette.menuBarActivePillBorder, lineWidth: 1)
                    }
            }
        }
        .animation(.easeOut(duration: 0.16), value: isPopoverOpen)
        .fixedSize()
    }
}
