import SwiftUI

struct ColdBrewPopoverView: View {
    @Bindable var store: ColdBrewStore
    var onOpenSensors: (() -> Void)?
    var onOpenPreferences: (() -> Void)?
    var onQuit: () -> Void
    var useLiveGlassBackdrop: Bool = true

    var body: some View {
        VStack(spacing: 0) {
            headerSection
            heroTelemetrySection
            fanModeSelectorSection
            modeDetailSection
            awakeSection
            sensorsSection
            footerSection
        }
        .frame(width: ColdBrewTheme.popoverWidth)
        .background {
            if useLiveGlassBackdrop {
                ZStack {
                    VisualEffectGlassBackground()
                    ColdBrewTheme.surfaceGlass
                }
            } else {
                Color(red: 18 / 255, green: 22 / 255, blue: 29 / 255, opacity: 0.92)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: ColdBrewTheme.popoverRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: ColdBrewTheme.popoverRadius, style: .continuous)
                .strokeBorder(ColdBrewTheme.borderGlass, lineWidth: 1)
        }
        .overlay(alignment: .top) {
            RoundedRectangle(cornerRadius: ColdBrewTheme.popoverRadius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                .mask(
                    VStack(spacing: 0) {
                        Rectangle().frame(height: 18)
                        Spacer()
                    }
                )
                .allowsHitTesting(false)
        }
        .environment(\.colorScheme, .dark)
    }

    // MARK: - 1. Header

    private var headerSection: some View {
        HStack {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                        .overlay {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                        }
                    ColdBrewSwirlIcon(size: 16)
                }
                .frame(width: 28, height: 28)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Cold Brew")
                        .font(ColdBrewFont.sans(15, weight: .semibold))
                        .tracking(-0.22)
                        .foregroundStyle(ColdBrewTheme.textPrimary)
                        .lineLimit(1)

                    Text(store.telemetry.headerSubtitle)
                        .font(ColdBrewFont.sans(11))
                        .foregroundStyle(ColdBrewTheme.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    // MARK: - 2. Hero Telemetry

    private var heroTelemetrySection: some View {
        VStack(spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("CPU / SOC")
                        .font(ColdBrewFont.sans(10, weight: .semibold))
                        .tracking(0.7)
                        .foregroundStyle(ColdBrewTheme.textSecondary)

                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(store.telemetry.isAvailable ? ColdBrewFormatter.temperatureWhole(store.telemetry.cpuTemperatureC) : "--")
                            .font(ColdBrewFont.mono(32, weight: .medium))
                            .tracking(-1.28)
                            .foregroundStyle(ColdBrewTheme.textPrimary)
                        Text("°C")
                            .font(ColdBrewFont.mono(16))
                            .foregroundStyle(ColdBrewTheme.textSecondary)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 3) {
                    Text("ROTAÇÃO ATIVA")
                        .font(ColdBrewFont.sans(10, weight: .semibold))
                        .tracking(0.7)
                        .foregroundStyle(ColdBrewTheme.textSecondary)

                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(store.telemetry.fans.isEmpty ? "--" : ColdBrewFormatter.rpmGrouped(store.telemetry.averageFanRPM))
                            .font(ColdBrewFont.mono(22, weight: .medium))
                            .tracking(-0.66)
                            .foregroundStyle(ColdBrewTheme.textPrimary)
                        Text("RPM")
                            .font(ColdBrewFont.mono(11, weight: .medium))
                            .foregroundStyle(ColdBrewTheme.textSecondary)
                    }

                    Text(store.fanSplitSubtitle)
                        .font(ColdBrewFont.mono(11))
                        .foregroundStyle(ColdBrewTheme.textSecondary)
                        .lineLimit(1)
                }
            }

            VStack(spacing: 5) {
                GeometryReader { geo in
                    let fillWidth = geo.size.width * CGFloat(store.telemetry.thermalBarProgress)
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(ColdBrewTheme.trackFill)
                            .frame(height: 4)
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        ColdBrewTheme.textPrimary.opacity(0.42),
                                        ColdBrewTheme.textPrimary.opacity(0.92)
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(fillWidth, 6), height: 4)
                    }
                }
                .frame(height: 4)

                HStack {
                    Text("40°C")
                        .font(ColdBrewFont.mono(10))
                        .foregroundStyle(ColdBrewTheme.textMonoMuted)
                    Spacer()
                    Text(store.thermalScaleDescription)
                        .font(ColdBrewFont.sans(11))
                        .foregroundStyle(ColdBrewTheme.textSecondary)
                        .lineLimit(1)
                    Spacer()
                    Text("95°C")
                        .font(ColdBrewFont.mono(10))
                        .foregroundStyle(ColdBrewTheme.textMonoMuted)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 2)
        .padding(.bottom, 14)
    }

