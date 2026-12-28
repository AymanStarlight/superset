//
//  FolderCard.swift
//  Superset
//
//  A folder on the home screen. The first workouts in it stick out of the top, with their
//  towers (`Skyline`), so you can see from outside what's been done.
//

import SwiftData
import SwiftUI

/// What the card shows. A copy, for the same reason as `WorkoutCardContent`.
struct FolderCardContent {
    let name: String
    let detail: String
    let isInProgress: Bool
    /// The towers of the first two.
    let efforts: [WeeklyEffort]

    /// How many weeks fit on the part that sticks out.
    static let weeks = 4

    init(_ folder: WorkoutFolder, effort: (Workout) -> WeeklyEffort) {
        let workouts = folder.orderedWorkouts
        name = folder.name
        isInProgress = workouts.contains(where: \.isInProgress)
        detail = switch workouts.count {
        case _ where isInProgress: "In progress"
        case 0: "Empty"
        case 1: "1 workout"
        case let count: "\(count) workouts"
        }
        efforts = workouts.prefix(2).map(effort)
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
                if content.efforts.indices.contains(index) {
                    SmallCard(effort: content.efforts[index])
                        .transition(.move(edge: .bottom))
                } else {
                    Color.clear
                }
            }
        }
        .padding(.horizontal, Theme.Spacing.sm)
        .padding(.top, Theme.Spacing.sm)
        .animation(Theme.Motion.slow, value: content.efforts.count)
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
    let effort: WeeklyEffort

    var body: some View {
        RoundedRectangle(cornerRadius: Theme.Radius.control)
            .fill(Theme.Colors.surface)
            .strokeBorder(Theme.Colors.borderSubtle, lineWidth: Theme.Size.border)
            .overlay(alignment: .top) {
                Skyline(weeks: effort.weeks, goal: effort.goal, size: .small)
                    // The front lies right below it.
                    .padding(.top, Theme.Spacing.xxs)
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
                    content: FolderCardContent(folder) { _ in WeeklyEffort(preview: [0.5, 0.75, 1, 0]) }, isLifted: false, scrollsNearEdge: { false },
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
