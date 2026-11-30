import SwiftUI

struct ColdBrewPopoverView: View {
    @Bindable var store: ColdBrewStore
    var onOpenSensors: (() -> Void)?
    var onOpenPreferences: (() -> Void)?
    var onLayoutChange: (() -> Void)? = nil
    var onQuit: () -> Void
    var useLiveGlassBackdrop: Bool = true

    @Environment(\.colorScheme) private var colorScheme

    private var palette: ColdBrewPalette {
        ColdBrewTheme.palette(for: colorScheme)
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                switch store.activePopoverPage {
                case .overview:
                    VStack(spacing: 0) {
                        PopoverHeaderView(hardwareModelName: store.hardwareModelName, colorScheme: colorScheme)
                            .equatable()
                        PopoverHeroTelemetryView(store: store)
                        PopoverFanModeSelectorView(store: store)
                        PopoverModeDetailView(store: store)
                        PopoverAwakeSectionView(awakeManager: store.awakeManager)
                        PopoverSensorsSectionView(store: store, onOpenSensors: onOpenSensors)
                    }
                    .transition(
                        .asymmetric(
                            insertion: .offset(x: -56).combined(with: .opacity),
                            removal: .offset(x: -56).combined(with: .opacity)
                        )
                    )
                case .sensors:
                    SensorsDetailView(store: store)
                        .transition(
                            .asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .trailing).combined(with: .opacity)
                            )
                        )
                }
            }
            .clipped()
            .animation(.spring(response: 0.30, dampingFraction: 0.88), value: store.activePopoverPage)

            PopoverFooterView(onOpenPreferences: onOpenPreferences, onQuit: onQuit)
        }
        .frame(width: ColdBrewTheme.popoverWidth)
        .background {
            if useLiveGlassBackdrop {
                ZStack {
                    VisualEffectGlassBackground()
                    palette.surfaceGlass
                }
            } else {
                palette.surfaceGlassSnapshot
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: ColdBrewTheme.popoverRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: ColdBrewTheme.popoverRadius, style: .continuous)
                .strokeBorder(palette.borderGlass, lineWidth: 1)
        }
        .overlay(alignment: .top) {
            RoundedRectangle(cornerRadius: ColdBrewTheme.popoverRadius, style: .continuous)
                .strokeBorder(palette.topInnerHighlight, lineWidth: 1)
                .frame(height: ColdBrewTheme.popoverRadius * 2)
                .frame(height: ColdBrewTheme.popoverRadius, alignment: .top)
                .clipped()
                .allowsHitTesting(false)
        }
        .modifier(ColdBrewAppearanceModifier(appearance: store.preferences.appearance))
        .onChange(of: store.activePopoverPage) { _, _ in
            onLayoutChange?()
        }
        .onChange(of: store.fanMode) { _, _ in
            onLayoutChange?()
        }
        .onChange(of: store.awakeManager.isActive) { _, _ in
            onLayoutChange?()
        }
        .onChange(of: store.authErrorMessage) { _, _ in
            onLayoutChange?()
        }
        .onChange(of: store.isAuthorizing) { _, _ in
            onLayoutChange?()
        }
        .onChange(of: store.safetyOverrideActive) { _, _ in
            onLayoutChange?()
        }
    }
}

// MARK: - 1. Header

private struct PopoverHeaderView: View, Equatable {
    let hardwareModelName: String
    let colorScheme: ColorScheme

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)

        HStack {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(palette.badgeFill)
                        .overlay {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(palette.badgeBorder, lineWidth: 1)
                        }
                    ColdBrewLogoIcon(size: 16, style: .header)
                }
                .frame(width: 28, height: 28)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Cold Brew")
                        .font(ColdBrewFont.sans(15, weight: .semibold))
                        .tracking(-0.22)
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)

                    Text(hardwareModelName)
                        .font(ColdBrewFont.sans(11))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }
}

// MARK: - 2. Hero Telemetry

