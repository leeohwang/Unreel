import FamilyControls
import SwiftUI
import UIKit

/// "Screen Time" in Settings: lock the real Instagram app so the only way in is Unreel.
/// Everything here happens inside Unreel: Apple's Screen Time prompt and app list
/// both appear over this screen. Only the optional jump from Instagram needs the
/// Shortcuts app, because Apple doesn't let apps create automations.
struct LockSection: View {
    @StateObject private var lock = LockModel()
    @State private var guide: SetupGuideView.Guide?

    var body: some View {
        Section {
            Toggle("Lock the Instagram app", isOn: Binding(
                get: { lock.enabled },
                set: { on in
                    if on { Task { await lock.turnOn() } } else { lock.turnOff() }
                }))
            // Presentations hang off this one row: on a Section inside a Form they'd apply
            // to every row, each would try to present at once, and Settings would close.
            .familyActivityPicker(isPresented: $lock.showPicker, selection: $lock.selection)
            .alert("Couldn't turn on the lock", isPresented: Binding(
                get: { lock.errorText != nil }, set: { if !$0 { lock.errorText = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(lock.errorText ?? "")
            }
            .sheet(item: $guide) { which in
                if which == .redirect {
                    SetupGuideView(guide: which, finishTitle: "Open Shortcuts") {
                        if let url = URL(string: "shortcuts://") { UIApplication.shared.open(url) }
                    }
                } else {
                    SetupGuideView(guide: which)
                }
            }
            if lock.enabled {
                if lock.hasApps {
                    Label("Instagram is locked", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Button("Change locked apps") { lock.showPicker = true }
                } else {
                    Button("Choose Instagram") { lock.showPicker = true }
                }
            }
            Button("Show me how") { guide = .lock }
        } header: {
            Text("Screen Time")
        } footer: {
            Text("In Apple's list, open Social and tick Instagram (Apple doesn't let apps pick it for you). Opening Instagram then shows a screen with an Open Unreel button. Its notifications still arrive, so you won't miss messages.")
        }

        // Jumping straight from Instagram to Unreel takes a Shortcuts automation, which only
        // the user can create: Apple gives apps no way to make or install one.
        Section {
            Button("Set it up") { guide = .redirect }
        } header: {
            Text("Optional: skip the lock screen")
        } footer: {
            Text("A Shortcuts automation can take you from Instagram straight to Unreel, without the lock screen. Apple only lets you create it yourself in the Shortcuts app. Takes about a minute.")
        }
    }
}

/// Offered once, after the app has been used on a couple of days (never at install).
struct LockOfferView: View {
    @StateObject private var lock = LockModel()
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer(minLength: 24)
            Image(systemName: "lock")
                .font(.system(size: 40))
            Text("Make Unreel the only way in")
                .font(.system(size: 30, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
            Text("Lock the Instagram app with Screen Time. Its notifications still arrive, and opening it points you back to Unreel.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button {
                Task {
                    await lock.turnOn()
                    if lock.enabled && lock.hasApps { onDone() }
                }
            } label: {
                Text("Lock it").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            Button("Not now", action: onDone)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .padding(24)
        .familyActivityPicker(isPresented: $lock.showPicker, selection: $lock.selection)
        .onChange(of: lock.showPicker) { _, showing in
            if !showing && lock.enabled { onDone() }
        }
        .alert("Couldn't turn on the lock", isPresented: Binding(
            get: { lock.errorText != nil }, set: { if !$0 { lock.errorText = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(lock.errorText ?? "")
        }
    }
}
