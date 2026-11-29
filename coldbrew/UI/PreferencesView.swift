import SwiftUI

struct ColdBrewPreferencesView: View {
    @Bindable var store: ColdBrewStore
    @State private var selectedTab: PreferencesTab
    @State private var showResetConfirmation = false
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var sidebarNamespace
    @Namespace private var unitNamespace
    @Namespace private var profileNamespace
    @Namespace private var formatNamespace
    @Namespace private var durationNamespace

    var useLiveGlassBackdrop: Bool = true
    var showMockWindowControls: Bool = false

    private var palette: ColdBrewPalette {
        ColdBrewTheme.palette(for: colorScheme)
    }

    init(
        store: ColdBrewStore,
        initialTab: PreferencesTab = .general,
        useLiveGlassBackdrop: Bool = true,
        showMockWindowControls: Bool = false
    ) {
        self.store = store
        self._selectedTab = State(initialValue: initialTab)
        self.useLiveGlassBackdrop = useLiveGlassBackdrop
        self.showMockWindowControls = showMockWindowControls
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebarSection
            contentPane
        }
        .frame(
            width: PreferencesWindowController.windowSize.width,
            height: PreferencesWindowController.windowSize.height
        )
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
                .strokeBorder(palette.preferencesTopInnerHighlight, lineWidth: 1)
                .mask(
                    VStack(spacing: 0) {
                        Rectangle().frame(height: 18)
                        Spacer()
                    }
                )
                .allowsHitTesting(false)
        }
        .modifier(ColdBrewAppearanceModifier(appearance: store.preferences.appearance))
        .ignoresSafeArea()
    }

    // MARK: - Sidebar

    private var sidebarSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if showMockWindowControls {
                HStack(spacing: 7) {
                    Circle()
                        .fill(palette.windowControlPrimaryFill)
                        .overlay { Circle().strokeBorder(palette.windowControlPrimaryBorder, lineWidth: 1) }
                        .frame(width: 11, height: 11)
                    Circle()
                        .fill(palette.windowControlSecondaryFill)
                        .overlay { Circle().strokeBorder(palette.windowControlSecondaryBorder, lineWidth: 1) }
                        .frame(width: 11, height: 11)
                    Circle()
                        .fill(palette.windowControlSecondaryFill)
                        .overlay { Circle().strokeBorder(palette.windowControlSecondaryBorder, lineWidth: 1) }
                        .frame(width: 11, height: 11)
                }
                .padding(.horizontal, 6)
            } else {
                Color.clear
                    .frame(height: 14)
            }

            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(palette.badgeFill)
                        .overlay {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(palette.badgeBorder, lineWidth: 1)
                        }
                    ColdBrewLogoIcon(size: 13, style: .sidebar)
                }
                .frame(width: 22, height: 22)

                Text("Cold Brew")
                    .font(ColdBrewFont.sans(13, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)

            VStack(spacing: 3) {
                ForEach(PreferencesTab.allCases) { tab in
                    let isSelected = selectedTab == tab
                    let iconColor = isSelected ? palette.textPrimary : palette.textSecondary
                    Button {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                            selectedTab = tab
                        }
                    } label: {
                        HStack(spacing: 8) {
                            sidebarIcon(for: tab, color: iconColor, isSelected: isSelected)
                                .frame(width: 18, height: 18)

                            Text(tab.title)
                                .font(ColdBrewFont.sans(12, weight: isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? palette.textPrimary : palette.textSecondary)
                                .lineLimit(1)

                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 8)
                        .frame(height: 30)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(palette.surfaceElevated)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(palette.preferencesActiveSegmentBorder, lineWidth: 1)
                                    }
                                    .shadow(
                                        color: palette.chipShadowColor,
                                        radius: palette.chipShadowRadius,
                                        y: palette.chipShadowY
                                    )
                                    .matchedGeometryEffect(id: "prefSidebarTab", in: sidebarNamespace)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(
                        ColdBrewInteractiveButtonStyle(
                            cornerRadius: 8,
                            pressScale: 0.97,
                            hoverFillOpacity: isSelected ? 0.03 : 0.06,
                            pressFillOpacity: 0.10
                        )
                    )
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.top, 16)
        .padding(.bottom, 14)
        .padding(.horizontal, 10)
        .frame(width: 176)
        .frame(maxHeight: .infinity)
        .background(useLiveGlassBackdrop ? palette.preferencesSidebarFill : palette.preferencesSidebarSnapshotFill)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(palette.borderSubtle)
                .frame(width: 1)
        }
    }

    @ViewBuilder
    private func sidebarIcon(for tab: PreferencesTab, color: Color, isSelected: Bool) -> some View {
        switch tab {
        case .general:
            SlidersTabIcon(size: 13, color: color)
        case .smartCurve:
            CurveTabIcon(size: 13, color: color)
        case .menuBar:
            MenuBarTabIcon(size: 13, color: color)
        case .awake:
            CoffeeCupIcon(isActive: isSelected, size: 13, showSteam: false, overrideColor: color)
        }
    }

    // MARK: - Content Pane

    private var contentPane: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(selectedTab.title)
                    .font(ColdBrewFont.sans(15, weight: .semibold))
                    .tracking(-0.225)
                    .foregroundStyle(palette.textPrimary)

                Text(selectedTab.subtitle)
                    .font(ColdBrewFont.sans(11))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 12)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(palette.borderSubtle)
                    .frame(height: 1)
            }

            ZStack(alignment: .top) {
                ScrollView(.vertical, showsIndicators: true) {
                    activeTabContent
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .padding(.horizontal, 20)
                        .padding(.top, 14)
                        .padding(.bottom, 18)
                }
                .scrollBounceBehavior(.basedOnSize)
                .id(selectedTab)
                .transition(.opacity.combined(with: .offset(y: 4)))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipped()
            .animation(.spring(response: 0.25, dampingFraction: 0.88), value: selectedTab)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.preferencesContentOverlay)
    }

    @ViewBuilder
    private var activeTabContent: some View {
        switch selectedTab {
        case .general:
            generalTabContent
        case .smartCurve:
            smartCurveTabContent
        case .menuBar:
            menuBarTabContent
        case .awake:
            awakeTabContent
        }
    }

    // MARK: - Tab 1: Geral

    private var generalTabContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingsGroup(title: L10n.tr("preferences.general.section.system")) {
                settingsRow(
                    title: L10n.tr("preferences.general.launch_at_login"),
                    subtitle: store.loginItemErrorMessage,
                    subtitleColor: store.loginItemErrorMessage == nil ? nil : palette.accentBrew,
                    verticalPadding: 10,
                    showsDivider: true
                ) {
                    ColdBrewToggle(isOn: store.launchAtLogin, style: .preferences) {
                        store.setLaunchAtLogin(!store.launchAtLogin)
                    }
                }

                settingsRow(title: L10n.tr("preferences.general.appearance"), showsDivider: true) {
                    ColdBrewMenuPicker(
                        selectedLabel: store.preferences.appearance.title,
                        options: AppAppearance.allCases,
                        optionLabel: \.title,
                        selection: store.preferences.appearance
                    ) { appearance in
                        store.setAppearance(appearance)
                    }
                }

                settingsRow(title: L10n.tr("preferences.general.startup_mode"), showsDivider: true) {
                    ColdBrewMenuPicker(
                        selectedLabel: store.preferences.launchFanMode.title,
                        options: FanMode.allCases,
                        optionLabel: \.title,
                        selection: store.preferences.launchFanMode
                    ) { mode in
                        store.setLaunchFanMode(mode)
                    }
                }

                settingsRow(title: L10n.tr("preferences.general.temperature_unit"), showsDivider: true) {
                    temperatureUnitSegmented
                }

                settingsRow(title: L10n.tr("preferences.general.sensor_interval"), showsDivider: false) {
                    ColdBrewMenuPicker(
                        selectedLabel: "\(Int(store.preferences.pollingIntervalSeconds))s",
                        options: ColdBrewPreferences.pollingIntervalOptions,
                        optionLabel: { "\(Int($0))s" },
                        selection: store.preferences.pollingIntervalSeconds,
                        usesMonospacedFont: true
                    ) { interval in
                        store.setPollingInterval(interval)
                    }
                }
            }

            settingsGroup(title: L10n.tr("preferences.general.section.thermal_protection")) {
                settingsRow(title: L10n.tr("preferences.general.reference_sensor"), showsDivider: true) {
                    ColdBrewMenuPicker(
                        selectedLabel: store.preferences.referenceSensor.title,
                        options: ReferenceThermalSensor.allCases,
                        optionLabel: \.title,
                        selection: store.preferences.referenceSensor
                    ) { sensor in
                        store.setReferenceSensor(sensor)
                    }
                }

                settingsRow(
                    title: L10n.tr("preferences.general.auto_resume_above"),
                    subtitle: L10n.tr("preferences.general.auto_resume_subtitle"),
                    verticalPadding: 10,
                    showsDivider: false
                ) {
                    ColdBrewMenuPicker(
                        selectedLabel: ColdBrewFormatter.temperatureWithUnit(store.preferences.safetyThresholdC, unit: store.temperatureUnit),
                        options: ColdBrewPreferences.safetyThresholdOptionsC,
                        optionLabel: { ColdBrewFormatter.temperatureWithUnit($0, unit: store.temperatureUnit) },
                        selection: store.preferences.safetyThresholdC,
                        usesMonospacedFont: true
                    ) { threshold in
                        store.setSafetyThresholdC(threshold)
                    }
                }
            }

            settingsGroup(title: L10n.tr("preferences.general.section.shortcuts")) {
                settingsRow(title: L10n.tr("preferences.general.shortcut.toggle_awake"), showsDivider: true) {
                    ColdBrewShortcutRecorderButton(shortcut: store.preferences.toggleAwakeShortcut) { shortcut in
                        store.setToggleAwakeShortcut(shortcut)
                    }
                }

                settingsRow(title: L10n.tr("preferences.general.shortcut.open_popover"), showsDivider: false) {
                    ColdBrewShortcutRecorderButton(shortcut: store.preferences.togglePopoverShortcut) { shortcut in
                        store.setTogglePopoverShortcut(shortcut)
                    }
                }
            }

            settingsGroup(title: L10n.tr("preferences.general.section.reset")) {
                settingsRow(
                    title: L10n.tr("preferences.general.reset.title"),
                    subtitle: showResetConfirmation
                        ? L10n.tr("preferences.general.reset.subtitle_done")
                        : L10n.tr("preferences.general.reset.subtitle"),
                    verticalPadding: 10,
                    showsDivider: false
                ) {
                    Button {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.84)) {
                            store.resetPreferencesToDefaults()
                            showResetConfirmation = true
                        }
                        Task { @MainActor in
                            try? await Task.sleep(for: .seconds(2))
                            withAnimation(.easeOut(duration: 0.2)) {
                                showResetConfirmation = false
                            }
                        }
                    } label: {
                        Text(showResetConfirmation ? L10n.tr("preferences.general.reset.button_done") : L10n.tr("preferences.general.reset.button"))
                            .font(ColdBrewFont.sans(11, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                            .padding(.horizontal, 10)
                            .frame(height: 24)
                            .background {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(palette.resetButtonFill)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .strokeBorder(palette.resetButtonBorder, lineWidth: 1)
                                    }
                                    .shadow(
                                        color: palette.chipShadowColor,
                                        radius: palette.chipShadowRadius,
                                        y: palette.chipShadowY
                                    )
                            }
                    }
                    .buttonStyle(
                        ColdBrewInteractiveButtonStyle(
                            cornerRadius: 6,
                            pressScale: 0.96,
                            hoverFillOpacity: 0.05,
                            pressFillOpacity: 0.11
                        )
                    )
                }
            }
        }
    }

    private var temperatureUnitSegmented: some View {
        HStack(spacing: 0) {
            ForEach(TemperatureUnit.allCases) { unit in
                let isSelected = store.temperatureUnit == unit
                Button {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.84)) {
                        store.setTemperatureUnit(unit)
                    }
                } label: {
                    Text(unit.symbol)
                        .font(ColdBrewFont.mono(10, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? palette.textPrimary : palette.textSecondary)
                        .frame(width: 28, height: 20)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(palette.surfaceElevated)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                                            .strokeBorder(palette.preferencesActiveSegmentBorder, lineWidth: 1)
                                    }
                                    .shadow(
                                        color: palette.chipShadowColor,
                                        radius: palette.chipShadowRadius,
                                        y: palette.chipShadowY
                                    )
                                    .matchedGeometryEffect(id: "prefUnitPill", in: unitNamespace)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(
                    ColdBrewInteractiveButtonStyle(
                        cornerRadius: 5,
                        pressScale: 0.94,
                        hoverFillOpacity: isSelected ? 0.03 : 0.07,
                        pressFillOpacity: 0.11
                    )
                )
            }
        }
        .animation(.spring(response: 0.24, dampingFraction: 0.84), value: store.temperatureUnit)
        .padding(2)
        .background {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(palette.segmentedTrackFill)
                .overlay {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                }
        }
    }

    // MARK: - Tab 2: Curva Inteligente

    private var smartCurveTabContent: some View {
        let activeProfile = store.preferences.defaultSmartProfile
        let sampleTempC = store.telemetry.isAvailable ? store.referenceTemperatureC : 62
        let minRPM = store.telemetry.minFanRPM
        let maxRPM = store.telemetry.maxFanRPM
        let proactiveRPM = SmartFanCurve.targetRPM(temperatureC: sampleTempC, profile: activeProfile, minRPM: minRPM, maxRPM: maxRPM)
        let baselineRPM = SmartFanCurve.macOSBaselineRPM(temperatureC: sampleTempC, minRPM: minRPM, maxRPM: maxRPM)
        let deltaRPM = max(0, proactiveRPM - baselineRPM)

        return VStack(alignment: .leading, spacing: 16) {
            settingsGroup(title: L10n.tr("preferences.smart.section.profile_preview")) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(L10n.tr("preferences.smart.default_profile"))
                            .font(ColdBrewFont.sans(12, weight: .medium))
                            .foregroundStyle(palette.textPrimary)

                        Spacer()

                        Text(
                            L10n.fmt(
                                "popover.smart.start_threshold",
                                ColdBrewFormatter.temperatureWithUnit(activeProfile.startTemperatureC, unit: store.temperatureUnit)
                            )
                        )
                            .font(ColdBrewFont.mono(11))
                            .foregroundStyle(palette.textSecondary)
                    }

                    HStack(spacing: 4) {
                        ForEach(SmartCurveProfile.allCases) { profile in
                            let isSelected = activeProfile == profile
                            Button {
                                withAnimation(.spring(response: 0.24, dampingFraction: 0.84)) {
                                    store.setDefaultSmartProfile(profile)
                                }
                            } label: {
                                Text(profile.title)
                                    .font(ColdBrewFont.sans(11, weight: isSelected ? .semibold : .medium))
                                    .foregroundStyle(isSelected ? palette.textPrimary : palette.textSecondary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 24)
                                    .background {
                                        if isSelected {
                                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                .fill(palette.surfaceElevated)
                                                .overlay {
                                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                        .strokeBorder(palette.borderActiveControl, lineWidth: 1)
                                                }
                                                .shadow(
                                                    color: palette.chipShadowColor,
                                                    radius: palette.chipShadowRadius,
                                                    y: palette.chipShadowY
                                                )
                                                .matchedGeometryEffect(id: "prefProfilePill", in: profileNamespace)
                                        }
                                    }
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(
                                ColdBrewInteractiveButtonStyle(
                                    cornerRadius: 6,
                                    pressScale: 0.96,
                                    hoverFillOpacity: isSelected ? 0.03 : 0.06,
                                    pressFillOpacity: 0.10
                                )
                            )
                        }
                    }
                    .animation(.spring(response: 0.24, dampingFraction: 0.84), value: activeProfile)
                    .padding(3)
                    .background {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(palette.segmentedTrackFill)
                            .overlay {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(palette.borderSubtle, lineWidth: 1)
                            }
                    }

                    SmartCurveChartView(
                        cpuTemperatureC: sampleTempC,
                        profile: activeProfile,
                        deltaRPM: deltaRPM,
                        unit: store.temperatureUnit
                    )
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }

            settingsGroup(title: L10n.tr("preferences.smart.section.sensitivity")) {
                settingsRow(
                    title: L10n.tr("preferences.smart.hysteresis.title"),
                    subtitle: L10n.tr("preferences.smart.hysteresis.subtitle"),
                    verticalPadding: 10,
                    showsDivider: true
                ) {
                    ColdBrewMenuPicker(
                        selectedLabel: "\(Int(store.preferences.smartDeadbandRPM)) RPM",
                        options: ColdBrewPreferences.smartDeadbandOptionsRPM,
                        optionLabel: { "\(Int($0)) RPM" },
                        selection: store.preferences.smartDeadbandRPM,
                        usesMonospacedFont: true
                    ) { deadband in
                        store.setSmartDeadbandRPM(deadband)
                    }
                }

                settingsRow(
                    title: L10n.tr("preferences.smart.below_threshold.title"),
                    subtitle: L10n.tr("preferences.smart.below_threshold.subtitle"),
                    verticalPadding: 10,
                    showsDivider: false
                ) {
                    ColdBrewMenuPicker(
                        selectedLabel: store.preferences.smartIdleBehavior.title,
                        options: SmartIdleBehavior.allCases,
                        optionLabel: \.title,
                        selection: store.preferences.smartIdleBehavior
                    ) { behavior in
                        store.setSmartIdleBehavior(behavior)
                    }
                }
            }
        }
    }

    // MARK: - Tab 3: Barra de Menu

    private var menuBarTabContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingsGroup(title: L10n.tr("preferences.menubar.section.preview")) {
                HStack {
                    Spacer()
                    MenuBarStatusView(store: store, isPopoverOpen: false, previewAwakeDot: true)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(palette.menuBarPreviewFill)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(palette.menuBarPreviewBorder, lineWidth: 1)
                                }
                                .shadow(
                                    color: palette.chipShadowColor,
                                    radius: palette.chipShadowRadius,
                                    y: palette.chipShadowY
                                )
                        }
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
            }

            settingsGroup(title: L10n.tr("preferences.menubar.section.display")) {
                settingsRow(title: L10n.tr("preferences.menubar.show_temperature"), verticalPadding: 10, showsDivider: true) {
                    ColdBrewToggle(isOn: store.preferences.showMenuBarTemperature, style: .preferences) {
                        store.setShowMenuBarTemperature(!store.preferences.showMenuBarTemperature)
                    }
                }

                settingsRow(title: L10n.tr("preferences.menubar.show_rpm"), verticalPadding: 10, showsDivider: true) {
                    ColdBrewToggle(isOn: store.preferences.showMenuBarRPM, style: .preferences) {
                        store.setShowMenuBarRPM(!store.preferences.showMenuBarRPM)
                    }
                }

                settingsRow(
                    title: L10n.tr("preferences.menubar.awake_indicator.title"),
                    subtitle: L10n.tr("preferences.menubar.awake_indicator.subtitle"),
                    verticalPadding: 10,
                    showsDivider: true
                ) {
                    ColdBrewToggle(isOn: store.preferences.showMenuBarAwakeDot, style: .preferences) {
                        store.setShowMenuBarAwakeDot(!store.preferences.showMenuBarAwakeDot)
                    }
                }

                settingsRow(title: L10n.tr("preferences.menubar.rpm_format"), showsDivider: false) {
                    HStack(spacing: 0) {
                        ForEach(MenuBarRPMFormat.allCases) { format in
                            let isSelected = store.preferences.menuBarRPMFormat == format
                            Button {
                                withAnimation(.spring(response: 0.24, dampingFraction: 0.84)) {
                                    store.setMenuBarRPMFormat(format)
                                }
                            } label: {
                                Text(format.title)
                                    .font(ColdBrewFont.sans(11, weight: isSelected ? .semibold : .medium))
                                    .foregroundStyle(isSelected ? palette.textPrimary : palette.textSecondary)
                                    .padding(.horizontal, 10)
                                    .frame(height: 20)
                                    .background {
                                        if isSelected {
                                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                                .fill(palette.surfaceElevated)
                                                .overlay {
                                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                                        .strokeBorder(palette.preferencesActiveSegmentBorder, lineWidth: 1)
                                                }
                                                .shadow(
                                                    color: palette.chipShadowColor,
                                                    radius: palette.chipShadowRadius,
                                                    y: palette.chipShadowY
                                                )
                                                .matchedGeometryEffect(id: "prefFormatPill", in: formatNamespace)
                                        }
                                    }
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(
                                ColdBrewInteractiveButtonStyle(
                                    cornerRadius: 5,
                                    pressScale: 0.95,
                                    hoverFillOpacity: isSelected ? 0.03 : 0.07,
                                    pressFillOpacity: 0.11
                                )
                            )
                        }
                    }
                    .animation(.spring(response: 0.24, dampingFraction: 0.84), value: store.preferences.menuBarRPMFormat)
                    .padding(2)
                    .background {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(palette.segmentedTrackFill)
                            .overlay {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(palette.borderSubtle, lineWidth: 1)
                            }
                    }
                }
            }
        }
    }

    // MARK: - Tab 4: Manter Desperto

    private var awakeTabContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingsGroup(title: L10n.tr("preferences.awake.section.defaults")) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.tr("preferences.awake.default_duration"))
                        .font(ColdBrewFont.sans(12, weight: .medium))
                        .foregroundStyle(palette.textPrimary)

                    HStack(spacing: 4) {
                        ForEach(AwakeDuration.allCases) { duration in
                            let isSelected = store.preferences.defaultAwakeDuration == duration
                            Button {
                                withAnimation(.spring(response: 0.24, dampingFraction: 0.84)) {
                                    store.setDefaultAwakeDuration(duration)
                                }
                            } label: {
                                Text(duration.title)
                                    .font(
                                        duration == .indefinite
                                            ? ColdBrewFont.sans(11, weight: isSelected ? .semibold : .medium)
                                            : ColdBrewFont.mono(11, weight: isSelected ? .semibold : .medium)
                                    )
                                    .foregroundStyle(isSelected ? palette.textPrimary : palette.textSecondary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 24)
                                    .background {
                                        if isSelected {
                                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                .fill(palette.surfaceElevated)
                                                .overlay {
                                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                        .strokeBorder(palette.borderActiveControl, lineWidth: 1)
                                                }
                                                .shadow(
                                                    color: palette.chipShadowColor,
                                                    radius: palette.chipShadowRadius,
                                                    y: palette.chipShadowY
                                                )
                                                .matchedGeometryEffect(id: "prefAwakeDurationPill", in: durationNamespace)
                                        }
                                    }
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(
                                ColdBrewInteractiveButtonStyle(
                                    cornerRadius: 6,
                                    pressScale: 0.96,
                                    hoverFillOpacity: isSelected ? 0.03 : 0.06,
                                    pressFillOpacity: 0.10
                                )
                            )
                        }
                    }
                    .animation(.spring(response: 0.24, dampingFraction: 0.84), value: store.preferences.defaultAwakeDuration)
                    .padding(3)
                    .background {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(palette.segmentedTrackFill)
                            .overlay {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(palette.borderSubtle, lineWidth: 1)
                            }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(palette.borderSubtle)
                        .frame(height: 1)
                }

                settingsRow(
                    title: L10n.tr("preferences.awake.allow_display_dim.title"),
                    subtitle: L10n.tr("preferences.awake.allow_display_dim.subtitle"),
                    verticalPadding: 10,
                    showsDivider: true
                ) {
                    ColdBrewToggle(isOn: store.preferences.defaultAllowDisplayDim, style: .preferences) {
                        store.setDefaultAllowDisplayDim(!store.preferences.defaultAllowDisplayDim)
                    }
                }

                settingsRow(title: L10n.tr("preferences.awake.enable_on_launch"), verticalPadding: 10, showsDivider: false) {
                    ColdBrewToggle(isOn: store.preferences.activateAwakeOnLaunch, style: .preferences) {
                        store.setActivateAwakeOnLaunch(!store.preferences.activateAwakeOnLaunch)
                    }
                }
            }

            settingsGroup(title: L10n.tr("preferences.awake.section.macos_behavior")) {
                HStack(alignment: .top, spacing: 10) {
                    Circle()
                        .fill(palette.accentBrew)
                        .frame(width: 5, height: 5)
                        .padding(.top, 5)

                    Text(L10n.tr("preferences.awake.macos_behavior.description"))
                        .font(ColdBrewFont.sans(11))
                        .foregroundStyle(palette.textSecondary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
            }
        }
    }

    // MARK: - Group & Row Helpers

    private func settingsGroup<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(ColdBrewFont.sans(10, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(palette.textMonoMuted)
                .padding(.horizontal, 2)

            VStack(spacing: 0) {
                content()
            }
            .frame(maxWidth: .infinity)
            .background(palette.wellBackground)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(palette.borderSubtle, lineWidth: 1)
            }
        }
    }

    private func settingsRow<Control: View>(
        title: String,
        subtitle: String? = nil,
        subtitleColor: Color? = nil,
        verticalPadding: CGFloat = 9,
        showsDivider: Bool,
        @ViewBuilder control: () -> Control
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(ColdBrewFont.sans(12, weight: .medium))
                    .foregroundStyle(palette.textPrimary)

                if let subtitle {
                    Text(subtitle)
                        .font(ColdBrewFont.sans(11))
                        .foregroundStyle(subtitleColor ?? palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)

            control()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, verticalPadding)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Rectangle()
                    .fill(palette.borderSubtle)
                    .frame(height: 1)
            }
        }
    }
}