private struct PopoverHeroTelemetryView: View {
    @Bindable var store: ColdBrewStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)
        let heroTempText = store.telemetry.isAvailable
            ? ColdBrewFormatter.temperatureWhole(store.telemetry.cpuTemperatureC, unit: store.temperatureUnit)
            : "--"
        let heroRPMText = store.telemetry.fans.isEmpty
            ? "--"
            : ColdBrewFormatter.rpmGrouped(store.telemetry.averageFanRPM)
        let barFraction = max(CGFloat(store.telemetry.thermalBarProgress), 0.02)
        let quantizedProgress = Int((barFraction * 100).rounded())

        VStack(spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.tr("popover.cpu_soc"))
                        .font(ColdBrewFont.sans(10, weight: .semibold))
                        .tracking(0.7)
                        .foregroundStyle(palette.textSecondary)

                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(heroTempText)
                            .font(ColdBrewFont.mono(32, weight: .medium))
                            .tracking(-1.28)
                            .foregroundStyle(palette.textPrimary)
                        Text(store.temperatureUnit.symbol)
                            .font(ColdBrewFont.mono(16))
                            .foregroundStyle(palette.textSecondary)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 3) {
                    Text(L10n.tr("popover.active_rpm"))
                        .font(ColdBrewFont.sans(10, weight: .semibold))
                        .tracking(0.7)
                        .foregroundStyle(palette.textSecondary)

                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(heroRPMText)
                            .font(ColdBrewFont.mono(22, weight: .medium))
                            .tracking(-0.66)
                            .foregroundStyle(palette.textPrimary)
                        Text("RPM")
                            .font(ColdBrewFont.mono(11, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                    }

                    Text(store.fanSplitSubtitle)
                        .font(ColdBrewFont.mono(11))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                }
            }

            VStack(spacing: 5) {
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(palette.trackFill)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    palette.thermalBarGradientStart,
                                    palette.thermalBarGradientEnd
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .scaleEffect(x: barFraction, y: 1, anchor: .leading)
                        .animation(.easeOut(duration: 0.18), value: quantizedProgress)
                }
                .frame(height: 4)
                .clipShape(Capsule())

                HStack {
                    Text(ColdBrewFormatter.temperatureWithUnit(40, unit: store.temperatureUnit))
                        .font(ColdBrewFont.mono(10))
                        .foregroundStyle(palette.textMonoMuted)
                    Spacer()
                    Text(store.thermalScaleDescription)
                        .font(ColdBrewFont.sans(11))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                    Spacer()
                    Text(ColdBrewFormatter.temperatureWithUnit(95, unit: store.temperatureUnit))
                        .font(ColdBrewFont.mono(10))
                        .foregroundStyle(palette.textMonoMuted)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 2)
        .padding(.bottom, 14)
    }
}

// MARK: - 3. Fan Mode Selector

private struct PopoverFanModeSelectorView: View {
    @Bindable var store: ColdBrewStore
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var controlNamespace

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)

        HStack(spacing: 3) {
            ForEach(FanMode.allCases) { mode in
                let isSelected = store.fanMode == mode
                Button {
                    Task { await store.selectFanMode(mode) }
                } label: {
                    Text(mode.title)
                        .font(ColdBrewFont.sans(12, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? palette.textPrimary : palette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 28)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(palette.surfaceElevated)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .strokeBorder(palette.borderActiveSegment, lineWidth: 1)
                                    }
                                    .shadow(
                                        color: palette.elevatedShadowColor,
                                        radius: palette.elevatedShadowRadius,
                                        y: palette.elevatedShadowY
                                    )
                                    .matchedGeometryEffect(id: "fanModePill", in: controlNamespace)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(
                    ColdBrewInteractiveButtonStyle(
                        cornerRadius: 7,
                        pressScale: 0.97,
                        hoverFillOpacity: isSelected ? 0.03 : 0.06,
                        pressFillOpacity: 0.10
                    )
                )
                .disabled(store.isAuthorizing)
            }
        }
        .animation(.spring(response: 0.26, dampingFraction: 0.84), value: store.fanMode)
        .padding(3)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(palette.segmentedTrackFill)
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 14)
    }
}

