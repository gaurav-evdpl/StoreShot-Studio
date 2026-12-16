import Foundation
import SwiftUI

// MARK: - Projects Home View

public struct ProjectsHomeView: View {
    @Environment(\.appEnvironment) private var env
    @AppStorage("pinnedProjectIDs") private var pinnedProjectIDsRaw = ""

    @State private var isSearching = false
    @State private var selectedSort: HomeProjectSort = .recentlyEdited
    @State private var selectedFilter: HomeProjectFilter = .all
    @State private var projectActionError: String?
    @State private var recentlyDeletedProject: StoreProject?
    @State private var pendingDeletionTask: Task<Void, Never>?

    private let recentProjectsLimit = 3
    private let deletionToastTabBarClearance: CGFloat = 68
    private let projectListTabBarClearance: CGFloat = 92

    public init() {}

    private var pinnedProjectIDs: Set<UUID> {
        Set(
            pinnedProjectIDsRaw
                .split(separator: ",")
                .compactMap { UUID(uuidString: String($0)) }
        )
    }

    private var visibleProjects: [StoreProject] {
        sortedProjects(
            filteredProjects(env.projects),
            pinnedIDs: pinnedProjectIDs,
            sort: selectedSort
        )
    }

    public var body: some View {
        @Bindable var bindableEnv = env
        NavigationStack {
            ZStack(alignment: .bottom) {
                HomeDashboardBackground()

                ScrollView {
                    // A plain stack on purpose: the dashboard is a short, fixed list of
                    // sections. Lazy containers re-create off-screen views while paging, and
                    // re-creating a view that owns a live menu interaction is what leaves the
                    // filter icon trailing the swipe.
                    VStack(alignment: .leading, spacing: 22) {
                        ProjectsDashboardHeader(
                            projectCount: env.projects.count,
                            isSearching: isSearching,
                            onToggleSearch: toggleSearch
                        )

                        if isSearching {
                            ProjectSearchField(
                                query: $bindableEnv.searchQuery,
                                onClose: toggleSearch
                            )
                            .transition(.move(edge: .top).combined(with: .opacity))
                            .zIndex(1)
                        }

                        CreateProjectHeroBox(
                            isCompact: !env.projects.isEmpty,
                            onCreate: {
                                env.router.presentSheet(.createProject)
                            },
                            onBrowseTemplates: {
                                env.router.navigateToTab(.templates)
                            }
                        )

                        QuickStartSection(
                            onCreateAppStoreProject: {
                                createQuickStartProject(
                                    name: "App Store Project",
                                    platform: .appStore,
                                    preset: .iphone15Pro
                                )
                            },
                            onCreatePlayStoreProject: {
                                createQuickStartProject(
                                    name: "Play Store Project",
                                    platform: .googlePlay,
                                    preset: .androidPhone
                                )
                            }
                        )

                        recentProjectsSection
                    }
                    .padding(.horizontal, DesignTokens.Spacing.containerMargin)
                    .padding(.top, 8)
                    .padding(.bottom, projectListTabBarClearance)
                }
                .scrollIndicators(.hidden)
                .refreshable {
                    env.reloadProjects()
                }

                if let recentlyDeletedProject {
                    ProjectDeletionUndoToast(
                        projectName: recentlyDeletedProject.name,
                        onUndo: undoPendingDeletion
                    )
                    .padding(.horizontal, DesignTokens.Spacing.containerMargin)
                    .padding(.bottom, deletionToastTabBarClearance)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .alert(
                "Unable to Complete Action",
                isPresented: Binding(
                    get: { projectActionError != nil },
                    set: { if !$0 { projectActionError = nil } }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(projectActionError ?? "Please try again.")
            }
            .onDisappear {
                finalizePendingDeletion()
            }
        }
    }

    private var recentProjectsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            RecentProjectsHeader(
                projectCount: visibleProjects.count,
                selectedSort: $selectedSort,
                selectedFilter: $selectedFilter,
                showsSeeAll: env.projects.count > recentProjectsLimit
            )

            if env.isLoading {
                ProjectLoadingPlaceholder()
            } else if visibleProjects.isEmpty {
                EmptyProjectsView(
                    isSearching: !env.searchQuery.isEmpty || selectedFilter != .all,
                    onCreate: {
                        env.router.presentSheet(.createProject)
                    },
                    onBrowseTemplates: {
                        env.router.navigateToTab(.templates)
                    }
                )
            } else {
                // Deliberately eager: the home screen only ever shows `recentProjectsLimit`
                // rows, and a lazy stack destroys / re-creates a row (and the `Menu` it owns)
                // while the page is scrolling. Re-creating a view that owns an in-flight menu
                // interaction is what leaves that menu's icon trailing the swipe.
                VStack(spacing: 14) {
                    ForEach(Array(visibleProjects.prefix(recentProjectsLimit))) { project in
                        projectCard(project)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func projectCard(_ project: StoreProject) -> some View {
        ProjectRowCard(
            project: project,
            isPinned: pinnedProjectIDs.contains(project.id),
            onTap: {
                env.router.openEditor(for: project)
            },
            onInfo: {
                env.router.presentSheet(.projectDetails(project: project))
            },
            onExport: {
                env.router.presentSheet(.exportSettings(project: project))
            },
            onRename: { newName in
                guard env.renameProject(project, newName: newName) else {
                    projectActionError = "A project with that name already exists."
                    return
                }
            },
            onDuplicate: {
                env.duplicateProject(project)
            },
            onTogglePin: {
                togglePinned(project.id)
            },
            onDelete: {
                stageDeletion(of: project)
            }
        )
    }

    private func filteredProjects(_ projects: [StoreProject]) -> [StoreProject] {
        let query = env.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)

        return projects.filter { project in
            let matchesFilter = selectedFilter.matches(project.platform)
            guard matchesFilter else { return false }
            guard !query.isEmpty else { return true }

            return project.name.localizedCaseInsensitiveContains(query)
        }
    }

    private func createQuickStartProject(
        name: String,
        platform: TargetPlatform,
        preset: CanvasPreset
    ) {
        let availableName = env.availableProjectName(for: name)
        guard let project = env.createProject(
            name: availableName,
            platform: platform,
            preset: preset
        ) else {
            projectActionError = "Could not create “\(availableName)”. Please try again."
            return
        }

        env.router.openEditor(for: project)
    }

    private func toggleSearch() {
        withAnimation(.easeOut(duration: 0.2)) {
            isSearching.toggle()
            if !isSearching {
                env.searchQuery = ""
            }
        }
    }

    private func togglePinned(_ projectID: UUID) {
        var ids = pinnedProjectIDs
        if ids.contains(projectID) {
            ids.remove(projectID)
        } else {
            ids.insert(projectID)
        }
        pinnedProjectIDsRaw = ids.map(\.uuidString).sorted().joined(separator: ",")
    }

    private func stageDeletion(of project: StoreProject) {
        finalizePendingDeletion()
        withAnimation(.snappy) {
            recentlyDeletedProject = project
            env.stageProjectRemoval(project)
        }
        pendingDeletionTask = Task { @MainActor in
            do {
                try await Task.sleep(for: .seconds(4))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            env.deleteProject(project)
            withAnimation(.easeOut(duration: 0.2)) {
                recentlyDeletedProject = nil
            }
        }
    }

    private func undoPendingDeletion() {
        pendingDeletionTask?.cancel()
        pendingDeletionTask = nil
        guard let project = recentlyDeletedProject else { return }
        env.restoreStagedProject(project)
        withAnimation(.snappy) {
            recentlyDeletedProject = nil
        }
    }

    private func finalizePendingDeletion() {
        pendingDeletionTask?.cancel()
        pendingDeletionTask = nil
        guard let project = recentlyDeletedProject else { return }
        env.deleteProject(project)
        recentlyDeletedProject = nil
    }
}

// MARK: - Full Project Library

private struct AllRecentProjectsView: View {
    @Environment(\.appEnvironment) private var env
    @AppStorage("pinnedProjectIDs") private var pinnedProjectIDsRaw = ""
    @State private var searchText = ""
    @State private var selectedSort: HomeProjectSort = .recentlyEdited
    @State private var selectedFilter: HomeProjectFilter = .all
    @State private var actionError: String?

    private var pinnedProjectIDs: Set<UUID> {
        Set(
            pinnedProjectIDsRaw
                .split(separator: ",")
                .compactMap { UUID(uuidString: String($0)) }
        )
    }

    private var projects: [StoreProject] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = env.projects.filter { project in
            guard selectedFilter.matches(project.platform) else { return false }
            guard !query.isEmpty else { return true }
            return project.name.localizedCaseInsensitiveContains(query)
        }
        return sortedProjects(filtered, pinnedIDs: pinnedProjectIDs, sort: selectedSort)
    }

    var body: some View {
        ZStack {
            HomeDashboardBackground()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    RecentProjectsHeader(
                        projectCount: projects.count,
                        selectedSort: $selectedSort,
                        selectedFilter: $selectedFilter,
                        showsSeeAll: false
                    )

                    if projects.isEmpty {
                        EmptyProjectsView(
                            isSearching: !searchText.isEmpty || selectedFilter != .all,
                            onCreate: {
                                env.router.presentSheet(.createProject)
                            },
                            onBrowseTemplates: {
                                env.router.navigateToTab(.templates)
                            }
                        )
                    } else {
                        ForEach(projects) { project in
                            ProjectRowCard(
                                project: project,
                                isPinned: pinnedProjectIDs.contains(project.id),
                                onTap: {
                                    env.router.openEditor(for: project)
                                },
                                onInfo: {
                                    env.router.presentSheet(.projectDetails(project: project))
                                },
                                onExport: {
                                    env.router.presentSheet(.exportSettings(project: project))
                                },
                                onRename: { newName in
                                    if !env.renameProject(project, newName: newName) {
                                        actionError = "A project with that name already exists."
                                    }
                                },
                                onDuplicate: {
                                    env.duplicateProject(project)
                                },
                                onTogglePin: {
                                    togglePinned(project.id)
                                },
                                onDelete: {
                                    env.deleteProject(project)
                                }
                            )
                        }
                    }
                }
                .padding(.horizontal, DesignTokens.Spacing.containerMargin)
                .padding(.top, DesignTokens.Spacing.md)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("All Projects")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .searchable(
            text: $searchText,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Search by project name"
        )
        .alert(
            "Unable to Rename Project",
            isPresented: Binding(
                get: { actionError != nil },
                set: { if !$0 { actionError = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(actionError ?? "Please try another name.")
        }
        .accessibilityIdentifier("all-recent-projects-screen")
    }

    private func togglePinned(_ projectID: UUID) {
        var ids = pinnedProjectIDs
        if ids.contains(projectID) {
            ids.remove(projectID)
        } else {
            ids.insert(projectID)
        }
        pinnedProjectIDsRaw = ids.map(\.uuidString).sorted().joined(separator: ",")
    }
}

// MARK: - Dashboard Header and Search

private struct ProjectsDashboardHeader: View {
    let projectCount: Int
    let isSearching: Bool
    let onToggleSearch: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: DesignTokens.Spacing.md) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Projects")
                    .font(DesignTokens.Typography.displayLg)
                    .foregroundStyle(DesignTokens.Colors.onBackground)

                Text(projectCount == 1 ? "1 screenshot project" : "\(projectCount) screenshot projects")
                    .font(DesignTokens.Typography.labelMd)
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.82))
                    .contentTransition(.numericText())
            }

            Spacer(minLength: 8)

            Button(action: onToggleSearch) {
                Image(systemName: isSearching ? "xmark" : "magnifyingglass")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(
                        isSearching
                            ? DesignTokens.Colors.primary
                            : DesignTokens.Colors.onBackground
                    )
                    .frame(width: 54, height: 54)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .background {
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(
                        Circle()
                            .fill(DesignTokens.Colors.primaryContainer.opacity(isSearching ? 0.28 : 0.08))
                    )
            }
            .accessibilityLabel(isSearching ? "Close project search" : "Search projects")
        }
    }
}

private struct ProjectSearchField: View {
    @Binding var query: String
    let onClose: () -> Void

    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)

            TextField("Search by project name", text: $query)
                .foregroundStyle(DesignTokens.Colors.onBackground)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($isFocused)
                .submitLabel(.search)

            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 8)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 50)
        .homeLiquidGlass(
            tint: DesignTokens.Colors.surfaceContainerHigh.opacity(0.2),
            cornerRadius: DesignTokens.Radii.xl,
            interactive: true
        )
        .onAppear {
            isFocused = true
        }
    }
}

