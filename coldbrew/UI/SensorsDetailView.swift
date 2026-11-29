import SwiftUI

struct SensorsDetailView: View {
    @Bindable var store: ColdBrewStore
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var unitNamespace

    private let maxListViewportHeight: CGFloat = 536

    private var palette: ColdBrewPalette {
        ColdBrewTheme.palette(for: colorScheme)
    }

    private var systemSensors: [TemperatureSensor] {
        store.telemetry.allSensors.filter { $0.category != .disk }
    }

    private var diskSensors: [TemperatureSensor] {
        store.telemetry.allSensors.filter { $0.category == .disk }
    }

    private var naturalRowsHeight: CGFloat {
        guard !store.telemetry.allSensors.isEmpty else { return 88 }

        var total: CGFloat = 4 // top padding above first row
        if !systemSensors.isEmpty {
            total += CGFloat(systemSensors.count) * 26 + CGFloat(max(systemSensors.count - 1, 0)) * 1
        }
        if !diskSensors.isEmpty {
            if !systemSensors.isEmpty {
                total += 1 // 1pt gap before disk divider
            }
            total += 28 // "UNIDADES DE DISCO" divider row (10 top + 14 text + 4 bottom)
            total += 1 // 1pt gap
            total += CGFloat(diskSensors.count) * 28 + CGFloat(max(diskSensors.count - 1, 0)) * 1
        }
        return total
    }

    var body: some View {
        VStack(spacing: 0) {
            headerSection
            listSection
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        let count = store.telemetry.totalSensorCount
        let subtitle = count == 1 ? L10n.tr("sensors.count.singular") : L10n.fmt("sensors.count.plural", count)

        return HStack(spacing: 12) {
            HStack(spacing: 10) {
                Button {
                    store.returnToOverview()
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(palette.controlFill)
                            .overlay {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(palette.controlBorder, lineWidth: 1)
                            }
                            .shadow(color: palette.chipShadowColor, radius: palette.chipShadowRadius, y: palette.chipShadowY)
                        ChevronLeftIcon(size: 12)
                    }
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
                }
                .buttonStyle(
                    ColdBrewInteractiveButtonStyle(
                        cornerRadius: 7,
                        pressScale: 0.92,
                        hoverFillOpacity: 0.08,
                        pressFillOpacity: 0.14
                    )
                )

                VStack(alignment: .leading, spacing: 1) {
                    Text(L10n.tr("sensors.title"))
                        .font(ColdBrewFont.sans(14, weight: .semibold))
                        .tracking(-0.14)
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)

                    Text(subtitle)
                        .font(ColdBrewFont.sans(11))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 0) {
                ForEach(TemperatureUnit.allCases) { unit in
                    let isSelected = store.temperatureUnit == unit
                    Button {
                        store.setTemperatureUnit(unit)
                    } label: {
                        Text(unit.symbol)
                            .font(ColdBrewFont.mono(10, weight: isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? palette.textPrimary : palette.textSecondary)
                            .frame(width: 24, height: 20)
                            .background {
                                if isSelected {
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .fill(palette.surfaceElevated)
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                                .strokeBorder(palette.preferencesActiveSegmentBorder, lineWidth: 1)
                                        }
                                        .shadow(color: palette.chipShadowColor, radius: palette.chipShadowRadius, y: palette.chipShadowY)
                                        .matchedGeometryEffect(id: "tempUnitPill", in: unitNamespace)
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
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(palette.borderSubtle)
                .frame(height: 1)
        }
    }

    // MARK: - Sensors Table

    private var listSection: some View {
        VStack(spacing: 2) {
            HStack {
                Text(L10n.tr("sensors.column.sensor"))
                    .font(ColdBrewFont.sans(10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(palette.textMonoMuted)

                Spacer()

                Text(L10n.fmt("sensors.column.value", store.temperatureUnit.symbol))
                    .font(ColdBrewFont.sans(10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(palette.textMonoMuted)
            }
            .padding(.horizontal, 8)
            .padding(.top, 2)
            .padding(.bottom, 6)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(palette.borderSubtle)
                    .frame(height: 1)
            }

            if store.telemetry.allSensors.isEmpty {
                Text(L10n.tr("sensors.empty"))
                    .font(ColdBrewFont.sans(12))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 88)
            } else if naturalRowsHeight > maxListViewportHeight {
                ScrollView(.vertical, showsIndicators: true) {
                    rowsContent
                }
                .frame(height: maxListViewportHeight)
            } else {
                rowsContent
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    private var rowsContent: some View {
        VStack(spacing: 1) {
            ForEach(Array(systemSensors.enumerated()), id: \.element.id) { index, sensor in
                SensorDetailRowView(
                    sensor: sensor,
                    unit: store.temperatureUnit,
                    height: 26,
                    zebraFill: index % 2 == 1
                )
            }

            if !diskSensors.isEmpty {
                HStack(spacing: 8) {
                    Color.clear
                        .frame(width: 18, height: 12)

                    Text(L10n.tr("sensors.disks_section"))
                        .font(ColdBrewFont.sans(10, weight: .semibold))
                        .tracking(0.5)
                        .foregroundStyle(palette.textMonoMuted)

                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.top, 10)
                .padding(.bottom, 4)

                ForEach(Array(diskSensors.enumerated()), id: \.element.id) { index, diskSensor in
                    SensorDetailRowView(
                        sensor: diskSensor,
                        unit: store.temperatureUnit,
                        height: 28,
                        zebraFill: index % 2 == 0
                    )
                }
            }
        }
        .padding(.top, 4)
    }
}

private struct SensorDetailRowView: View {
    let sensor: TemperatureSensor
    let unit: TemperatureUnit
    let height: CGFloat
    let zebraFill: Bool

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovering = false

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)
        let isStrong = sensor.emphasis == .strong
        let isMedium = sensor.emphasis == .medium
        let iconColor = isStrong ? palette.textPrimary : palette.textSecondary
        let nameWeight: Font.Weight = isStrong ? .semibold : (isMedium ? .medium : .regular)
        let valueWeight: Font.Weight = isStrong ? .semibold : (isMedium ? .medium : .regular)
        let valueColor = sensor.isHighlighted ? palette.textPrimary : palette.textSecondary
        let valueText = ColdBrewFormatter.temperatureWithDegree(sensor.temperatureC, unit: unit)

        let rowFill: Color = {
            if isHovering {
                return isStrong ? palette.sensorStrongHoverFill : palette.sensorHoverFill
            }
            if isStrong {
                return palette.sensorStrongFill
            }
            if zebraFill {
                return palette.sensorZebraFill
            }
            return .clear
        }()

        HStack(spacing: 8) {
            SensorRowIcon(category: sensor.category, size: 13, color: iconColor)
                .frame(width: 18, height: 18)

            Text(sensor.name)
                .font(ColdBrewFont.sans(12, weight: nameWeight))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 8)

            Text(valueText)
                .font(ColdBrewFont.mono(12, weight: valueWeight))
                .foregroundStyle(valueColor)
                .frame(minWidth: 36, alignment: .trailing)
                .contentTransition(.numericText())
                .animation(.easeOut(duration: 0.22), value: valueText)
        }
        .padding(.horizontal, 8)
        .frame(height: height)
        .background {
            if rowFill != .clear {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(rowFill)
            }
        }
        .contentShape(Rectangle())
        .animation(.easeOut(duration: 0.12), value: isHovering)
        .onHover { hovering in
            isHovering = hovering
        }
    }
}
