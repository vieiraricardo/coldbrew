import AppKit
import SwiftUI

struct ColdBrewToggle: View {
    enum Style {
        case regular
        case compact

        var width: CGFloat { self == .regular ? 36 : 32 }
        var height: CGFloat { self == .regular ? 20 : 18 }
        var activeKnob: CGFloat { self == .regular ? 16 : 14 }
        var inactiveKnob: CGFloat { self == .regular ? 14 : 12 }
    }

    let isOn: Bool
    var style: Style = .regular
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(
                        isOn
                            ? ColdBrewTheme.toggleActiveTrack
                            : (style == .regular ? Color.white.opacity(0.14) : Color.white.opacity(0.12))
                    )
                    .overlay {
                        if !isOn {
                            Capsule()
                                .strokeBorder(ColdBrewTheme.borderSubtle, lineWidth: 1)
                        }
                    }

                Circle()
                    .fill(
                        isOn
                            ? ColdBrewTheme.toggleActiveKnob
                            : ColdBrewTheme.textPrimary.opacity(style == .regular ? 0.78 : 0.72)
                    )
                    .frame(
                        width: isOn ? style.activeKnob : style.inactiveKnob,
                        height: isOn ? style.activeKnob : style.inactiveKnob
                    )
                    .shadow(color: isOn ? Color.black.opacity(0.35) : .clear, radius: 2, y: 1)
                    .padding(isOn ? 2 : 3)
            }
            .frame(width: style.width, height: style.height)
            .animation(.spring(response: 0.22, dampingFraction: 0.84), value: isOn)
        }
        .buttonStyle(.plain)
    }
}

struct ColdBrewSlider: View {
    let value: Double
    let range: ClosedRange<Double>
    let onChanged: (Double) -> Void
    let onCommit: (Double) -> Void

    @State private var isDragging = false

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

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(ColdBrewTheme.sliderTrackFill)
                    .frame(height: 4)

                Capsule()
                    .fill(ColdBrewTheme.sliderActiveFill)
                    .frame(width: min(fillWidth, trackWidth), height: 4)

                Circle()
                    .fill(ColdBrewTheme.textPrimary)
                    .frame(width: thumbSize, height: thumbSize)
                    .shadow(color: Color.black.opacity(0.55), radius: 3, y: 2)
                    .offset(x: thumbX)
            }
            .frame(height: 16)
            .contentShape(Rectangle())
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