// MARK: - 4. Mode Detail Section

private struct DashedHorizontalLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.width, y: rect.midY))
        return path
    }
}

private struct PopoverSmartCurveLiveSection: View {
    @Bindable var store: ColdBrewStore

    var body: some View {
        SmartCurveChartView(
            cpuTemperatureC: store.referenceTemperatureC,
            profile: store.smartProfile,
            deltaRPM: store.smartDeltaRPM,
            unit: store.temperatureUnit
        )
    }
}

private struct PopoverModeDetailView: View {
    @Bindable var store: ColdBrewStore
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ColdBrewPalette {
        ColdBrewTheme.palette(for: colorScheme)
    }

    private var inlineStatusMessage: String? {
        if store.isAuthorizing {
            return L10n.tr("popover.auth_in_progress")
        }
        if store.safetyOverrideActive {
            let thresholdText = ColdBrewFormatter.temperatureWithUnit(
                store.safetyThresholdC,
                unit: store.temperatureUnit
            )
            return L10n.fmt("popover.thermal_override", thresholdText)
        }
        return store.authErrorMessage
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .top) {
                switch store.fanMode {
                case .automatic:
                    automaticModeWell
                        .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
                case .smart:
                    smartModeWell
                        .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
                case .manual:
                    manualModeWell
                        .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
                }
            }
            .clipped()
            .animation(.spring(response: 0.28, dampingFraction: 0.88), value: store.fanMode)

            if let message = inlineStatusMessage {
                HStack(spacing: 6) {
                    Circle()
                        .fill(palette.accentBrew)
                        .frame(width: 5, height: 5)
                    Text(message)
                        .font(ColdBrewFont.sans(11))
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(palette.wellBackground)
                        .overlay {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(palette.borderSubtle, lineWidth: 1)
                        }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.spring(response: 0.24, dampingFraction: 0.86), value: inlineStatusMessage)
        .padding(.horizontal, 18)
        .padding(.bottom, 14)
    }

    private var automaticModeWell: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                HStack(spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(palette.controlFill)
                            .overlay {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(palette.controlBorder, lineWidth: 1)
                            }
                        CheckCircleIcon(size: 12)
                    }
                    .frame(width: 22, height: 22)

