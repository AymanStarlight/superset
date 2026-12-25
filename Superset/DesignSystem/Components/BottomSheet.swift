//
//  BottomSheet.swift
//  Superset
//
//  A short sheet that spans the full width and runs down to the bottom edge.
//
//  iOS floats its own short sheets with gaps around them, and over another sheet
//  it dims only part of the screen. There's no setting for either (checked on
//  27.2). This one is a see-through full-screen cover, so nothing behind it moves,
//  with a scrim and a panel that we slide ourselves.
//
//  The panel's bottom corners are square on purpose: they sit under the screen's
//  own rounded corners, so they match on every iPhone.
//

import SwiftUI

extension View {
    /// As tall as its content, which scrolls if it doesn't fit. Closes with a drag
    /// down, a tap outside, or by setting `isPresented` to false. Don't close it with
    /// `dismiss`: that skips our animation. `onDismiss` runs once it's fully gone.
    func bottomSheet(
        isPresented: Binding<Bool>,
        isEdgeToEdge: Bool = false,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> some View
    ) -> some View {
        modifier(BottomSheetPresenter(
            isPresented: isPresented, isEdgeToEdge: isEdgeToEdge, swap: nil, onDismiss: onDismiss, sheet: content
        ))
    }

    /// Open while `item` has a value. Changing it to another item slides this sheet down
    /// and the next one up, with the page staying dimmed. `isEdgeToEdge` leaves out the padding, for content
    /// with its own backgrounds and gestures; that sheet is only dragged by its top.
    func bottomSheet<Item: Identifiable>(
        item: Binding<Item?>,
        isEdgeToEdge: Bool = false,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> some View
    ) -> some View {
        modifier(BottomSheetItemPresenter(item: item, isEdgeToEdge: isEdgeToEdge, onDismiss: onDismiss, sheet: content))
    }
}

/// iOS can't open a second one from the same page. Something that opens by itself checks
/// this first.
enum BottomSheets {
    fileprivate static var openCount = 0
    static var isAnyOpen: Bool { openCount > 0 }
}

private struct BottomSheetItemPresenter<Item: Identifiable, Sheet: View>: ViewModifier {
    @Binding var item: Item?
    let isEdgeToEdge: Bool
    let onDismiss: (() -> Void)?
    @ViewBuilder let sheet: (Item) -> Sheet

    /// What's on screen. Behind `item` while the sheet closes or makes way for the next.
    @State private var shown: Item?

    func body(content: Content) -> some View {
        // Read here, not inside the sheet's closure: only what `body` reads makes
        // it run again, and the sheet would otherwise open empty.
        let isSwapping = item != nil && shown != nil && item?.id != shown?.id
        let current = isSwapping ? shown : item ?? shown

        content
            .onChange(of: item?.id) { if shown == nil { shown = item } }
            .modifier(BottomSheetPresenter(
                isPresented: Binding(get: { item != nil }, set: { if !$0 { item = nil } }),
                isEdgeToEdge: isEdgeToEdge,
                swap: SheetSwap(isNeeded: isSwapping) { shown = item },
                onDismiss: {
                    shown = nil
                    onDismiss?()
                }
            ) {
                if let current { sheet(current) }
            })
    }
}

/// Another sheet is waiting. `perform` puts it in place, once this one is out of sight.
private struct SheetSwap {
    let isNeeded: Bool
    let perform: () -> Void
}

private struct BottomSheetPresenter<Sheet: View>: ViewModifier {
    @Binding var isPresented: Bool
    let isEdgeToEdge: Bool
    let swap: SheetSwap?
    let onDismiss: (() -> Void)?
    @ViewBuilder let sheet: () -> Sheet

    /// Stays true until the closing animation is done, unlike `isPresented`.
    @State private var isCovering = false

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented) { if isPresented { setCovering(true) } }
            .fullScreenCover(isPresented: $isCovering, onDismiss: onDismiss) {
                BottomSheet(
                    isPresented: $isPresented, isEdgeToEdge: isEdgeToEdge, swap: swap,
                    onClosed: { setCovering(false) }, content: sheet
                )
                    .presentationBackground(.clear)
            }
    }

    /// Without the system's slide, which would move the scrim along with the panel.
    private func setCovering(_ covering: Bool) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { isCovering = covering }
    }
}

private struct BottomSheet<Content: View>: View {
    @Binding var isPresented: Bool
    let isEdgeToEdge: Bool
    let swap: SheetSwap?
    let onClosed: () -> Void
    @ViewBuilder let content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isOpen = false
    /// Between two sheets: the panel is down, the scrim stays.
    @State private var isBetween = false
    /// How many sheets came before this one. Makes each a new view, so it's measured
    /// even when it's as tall as the last.
    @State private var swaps = 0
    @State private var drag: CGFloat = 0
    @State private var contentHeight: CGFloat = 0
    /// The finger's speed when it let go, in points per second.
    @State private var flickSpeed: CGFloat = 0

