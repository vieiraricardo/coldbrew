import AppKit
import SwiftUI

struct ColdBrewInteractiveButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = 7
    var pressScale: CGFloat = 0.965
    var hoverFillOpacity: Double = 0.06
    var pressFillOpacity: Double = 0.11

    func makeBody(configuration: Configuration) -> some View {
        InteractiveButtonBody(
            configuration: configuration,
            cornerRadius: cornerRadius,
            pressScale: pressScale,
            hoverFillOpacity: hoverFillOpacity,
            pressFillOpacity: pressFillOpacity
        )
    }

    private struct InteractiveButtonBody: View {
        let configuration: Configuration
        let cornerRadius: CGFloat
        let pressScale: CGFloat
        let hoverFillOpacity: Double
        let pressFillOpacity: Double

        @State private var isHovering = false

        private var highlightOpacity: Double {
            if configuration.isPressed {
                return pressFillOpacity
            }
            if isHovering {
                return hoverFillOpacity
            }
            return 0
        }

        var body: some View {
            configuration.label
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(Color.white.opacity(highlightOpacity))
                        .allowsHitTesting(false)
                }
                .brightness(isHovering && !configuration.isPressed ? 0.03 : 0)
                .scaleEffect(configuration.isPressed ? pressScale : 1.0)
                .opacity(configuration.isPressed ? 0.90 : 1.0)
                .animation(.spring(response: 0.18, dampingFraction: 0.78), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.13), value: isHovering)
                .onHover { hovering in
                    isHovering = hovering
                }
        }
    }
}

struct ColdBrewGhostButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = 6
    var horizontalPadding: CGFloat = 7
    var verticalPadding: CGFloat = 4

    func makeBody(configuration: Configuration) -> some View {
        GhostButtonBody(
            configuration: configuration,
            cornerRadius: cornerRadius,
            horizontalPadding: horizontalPadding,
            verticalPadding: verticalPadding
        )
    }

    private struct GhostButtonBody: View {
        let configuration: Configuration
        let cornerRadius: CGFloat
        let horizontalPadding: CGFloat
        let verticalPadding: CGFloat

        @State private var isHovering = false

        private var fillOpacity: Double {
            if configuration.isPressed {
                return 0.13
            }
            if isHovering {
                return 0.08
            }
            return 0
        }

        var body: some View {
            configuration.label
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .background {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(Color.white.opacity(fillOpacity))
                        .overlay {
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .strokeBorder(
                                    Color.white.opacity(isHovering || configuration.isPressed ? 0.09 : 0),
                                    lineWidth: 1
                                )
                        }
                }
                .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .brightness(isHovering && !configuration.isPressed ? 0.08 : 0)
                .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
                .opacity(configuration.isPressed ? 0.88 : 1.0)
                .animation(.spring(response: 0.18, dampingFraction: 0.78), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.13), value: isHovering)
                .onHover { hovering in
                    isHovering = hovering
                }
        }
    }
}

struct ColdBrewMenuPicker<Option: Hashable>: View {
    let selectedLabel: String
    let options: [Option]
    let optionLabel: (Option) -> String
    let selection: Option
    var usesMonospacedFont: Bool = false
    let onSelect: (Option) -> Void

    @State private var buttonGlobalFrame: CGRect = .zero

    var body: some View {
        Button {
            presentMenu()
        } label: {
            HStack(spacing: 6) {
                Text(selectedLabel)
                    .font(
                        usesMonospacedFont
                            ? ColdBrewFont.mono(11, weight: .medium)
                            : ColdBrewFont.sans(11, weight: .medium)
                    )
                    .foregroundStyle(ColdBrewTheme.textPrimary)
                    .lineLimit(1)
                ChevronDownIcon(size: 10, color: ColdBrewTheme.textSecondary)
            }
            .padding(.horizontal, 9)
            .frame(height: 24)
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.white.opacity(0.07))
                    .overlay {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                    }
            }
            .background {
                GeometryReader { geo in
                    Color.clear
                        .onAppear {
                            buttonGlobalFrame = geo.frame(in: .global)
                        }
                        .onChange(of: geo.frame(in: .global)) { _, newFrame in
                            buttonGlobalFrame = newFrame
                        }
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(
            ColdBrewInteractiveButtonStyle(
                cornerRadius: 6,
                pressScale: 0.96,
                hoverFillOpacity: 0.05,
                pressFillOpacity: 0.10
            )
        )
        .fixedSize()
    }

    private func presentMenu() {
        guard let window = NSApp.currentEvent?.window ?? NSApp.keyWindow,
              let contentView = window.contentView else {
            return
        }
        let coordinator = MenuActionCoordinator<Option>(onSelect: onSelect)
        let menu = NSMenu()
        menu.appearance = NSAppearance(named: .darkAqua)

        var selectedItem: NSMenuItem?
        for option in options {
            let item = NSMenuItem(
                title: optionLabel(option),
                action: #selector(MenuActionCoordinator<Option>.handleSelect(_:)),
                keyEquivalent: ""
            )
            item.target = coordinator
            item.representedObject = option
            if option == selection {
                item.state = .on
                selectedItem = item
            }
            menu.addItem(item)
        }

        let targetX = buttonGlobalFrame.minX
        let targetY = contentView.isFlipped
            ? buttonGlobalFrame.maxY + 4
            : contentView.bounds.height - buttonGlobalFrame.maxY - 4

        withExtendedLifetime(coordinator) {
            _ = menu.popUp(
                positioning: selectedItem,
                at: NSPoint(x: targetX, y: targetY),
                in: contentView
            )
        }
    }
}

@MainActor
private final class MenuActionCoordinator<Option>: NSObject {
    private let onSelect: (Option) -> Void

