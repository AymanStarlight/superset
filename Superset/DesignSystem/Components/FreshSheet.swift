//
//  FreshSheet.swift
//  Superset
//
//  A sheet that always opens on its first page.
//
//  Opened again while it's still sliding away, a normal sheet comes back as it was: SwiftUI
//  reuses it, with the page it was on. Here every opening gets a new identity, which makes
//  SwiftUI start over.
//

import SwiftUI

extension View {
    func freshSheet(
        isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> some View
    ) -> some View {
        modifier(FreshSheet(isPresented: isPresented, onDismiss: onDismiss, sheet: content))
    }

    func freshSheet<Item: Identifiable>(
        item: Binding<Item?>, onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> some View
    ) -> some View {
        modifier(FreshItemSheet(item: item, onDismiss: onDismiss, sheet: content))
    }
}

private struct FreshSheet<Sheet: View>: ViewModifier {
    @Binding var isPresented: Bool
    let onDismiss: (() -> Void)?
    let sheet: () -> Sheet

    @State private var opening = 0

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented, onDismiss: onDismiss) { sheet().id(opening) }
            .onChange(of: isPresented) { if isPresented { opening += 1 } }
    }
}

private struct FreshItemSheet<Item: Identifiable, Sheet: View>: ViewModifier {
    @Binding var item: Item?
    let onDismiss: (() -> Void)?
    let sheet: (Item) -> Sheet

    @State private var opening = 0

    func body(content: Content) -> some View {
        content
            .sheet(item: $item, onDismiss: onDismiss) { sheet($0).id(opening) }
            .onChange(of: item?.id) { if item != nil { opening += 1 } }
    }
}