                    Text(L10n.tr("popover.auto.title"))
                        .font(ColdBrewFont.sans(12, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                }

                Spacer()

                Text(L10n.tr("popover.auto.badge"))
                    .font(ColdBrewFont.mono(10, weight: .medium))
                    .foregroundStyle(palette.textMonoMuted)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(palette.badgeSubtleFill)
                            .overlay {
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .strokeBorder(palette.badgeSubtleBorder, lineWidth: 1)
                            }
                    }
            }

            Text(L10n.tr("popover.auto.description"))
                .font(ColdBrewFont.sans(12))
                .foregroundStyle(palette.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 0) {
                Rectangle()
                    .fill(palette.borderSubtle)
                    .frame(height: 1)
                    .padding(.bottom, 9)

                HStack {
                    Text("\(ColdBrewFormatter.rpmGrouped(store.fanMinRPM)) – \(ColdBrewFormatter.rpmGrouped(store.fanMaxRPM)) RPM")
                        .font(ColdBrewFont.mono(11))
                        .foregroundStyle(palette.textMonoMuted)

                    Spacer()

                    Button {
                        Task { await store.selectFanMode(.smart) }
                    } label: {
                        HStack(spacing: 4) {
                            Text(L10n.tr("popover.auto.cta"))
                                .font(ColdBrewFont.sans(11, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                            ChevronRightIcon(size: 10, color: palette.textPrimary)
                        }
                    }
                    .buttonStyle(ColdBrewGhostButtonStyle(cornerRadius: 6, horizontalPadding: 6, verticalPadding: 3))
                    .padding(.trailing, -6)
                    .padding(.vertical, -3)
                }
            }
        }
        .padding(.vertical, 13)
        .padding(.horizontal, 14)
        .background(wellCardBackground)
    }

    private var smartModeWell: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.tr("popover.smart.title"))
                    .font(ColdBrewFont.sans(12, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)

                Spacer()

                HStack(spacing: 10) {
                    HStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(palette.accentCurve)
                            .frame(width: 10, height: 2)
                        Text("Cold Brew")
                            .font(ColdBrewFont.sans(11, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                    }

                    HStack(spacing: 5) {
                        DashedHorizontalLine()
                            .stroke(palette.curveBaseline, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                            .frame(width: 10, height: 2)

                        Text("macOS")
                            .font(ColdBrewFont.sans(11))
                            .foregroundStyle(palette.textMuted)
                    }
                }
            }

            PopoverSmartCurveLiveSection(store: store)

            HStack {
                HStack(spacing: 5) {
                    ForEach(SmartCurveProfile.allCases) { profile in
                        let isSelected = store.smartProfile == profile
                        Button {
                            Task { await store.selectSmartProfile(profile) }
                        } label: {
                            Text(profile.title)
                                .font(ColdBrewFont.sans(11, weight: isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? palette.textPrimary : palette.textSecondary)
                                .padding(.horizontal, 8)
                                .frame(height: 24)
                                .background {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(isSelected ? palette.surfaceElevated : palette.chipInactiveFill)
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                .strokeBorder(
                                                    isSelected ? palette.borderActiveControl : palette.chipInactiveBorder,
                                                    lineWidth: 1
                                                )
                                        }
                                        .shadow(
                                            color: isSelected ? palette.chipShadowColor : .clear,
                                            radius: palette.chipShadowRadius,
                                            y: palette.chipShadowY
                                        )
                                }
                        }
                        .buttonStyle(
                            ColdBrewInteractiveButtonStyle(
                                cornerRadius: 6,
                                pressScale: 0.95,
                                hoverFillOpacity: isSelected ? 0.04 : 0.06,
                                pressFillOpacity: 0.11
                            )
                        )
                    }
                }
                .animation(.spring(response: 0.22, dampingFraction: 0.84), value: store.smartProfile)

                Spacer()

                Text(
                    L10n.fmt(
                        "popover.smart.start_threshold",
                        ColdBrewFormatter.temperatureWithUnit(store.smartProfile.startTemperatureC, unit: store.temperatureUnit)
                    )
                )
                    .font(ColdBrewFont.mono(11))
                    .foregroundStyle(palette.textSecondary)
                    .contentTransition(.numericText())
                    .animation(.easeOut(duration: 0.20), value: store.smartProfile)
            }
            .padding(.top, 2)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .background(wellCardBackground)
    }

    private var manualModeWell: some View {
        let minRPM = store.fanMinRPM
        let maxRPM = store.fanMaxRPM
        let presets = ManualFanPreset.presets(minRPM: minRPM, maxRPM: maxRPM)

        return VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text(L10n.tr("popover.manual.title"))
                    .font(ColdBrewFont.sans(12, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)

                Spacer()

                if store.fanCount > 1 {
                    Button {
                        Task { await store.setFansSynchronized(!store.fansSynchronized) }
                    } label: {
                        HStack(spacing: 5) {
                            if store.fansSynchronized {
                                CheckmarkIcon(size: 10)
                                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                            }
                            Text(L10n.tr("popover.manual.synced"))
                                .font(ColdBrewFont.sans(11, weight: .medium))
                                .foregroundStyle(store.fansSynchronized ? palette.textPrimary : palette.textSecondary)
                        }
                        .padding(.horizontal, 8)
                        .frame(height: 22)
                        .background {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(store.fansSynchronized ? palette.badgeFill : palette.chipInactiveFill)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(
                                            store.fansSynchronized ? palette.badgeBorder : palette.chipInactiveBorder,
                                            lineWidth: 1
                                        )
                                }
                                .shadow(
                                    color: store.fansSynchronized ? palette.chipShadowColor : .clear,
                                    radius: palette.chipShadowRadius,
                                    y: palette.chipShadowY
                                )
                        }
                    }
                    .buttonStyle(
                        ColdBrewInteractiveButtonStyle(
                            cornerRadius: 6,
                            pressScale: 0.95,
                            hoverFillOpacity: 0.06,
                            pressFillOpacity: 0.11
                        )
                    )
                    .animation(.spring(response: 0.22, dampingFraction: 0.82), value: store.fansSynchronized)
                }
            }

            ForEach(Array(store.fanSpecs.enumerated()), id: \.element.id) { idx, fan in
                let target = idx < store.manualTargetRPMs.count ? store.manualTargetRPMs[idx] : fan.minRPM
                let targetText = "\(ColdBrewFormatter.rpmGrouped(target)) RPM"

                VStack(spacing: 7) {
                    HStack {
                        Text(fan.label)
                            .font(ColdBrewFont.sans(12, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        Text(targetText)
                            .font(ColdBrewFont.mono(12, weight: .medium))
                            .foregroundStyle(palette.textPrimary)
                            .contentTransition(.numericText())
                            .animation(.easeOut(duration: 0.16), value: targetText)
                    }

                    ColdBrewSlider(
                        value: target,
                        range: min(fan.minRPM, fan.maxRPM)...max(fan.minRPM, fan.maxRPM),
                        onChanged: { draft in
                            store.updateManualTargetDraft(fanIndex: idx, rpm: draft)
                        },
                        onCommit: { finalValue in
                            Task { await store.commitManualTarget(fanIndex: idx, rpm: finalValue) }
                        }
                    )
                }
            }

            HStack(spacing: 5) {
                ForEach(presets) { preset in
                    let isSelected = isPresetActive(preset)
                    Button {
                        Task { await store.applyManualPreset(preset) }
                    } label: {
                        VStack(spacing: 1) {
                            Text(preset.title)
                                .font(ColdBrewFont.sans(11, weight: isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? palette.textPrimary : palette.textSecondary)
                            Text(ColdBrewFormatter.rpmCompact(preset.rpm))
                                .font(ColdBrewFont.mono(10, weight: isSelected ? .medium : .regular))
                                .foregroundStyle(isSelected ? palette.textSecondary : palette.textMonoMuted)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 4)
                        .background {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(isSelected ? palette.surfaceElevated : palette.chipInactiveFill)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(
                                            isSelected ? palette.borderActiveControl : palette.chipInactiveBorder,
                                            lineWidth: 1
                                        )
                                }
                                .shadow(
                                    color: isSelected ? palette.chipShadowColor : .clear,
                                    radius: palette.chipShadowRadius,
                                    y: palette.chipShadowY
                                )
                        }
                    }
                    .buttonStyle(
                        ColdBrewInteractiveButtonStyle(
                            cornerRadius: 7,
                            pressScale: 0.95,
                            hoverFillOpacity: isSelected ? 0.04 : 0.06,
                            pressFillOpacity: 0.11
                        )
                    )
                }
            }
            .animation(.spring(response: 0.22, dampingFraction: 0.84), value: store.manualTargetRPMs)
            .padding(.top, 2)
        }
        .padding(.top, 13)
        .padding(.bottom, 14)
        .padding(.horizontal, 14)
        .background(wellCardBackground)
    }

    private func isPresetActive(_ preset: ManualFanPreset) -> Bool {
        guard !store.manualTargetRPMs.isEmpty else { return false }
        return store.manualTargetRPMs.allSatisfy { abs($0 - preset.rpm) <= 60 }
    }

    private var wellCardBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(palette.wellBackground)
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(palette.borderSubtle, lineWidth: 1)
            }
    }
}

