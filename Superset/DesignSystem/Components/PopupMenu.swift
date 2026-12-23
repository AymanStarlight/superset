//
//  PopupMenu.swift
//  Superset
//
//  Our own dropdown menu. Apple's `Menu` can't be restyled, and this one has
//  grouped rows on a solid panel. It grows out of the button that opened it.
//

import SwiftUI

struct MenuAction: Identifiable {
    let icon: Icon
    let title: String
    let perform: () -> Void

    var id: String { title }
}

/// An open menu: what it offers, and where the button that opened it is.
struct PopupMenu {
    /// In global coordinates.
    let source: CGRect
    /// Groups are separated by a thick gap, actions within one by a thin line.
    let groups: [[MenuAction]]
}

extension View {
    /// Goes on the whole screen or sheet, so the menu can dim everything behind it.
    func popupMenu(_ menu: Binding<PopupMenu?>) -> some View {
        modifier(PopupMenuPresenter(menu: menu))
    }
}

/// The "•••" button. Tells its action where it is, so a menu can open from there.
struct MoreButton: View {
    let label: String
    let action: (CGRect) -> Void

    @State private var frame = CGRect.zero
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action(frame)
        } label: {
            Icon.more.image
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.Colors.textTertiary)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
        .sensoryFeedback(.impact(weight: .medium), trigger: taps)
        .accessibilityLabel(label)
    }
}

private struct PopupMenuPresenter: ViewModifier {
    @Binding var menu: PopupMenu?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { space in
                    if menu != nil {
                        Theme.Colors.scrim
                            // iOS clips us to the sheet, but the card behind it sticks out a
                            // little higher. Fading in avoids a hard line across the card.
                            .mask {
                                VStack(spacing: 0) {
                                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                                        .frame(height: Theme.Spacing.md)
                                    Color.black
                                }
                            }
                            .contentShape(.rect)
                            .onTapGesture(perform: close)
                            .accessibilityHidden(true)
                            .transition(.opacity)
                    }
                    if let menu {
                        placed(menu, in: space)
                    }
                }
                .ignoresSafeArea()
            }
    }

    private func placed(_ menu: PopupMenu, in space: GeometryProxy) -> some View {
        let origin = space.frame(in: .global).origin
        let source = menu.source.offsetBy(dx: -origin.x, dy: -origin.y)
        // Low on the screen there's no room below the button.
        let opensUp = source.midY > space.size.height * 0.6
        let gap = opensUp ? Theme.Spacing.xs : Theme.Spacing.md
        let button = UnitPoint(x: source.midX / space.size.width, y: source.midY / space.size.height)

        return PopupMenuPanel(groups: menu.groups, close: close)
            .padding(.trailing, max(space.size.width - source.maxX, Theme.Spacing.screenMargin))
            .padding(opensUp ? .bottom : .top, opensUp ? space.size.height - source.minY + gap : source.maxY + gap)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: opensUp ? .bottomTrailing : .topTrailing)
            .transition(reduceMotion ? .opacity : .scale(scale: 0.5, anchor: button).combined(with: .opacity))
    }

    private func close() {
        withAnimation(Theme.Motion.fast) { menu = nil }
    }
}

private struct PopupMenuPanel: View {
    let groups: [[MenuAction]]
    let close: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.menu)

        // The gaps between the groups show the darker background.
        VStack(spacing: Theme.Spacing.xs) {
            ForEach(groups.indices, id: \.self) { group in
                VStack(spacing: 0) {
                    ForEach(groups[group]) { action in
                        if action.id != groups[group].first?.id {
                            Theme.Colors.separator
                                .frame(height: Theme.Size.border)
                                .padding(.horizontal, Theme.Spacing.lg)
                        }
                        row(action)
                    }
                }
                .background(Theme.Colors.surfaceRaised)
            }
        }
        .frame(width: Theme.Size.menuWidth)
        .background(Theme.Colors.surface)
        .clipShape(shape)
        .overlay { shape.strokeBorder(Theme.Colors.separator, lineWidth: Theme.Size.border) }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
    }

    private func row(_ action: MenuAction) -> some View {
        Button {
            close()
            action.perform()
        } label: {
            HStack(spacing: Theme.Spacing.xs) {
                action.icon.image
                    .font(.title3.weight(.medium))
                    .frame(width: Theme.Spacing.xl)
                    .accessibilityHidden(true)
                Text(action.title).textStyle(.label)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.Colors.textPrimary)
            .padding(.horizontal, Theme.Spacing.md)
            .frame(minHeight: Theme.Size.menuRow)
            .contentShape(.rect)
        }
        .buttonStyle(MenuRowButtonStyle())
    }
}

private struct MenuRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Theme.Colors.separator : .clear)
    }
}

#Preview {
    @Previewable @State var menu: PopupMenu?
    MoreButton(label: "More") { frame in
        withAnimation(Theme.Motion.base) {
            menu = PopupMenu(source: frame, groups: [
                [MenuAction(icon: .settings, title: "First") {}, MenuAction(icon: .notes, title: "Second") {}],
                [MenuAction(icon: .remove, title: "Remove") {}],
            ])
        }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Theme.Colors.canvas)
    .popupMenu($menu)
}
