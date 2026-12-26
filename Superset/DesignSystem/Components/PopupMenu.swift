//
//  PopupMenu.swift
//  Superset
//
//  Our own dropdown menu. Apple's `Menu` can't be restyled, and this one is
//  a solid panel. It grows out of the button that opened it.
//

import SwiftUI

struct MenuAction: Identifiable {
    var icon: Icon?
    let title: String
    /// Shows a dot, for actions that switch something on and off.
    var isOn = false
    var isEnabled = true
    let perform: () -> Void

    var id: String { title }
}

/// An open menu: what it offers, and where the button that opened it is.
struct PopupMenu {
    /// In global coordinates.
    let source: CGRect
    /// nil: up when the button is low on the screen.
    var opensUp: Bool?
    let actions: [MenuAction]
}

/// Lets a page open a menu that the screen around it shows. An object, so handing
/// it to a pushed page never counts as a change (docs/swift-concepts.md §22).
@Observable
final class PopupMenuState {
    var menu: PopupMenu?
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
                .fitsFixedBox()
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
        let opensUp = menu.opensUp ?? (source.midY > space.size.height * 0.6)
        // Lines up with the side of the button that's closest to the edge.
        let isLeading = source.midX < space.size.width / 2
        let sideRoom = max(isLeading ? source.minX : space.size.width - source.maxX, Theme.Spacing.screenMargin)
        let gap = opensUp ? Theme.Spacing.xs : Theme.Spacing.md
        let button = UnitPoint(x: source.midX / space.size.width, y: source.midY / space.size.height)

        return PopupMenuPanel(actions: menu.actions, close: close)
            .padding(isLeading ? .leading : .trailing, sideRoom)
            .padding(opensUp ? .bottom : .top, opensUp ? space.size.height - source.minY + gap : source.maxY + gap)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment(horizontal: isLeading ? .leading : .trailing, vertical: opensUp ? .bottom : .top))
            .transition(reduceMotion ? .opacity : .scale(scale: 0.5, anchor: button).combined(with: .opacity))
    }

    private func close() {
        withAnimation(Theme.Motion.fast) { menu = nil }
    }
}

private struct PopupMenuPanel: View {
    let actions: [MenuAction]
    let close: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.menu)

        VStack(spacing: 0) {
            ForEach(actions) { action in
                if action.id != actions.first?.id {
                    Theme.Colors.separator
                        .frame(height: Theme.Size.border)
                        .padding(.horizontal, Theme.Spacing.lg)
                }
                row(action)
            }
        }
        .frame(width: Theme.Size.menuWidth)
        .background(Theme.Colors.surfaceRaised)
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
                if let icon = action.icon {
                    icon.image
                        .font(.title3.weight(.medium))
                        .frame(width: Theme.Spacing.xl)
                        .accessibilityHidden(true)
                }
                Text(action.title).textStyle(.label).lineLimit(1)
                Spacer(minLength: 0)
                if action.isOn {
                    Circle()
                        .fill(Theme.Colors.accent)
                        .frame(width: Theme.Spacing.xs, height: Theme.Spacing.xs)
                }
            }
            .foregroundStyle(action.isEnabled ? Theme.Colors.textPrimary : Theme.Colors.textTertiary)
            .padding(.horizontal, action.icon == nil ? Theme.Spacing.lg : Theme.Spacing.md)
            .frame(minHeight: Theme.Size.menuRow)
            .contentShape(.rect)
        }
        .buttonStyle(MenuRowButtonStyle())
        .disabled(!action.isEnabled)
        .accessibilityAddTraits(action.isOn ? .isSelected : [])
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
            menu = PopupMenu(source: frame, actions: [
                MenuAction(icon: .replace, title: "Replace") {},
                MenuAction(icon: .remove, title: "Remove") {},
            ])
        }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Theme.Colors.canvas)
    .popupMenu($menu)
}