// MARK: - 5. Manter Desperto

private struct PopoverAwakeSectionView: View {
    @Bindable var awakeManager: AwakeManager
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)
        let isActive = awakeManager.isActive

        VStack(spacing: 11) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isActive ? palette.awakeBadgeActiveFill : palette.awakeBadgeInactiveFill)
                        .overlay {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(isActive ? palette.awakeBadgeActiveBorder : palette.awakeBadgeInactiveBorder, lineWidth: 1)
                        }
                    CoffeeCupIcon(isActive: isActive, size: 15)
                }
                .frame(width: 28, height: 28)

                VStack(alignment: .leading, spacing: 1) {
                    Text(L10n.tr("popover.awake.title"))
                        .font(ColdBrewFont.sans(13, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)

                    if isActive {
                        HStack(spacing: 0) {
                            Text(L10n.tr("popover.awake.active_prefix"))
                                .font(ColdBrewFont.sans(11))
                                .foregroundStyle(palette.textSecondary)
                            Text(awakeManager.formattedRemaining)
                                .font(ColdBrewFont.mono(11, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                                .contentTransition(.numericText())
                                .animation(.easeOut(duration: 0.20), value: awakeManager.formattedRemaining)
                        }
                    } else {
                        Text(L10n.tr("popover.awake.inactive_subtitle"))
                            .font(ColdBrewFont.sans(11))
                            .foregroundStyle(palette.textSecondary)
                    }
                }

                Spacer()

                ColdBrewToggle(isOn: isActive, style: .regular) {
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                        awakeManager.toggle()
                    }
                }
            }

            if isActive {
                VStack(spacing: 11) {
                    HStack(spacing: 5) {
                        ForEach(AwakeDuration.allCases) { duration in
                            let isSelected = awakeManager.selectedDuration == duration
                            Button {
                                awakeManager.selectDuration(duration)
                            } label: {
                                Text(duration.title)
                                    .font(
                                        duration == .indefinite
                                            ? ColdBrewFont.sans(11, weight: isSelected ? .semibold : .medium)
                                            : ColdBrewFont.mono(11, weight: isSelected ? .semibold : .medium)
                                    )
                                    .foregroundStyle(isSelected ? palette.textPrimary : palette.textSecondary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 25)
                                    .background {
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(isSelected ? palette.surfaceElevated : palette.chipInactiveFill)
                                            .overlay {
                                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                    .strokeBorder(
                                                        isSelected ? palette.borderActiveControl : palette.chipInactiveBorder,
                                                        lineWidth: 1
                                                    )
                                            }
                                            .shadow(
                                                color: isSelected ? palette.chipShadowColor : .clear,
                                                radius: palette.chipShadowRadius,
                                                y: palette.chipShadowY
                                            )
                                    }
                            }
                            .buttonStyle(
                                ColdBrewInteractiveButtonStyle(
                                    cornerRadius: 7,
                                    pressScale: 0.95,
                                    hoverFillOpacity: isSelected ? 0.04 : 0.06,
                                    pressFillOpacity: 0.11
                                )
                            )
                        }
                    }
                    .animation(.spring(response: 0.22, dampingFraction: 0.84), value: awakeManager.selectedDuration)

                    HStack(spacing: 10) {
                        DisplayIcon(size: 14)
                            .frame(width: 28, height: 20)

                        Text(L10n.tr("popover.awake.allow_display_dim"))
                            .font(ColdBrewFont.sans(12))
                            .foregroundStyle(palette.textSecondary)

                        Spacer()

                        ColdBrewToggle(isOn: awakeManager.allowDisplayDim, style: .compact) {
                            awakeManager.setAllowDisplayDim(!awakeManager.allowDisplayDim)
                        }
                    }
                    .padding(.top, 1)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .clipped()
        .animation(.spring(response: 0.26, dampingFraction: 0.86), value: isActive)
        .padding(.horizontal, 18)
        .padding(.top, isActive ? 13 : 14)
        .padding(.bottom, isActive ? 14 : 16)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(palette.borderSubtle)
                .frame(height: 1)
        }
    }
}