    init(onSelect: @escaping (Option) -> Void) {
        self.onSelect = onSelect
    }

    @objc func handleSelect(_ sender: NSMenuItem) {
        guard let option = sender.representedObject as? Option else { return }
        onSelect(option)
    }
}

struct ColdBrewShortcutRecorderButton: View {
    let shortcut: GlobalShortcut?
    let onChange: (GlobalShortcut?) -> Void

    @State private var isRecording = false
    @State private var keyMonitor: Any?

    var body: some View {
        Button {
            if isRecording {
                stopRecording()
            } else {
                startRecording()
            }
        } label: {
            Text(displayText)
                .font(
                    isRecording
                        ? ColdBrewFont.sans(11, weight: .medium)
                        : ColdBrewFont.sans(11, weight: .medium)
                )
                .tracking(isRecording ? 0 : 0.88)
                .foregroundStyle(isRecording ? ColdBrewTheme.textPrimary : (shortcut == nil ? ColdBrewTheme.textMuted : ColdBrewTheme.textPrimary))
                .padding(.horizontal, 8)
                .frame(height: 24)
                .background {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.white.opacity(isRecording ? 0.13 : 0.07))
                        .overlay {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(
                                    isRecording ? ColdBrewTheme.accentCool.opacity(0.55) : Color.white.opacity(0.12),
                                    lineWidth: 1
                                )
                        }
                }
        }
        .buttonStyle(
            ColdBrewInteractiveButtonStyle(
                cornerRadius: 6,
                pressScale: 0.96,
                hoverFillOpacity: 0.05,
                pressFillOpacity: 0.10
            )
        )
        .onDisappear {
            stopRecording()
        }
    }

    private var displayText: String {
        if isRecording {
            return "Pressione atalho…"
        }
        return shortcut?.displayString ?? "Desativado"
    }

    private func startRecording() {
        stopRecording()
        isRecording = true
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { event in
            if event.keyCode == 53 { // Esc cancels
                stopRecording()
                return nil
            }
            let rawMods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if (event.keyCode == 51 || event.keyCode == 117), rawMods.isEmpty { // Delete / ForwardDelete clears
                stopRecording()
                onChange(nil)
                return nil
            }
            if let captured = GlobalShortcut.from(event: event) {
                stopRecording()
                onChange(captured)
                return nil
            }
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }
}

struct ColdBrewToggle: View {
    enum Style {
        case regular
        case compact
        case preferences

        var width: CGFloat {
            switch self {
            case .regular: return 36
            case .compact: return 32
            case .preferences: return 34
            }
        }

        var height: CGFloat {
            switch self {
            case .regular: return 20
            case .compact: return 18
            case .preferences: return 19
            }
        }

        var activeKnob: CGFloat {
            switch self {
            case .regular: return 16
            case .compact: return 14
            case .preferences: return 15
            }
        }

        var inactiveKnob: CGFloat {
            switch self {
            case .regular: return 14
            case .compact: return 12
            case .preferences: return 13
            }
        }
    }