// MARK: - Primary Creation and Quick Start

private struct CreateProjectHeroBox: View {
    let isCompact: Bool
    let onCreate: () -> Void
    let onBrowseTemplates: () -> Void

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    DesignTokens.Colors.primaryContainer.opacity(0.34),
                    DesignTokens.Colors.surfaceContainerHigh.opacity(0.48),
                    DesignTokens.Colors.secondaryContainer.opacity(0.08)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(DesignTokens.Colors.primary.opacity(0.16))
                .frame(width: 150, height: 150)
                .blur(radius: 28)
                .offset(x: 125, y: -80)

            VStack(alignment: .leading, spacing: isCompact ? 14 : 18) {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: "rectangle.stack.badge.plus")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(DesignTokens.Colors.primary)
                        .frame(width: 48, height: 48)
                        .background(
                            DesignTokens.Colors.primaryContainer.opacity(0.25),
                            in: RoundedRectangle(cornerRadius: 15)
                        )

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Create a screenshot set")
                            .font(DesignTokens.Typography.headlineSm)
                            .foregroundStyle(DesignTokens.Colors.onBackground)

                        Text("Start blank or customize a market-ready template.")
                            .font(DesignTokens.Typography.labelMd)
                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                            .lineLimit(2)
                    }
                }

                HeroActionRow(
                    onCreate: onCreate,
                    onBrowseTemplates: onBrowseTemplates
                )
            }
            .padding(isCompact ? 16 : 20)
        }
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2))
        .homeLiquidGlass(
            tint: DesignTokens.Colors.primaryContainer.opacity(0.16),
            cornerRadius: DesignTokens.Radii.xl2
        )
        .accessibilityElement(children: .contain)
    }
}