    var body: some View {
        // Measured out here, where nothing moves. If the panel read the safe area
        // itself, its layout would change while it slides off the screen.
        GeometryReader { proxy in
            // The home indicator, or the keyboard while it's up.
            let bottomInset = proxy.safeAreaInsets.bottom
            let maxHeight = proxy.size.height
            let height = min(contentHeight, maxHeight) + bottomInset

            ZStack(alignment: .bottom) {
                Theme.Colors.scrim
                    // Clears as the panel is dragged away.
                    .opacity(isOpen ? 1 - max(drag, 0) / height : 0)
                    .onTapGesture { isPresented = false }
                    .accessibilityHidden(true)

                panel(scrolls: contentHeight > maxHeight, maxHeight: maxHeight, bottomInset: bottomInset)
                    // Moves as one piece. Otherwise anything inside with its animations
                    // off, like our chips, jumps ahead to where the panel will end up.
                    .geometryGroup()
                    .offset(y: isUp || reduceMotion ? drag : height)
                    // Hidden until it's measured: before that we don't know how far to push it down.
                    .opacity(contentHeight > 0 && (isUp || !reduceMotion) ? 1 : 0)
            }
            .ignoresSafeArea()
        }
        .accessibilityAction(.escape) { isPresented = false }
        .onAppear { BottomSheets.openCount += 1 }
        .onDisappear { BottomSheets.openCount -= 1 }
        .task(id: contentHeight > 0 ? swaps : nil) {
            guard contentHeight > 0, isPresented else { return }
            // Setting up the sheet costs a frame. Let it pass while nothing moves yet,
            // or it shows as a stutter at the start of the slide.
            try? await Task.sleep(for: .milliseconds(16))
            guard isPresented else { return }
            withAnimation(.spring(isBetween ? Theme.Motion.sheetSwap : Theme.Motion.sheet)) {
                isOpen = true
                isBetween = false
            }
        }
        .onChange(of: swap?.isNeeded) { if swap?.isNeeded == true { makeWay() } }
        .onChange(of: isPresented) { if !isPresented { close() } }
    }

    private var isUp: Bool { isOpen && !isBetween }

    /// Slides down and lets the next sheet in. Measuring that one brings it up.
    private func makeWay() {
        withAnimation(.spring(Theme.Motion.sheetSwap)) {
            isBetween = true
            drag = 0
        } completion: {
            // Closed in the meantime.
            guard isPresented else { return }
            contentHeight = 0
            swaps += 1
            swap?.perform()
        }
    }

    private func panel(scrolls: Bool, maxHeight: CGFloat, bottomInset: CGFloat) -> some View {
        Group {
            // Dragging and scrolling would fight over the same gesture, so a sheet
            // that scrolls is only dragged by its top.
            if scrolls {
                ScrollView { padded }
                    .frame(height: maxHeight)
                    .overlay(alignment: .top) { dragStrip }
            } else if isEdgeToEdge {
                padded
                    .clipShape(shape)
                    .overlay(alignment: .top) { dragStrip }
            } else {
                padded
                    .contentShape(.rect)
                    .highPriorityGesture(dragToClose)
            }
        }
        .padding(.bottom, bottomInset)
        .background {
            shape
                .fill(Theme.Colors.surface)
                // Longer than the screen, so pulling the panel up never shows its end.
                .padding(.bottom, -200)
        }
        .overlay {
            // Content with its own backgrounds needs an edge to stand out from the page.
            if isEdgeToEdge {
                shape
                    .strokeBorder(Theme.Colors.borderSubtle, lineWidth: Theme.Size.border)
                    .padding(.bottom, -200)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .top) { SheetGrabber() }
    }

    private var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: Theme.Radius.sheetFull, topTrailingRadius: Theme.Radius.sheetFull)
    }

    private var dragStrip: some View {
        Color.clear
            .frame(height: Theme.Spacing.xxxl)
            .contentShape(.rect)
            .gesture(dragToClose)
    }

    private var padded: some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, isEdgeToEdge ? 0 : Theme.Spacing.xxxl)
            .padding(.bottom, isEdgeToEdge ? 0 : Theme.Spacing.lg)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            .id(swaps)
    }

    /// High priority, so a drag that starts on a button moves the sheet instead of
    /// pressing it. Global, because the panel moves under the finger.
    private var dragToClose: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                let distance = value.translation.height
                // Upwards there's nothing more to show, so it resists.
                drag = distance > 0 ? distance : distance / 8
            }
            .onEnded { value in
                // Where a flick would carry it, not only where the finger let go.
                if value.predictedEndTranslation.height > contentHeight / 2 {
                    flickSpeed = max(value.velocity.height, 0)
                    isPresented = false
                } else {
                    withAnimation(.spring(Theme.Motion.sheet)) { drag = 0 }
                }
            }
    }

    private func close() {
        // The keyboard leaves together with the sheet, not after it.
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        // Carries on at the finger's speed. A spring counts speed in "whole distances
        // per second", so divide by what's left to travel.
        let remaining = max(contentHeight - drag, 1)
        withAnimation(.interpolatingSpring(Theme.Motion.sheet, initialVelocity: flickSpeed / remaining)) {
            isOpen = false
            drag = 0
        } completion: {
            onClosed()
        }
    }
}

#Preview {
    @Previewable @State var isPresented = true
    Button("Open") { isPresented = true }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Colors.canvas)
        .bottomSheet(isPresented: $isPresented) {
            Text("Drag me down")
                .textStyle(.title3)
                .foregroundStyle(Theme.Colors.textPrimary)
                .padding(.horizontal, Theme.Spacing.screenMargin)
        }
        .preferredColorScheme(.dark)
}