// MARK: - 6. Sensores Summary

private struct PopoverSensorsSectionView: View {
    @Bindable var store: ColdBrewStore
    var onOpenSensors: (() -> Void)?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)
        let unit = store.temperatureUnit

        VStack(spacing: 7) {
            HStack {
                Text(L10n.tr("popover.sensors.header"))
                    .font(ColdBrewFont.sans(11, weight: .semibold))
                    .tracking(0.44)
                    .foregroundStyle(palette.textSecondary)

                Spacer()

                Button {
                    store.openSensors()
                    onOpenSensors?()
                } label: {
                    HStack(spacing: 4) {
                        Text(L10n.fmt("popover.sensors.view_all", store.telemetry.totalSensorCount))
                            .font(ColdBrewFont.sans(11, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                        ChevronRightIcon(size: 10, color: palette.textSecondary)
                    }
                }
                .buttonStyle(ColdBrewGhostButtonStyle(cornerRadius: 6, horizontalPadding: 6, verticalPadding: 3))
                .padding(.trailing, -6)
                .padding(.vertical, -3)
            }

            VStack(spacing: 5) {
                ForEach(store.telemetry.previewSensors) { sensor in
                    PopoverPreviewSensorRowView(
                        name: sensor.name,
                        category: sensor.category,
                        isHighlighted: sensor.isHighlighted,
                        formattedTemp: ColdBrewFormatter.temperatureWithUnit(sensor.temperatureC, unit: unit),
                        colorScheme: colorScheme,
                        action: {
                            store.openSensors()
                            onOpenSensors?()
                        }
                    )
                    .equatable()
                }
            }
            .padding(.horizontal, -6)
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 13)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(palette.borderSubtle)
                .frame(height: 1)
        }
    }
}