private struct HeroActionRow: View {
    let onCreate: () -> Void
    let onBrowseTemplates: () -> Void

    var body: some View {
        Group {
            #if os(iOS)
            if #available(iOS 26.0, *) {
                GlassEffectContainer(spacing: 12) {
                    buttons
                }
            } else {
                buttons
            }
            #else
            buttons
            #endif
        }
    }

    private var buttons: some View {
        HStack(spacing: 10) {
            HomeHeroButton(
                title: "New Project",
                icon: "plus",
                isProminent: true,
                action: onCreate
            )

            HomeHeroButton(
                title: "Templates",
                icon: "square.grid.2x2",
                isProminent: false,
                action: onBrowseTemplates
            )
        }
    }
}

private struct HomeHeroButton: View {
    let title: String
    let icon: String
    let isProminent: Bool
    let action: () -> Void

    @ViewBuilder
    var body: some View {
        #if os(iOS)
        if #available(iOS 26.0, *) {
            if isProminent {
                button
                    .buttonStyle(.glassProminent)
                    .tint(DesignTokens.Colors.primaryAction)
                    .foregroundStyle(DesignTokens.Colors.onPrimaryAction)
            } else {
                button
                    .buttonStyle(.glass)
            }
        } else {
            fallbackButton
        }
        #else
        fallbackButton
        #endif
    }

    private var button: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(DesignTokens.Typography.labelMd)
                .frame(maxWidth: .infinity)
                .frame(height: 42)
        }
    }

    private var fallbackButton: some View {
        button
            .foregroundStyle(
                isProminent
                    ? DesignTokens.Colors.onPrimaryContainer
                    : DesignTokens.Colors.onBackground
            )
            .background(
                isProminent
                    ? DesignTokens.Colors.primaryContainer
                    : DesignTokens.Colors.surfaceContainerHighest.opacity(0.72),
                in: Capsule()
            )
            .buttonStyle(.plain)
    }
}

