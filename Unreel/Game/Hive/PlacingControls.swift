import SwiftUI

/// The tick and the cross that float over the thing being placed.
struct PlacingControls: View {
    @ObservedObject private var guide = HiveGuide.shared

    var body: some View {
        HiveOverlay {
            if let placement = guide.placement, let point = guide.placementPoint {
                let screen = guide.scene.size
                HStack(spacing: 26) {
                    button("xmark", color: GameUI.Palette.red, label: Text("Cancel"),
                           control: .cancelPlacement, isOn: true) { guide.cancelPlacement() }
                    button("checkmark", color: GameUI.Palette.green, label: tickLabel(placement),
                           control: .confirmPlacement, isOn: placement.fits) { guide.confirmPlacement() }
                }
                // Clear of the notch at the sides and of the strip at the bottom.
                .position(x: min(max(point.x, 140), max(screen.width - 140, 140)),
                          y: min(max(point.y - 48, 44), max(screen.height - 116, 44)))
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
                .font(.system(size: 26, weight: .black))
                .foregroundStyle(.white)
                .gameOutline()
                .frame(width: 62, height: 54)
                .contentShape(Rectangle())
        }
        .buttonStyle(TileStyle(color: color))
        .overlay {
            if guide.isSpotlit(control) {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(.white, lineWidth: 4)
                    .padding(.bottom, 5)
                    .allowsHitTesting(false)
            }
        }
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
        HStack(alignment: .bottom, spacing: 10) {
            GameChip { subject }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(hint)
            Spacer(minLength: 0)
            if let placement = guide.placement {
                if placement.moving == nil {
                    Button { guide.moveToSuggestedSpot() } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "wand.and.stars")
                            Text("Auto")
                        }
                    }
                    .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.blue))
                    .accessibilityLabel(Text("Suggested spot"))
                }
                if placement.moving == nil, placement.kind.isInstant {
                    done { guide.cancelPlacement() }
                        .disabled(!guide.allows(.cancelPlacement))
                }
            } else {
                done { guide.setRearranging(false) }
            }
        }
        .dynamicTypeSize(.large)
    }

    /// What it costs, or that things are being moved around.
    @ViewBuilder
    private var subject: some View {
        if let placement = guide.placement, placement.moving == nil {
            HiveCost(honey: Balance.cost(placement.kind, toLevel: 1).honey, seconds: 0, size: 18)
        } else {
            Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
            Text("Move")
        }
    }

    /// Only spoken.
    private var hint: Text {
        guard let placement = guide.placement else { return Text("Tap anything to pick it up.") }
        if !placement.fits { return Text("It does not fit here. Try another spot.") }
        let name = HiveText.name(placement.kind, variant: placement.variant)
        if placement.moving != nil { return Text("Drag the \(name) to a new place.") }
        return Text("Drag the \(name) where you want it. It costs \(HiveFormat.whole(Balance.cost(placement.kind, toLevel: 1).honey)) honey.")
    }

    private func done(action: @escaping () -> Void) -> some View {
        Button(action: action) { Text("Done") }
            .buttonStyle(ChunkyButtonStyle(color: GameUI.Palette.green))
    }
}
