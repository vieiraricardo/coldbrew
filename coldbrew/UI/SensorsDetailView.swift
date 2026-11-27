import SwiftUI

struct SensorsDetailView: View {
    @Bindable var store: ColdBrewStore
    @Namespace private var unitNamespace

    private let maxListViewportHeight: CGFloat = 536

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
        let subtitle = count == 1 ? "1 sensor ativo" : "\(count) sensores ativos"

        return HStack(spacing: 12) {
            HStack(spacing: 10) {
                Button {
                    store.returnToOverview()
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.white.opacity(0.07))
                            .overlay {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                            }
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
                    Text("Sensores de temperatura")
                        .font(ColdBrewFont.sans(14, weight: .semibold))
                        .tracking(-0.14)
                        .foregroundStyle(ColdBrewTheme.textPrimary)
                        .lineLimit(1)

                    Text(subtitle)
                        .font(ColdBrewFont.sans(11))
                        .foregroundStyle(ColdBrewTheme.textSecondary)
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
                            .foregroundStyle(isSelected ? ColdBrewTheme.textPrimary : ColdBrewTheme.textSecondary)
                            .frame(width: 24, height: 20)
                            .background {
                                if isSelected {
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .fill(ColdBrewTheme.surfaceElevated)
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                                        }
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
                    .fill(ColdBrewTheme.segmentedTrackFill)
                    .overlay {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(ColdBrewTheme.borderSubtle, lineWidth: 1)
                    }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(ColdBrewTheme.borderSubtle)
                .frame(height: 1)
        }
    }

    // MARK: - Sensors Table

    private var listSection: some View {
        VStack(spacing: 2) {
            HStack {
                Text("SENSOR")
                    .font(ColdBrewFont.sans(10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(ColdBrewTheme.textMonoMuted)

                Spacer()

                Text("VALOR \(store.temperatureUnit.symbol)")
                    .font(ColdBrewFont.sans(10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(ColdBrewTheme.textMonoMuted)
            }
            .padding(.horizontal, 8)
            .padding(.top, 2)
            .padding(.bottom, 6)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(ColdBrewTheme.borderSubtle)
                    .frame(height: 1)
            }

            if store.telemetry.allSensors.isEmpty {
                Text("Nenhum sensor térmico detectado.")
                    .font(ColdBrewFont.sans(12))
                    .foregroundStyle(ColdBrewTheme.textSecondary)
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

                    Text("UNIDADES DE DISCO")
                        .font(ColdBrewFont.sans(10, weight: .semibold))
                        .tracking(0.5)
                        .foregroundStyle(ColdBrewTheme.textMonoMuted)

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

    @State private var isHovering = false

    var body: some View {
        let isStrong = sensor.emphasis == .strong
        let isMedium = sensor.emphasis == .medium
        let iconColor = isStrong ? ColdBrewTheme.textPrimary : ColdBrewTheme.textSecondary
        let nameWeight: Font.Weight = isStrong ? .semibold : (isMedium ? .medium : .regular)
        let valueWeight: Font.Weight = isStrong ? .semibold : (isMedium ? .medium : .regular)
        let valueColor = sensor.isHighlighted ? ColdBrewTheme.textPrimary : ColdBrewTheme.textSecondary
        let valueText = ColdBrewFormatter.temperatureWithDegree(sensor.temperatureC, unit: unit)

        let baseOpacity: Double = isStrong ? 0.055 : (zebraFill ? 0.024 : 0)
        let effectiveOpacity: Double = isHovering ? max(baseOpacity, isStrong ? 0.095 : 0.065) : baseOpacity

        HStack(spacing: 8) {
            SensorRowIcon(category: sensor.category, size: 13, color: iconColor)
                .frame(width: 18, height: 18)

            Text(sensor.name)
                .font(ColdBrewFont.sans(12, weight: nameWeight))
                .foregroundStyle(ColdBrewTheme.textPrimary)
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
            if effectiveOpacity > 0 {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.white.opacity(effectiveOpacity))
            }
        }
        .contentShape(Rectangle())
        .animation(.easeOut(duration: 0.12), value: isHovering)
        .onHover { hovering in
            isHovering = hovering
        }
    }
}