private struct QuickStartSection: View {
    let onCreateAppStoreProject: () -> Void
    let onCreatePlayStoreProject: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Quick Start", subtitle: "Skip setup and begin with a store preset")

            HStack(spacing: 12) {
                QuickStartTile(
                    title: "App Store Project",
                    subtitle: "iPhone screenshot set",
                    iconName: "apple.logo",
                    accent: DesignTokens.Colors.primary,
                    action: onCreateAppStoreProject
                )

                QuickStartTile(
                    title: "Play Store Project",
                    subtitle: "Android screenshot set",
                    iconName: "play.fill",
                    accent: DesignTokens.Colors.secondary,
                    action: onCreatePlayStoreProject
                )
            }
        }
    }
}

private struct QuickStartTile: View {
    let title: String
    let subtitle: String
    let iconName: String
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: iconName)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 38, height: 38)
                    .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(DesignTokens.Typography.labelMd)
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                        .lineLimit(2)

                    Text(subtitle)
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.76))
                        .lineLimit(2)
                }

                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .background(
                DesignTokens.Colors.surfaceContainerLow.opacity(0.9),
                in: RoundedRectangle(cornerRadius: DesignTokens.Radii.xl)
            )
            .overlay {
                RoundedRectangle(cornerRadius: DesignTokens.Radii.xl)
                    .strokeBorder(DesignTokens.Colors.specular(0.07), lineWidth: 1)
            }
        }
        .buttonStyle(HomePressButtonStyle())
        .accessibilityLabel("Create \(title)")
        .accessibilityHint(subtitle)
    }
}

// MARK: - Recent Project Controls

private struct RecentProjectsHeader: View {
    let projectCount: Int
    @Binding var selectedSort: HomeProjectSort
    @Binding var selectedFilter: HomeProjectFilter
    let showsSeeAll: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Recent Projects")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(DesignTokens.Colors.onBackground)

                Text(projectCount == 1 ? "1 project" : "\(projectCount) projects")
                    .font(DesignTokens.Typography.labelSm)
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.74))
                    .contentTransition(.numericText())
            }

            Spacer()

            Menu {
                Section("Filter") {
                    Picker("Marketplace", selection: $selectedFilter) {
                        ForEach(HomeProjectFilter.allCases) { filter in
                            Label(filter.title, systemImage: filter.iconName)
                                .tag(filter)
                        }
                    }
                }

                Section("Sort") {
                    Picker("Sort Projects", selection: $selectedSort) {
                        ForEach(HomeProjectSort.allCases) { sort in
                            Label(sort.title, systemImage: sort.iconName)
                                .tag(sort)
                        }
                    }
                }
            } label: {
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(
                        selectedFilter == .all
                            ? DesignTokens.Colors.onSurfaceVariant
                            : DesignTokens.Colors.primary
                    )
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // Non-interactive glass on purpose. `Glass.interactive()` makes the material react
            // to touch and pointer input in real time - the same responsive, fluid reaction the
            // `.glass` button style gives standard buttons. That reaction keeps tracking the
            // finger while it settles after the tap, so a swipe started in that window drags the
            // glass, and the icon sitting inside it, along with the gesture. A menu trigger needs
            // no touch-following feedback, so it uses the static variant.
            .homeLiquidGlass(
                tint: DesignTokens.Colors.surfaceContainerHigh.opacity(0.16),
                cornerRadius: 20,
                interactive: false
            )
            // Keeps the glass and its label out of implicit animations, so the reaction above
            // can never be replayed as the page scrolls.
            .transaction { $0.disablesAnimations = true }
            .accessibilityLabel("Filter and sort projects")

            if showsSeeAll {
                NavigationLink {
                    AllRecentProjectsView()
                } label: {
                    Text("See All")
                        .font(DesignTokens.Typography.labelMd)
                        .foregroundStyle(DesignTokens.Colors.primary)
                        .padding(.horizontal, 4)
                        .frame(height: 40)
                }
                .accessibilityLabel("View all recent projects")
                .accessibilityIdentifier("view-all-recent-projects")
            }
        }
    }
}