    // MARK: - 3. Fan Mode Selector

    private var fanModeSelectorSection: some View {
        HStack(spacing: 3) {
            ForEach(FanMode.allCases) { mode in
                let isSelected = store.fanMode == mode
                Button {
                    Task { await store.selectFanMode(mode) }
                } label: {
                    Text(mode.title)
                        .font(ColdBrewFont.sans(12, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? ColdBrewTheme.textPrimary : ColdBrewTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 28)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(ColdBrewTheme.surfaceElevated)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .strokeBorder(ColdBrewTheme.borderActiveSegment, lineWidth: 1)
                                    }
                                    .shadow(color: Color.black.opacity(0.28), radius: 4, y: 2)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(store.isAuthorizing)
            }
        }
        .padding(3)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(ColdBrewTheme.segmentedTrackFill)
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(ColdBrewTheme.borderSubtle, lineWidth: 1)
                }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 14)
    }

    // MARK: - 4. Mode Detail Section

    private var modeDetailSection: some View {
        VStack(spacing: 8) {
            Group {
                switch store.fanMode {
                case .automatic:
                    automaticModeWell
                case .smart:
                    smartModeWell
                case .manual:
                    manualModeWell
                }
            }

            if let message = inlineStatusMessage {
                HStack(spacing: 6) {
                    Circle()
                        .fill(ColdBrewTheme.accentBrew)
                        .frame(width: 5, height: 5)
                    Text(message)
                        .font(ColdBrewFont.sans(11))
                        .foregroundStyle(ColdBrewTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(ColdBrewTheme.wellBackground)
                        .overlay {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(ColdBrewTheme.borderSubtle, lineWidth: 1)
                        }
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 14)
    }

    private var inlineStatusMessage: String? {
        if store.isAuthorizing {
            return "Solicitando permissão de administrador…"
        }
        if store.safetyOverrideActive {
            return "Proteção térmica: modo automático retomado acima de 92°C."
        }
        return store.authErrorMessage
    }

    private var automaticModeWell: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                HStack(spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.white.opacity(0.07))
                            .overlay {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
                            }
                        CheckCircleIcon(size: 12)
                    }
                    .frame(width: 22, height: 22)

                    Text("Gerenciado pelo macOS")
                        .font(ColdBrewFont.sans(12, weight: .semibold))
                        .foregroundStyle(ColdBrewTheme.textPrimary)
                }

                Spacer()

                Text("SMC padrão")
                    .font(ColdBrewFont.mono(10, weight: .medium))
                    .foregroundStyle(ColdBrewTheme.textMonoMuted)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color.white.opacity(0.05))
                            .overlay {
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                            }
                    }
            }

            Text("As ventoinhas seguem a curva original do sistema e mantêm rotação mínima até cargas mais pesadas.")
                .font(ColdBrewFont.sans(12))
                .foregroundStyle(ColdBrewTheme.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 0) {
                Rectangle()
                    .fill(ColdBrewTheme.borderSubtle)
                    .frame(height: 1)
                    .padding(.bottom, 9)

                HStack {
                    Text("\(ColdBrewFormatter.rpmGrouped(store.telemetry.minFanRPM)) – \(ColdBrewFormatter.rpmGrouped(store.telemetry.maxFanRPM)) RPM")
                        .font(ColdBrewFont.mono(11))
                        .foregroundStyle(ColdBrewTheme.textMonoMuted)

                    Spacer()

                    Button {
                        Task { await store.selectFanMode(.smart) }
                    } label: {
                        HStack(spacing: 4) {
                            Text("Usar Inteligente")
                                .font(ColdBrewFont.sans(11, weight: .medium))
                                .foregroundStyle(ColdBrewTheme.textPrimary)
                            ChevronRightIcon(size: 10, color: ColdBrewTheme.textPrimary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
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
                Text("Curva proativa")
                    .font(ColdBrewFont.sans(12, weight: .semibold))
                    .foregroundStyle(ColdBrewTheme.textPrimary)

                Spacer()

                HStack(spacing: 10) {
                    HStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(ColdBrewTheme.accentCurve)
                            .frame(width: 10, height: 2)
                        Text("Cold Brew")
                            .font(ColdBrewFont.sans(11, weight: .medium))
                            .foregroundStyle(ColdBrewTheme.textSecondary)
                    }

                    HStack(spacing: 5) {
                        Canvas { context, size in
                            var path = Path()
                            path.move(to: CGPoint(x: 0, y: size.height / 2))
                            path.addLine(to: CGPoint(x: size.width, y: size.height / 2))
                            context.stroke(
                                path,
                                with: .color(ColdBrewTheme.textMuted),
                                style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])
                            )
                        }
                        .frame(width: 10, height: 2)

                        Text("macOS")
                            .font(ColdBrewFont.sans(11))
                            .foregroundStyle(ColdBrewTheme.textMuted)
                    }
                }
            }

            SmartCurveChartView(
                cpuTemperatureC: store.telemetry.cpuTemperatureC,
                profile: store.smartProfile,
                deltaRPM: store.smartDeltaRPM
            )

            HStack {
                HStack(spacing: 5) {
                    ForEach(SmartCurveProfile.allCases) { profile in
                        let isSelected = store.smartProfile == profile
                        Button {
                            Task { await store.selectSmartProfile(profile) }
                        } label: {
                            Text(profile.title)
                                .font(ColdBrewFont.sans(11, weight: isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? ColdBrewTheme.textPrimary : ColdBrewTheme.textSecondary)
                                .padding(.horizontal, 8)
                                .frame(height: 24)
                                .background {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(isSelected ? ColdBrewTheme.surfaceElevated : ColdBrewTheme.chipInactiveFill)
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                .strokeBorder(
                                                    isSelected ? ColdBrewTheme.borderActiveControl : ColdBrewTheme.chipInactiveBorder,
                                                    lineWidth: 1
                                                )
                                        }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()

                Text("Início \(Int(store.smartProfile.startTemperatureC))°C")
                    .font(ColdBrewFont.mono(11))
                    .foregroundStyle(ColdBrewTheme.textSecondary)
            }
            .padding(.top, 2)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .background(wellCardBackground)
    }

    private var manualModeWell: some View {
        let minRPM = store.telemetry.minFanRPM
        let maxRPM = store.telemetry.maxFanRPM
        let presets = ManualFanPreset.presets(minRPM: minRPM, maxRPM: maxRPM)

        return VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("Rotação manual")
                    .font(ColdBrewFont.sans(12, weight: .semibold))
                    .foregroundStyle(ColdBrewTheme.textPrimary)

                Spacer()

                if store.telemetry.fans.count > 1 {
                    Button {
                        Task { await store.setFansSynchronized(!store.fansSynchronized) }
                    } label: {
                        HStack(spacing: 5) {
                            if store.fansSynchronized {
                                CheckmarkIcon(size: 10)
                            }
                            Text("Sincronizadas")
                                .font(ColdBrewFont.sans(11, weight: .medium))
                                .foregroundStyle(store.fansSynchronized ? ColdBrewTheme.textPrimary : ColdBrewTheme.textSecondary)
                        }
                        .padding(.horizontal, 8)
                        .frame(height: 22)
                        .background {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(store.fansSynchronized ? Color.white.opacity(0.08) : ColdBrewTheme.chipInactiveFill)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(
                                            store.fansSynchronized ? Color.white.opacity(0.14) : ColdBrewTheme.chipInactiveBorder,
                                            lineWidth: 1
                                        )
                                }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            ForEach(Array(store.telemetry.fans.enumerated()), id: \.element.id) { idx, fan in
                let target = idx < store.manualTargetRPMs.count ? store.manualTargetRPMs[idx] : fan.currentRPM
                VStack(spacing: 7) {
                    HStack {
                        Text(fan.label)
                            .font(ColdBrewFont.sans(12, weight: .medium))
                            .foregroundStyle(ColdBrewTheme.textSecondary)
                        Spacer()
                        Text("\(ColdBrewFormatter.rpmGrouped(target)) RPM")
                            .font(ColdBrewFont.mono(12, weight: .medium))
                            .foregroundStyle(ColdBrewTheme.textPrimary)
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
                                .foregroundStyle(isSelected ? ColdBrewTheme.textPrimary : ColdBrewTheme.textSecondary)
                            Text(ColdBrewFormatter.rpmCompact(preset.rpm))
                                .font(ColdBrewFont.mono(10, weight: isSelected ? .medium : .regular))
                                .foregroundStyle(isSelected ? ColdBrewTheme.textSecondary : ColdBrewTheme.textMonoMuted)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 4)
                        .background {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(isSelected ? ColdBrewTheme.surfaceElevated : ColdBrewTheme.chipInactiveFill)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(
                                            isSelected ? ColdBrewTheme.borderActiveControl : ColdBrewTheme.chipInactiveBorder,
                                            lineWidth: 1
                                        )
                                }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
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
            .fill(ColdBrewTheme.wellBackground)
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(ColdBrewTheme.borderSubtle, lineWidth: 1)
            }
    }

    // MARK: - 5. Manter Desperto

    private var awakeSection: some View {
        let isActive = store.awakeManager.isActive

        return VStack(spacing: 11) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isActive ? Color.white.opacity(0.08) : Color.white.opacity(0.05))
                        .overlay {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(isActive ? Color.white.opacity(0.14) : Color.white.opacity(0.09), lineWidth: 1)
                        }
                    CoffeeCupIcon(isActive: isActive, size: 15)
                }
                .frame(width: 28, height: 28)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Manter desperto")
                        .font(ColdBrewFont.sans(13, weight: .semibold))
                        .foregroundStyle(ColdBrewTheme.textPrimary)

                    if isActive {
                        HStack(spacing: 0) {
                            Text("Ativo · ")
                                .font(ColdBrewFont.sans(11))
                                .foregroundStyle(ColdBrewTheme.textSecondary)
                            Text(store.awakeManager.formattedRemaining)
                                .font(ColdBrewFont.mono(11, weight: .medium))
                                .foregroundStyle(ColdBrewTheme.textPrimary)
                        }
                    } else {
                        Text("Inativo · segue o repouso do macOS")
                            .font(ColdBrewFont.sans(11))
                            .foregroundStyle(ColdBrewTheme.textSecondary)
                    }
                }

                Spacer()

                ColdBrewToggle(isOn: isActive, style: .regular) {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                        store.awakeManager.toggle()
                    }
                }
            }

            if isActive {
                HStack(spacing: 5) {
                    ForEach(AwakeDuration.allCases) { duration in
                        let isSelected = store.awakeManager.selectedDuration == duration
                        Button {
                            store.awakeManager.selectDuration(duration)
                        } label: {
                            Text(duration.title)
                                .font(
                                    duration == .indefinite
                                        ? ColdBrewFont.sans(11, weight: isSelected ? .semibold : .medium)
                                        : ColdBrewFont.mono(11, weight: isSelected ? .semibold : .medium)
                                )
                                .foregroundStyle(isSelected ? ColdBrewTheme.textPrimary : ColdBrewTheme.textSecondary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 25)
                                .background {
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(isSelected ? ColdBrewTheme.surfaceElevated : ColdBrewTheme.chipInactiveFill)
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                .strokeBorder(
                                                    isSelected ? ColdBrewTheme.borderActiveControl : ColdBrewTheme.chipInactiveBorder,
                                                    lineWidth: 1
                                                )
                                        }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 10) {
                    DisplayIcon(size: 14)
                        .frame(width: 28, height: 20)

                    Text("Permitir escurecer display")
                        .font(ColdBrewFont.sans(12))
                        .foregroundStyle(ColdBrewTheme.textSecondary)

                    Spacer()

                    ColdBrewToggle(isOn: store.awakeManager.allowDisplayDim, style: .compact) {
                        store.awakeManager.setAllowDisplayDim(!store.awakeManager.allowDisplayDim)
                    }
                }
                .padding(.top, 1)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, isActive ? 13 : 14)
        .padding(.bottom, isActive ? 14 : 16)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(ColdBrewTheme.borderSubtle)
                .frame(height: 1)
        }
    }

    // MARK: - 6. Sensores Summary

    private var sensorsSection: some View {
        VStack(spacing: 7) {
            HStack {
                Text("SENSORES")
                    .font(ColdBrewFont.sans(11, weight: .semibold))
                    .tracking(0.44)
                    .foregroundStyle(ColdBrewTheme.textSecondary)

                Spacer()

                Button {
                    onOpenSensors?()
                } label: {
                    HStack(spacing: 4) {
                        Text("Ver todos (\(store.telemetry.totalSensorCount))")
                            .font(ColdBrewFont.sans(11, weight: .medium))
                            .foregroundStyle(ColdBrewTheme.textSecondary)
                        ChevronRightIcon(size: 10, color: ColdBrewTheme.textSecondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            VStack(spacing: 5) {
                ForEach(store.telemetry.previewSensors) { sensor in
                    HStack(spacing: 8) {
                        SensorRowIcon(category: sensor.category, size: 13)
                            .frame(width: 18, height: 18)

                        Text(sensor.name)
                            .font(ColdBrewFont.sans(12))
                            .foregroundStyle(ColdBrewTheme.textPrimary)
                            .lineLimit(1)
                            .truncationMode(.tail)

                        Spacer()

                        Text("\(ColdBrewFormatter.temperatureWhole(sensor.temperatureC))°C")
                            .font(ColdBrewFont.mono(12, weight: sensor.isHighlighted ? .medium : .regular))
                            .foregroundStyle(sensor.isHighlighted ? ColdBrewTheme.textPrimary : ColdBrewTheme.textSecondary)
                            .frame(width: 38, alignment: .trailing)
                    }
                    .frame(height: 22)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 13)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(ColdBrewTheme.borderSubtle)
                .frame(height: 1)
        }
    }

    // MARK: - 7. Footer

    private var footerSection: some View {
        HStack {
            Button {
                onOpenPreferences?()
            } label: {
                HStack(spacing: 6) {
                    PreferencesGearIcon(size: 13)
                    Text("Preferências…")
                        .font(ColdBrewFont.sans(11, weight: .medium))
                        .foregroundStyle(ColdBrewTheme.textSecondary)
                    keycap("⌘,")
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer()

            Button(action: onQuit) {
                HStack(spacing: 6) {
                    Text("Sair")
                        .font(ColdBrewFont.sans(11, weight: .medium))
                        .foregroundStyle(ColdBrewTheme.textSecondary)
                    keycap("⌘Q")
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(ColdBrewTheme.footerFill)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(ColdBrewTheme.borderSubtle)
                .frame(height: 1)
        }
    }

    private func keycap(_ text: String) -> some View {
        Text(text)
            .font(ColdBrewFont.mono(10, weight: .medium))
            .foregroundStyle(ColdBrewTheme.textMonoMuted)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(ColdBrewTheme.keycapFill)
                    .overlay {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(ColdBrewTheme.keycapBorder, lineWidth: 1)
                    }
            }
    }
}
