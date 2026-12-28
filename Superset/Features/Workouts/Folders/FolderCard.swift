//
//  FolderCard.swift
//  Superset
//
//  A folder on the home screen. The first workouts in it stick out of the top, with their
//  rings, so you can see from outside whether something is up.
//

import SwiftData
import SwiftUI

/// What the card shows. A copy, for the same reason as `WorkoutCardContent`.
struct FolderCardContent {
    let name: String
    let detail: String
    let isInProgress: Bool
    /// How full the rings of the first two are.
    let rings: [Double]

    init(_ folder: WorkoutFolder, now: Date) {
        let workouts = folder.orderedWorkouts
        name = folder.name
        isInProgress = workouts.contains(where: \.isInProgress)
        detail = switch workouts.count {
        case _ where isInProgress: "In progress"
        case 0: "Empty"
        case 1: "1 workout"
        case let count: "\(count) workouts"
        }
        rings = workouts.prefix(2).map { $0.isInProgress ? 1 : $0.rhythm(now: now)?.cooldown ?? 0 }
    }
}

struct FolderCard: View {
    let content: FolderCardContent
    let isLifted: Bool
    let scrollsNearEdge: () -> Bool
    let onLift: (LiftPhase) -> Void
    let onOpen: () -> Void
    let onSettings: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    /// Where the front starts: at the tab, and next to it.
    private let tabTop: CGFloat = 32
    private let frontTop: CGFloat = 46

    var body: some View {
        ZStack(alignment: .top) {
            Theme.Colors.inset
            contents
            front.padding(.top, tabTop)
        }
        .homeCard(
            settingsTop: frontTop + Theme.Spacing.xs, name: content.name, hint: "Opens the folder",
            isLifted: isLifted, scrollsNearEdge: scrollsNearEdge, onLift: onLift, onOpen: onOpen, onSettings: onSettings
        )
    }

    private var contents: some View {
        HStack(spacing: Theme.Spacing.xs) {
            ForEach(0..<2, id: \.self) { index in
                if content.rings.indices.contains(index) {
                    SmallCard(ring: content.rings[index])
                        .transition(.move(edge: .bottom))
                } else {
                    Color.clear
                }
            }
        }
        .padding(.horizontal, Theme.Spacing.sm)
        .padding(.top, Theme.Spacing.sm)
        .animation(Theme.Motion.slow, value: content.rings.count)
        .accessibilityHidden(true)
    }

    private var front: some View {
        let shape = FolderFront(drop: frontTop - tabTop, radius: Theme.Radius.card)

        return VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Spacer(minLength: 0)
            Text(content.name)
                .textStyle(.bodyStrong)
                .foregroundStyle(Theme.Colors.textPrimary)
                // Larger text has room for one line under the settings button.
                .lineLimit(typeSize > .xLarge ? 1 : 2)
                .minimumScaleFactor(0.8)
            Text(content.detail)
                .textStyle(.caption)
                .foregroundStyle(content.isInProgress ? Theme.Colors.textPrimary : Theme.Colors.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(Theme.Spacing.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background {
            shape
                .fill(LinearGradient(colors: [Theme.Colors.surfaceRaised, Theme.Colors.surface], startPoint: .top, endPoint: .bottom))
                // Lies on top of what's in it.
                .shadow(color: Theme.Colors.canvas.opacity(0.5), radius: Theme.Spacing.xs)
        }
        .overlay { shape.stroke(Theme.Colors.separator, lineWidth: Theme.Size.border) }
    }
}

/// A workout that sticks out of a folder.
private struct SmallCard: View {
    let ring: Double

    var body: some View {
        RoundedRectangle(cornerRadius: Theme.Radius.control)
            .fill(Theme.Colors.surface)
            .strokeBorder(Theme.Colors.borderSubtle, lineWidth: Theme.Size.border)
            .overlay(alignment: .topLeading) {
                Circle()
                    .strokeBorder(Theme.Colors.surfaceTop, lineWidth: 2)
                    .overlay {
                        // Like the ring on its own card.
                        Circle()
                            .inset(by: 1)
                            .trim(from: 1 - ring, to: 1)
                            .stroke(Theme.Colors.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .opacity(ring > 0 ? 1 : 0)
                    }
                    .frame(width: 24, height: 24)
                    .padding(Theme.Spacing.xs)
            }
    }
}

/// The front of a folder, with a tab on the left. `drop` is how much higher the tab is. Its
/// lower corners are cut by the card.
private nonisolated struct FolderFront: Shape {
    let drop: CGFloat
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let tab = rect.width * 0.4
        let slope: CGFloat = 26

        return Path { path in
            path.move(to: CGPoint(x: 0, y: rect.maxY))
            path.addLine(to: CGPoint(x: 0, y: radius))
            path.addQuadCurve(to: CGPoint(x: radius, y: 0), control: .zero)
            path.addLine(to: CGPoint(x: tab, y: 0))
            path.addCurve(
                to: CGPoint(x: tab + slope, y: drop),
                control1: CGPoint(x: tab + slope * 0.5, y: 0), control2: CGPoint(x: tab + slope * 0.5, y: drop)
            )
            path.addLine(to: CGPoint(x: rect.maxX - radius, y: drop))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: drop + radius), control: CGPoint(x: rect.maxX, y: drop))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let context = container.mainContext
    let push = (try! context.fetch(FetchDescriptor<Workout>())).first!
    let folders = ["Main", "Four weeks to stronger shoulders", "Empty"].enumerated().map { index, name in
        let folder = WorkoutFolder(name: name)
        let _ = context.insert(folder)
        if index == 0 { folder.add(push) }
        if index < 2 { folder.add(Workout(name: "Legs")) }
        return folder
    }

    // As wide as on the home screen.
    ScrollView {
        LazyVGrid(columns: Array(repeating: GridItem(spacing: Theme.Spacing.gridGap), count: 2), spacing: Theme.Spacing.gridGap) {
            ForEach(folders) { folder in
                FolderCard(
                    content: FolderCardContent(folder, now: .now), isLifted: false, scrollsNearEdge: { false },
                    onLift: { _ in }, onOpen: {}, onSettings: {}
                )
                .aspectRatio(1, contentMode: .fit)
            }
        }
        .padding(Theme.Spacing.screenMargin)
    }
    .background(Theme.Colors.canvas)
    .modelContainer(container)
    .preferredColorScheme(.dark)
}