private enum HomeProjectSort: String, CaseIterable, Identifiable {
    case recentlyEdited
    case newest
    case name
    case mostPages

    var id: String { rawValue }

    var title: String {
        switch self {
        case .recentlyEdited: return "Recently Edited"
        case .newest: return "Recently Created"
        case .name: return "Project Name"
        case .mostPages: return "Most Pages"
        }
    }

    var iconName: String {
        switch self {
        case .recentlyEdited: return "clock.arrow.circlepath"
        case .newest: return "calendar.badge.plus"
        case .name: return "textformat"
        case .mostPages: return "rectangle.stack"
        }
    }
}

private enum HomeProjectFilter: String, CaseIterable, Identifiable {
    case all
    case appStore
    case playStore
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "All Projects"
        case .appStore: return "App Store"
        case .playStore: return "Play Store"
        case .custom: return "Custom"
        }
    }

    var iconName: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .appStore: return "apple.logo"
        case .playStore: return "play.fill"
        case .custom: return "slider.horizontal.3"
        }
    }

    func matches(_ platform: TargetPlatform) -> Bool {
        switch self {
        case .all: return true
        case .appStore: return platform == .appStore
        case .playStore: return platform == .googlePlay
        case .custom: return platform == .custom
        }
    }
}

private func sortedProjects(
    _ projects: [StoreProject],
    pinnedIDs: Set<UUID>,
    sort: HomeProjectSort
) -> [StoreProject] {
    projects.sorted { lhs, rhs in
        let lhsPinned = pinnedIDs.contains(lhs.id)
        let rhsPinned = pinnedIDs.contains(rhs.id)
        if lhsPinned != rhsPinned {
            return lhsPinned
        }

        switch sort {
        case .recentlyEdited:
            return lhs.updatedDate > rhs.updatedDate
        case .newest:
            return lhs.createdDate > rhs.createdDate
        case .name:
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        case .mostPages:
            if lhs.pages.count == rhs.pages.count {
                return lhs.updatedDate > rhs.updatedDate
            }
            return lhs.pages.count > rhs.pages.count
        }
    }
}

// MARK: - Project Card

private struct ProjectRowCard: View {
    let project: StoreProject
    let isPinned: Bool
    let onTap: () -> Void
    let onInfo: () -> Void
    let onExport: () -> Void
    let onRename: (String) -> Void
    let onDuplicate: () -> Void
    let onTogglePin: () -> Void
    let onDelete: () -> Void

    @State private var isConfirmingDelete = false
    @State private var isRenaming = false
    @State private var renameDraft = ""

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Button(action: onTap) {
                VStack(alignment: .leading, spacing: 0) {
                    // Long-press lives on the banner only. The card used to carry a
                    // `.contextMenu` *and* the ellipsis carried a `Menu`, which put two menu
                    // interactions on the same 44x44 region. Tapping the ellipsis then left the
                    // card's interaction in its highlighted state, and its un-highlight was still
                    // animating when the next swipe began - so the icon appeared to chase the
                    // swipe. One menu interaction per region removes that overlap.
                    ProjectThumbnailBanner(project: project, isPinned: isPinned)
                        .contextMenu {
                            projectActions
                        }

                    HStack(alignment: .center, spacing: 12) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(project.name)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(DesignTokens.Colors.onBackground)
                                .lineLimit(1)

                            Text(relativeEditedText)
                                .font(DesignTokens.Typography.labelSm)
                                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.75))

