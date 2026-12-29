//
//  FolderCard.swift
//  Superset
//
//  A folder on the home screen: a pocket with light coming out of it. The light only looks
//  nice. It gets brighter while a workout is held over the folder.
//

import SwiftData
import SwiftUI

/// What the card shows. A copy, for the same reason as `WorkoutCardContent`.
struct FolderCardContent {
    let name: String
    /// The workouts in it.
    let detail: String
    let isInProgress: Bool

    init(_ folder: WorkoutFolder) {
        let workouts = folder.orderedWorkouts
        name = folder.name
        isInProgress = workouts.contains(where: \.isInProgress)
        detail = if isInProgress {
            "In progress"
        } else if workouts.isEmpty {
            "Empty"
        } else {
            workouts.map(\.name).joined(separator: ", ")
        }
    }
}

struct FolderCard: View {
    let content: FolderCardContent
    let isLifted: Bool
    /// Something covers the home screen.
    var isPaused = false
    let scrollsNearEdge: () -> Bool
    let onLift: (LiftPhase) -> Void
    let onOpen: () -> Void
    let onSettings: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.isDropTarget) private var isDropTarget
    /// How bright the light is.
    @State private var strength = 0.0

    private let frontTop: CGFloat = 46
    private let dip: CGFloat = 16

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [Theme.Colors.inset, Theme.Colors.canvas], startPoint: .top, endPoint: .center)
            PocketGlow(strength: strength, isPaused: isPaused)
                // Down to the lowest point of the dip.
                .frame(height: frontTop + dip)
                // Up at once, and slowly down again after the workout went in. In a task: the grid
                // turns animations off when it's done with a drag, and would turn this one off too.
                .onChange(of: isDropTarget, initial: true) {
                    let isLit = isDropTarget
                    Task { withAnimation(isLit ? Theme.Motion.base : Theme.Motion.afterglow) { strength = isLit ? 1 : 0 } }
                }
            front.padding(.top, frontTop)
        }
        .homeCard(
            settingsTop: frontTop + Theme.Spacing.xs, name: content.name, hint: "Opens the folder",
            isLifted: isLifted, scrollsNearEdge: scrollsNearEdge, onLift: onLift, onOpen: onOpen, onSettings: onSettings
        )
    }

    private var front: some View {
        let shape = PocketFront(dip: dip, radius: Theme.Radius.card)

        return VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            // Together they get three lines, so they stay below the settings button.
            Spacer(minLength: Theme.Spacing.lg)
            Text(content.name)
                .textStyle(.bodyStrong)
                .foregroundStyle(Theme.Colors.textPrimary)
                // Larger text has room for one line under the settings button.
                .lineLimit(typeSize > .xLarge ? 1 : 2)
                .minimumScaleFactor(0.8)
                // Takes the lines it needs first. The workouts get what's left.
                .layoutPriority(1)
            Text(content.detail)
                .textStyle(.caption)
                .foregroundStyle(content.isInProgress ? Theme.Colors.textPrimary : Theme.Colors.textSecondary)
                .lineLimit(typeSize > .xLarge ? 1 : 2)
        }
        .padding(Theme.Spacing.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background {
            shape
                .fill(LinearGradient(colors: [Theme.Colors.surfaceRaised, Theme.Colors.surface], startPoint: .top, endPoint: .bottom))
                // Lies on top of what's in it.
                .shadow(color: Theme.Colors.canvas.opacity(0.5), radius: Theme.Spacing.xs)
        }
        // Light on the edge, fading down the sides.
        .overlay {
            shape.stroke(
                LinearGradient(colors: [Theme.Colors.borderStrong, Theme.Colors.borderSubtle], startPoint: .top, endPoint: .center),
                lineWidth: Theme.Size.border
            )
        }
    }
}

/// The front of a pocket, with a dip in the middle of its top. Its lower corners are cut by
/// the card.
private nonisolated struct PocketFront: Shape {
    let dip: CGFloat
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        /// From the middle of the dip to where it starts.
        let half: CGFloat = 50
        let middle = rect.midX

        return Path { path in
            path.move(to: CGPoint(x: 0, y: rect.maxY))
            path.addLine(to: CGPoint(x: 0, y: radius))
            path.addQuadCurve(to: CGPoint(x: radius, y: 0), control: .zero)
            path.addLine(to: CGPoint(x: middle - half, y: 0))
            path.addCurve(
                to: CGPoint(x: middle, y: dip),
                control1: CGPoint(x: middle - half * 0.5, y: 0), control2: CGPoint(x: middle - half * 0.55, y: dip)
            )
            path.addCurve(
                to: CGPoint(x: middle + half, y: 0),
                control1: CGPoint(x: middle + half * 0.55, y: dip), control2: CGPoint(x: middle + half * 0.5, y: 0)
            )
            path.addLine(to: CGPoint(x: rect.maxX - radius, y: 0))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: radius), control: CGPoint(x: rect.maxX, y: 0))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let context = container.mainContext
    let push = (try! context.fetch(FetchDescriptor<Workout>())).first!
    let contents = [
        ("Main", ["Push", "Pull", "Legs"]), ("Four weeks to stronger shoulders", ["Upper body and shoulders", "Legs"]),
        ("At home", ["Upper body and shoulders", "Core", "Morning run"]), ("Running", [push.name]), ("Empty", []),
    ]
    let folders = contents.map { name, workouts in
        let folder = WorkoutFolder(name: name)
        let _ = context.insert(folder)
        for workout in workouts { folder.add(workout == push.name ? push : Workout(name: workout)) }
        return folder
    }

    // As wide as on the home screen.
    ScrollView {
        LazyVGrid(columns: Array(repeating: GridItem(spacing: Theme.Spacing.gridGap), count: 2), spacing: Theme.Spacing.gridGap) {
            ForEach(folders) { folder in
                FolderCard(
                    content: FolderCardContent(folder), isLifted: false, scrollsNearEdge: { false },
                    onLift: { _ in }, onOpen: {}, onSettings: {}
                )
                .aspectRatio(1, contentMode: .fit)
                // The second one has a workout held over it.
                .environment(\.isDropTarget, folder === folders[1])
            }
        }
        .padding(Theme.Spacing.screenMargin)
    }
    .background(Theme.Colors.canvas)
    .modelContainer(container)
    .preferredColorScheme(.dark)
}
