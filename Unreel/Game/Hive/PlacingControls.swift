import SwiftUI

/// The tick and the cross that float over the thing being placed.
struct PlacingControls: View {
    @ObservedObject private var guide = HiveGuide.shared

    var body: some View {
        HiveOverlay {
            if let placement = guide.placement, let point = guide.placementPoint {
                let screen = guide.scene.size
                HStack(spacing: 26) {
                    button("xmark", color: Color(red: 0.86, green: 0.34, blue: 0.28), label: Text("Cancel"),
                           control: .cancelPlacement, isOn: true) { guide.cancelPlacement() }
                    button("checkmark", color: Color(red: 0.36, green: 0.68, blue: 0.30), label: tickLabel(placement),
                           control: .confirmPlacement, isOn: placement.fits) { guide.confirmPlacement() }
                }
                .position(x: min(max(point.x, 84), max(screen.width - 84, 84)),
                          y: min(max(point.y - 44, 190), max(screen.height - 200, 190)))
            }
        }
    }

    private func tickLabel(_ placement: HivePlacement) -> Text {
        placement.fits ? Text("Put it here") : Text("Put it here. It does not fit.")
    }

    private func button(_ symbol: String, color: Color, label: Text, control: HiveControl, isOn: Bool,
                        action: @escaping () -> Void) -> some View {
        let works = isOn && guide.allows(control)
        return Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 22, weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: 56, height: 50)
                .background(works ? color : Color.gray, in: HexShape())
                .overlay(HexShape().stroke(.white.opacity(0.9), lineWidth: guide.isSpotlit(control) ? 4 : 2))
                .shadow(color: .black.opacity(0.3), radius: 3, y: 2)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!works)
        .opacity(works ? 1 : 0.7)
        .accessibilityLabel(label)
        .hiveFrame(control)
    }
}

/// The strip at the bottom while something is being placed or the hive is being rearranged.
struct PlacingBar: View {
    @ObservedObject private var guide = HiveGuide.shared

    var body: some View {
        HStack(spacing: 10) {
            hint
                .font(.footnote.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let placement = guide.placement {
                if placement.moving == nil {
                    small(Text("Suggested spot")) { guide.moveToSuggestedSpot() }
                }
                if placement.moving == nil, placement.kind.isInstant {
                    small(Text("Done")) { guide.cancelPlacement() }
                        .disabled(!guide.allows(.cancelPlacement))
                }
            } else {
                small(Text("Done")) { guide.setRearranging(false) }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var hint: Text {
        guard let placement = guide.placement else { return Text("Tap anything to pick it up.") }
        if !placement.fits { return Text("It does not fit here. Try another spot.") }
        let name = HiveText.name(placement.kind, variant: placement.variant)
        if placement.moving != nil { return Text("Drag the \(name) to a new place.") }
        return Text("Drag the \(name) where you want it. It costs \(HiveFormat.whole(Balance.cost(placement.kind, toLevel: 1).honey)) honey.")
    }

    private func small(_ title: Text, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            title.font(.footnote.weight(.bold)).foregroundStyle(Color.primary)
        }
        .buttonStyle(.bordered)
        .controlSize(.regular)
        .tint(Art.Resource.honey.color)
    }
}