                            Text(projectMetadata)
                                .font(DesignTokens.Typography.labelSm)
                                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                                .lineLimit(1)
                        }

                        Spacer()

                        Color.clear
                            .frame(width: 44, height: 44)
                    }
                    .padding(.leading, 16)
                    .padding(.trailing, 10)
                    .padding(.vertical, 12)
                }
            }
            .buttonStyle(HomePressButtonStyle())
            .contentShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2))
            .accessibilityLabel("Open \(project.name)")
            .accessibilityHint("Edited \(relativeEditedText.lowercased())")
            .accessibilityIdentifier("project-card-\(project.id.uuidString)")

            Menu {
                projectActions
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    // Keeps the icon's own geometry out of implicit animations, so an animation
                    // still settling from an earlier interaction can't drag the icon behind the
                    // row while the page scrolls.
                    .transaction { $0.disablesAnimations = true }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("More options for \(project.name)")
            .accessibilityIdentifier("project-menu-\(project.id.uuidString)")
            .popover(
                isPresented: $isConfirmingDelete,
                attachmentAnchor: .rect(.bounds),
                arrowEdge: .trailing
            ) {
                DeleteProjectPopover(
                    projectName: project.name,
                    onDelete: {
                        isConfirmingDelete = false
                        onDelete()
                    }
                )
                .presentationCompactAdaptation(.popover)
            }
            .padding(.trailing, 8)
            .padding(.bottom, 10)
        }
        .background(
            DesignTokens.Colors.surfaceContainerLow.opacity(0.94),
            in: RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2)
        )
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2)
                .strokeBorder(DesignTokens.Colors.specular(0.07), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .shadow(
            color: DesignTokens.dynamicShadow(darkAlpha: 0.22, lightAlpha: 0.08),
            radius: 12,
            x: 0,
            y: 7
        )
        .alert("Rename Project", isPresented: $isRenaming) {
            TextField("Project name", text: $renameDraft)
                .textInputAutocapitalization(.words)

            Button("Cancel", role: .cancel) {}

            Button("Rename") {
                let cleaned = renameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !cleaned.isEmpty else { return }
                onRename(String(cleaned.prefix(80)))
            }
            .disabled(renameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        } message: {
            Text("Use a clear name you can recognize later.")
        }
    }

    @ViewBuilder
    private var projectActions: some View {
        Button(action: onTap) {
            Label("Open in Editor", systemImage: "slider.horizontal.3")
        }

        Button(action: onExport) {
            Label("Export", systemImage: "square.and.arrow.up")
        }

        Divider()

        Button {
            renameDraft = project.name
            isRenaming = true
        } label: {
            Label("Rename Project", systemImage: "pencil")
        }

        Button(action: onDuplicate) {
            Label("Duplicate", systemImage: "doc.on.doc")
        }

        Button(action: onTogglePin) {
            Label(
                isPinned ? "Unpin Project" : "Pin Project",
                systemImage: isPinned ? "pin.slash" : "pin"
            )
        }

        Button(action: onInfo) {
            Label("Project Details", systemImage: "info.circle")
        }

        Divider()

        Button(role: .destructive) {
            isConfirmingDelete = true
        } label: {
            Label("Delete Project", systemImage: "trash")
        }
    }

    private var projectMetadata: String {
        let pageText = project.pages.count == 1 ? "1 page" : "\(project.pages.count) pages"
        return "\(pageText)  ·  \(platformTitle)  ·  \(shortPresetName)"
    }

    private var platformTitle: String {
        switch project.platform {
        case .appStore: return "App Store"
        case .googlePlay: return "Play Store"
        case .custom: return "Custom"
        }
    }

    private var shortPresetName: String {
        project.preset.name.components(separatedBy: " (").first ?? project.preset.name
    }

    private var relativeEditedText: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        let text = formatter.localizedString(for: project.updatedDate, relativeTo: Date())
        return text == "now" ? "Edited just now" : "Edited \(text)"
    }
}

private struct ProjectThumbnailBanner: View {
    let project: StoreProject
    let isPinned: Bool

    var body: some View {
        ZStack {
            previewBackground

            LinearGradient(
                colors: [
                    DesignTokens.Colors.surfaceContainerLowest.opacity(0.18),
                    DesignTokens.Colors.surfaceContainerLowest.opacity(0.86)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: project.platform.iconName)
                            .font(.system(size: 11, weight: .bold))
                        Text(platformTitle)
                            .font(DesignTokens.Typography.labelSm)
                    }
                    .foregroundStyle(DesignTokens.Colors.onBackground)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 10)
                    .background(
                        DesignTokens.Colors.surfaceContainerHighest.opacity(0.7),
                        in: Capsule()
                    )

                    ProjectStatusBadge(project: project)

                    if isPinned {
                        Label("Pinned", systemImage: "pin.fill")
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundStyle(DesignTokens.Colors.primary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                ProjectPageStack(project: project)
                    .frame(width: 142, height: 138)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .frame(height: 158)
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: DesignTokens.Radii.xl2,
                topTrailingRadius: DesignTokens.Radii.xl2
            )
        )
    }