    let isOn: Bool
    var style: Style = .regular
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            EmptyView()
        }
        .buttonStyle(
            ToggleButtonStyle(
                isOn: isOn,
                style: style,
                isHovering: isHovering
            )
        )
        .onHover { hovering in
            isHovering = hovering
        }
    }

    private struct ToggleButtonStyle: ButtonStyle {
        let isOn: Bool
        let style: Style
        let isHovering: Bool

        func makeBody(configuration: Configuration) -> some View {
            let baseKnob = isOn ? style.activeKnob : style.inactiveKnob
            let knobWidth = configuration.isPressed ? baseKnob + 2.5 : baseKnob
            let inactiveTrackOpacity = (style == .regular ? 0.14 : 0.12) + (isHovering ? 0.04 : 0)

            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(
                        isOn
                            ? ColdBrewTheme.toggleActiveTrack
                            : Color.white.opacity(inactiveTrackOpacity)
                    )
                    .overlay {
                        if !isOn {
                            Capsule()
                                .strokeBorder(ColdBrewTheme.borderSubtle, lineWidth: 1)
                        }
                    }

                Capsule()
                    .fill(
                        isOn
                            ? ColdBrewTheme.toggleActiveKnob
                            : ColdBrewTheme.textPrimary.opacity(style == .regular ? 0.78 : 0.72)
                    )
                    .frame(width: knobWidth, height: baseKnob)
                    .shadow(color: isOn ? Color.black.opacity(0.35) : .clear, radius: 2, y: 1)
                    .padding(isOn ? 2 : 3)
            }
            .frame(width: style.width, height: style.height)
            .brightness(isHovering && !configuration.isPressed ? 0.04 : 0)
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .contentShape(Capsule())
            .animation(.spring(response: 0.22, dampingFraction: 0.80), value: isOn)
            .animation(.spring(response: 0.16, dampingFraction: 0.76), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.13), value: isHovering)
        }
    }
}

struct ColdBrewSlider: View {
    let value: Double
    let range: ClosedRange<Double>
    let onChanged: (Double) -> Void
    let onCommit: (Double) -> Void

    @State private var isDragging = false
    @State private var isHovering = false

    private var fraction: Double {
        let span = max(range.upperBound - range.lowerBound, 1)
        return min(max((value - range.lowerBound) / span, 0), 1)
    }

    var body: some View {
        GeometryReader { geo in
            let trackWidth = max(geo.size.width, 14)
            let thumbSize: CGFloat = 14
            let usableTravel = max(trackWidth - thumbSize, 1)
            let thumbX = CGFloat(fraction) * usableTravel
            let fillWidth = max(thumbX + thumbSize * 0.5, 4)
            let haloOpacity = isDragging ? 0.18 : (isHovering ? 0.10 : 0)
            let thumbScale: CGFloat = isDragging ? 1.18 : (isHovering ? 1.10 : 1.0)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(ColdBrewTheme.sliderTrackFill)
                    .frame(height: 4)

                Capsule()
                    .fill(ColdBrewTheme.sliderActiveFill)
                    .frame(width: min(fillWidth, trackWidth), height: 4)
                    .animation(isDragging ? nil : .spring(response: 0.24, dampingFraction: 0.86), value: value)

                Circle()
                    .fill(Color.white.opacity(haloOpacity))
                    .frame(width: 24, height: 24)
                    .offset(x: thumbX - 5)
                    .allowsHitTesting(false)

                Circle()
                    .fill(ColdBrewTheme.textPrimary)
                    .frame(width: thumbSize, height: thumbSize)
                    .shadow(color: Color.black.opacity(0.55), radius: 3, y: 2)
                    .scaleEffect(thumbScale)
                    .offset(x: thumbX)
                    .animation(isDragging ? nil : .spring(response: 0.24, dampingFraction: 0.86), value: value)
            }
            .frame(height: 16)
            .contentShape(Rectangle())
            .animation(.spring(response: 0.18, dampingFraction: 0.78), value: isDragging)
            .animation(.easeOut(duration: 0.13), value: isHovering)
            .onHover { hovering in
                isHovering = hovering
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        isDragging = true
                        let rawFraction = Double((gesture.location.x - thumbSize * 0.5) / usableTravel)
                        let clamped = min(max(rawFraction, 0), 1)
                        let updated = range.lowerBound + clamped * (range.upperBound - range.lowerBound)
                        let stepped = (updated / 50.0).rounded() * 50.0
                        onChanged(min(max(stepped, range.lowerBound), range.upperBound))
                    }
                    .onEnded { gesture in
                        let rawFraction = Double((gesture.location.x - thumbSize * 0.5) / usableTravel)
                        let clamped = min(max(rawFraction, 0), 1)
                        let updated = range.lowerBound + clamped * (range.upperBound - range.lowerBound)
                        let stepped = (updated / 50.0).rounded() * 50.0
                        isDragging = false
                        onCommit(min(max(stepped, range.lowerBound), range.upperBound))
                    }
            )
        }
        .frame(height: 16)
    }
}

struct VisualEffectGlassBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = .hudWindow
        nsView.blendingMode = .behindWindow
        nsView.state = .active
        nsView.appearance = NSAppearance(named: .darkAqua)
    }
}