private struct PopoverPreviewSensorRowView: View, Equatable {
    let name: String
    let category: SensorCategory
    let isHighlighted: Bool
    let formattedTemp: String
    let colorScheme: ColorScheme
    let action: () -> Void

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.name == rhs.name
            && lhs.category == rhs.category
            && lhs.isHighlighted == rhs.isHighlighted
            && lhs.formattedTemp == rhs.formattedTemp
            && lhs.colorScheme == rhs.colorScheme
    }

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)

        Button(action: action) {
            HStack(spacing: 8) {
                SensorRowIcon(category: category, size: 13)
                    .frame(width: 18, height: 18)

                Text(name)
                    .font(ColdBrewFont.sans(12))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer()

                Text(formattedTemp)
                    .font(ColdBrewFont.mono(12, weight: isHighlighted ? .medium : .regular))
                    .foregroundStyle(isHighlighted ? palette.textPrimary : palette.textSecondary)
                    .frame(width: 42, alignment: .trailing)
            }
            .padding(.horizontal, 6)
            .frame(height: 22)
            .contentShape(Rectangle())
        }
        .buttonStyle(
            ColdBrewInteractiveButtonStyle(
                cornerRadius: 6,
                pressScale: 0.985,
                hoverFillOpacity: 0.055,
                pressFillOpacity: 0.10
            )
        )
    }
}

// MARK: - 7. Footer

private struct PopoverFooterView: View {
    var onOpenPreferences: (() -> Void)?
    var onQuit: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)

        HStack {
            Button {
                onOpenPreferences?()
            } label: {
                HStack(spacing: 6) {
                    PreferencesGearIcon(size: 13)
                    Text(L10n.tr("popover.footer.preferences"))
                        .font(ColdBrewFont.sans(11, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                    keycap("⌘,", palette: palette)
                }
            }
            .buttonStyle(ColdBrewGhostButtonStyle(cornerRadius: 6, horizontalPadding: 7, verticalPadding: 4))

            Spacer()

            Button(action: onQuit) {
                HStack(spacing: 6) {
                    Text(L10n.tr("popover.footer.quit"))
                        .font(ColdBrewFont.sans(11, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                    keycap("⌘Q", palette: palette)
                }
            }
            .buttonStyle(ColdBrewGhostButtonStyle(cornerRadius: 6, horizontalPadding: 7, verticalPadding: 4))
        }
        .padding(.horizontal, 11)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .background(palette.footerFill)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(palette.borderSubtle)
                .frame(height: 1)
        }
    }

    private func keycap(_ text: String, palette: ColdBrewPalette) -> some View {
        Text(text)
            .font(ColdBrewFont.mono(10, weight: .medium))
            .foregroundStyle(palette.textMonoMuted)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(palette.keycapFill)
                    .overlay {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(palette.keycapBorder, lineWidth: 1)
                    }
            }
    }
}