    @ViewBuilder
    private var previewBackground: some View {
        if let firstPage = project.pages.first {
            // Rendered small on purpose: this backdrop is blurred by 16pt and dropped to 62%
            // opacity, so a low-resolution bitmap is indistinguishable from a full-size one and
            // costs a fraction of the memory.
            PageThumbnailView(
                page: firstPage,
                preset: project.preset,
                size: backdropRenderSize
            )
                .scaleEffect(1.18)
                .blur(radius: 16)
                .opacity(0.62)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
        } else {
            LinearGradient(
                colors: [
                    DesignTokens.Colors.surfaceContainerHigh,
                    DesignTokens.Colors.surfaceContainerLowest
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    /// Size the blurred banner backdrop is rasterized at.
    ///
    /// Matches the banner's 158pt height and the preset's aspect ratio so the bitmap fills the
    /// card without distortion once `scaleEffect` overscans it.
    private var backdropRenderSize: CGSize {
        let height: CGFloat = 158
        let aspectRatio = max(0.01, project.preset.aspectRatio)
        return CGSize(width: height * aspectRatio, height: height)
    }

    private var platformTitle: String {
        project.platform == .googlePlay ? "Play Store" : project.platform == .custom ? "Custom" : "App Store"
    }
}

private struct ProjectPageStack: View {
    let project: StoreProject

    var body: some View {
        let pages = Array(project.pages.prefix(3))
        let previewSize = fittedPreviewSize(maxWidth: 78, maxHeight: 126)

        ZStack {
            if pages.isEmpty {
                EmptyProjectThumbnail(project: project)
                    .frame(width: previewSize.width, height: previewSize.height)
            } else {
                ForEach(Array(pages.enumerated()).reversed(), id: \.element.id) { index, page in
                    PageThumbnailView(
                        page: page,
                        preset: project.preset,
                        size: previewSize
                    )
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                        .overlay {
                            RoundedRectangle(cornerRadius: 11)
                                .strokeBorder(DesignTokens.Colors.specular(index == 0 ? 0.34 : 0.16), lineWidth: 1)
                        }
                        .shadow(
                            color: DesignTokens.dynamicShadow(darkAlpha: 0.36, lightAlpha: 0.12),
                            radius: 9,
                            x: 0,
                            y: 6
                        )
                        .rotationEffect(.degrees(Double(index) * -2.2))
                        .offset(x: CGFloat(index) * -18, y: CGFloat(index) * 4)
                        .zIndex(Double(pages.count - index))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
    }

    private func fittedPreviewSize(maxWidth: CGFloat, maxHeight: CGFloat) -> CGSize {
        let aspectRatio = max(0.01, project.preset.aspectRatio)
        let widthFromHeight = maxHeight * aspectRatio
        if widthFromHeight <= maxWidth {
            return CGSize(width: widthFromHeight, height: maxHeight)
        }
        return CGSize(width: maxWidth, height: maxWidth / aspectRatio)
    }
}

private struct ProjectStatusBadge: View {
    let project: StoreProject

    private var status: ProjectStatus {
        let screenshots = project.pages.flatMap(\.elements).filter {
            $0.elementType == .screenshot && $0.imageRelativePath != nil
        }
        let hasAnyContent = project.pages.contains { !$0.elements.isEmpty }

        if !screenshots.isEmpty {
            return .ready
        }
        return hasAnyContent ? .inProgress : .needsScreenshots
    }

    var body: some View {
        Label(status.title, systemImage: status.iconName)
            .font(DesignTokens.Typography.labelSm)
            .foregroundStyle(status.color)
            .padding(.vertical, 5)
            .padding(.horizontal, 9)
            .background(status.color.opacity(0.12), in: Capsule())
    }
}

private enum ProjectStatus {
    case ready
    case inProgress
    case needsScreenshots

    var title: String {
        switch self {
        case .ready: return "Ready to Export"
        case .inProgress: return "In Progress"
        case .needsScreenshots: return "Needs Screenshots"
        }
    }

    var iconName: String {
        switch self {
        case .ready: return "checkmark.circle.fill"
        case .inProgress: return "circle.dotted"
        case .needsScreenshots: return "photo.badge.plus"
        }
    }

    var color: Color {
        switch self {
        case .ready: return DesignTokens.Colors.success
        case .inProgress: return DesignTokens.Colors.secondary
        case .needsScreenshots: return DesignTokens.Colors.primary
        }
    }
}

private struct DeleteProjectPopover: View {
    let projectName: String
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Delete Project?")
                    .font(DesignTokens.Typography.headlineSm)
                    .foregroundStyle(DesignTokens.Colors.onBackground)

                Text("This removes the project and its saved exports.")
                    .font(DesignTokens.Typography.labelSm)
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()
                .overlay(DesignTokens.Colors.outlineVariant.opacity(0.6))
                .padding(.top, DesignTokens.Spacing.sm)

            Button(role: .destructive, action: onDelete) {
                Label("Delete Project", systemImage: "trash")
                    .font(DesignTokens.Typography.bodyMd)
                    .foregroundStyle(DesignTokens.Colors.error)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete \(projectName)")
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 4)
        .frame(width: 240)
    }
}

private struct EmptyProjectThumbnail: View {
    let project: StoreProject

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: project.platform.iconName)
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(DesignTokens.Colors.primary)

            Text("No preview")
                .font(DesignTokens.Typography.labelSm)
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
        }
        .padding(DesignTokens.Spacing.sm)
        .background(DesignTokens.Colors.surfaceContainerHigh)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.lg))
    }
}

// MARK: - Empty, Loading, and Feedback States

private struct EmptyProjectsView: View {
    let isSearching: Bool
    let onCreate: () -> Void
    let onBrowseTemplates: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(DesignTokens.Colors.surfaceContainerHighest.opacity(0.72))
                    .frame(width: 48, height: 72)
                    .rotationEffect(.degrees(-7))
                    .offset(x: -18, y: 4)

