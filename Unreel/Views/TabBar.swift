import SwiftUI
import UIKit

/// The app's bottom bar, shown the same way on every tab, like the Instagram
/// app's (minus Reels): Home, Messages, Search and Profile, icons only, with
/// your profile picture on the Profile tab. Activity is the heart in the header.
///
/// It is a real UIKit tab bar, so it moves exactly like Instagram's (which is
/// the system one): on iOS 26 and later that is the floating glass bar, with
/// the selection sliding between tabs and press-and-hold-and-drag to pick one.
/// Instagram's own web bar is hidden on every page (see hideIgBar in cage.js).
struct TabBar: UIViewRepresentable {
    @ObservedObject var navigator: WebNavigator
    let showHome: Bool
    @Environment(\.colorScheme) private var colorScheme

    struct Tab: Equatable {
        let id: String
        let title: String
        let symbol: String
        let selectedSymbol: String
        let path: String?   // nil = own profile
    }

    var tabs: [Tab] {
        var list: [Tab] = []
        if showHome {
            list.append(Tab(id: "home", title: "Home", symbol: "house", selectedSymbol: "house.fill", path: "/"))
        }
        // Instagram's order: Home, (Reels), Messages, Search, Profile.
        list += [
            Tab(id: "dm", title: "Messages", symbol: "paperplane", selectedSymbol: "paperplane.fill", path: "/direct/inbox/"),
            Tab(id: "search", title: "Search", symbol: "magnifyingglass", selectedSymbol: "magnifyingglass", path: "/explore/search/"),
            Tab(id: "profile", title: "Profile", symbol: "person.crop.circle", selectedSymbol: "person.crop.circle.fill", path: nil),
        ]
        return list
    }

    /// The tab the current page belongs to. Pages no tab owns (someone's
    /// profile, a post) keep the tab you came from, as in Instagram.
    var selectedID: String? {
        let path = navigator.currentPath
        if path == "/" && showHome { return "home" }
        if path.hasPrefix("/direct") { return "dm" }
        if path.hasPrefix("/explore") { return "search" }
        if let name = navigator.username, path.lowercased().hasPrefix("/\(name.lowercased())/") { return "profile" }
        if path.hasPrefix("/notifications") || path.hasPrefix("/accounts/activity") { return nil }
        return navigator.lastTappedTab
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> UITabBar {
        let bar = UITabBar()
        bar.delegate = context.coordinator
        // Instagram's icons are black (white in dark mode), never tinted.
        bar.tintColor = .label
        bar.unselectedItemTintColor = .label
        if #unavailable(iOS 26) {
            // Before the glass bar: flat, over the page's own colour, with a hairline.
            let appearance = UITabBarAppearance()
            appearance.configureWithTransparentBackground()
            appearance.shadowColor = .separator
            bar.standardAppearance = appearance
            bar.scrollEdgeAppearance = appearance
        }
        return bar
    }

    func updateUIView(_ bar: UITabBar, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        let tabs = tabs
        let avatarKey = (navigator.profileImage.map { ObjectIdentifier($0).hashValue } ?? 0) ^ (colorScheme == .dark ? 1 : 2)
        if tabs != coordinator.tabs || avatarKey != coordinator.avatarKey || bar.items == nil {
            coordinator.tabs = tabs
            coordinator.avatarKey = avatarKey
            let items = tabs.enumerated().map { index, tab in
                makeItem(tab, tag: index, traits: bar.traitCollection)
            }
            // Keep the existing items when only a picture changed, so nothing jumps.
            if let current = bar.items, current.count == items.count {
                for (old, new) in zip(current, items) {
                    old.image = new.image
                    old.selectedImage = new.selectedImage
                }
            } else {
                bar.setItems(items, animated: false)
            }
        }
        let selected = selectedID.flatMap { id in tabs.firstIndex { $0.id == id } }
        let item = selected.flatMap { bar.items?[$0] }
        if bar.selectedItem !== item { bar.selectedItem = item }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITabBar, context: Context) -> CGSize? {
        let width = proposal.width ?? UIScreen.main.bounds.width
        let fitted = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: fitted.height)
    }

    private func makeItem(_ tab: Tab, tag: Int, traits: UITraitCollection) -> UITabBarItem {
        let image: UIImage?
        let selectedImage: UIImage?
        if tab.id == "profile", let photo = navigator.profileImage {
            let ring = UIColor.label.resolvedColor(with: UITraitCollection(userInterfaceStyle: colorScheme == .dark ? .dark : .light))
            image = Self.avatar(photo, ring: nil)
            selectedImage = Self.avatar(photo, ring: ring)
        } else {
            let regular = UIImage.SymbolConfiguration(weight: .regular)
            image = UIImage(systemName: tab.symbol, withConfiguration: regular)
            // Instagram's selected Search icon is the same glass, drawn bolder.
            let selectedWeight = UIImage.SymbolConfiguration(weight: tab.id == "search" ? .bold : .regular)
            selectedImage = UIImage(systemName: tab.selectedSymbol, withConfiguration: selectedWeight)
        }
        // Icons only, like Instagram's bar; the title is still read by VoiceOver.
        let item = UITabBarItem(title: nil, image: image, selectedImage: selectedImage)
        item.tag = tag
        item.accessibilityLabel = NSLocalizedString(tab.title, comment: "")
        if #unavailable(iOS 26) {
            item.imageInsets = UIEdgeInsets(top: 6, left: 0, bottom: -6, right: 0)
        }
        return item
    }

    /// A round profile picture; the selected one gets a thin ring, as in Instagram.
    static func avatar(_ photo: UIImage, ring: UIColor?) -> UIImage {
        let side: CGFloat = 28
        let format = UIGraphicsImageRendererFormat.preferred()
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            let bounds = CGRect(x: 0, y: 0, width: side, height: side)
            let inset: CGFloat = ring == nil ? 2 : 3.5
            let photoRect = bounds.insetBy(dx: inset, dy: inset)
            if let ring {
                ring.setStroke()
                let path = UIBezierPath(ovalIn: bounds.insetBy(dx: 0.9, dy: 0.9))
                path.lineWidth = 1.8
                path.stroke()
            }
            UIBezierPath(ovalIn: photoRect).addClip()
            // Fill (crop) the circle with the photo.
            let scale = max(photoRect.width / photo.size.width, photoRect.height / photo.size.height)
            let size = CGSize(width: photo.size.width * scale, height: photo.size.height * scale)
            photo.draw(in: CGRect(x: photoRect.midX - size.width / 2, y: photoRect.midY - size.height / 2,
                                  width: size.width, height: size.height))
        }
        return image.withRenderingMode(.alwaysOriginal)
    }

    @MainActor
    final class Coordinator: NSObject, UITabBarDelegate {
        var parent: TabBar
        var tabs: [Tab] = []
        var avatarKey = 0

        init(parent: TabBar) { self.parent = parent }

        func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
            guard tabs.indices.contains(item.tag) else { return }
            let tab = tabs[item.tag]
            let navigator = parent.navigator
            navigator.lastTappedTab = tab.id
            // Tapping the tab you're on goes back to its first page, as in Instagram.
            if let path = tab.path { navigator.go(path) } else { navigator.goProfile() }
        }
    }
}
