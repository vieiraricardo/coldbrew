import SwiftUI

struct SensorsDetailView: View {
    @Bindable var store: ColdBrewStore
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var unitNamespace

    private let maxListViewportHeight: CGFloat = 536

    private var palette: ColdBrewPalette {
        ColdBrewTheme.palette(for: colorScheme)
    }

    private func naturalRowsHeight(systemCount: Int, diskCount: Int) -> CGFloat {
        guard systemCount + diskCount > 0 else { return 88 }

        var total: CGFloat = 4 // top padding above first row
        if systemCount > 0 {
            total += CGFloat(systemCount) * 26 + CGFloat(max(systemCount - 1, 0)) * 1
        }
        if diskCount > 0 {
            if systemCount > 0 {
                total += 1 // 1pt gap before disk divider
            }
            total += 28 // "UNIDADES DE DISCO" divider row (10 top + 14 text + 4 bottom)
            total += 1 // 1pt gap
            total += CGFloat(diskCount) * 28 + CGFloat(max(diskCount - 1, 0)) * 1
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
        let allSensors = store.telemetry.allSensors
        let systemSensors = allSensors.filter { $0.category != .disk }
        let diskSensors = allSensors.filter { $0.category == .disk }
        let rowsHeight = naturalRowsHeight(systemCount: systemSensors.count, diskCount: diskSensors.count)

        return VStack(spacing: 2) {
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

            if allSensors.isEmpty {
                Text(L10n.tr("sensors.empty"))
                    .font(ColdBrewFont.sans(12))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 88)
            } else if rowsHeight > maxListViewportHeight {
                ScrollView(.vertical, showsIndicators: true) {
                    rowsContent(systemSensors: systemSensors, diskSensors: diskSensors)
                }
                .frame(height: maxListViewportHeight)
            } else {
                rowsContent(systemSensors: systemSensors, diskSensors: diskSensors)
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    private func rowsContent(systemSensors: [TemperatureSensor], diskSensors: [TemperatureSensor]) -> some View {
        let unit = store.temperatureUnit
        return VStack(spacing: 1) {
            ForEach(Array(systemSensors.enumerated()), id: \.element.id) { index, sensor in
                SensorDetailRowView(
                    name: sensor.name,
                    category: sensor.category,
                    emphasis: sensor.emphasis,
                    isHighlighted: sensor.isHighlighted,
                    valueText: ColdBrewFormatter.temperatureWithDegree(sensor.temperatureC, unit: unit),
                    height: 26,
                    zebraFill: index % 2 == 1,
                    colorScheme: colorScheme
                )
                .equatable()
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
                        name: diskSensor.name,
                        category: diskSensor.category,
                        emphasis: diskSensor.emphasis,
                        isHighlighted: diskSensor.isHighlighted,
                        valueText: ColdBrewFormatter.temperatureWithDegree(diskSensor.temperatureC, unit: unit),
                        height: 28,
                        zebraFill: index % 2 == 0,
                        colorScheme: colorScheme
                    )
                    .equatable()
                }
            }
        }
        .padding(.top, 4)
    }
}

private struct SensorDetailRowView: View, Equatable {
    let name: String
    let category: SensorCategory
    let emphasis: SensorEmphasis
    let isHighlighted: Bool
    let valueText: String
    let height: CGFloat
    let zebraFill: Bool
    let colorScheme: ColorScheme

    @State private var isHovering = false

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.name == rhs.name
            && lhs.category == rhs.category
            && lhs.emphasis == rhs.emphasis
            && lhs.isHighlighted == rhs.isHighlighted
            && lhs.valueText == rhs.valueText
            && lhs.height == rhs.height
            && lhs.zebraFill == rhs.zebraFill
            && lhs.colorScheme == rhs.colorScheme
    }

    var body: some View {
        let palette = ColdBrewTheme.palette(for: colorScheme)
        let isStrong = emphasis == .strong
        let isMedium = emphasis == .medium
        let iconColor = isStrong ? palette.textPrimary : palette.textSecondary
        let nameWeight: Font.Weight = isStrong ? .semibold : (isMedium ? .medium : .regular)
        let valueWeight: Font.Weight = isStrong ? .semibold : (isMedium ? .medium : .regular)
        let valueColor = isHighlighted ? palette.textPrimary : palette.textSecondary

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
            SensorRowIcon(category: category, size: 13, color: iconColor)
                .frame(width: 18, height: 18)

            Text(name)
                .font(ColdBrewFont.sans(12, weight: nameWeight))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 8)

            Text(valueText)
                .font(ColdBrewFont.mono(12, weight: valueWeight))
                .foregroundStyle(valueColor)
                .frame(minWidth: 36, alignment: .trailing)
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