                RoundedRectangle(cornerRadius: 12)
                    .fill(DesignTokens.Colors.primaryContainer.opacity(0.42))
                    .frame(width: 48, height: 72)
                    .rotationEffect(.degrees(7))
                    .offset(x: 18, y: 4)

                Image(systemName: isSearching ? "magnifyingglass" : "rectangle.stack.badge.plus")
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(DesignTokens.Colors.primary)
            }
            .frame(height: 82)

            VStack(spacing: 5) {
                Text(isSearching ? "No matching projects" : "Your projects will appear here")
                    .font(DesignTokens.Typography.headlineSm)
                    .foregroundStyle(DesignTokens.Colors.onBackground)

                Text(
                    isSearching
                        ? "Try another name, page title, marketplace, or filter."
                        : "Create polished store screenshots and continue editing them anytime."
                )
                .font(DesignTokens.Typography.bodyMd)
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 310)
            }

            if !isSearching {
                HeroActionRow(
                    onCreate: onCreate,
                    onBrowseTemplates: onBrowseTemplates
                )
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(
            DesignTokens.Colors.surfaceContainerLow.opacity(0.8),
            in: RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2)
        )
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2)
                .strokeBorder(DesignTokens.Colors.specular(0.07), lineWidth: 1)
        }
    }
}

private struct ProjectLoadingPlaceholder: View {
    var body: some View {
        VStack(spacing: 12) {
            ForEach(0..<2, id: \.self) { _ in
                RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2)
                    .fill(DesignTokens.Colors.surfaceContainerLow)
                    .frame(height: 245)
                    .overlay {
                        ProgressView()
                            .tint(DesignTokens.Colors.primary)
                    }
                    .redacted(reason: .placeholder)
            }
        }
        .accessibilityLabel("Loading projects")
    }
}

private struct ProjectDeletionUndoToast: View {
    let projectName: String
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "trash")
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)

            Text("“\(projectName)” deleted")
                .font(DesignTokens.Typography.labelMd)
                .foregroundStyle(DesignTokens.Colors.onBackground)
                .lineLimit(1)

            Spacer()

            Button("Undo", action: onUndo)
                .font(DesignTokens.Typography.labelMd)
                .foregroundStyle(DesignTokens.Colors.primary)
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .homeLiquidGlass(
            tint: DesignTokens.Colors.surfaceContainerHigh.opacity(0.24),
            cornerRadius: DesignTokens.Radii.xl,
            interactive: true
        )
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Shared Home Styling

private struct SectionTitle: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(DesignTokens.Colors.onBackground)

            Text(subtitle)
                .font(DesignTokens.Typography.labelSm)
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.72))
        }
    }
}

private struct HomeDashboardBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    DesignTokens.Colors.surfaceContainerLowest,
                    DesignTokens.Colors.background
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            RadialGradient(
                colors: [
                    DesignTokens.Colors.primaryContainer.opacity(0.16),
                    Color.clear
                ],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 360
            )
        }
        .ignoresSafeArea()
    }
}

private struct HomePressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            // Scoped to `isPressed` on purpose. The `animation(_:body:)` form opens an
            // unscoped animation scope, which also animates the layout changes the enclosing
            // ScrollView produces on every frame. That makes the row - and the icons inside it -
            // drift behind the finger instead of tracking it one-to-one.
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

private struct HomeLiquidGlassModifier: ViewModifier {
    let tint: Color
    let cornerRadius: CGFloat
    let interactive: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 26.0, *) {
            content
                .lightModeGlassUnderlay(cornerRadius: cornerRadius)
                .glassEffect(
                    .regular.tint(tint).interactive(interactive),
                    in: .rect(cornerRadius: cornerRadius)
                )
        } else {
            content.glassSurface(.regular, cornerRadius: cornerRadius)
        }
        #else
        content.glassSurface(.regular, cornerRadius: cornerRadius)
        #endif
    }
}

private extension View {
    func homeLiquidGlass(
        tint: Color,
        cornerRadius: CGFloat,
        interactive: Bool = false
    ) -> some View {
        modifier(
            HomeLiquidGlassModifier(
                tint: tint,
                cornerRadius: cornerRadius,
                interactive: interactive
            )
        )
    }
}
