import SwiftUI

// MARK: - Project Details View

/// Project metadata and actions matching the supplied Liquid Studio design.
public struct ProjectDetailsView: View {
    @Environment(\.appEnvironment) private var env

    public let project: StoreProject

    @State private var isRenaming = false
    @State private var renameText = ""
    @State private var showDeleteConfirmation = false
    @State private var showPlatformPicker = false
    @State private var showExport = false
    @State private var storageBytes: Int64 = 0
    @State private var duplicatedProjectName: String?

    public init(project: StoreProject) {
        self.project = project
        _renameText = State(initialValue: project.name)
    }

    private var currentProject: StoreProject {
        env.projects.first(where: { $0.id == project.id }) ?? project
    }

    private var createdDate: String {
        currentProject.createdDate.formatted(
            .dateTime.month(.abbreviated).day().year()
        )
    }

    private var lastEditedDate: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(
            for: currentProject.updatedDate,
            relativeTo: Date()
        )
    }

    private var compactPresetName: String {
        switch currentProject.preset.id {
        case "iphone_6_9": return "iPhone 6.9″"
        case "iphone_6_7": return "iPhone 6.7″"
        case "iphone_6_5": return "iPhone 6.5″"
        case "iphone_6_3": return "iPhone 6.3″"
        case "iphone_6_1": return "iPhone 6.1″"
        case "iphone_5_5": return "iPhone 5.5″"
        case "ipad_pro_13": return "iPad Pro 13″"
        case "ipad_pro_12_9": return "iPad Pro 12.9″"
        case "ipad_pro_11": return "iPad Pro 11″"
        case "mac_app_store": return "Mac 16:10"
        case "apple_watch_ultra": return "Watch Ultra"
        case "android_phone": return "Android Phone"
        case "android_tablet_10": return "Android Tablet"
        default: return currentProject.preset.name
        }
    }

    private var formattedStorage: String {
        guard storageBytes > 0 else { return "0 KB used" }

        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        formatter.includesUnit = true
        formatter.isAdaptive = true
        return "\(formatter.string(fromByteCount: storageBytes)) used"
    }

    private var storageProgress: Double {
        let hundredMegabytes = 100.0 * 1_024.0 * 1_024.0
        guard storageBytes > 0 else { return 0 }
        return min(max(Double(storageBytes) / hundredMegabytes, 0.025), 1)
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                DesignTokens.Colors.background
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: DesignTokens.Spacing.md) {
                        ProjectHeroCard(project: currentProject) {
                            openEditor()
                        }

                        LazyVGrid(
                            columns: [
                                GridItem(.flexible(), spacing: DesignTokens.Spacing.sm),
                                GridItem(.flexible(), spacing: DesignTokens.Spacing.sm)
                            ],
                            spacing: DesignTokens.Spacing.sm
                        ) {
                            ProjectMetadataCard(
                                iconName: "iphone",
                                label: "Canvas Size",
                                value: compactPresetName
                            )

                            ProjectMetadataCard(
                                iconName: "square.on.square",
                                label: "Pages",
                                value: "\(currentProject.pages.count)"
                            )

                            ProjectMetadataCard(
                                iconName: "calendar",
                                label: "Created",
                                value: createdDate
                            )

                            ProjectMetadataCard(
                                iconName: "clock.arrow.circlepath",
                                label: "Last Edited",
                                value: lastEditedDate
                            )
                        }

                        StorageUsageCard(
                            label: formattedStorage,
                            progress: storageProgress
                        )

                        VStack(spacing: 0) {
                            ProjectActionRow(
                                label: "Rename Project",
                                iconName: "doc.badge.ellipsis"
                            ) {
                                renameText = currentProject.name
                                isRenaming = true
                            }

                            ProjectActionDivider()

                            ProjectActionRow(
                                label: "Duplicate",
                                iconName: "square.on.square"
                            ) {
                                let duplicate = env.duplicateProject(currentProject)
                                duplicatedProjectName = duplicate.name
                            }

                            ProjectActionDivider()

                            ProjectActionRow(
                                label: "Change Platform",
                                iconName: "rectangle.on.rectangle"
                            ) {
                                showPlatformPicker = true
                            }

                            ProjectActionDivider()

                            ProjectActionRow(
                                label: "Delete Project",
                                iconName: "trash",
                                role: .destructive,
                                showsChevron: false
                            ) {
                                showDeleteConfirmation = true
                            }
                        }
                        .glassSurface(.regular, cornerRadius: DesignTokens.Radii.xl)
                    }
                    .padding(.horizontal, DesignTokens.Spacing.gutter)
                    .padding(.top, DesignTokens.Spacing.md)
                    .padding(.bottom, DesignTokens.Spacing.xl)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("Project Details")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        env.router.dismissSheet()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .frame(width: 32, height: 32)
                    }
                    .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    .accessibilityLabel("Back")
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Export") {
                        showExport = true
                    }
                    .font(DesignTokens.Typography.labelMd)
                    .foregroundColor(DesignTokens.Colors.primary)
                    .padding(.horizontal, 4)
                }
            }
            .task(id: currentProject.id) {
                storageBytes = env.projectFileStore.calculateProjectSize(
                    for: currentProject.id
                )
            }
            .sheet(isPresented: $showExport) {
                ExportSettingsView(project: currentProject)
            }
            .alert("Rename Project", isPresented: $isRenaming) {
                TextField("Project Name", text: $renameText)
                Button("Cancel", role: .cancel) {}
                Button("Save") {
                    let trimmed = renameText.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    )
                    if !trimmed.isEmpty {
                        _ = env.renameProject(
                            currentProject,
                            newName: trimmed
                        )
                    }
                }
            }
            .alert(
                "Project Duplicated",
                isPresented: Binding(
                    get: { duplicatedProjectName != nil },
                    set: { isPresented in
                        if !isPresented {
                            duplicatedProjectName = nil
                        }
                    }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Created “\(duplicatedProjectName ?? "")”.")
            }
            .confirmationDialog(
                "Change Platform",
                isPresented: $showPlatformPicker,
                titleVisibility: .visible
            ) {
                Button("Apple App Store") {
                    changePlatform(to: .appStore)
                }
                Button("Google Play") {
                    changePlatform(to: .googlePlay)
                }
                Button("Custom Marketplace") {
                    changePlatform(to: .custom)
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Choose the new target. The canvas preset updates to a compatible size.")
            }
            .confirmationDialog(
                "Delete Project",
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete “\(currentProject.name)”", role: .destructive) {
                    env.deleteProject(currentProject)
                    env.router.dismissSheet()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(
                    "This permanently removes all screenshots and pages in this project."
                )
            }
        }
    }

    private func openEditor() {
        env.router.dismissSheet()
        env.router.openEditor(for: currentProject)
    }

    private func changePlatform(to platform: TargetPlatform) {
        var updatedProject = currentProject
        updatedProject.platform = platform

        switch platform {
        case .appStore:
            updatedProject.preset = .iphone15Pro
        case .googlePlay:
            updatedProject.preset = .androidPhone
        case .custom:
            updatedProject.preset = CanvasPreset(
                id: "custom_\(currentProject.preset.pixelWidth)x\(currentProject.preset.pixelHeight)",
                name: "Custom \(currentProject.preset.pixelWidth) × \(currentProject.preset.pixelHeight)",
                platform: .custom,
                pixelWidth: currentProject.preset.pixelWidth,
                pixelHeight: currentProject.preset.pixelHeight,
                descriptionText: "Custom marketplace dimensions"
            )
        }

        updatedProject.updatedDate = Date()
        env.updateProject(updatedProject)
    }
}

// MARK: - Hero

private struct ProjectHeroCard: View {
    let project: StoreProject
    let editAction: () -> Void

    private var platformLabel: String {
        switch project.platform {
        case .appStore: return "iOS"
        case .googlePlay: return "ANDROID"
        case .custom: return "CUSTOM"
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            heroArtwork

            LinearGradient(
                colors: [
                    Color.clear,
                    DesignTokens.Colors.surfaceContainerLowest.opacity(0.97)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            HStack(alignment: .bottom, spacing: DesignTokens.Spacing.md) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(project.name)
                        .font(DesignTokens.Typography.headlineMd)
                        .fontWeight(.bold)
                        .foregroundColor(DesignTokens.Colors.onBackground)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    HStack(spacing: DesignTokens.Spacing.sm) {
                        Text(platformLabel)
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundColor(DesignTokens.Colors.secondaryContainer)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                DesignTokens.Colors.secondaryContainer.opacity(0.14)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 5))
                            .overlay {
                                RoundedRectangle(cornerRadius: 5)
                                    .strokeBorder(
                                        DesignTokens.Colors.secondaryContainer.opacity(0.3),
                                        lineWidth: 1
                                    )
                            }

                        Text("\(project.preset.pixelWidth) × \(project.preset.pixelHeight)")
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    }
                }

                Spacer(minLength: 4)

                Button(action: editAction) {
                    Image(systemName: "pencil")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(DesignTokens.Colors.surfaceContainerLowest)
                        .frame(width: 44, height: 44)
                        .background(DesignTokens.Colors.primary)
                        .clipShape(Circle())
                        .appShadow(DesignTokens.Shadows.primaryGlow)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open \(project.name) in editor")
            }
            .padding(DesignTokens.Spacing.md)
        }
        .frame(height: 194)
        .background(DesignTokens.Colors.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl))
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.Radii.xl)
                .strokeBorder(DesignTokens.Colors.specular(0.1), lineWidth: 1)
        }
    }

    @ViewBuilder
    private var heroArtwork: some View {
        if let firstPage = project.pages.sorted(
            by: { $0.orderIndex < $1.orderIndex }
        ).first {
            ZStack {
                ExportCanvasView(page: firstPage, preset: project.preset)
                    .scaleEffect(1.08)
                    .blur(radius: 12)
                    .opacity(0.64)

                preview(page: firstPage)
                    .rotationEffect(.degrees(-6))
                    .offset(y: -18)
            }
        } else {
            LinearGradient(
                colors: [
                    DesignTokens.Colors.primaryContainer.opacity(0.5),
                    DesignTokens.Colors.surfaceContainerLowest,
                    DesignTokens.Colors.secondaryContainer.opacity(0.18)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .overlay {
                Image(systemName: project.platform.iconName)
                    .font(.system(size: 54, weight: .light))
                    .foregroundColor(DesignTokens.Colors.primary.opacity(0.72))
                    .offset(y: -16)
            }
        }
    }

    private func preview(page: ScreenshotPage) -> some View {
        let aspectRatio = max(0.01, project.preset.aspectRatio)
        let height: CGFloat = 150
        let width = min(170, height * aspectRatio)

        return PageThumbnailView(
            page: page,
            preset: project.preset,
            size: CGSize(width: width, height: height)
        )
            .clipShape(RoundedRectangle(cornerRadius: 13))
            .overlay {
                RoundedRectangle(cornerRadius: 13)
                    .strokeBorder(DesignTokens.Colors.specular(0.28), lineWidth: 1)
            }
            .shadow(
                color: DesignTokens.dynamicShadow(darkAlpha: 0.5, lightAlpha: 0.15),
                radius: 14,
                x: 0,
                y: 8
            )
    }
}

// MARK: - Metadata

private struct ProjectMetadataCard: View {
    let iconName: String
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: iconName)
                .font(.system(size: 17, weight: .medium))
                .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                .frame(height: 20)

            Text(label)
                .font(DesignTokens.Typography.labelSm)
                .foregroundColor(DesignTokens.Colors.onSurfaceVariant)

            Text(value)
                .font(DesignTokens.Typography.labelMd)
                .foregroundColor(DesignTokens.Colors.onBackground)
                .lineLimit(1)
                .minimumScaleFactor(0.76)
        }
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
        .padding(DesignTokens.Spacing.sm)
        .glassSurface(.regular, cornerRadius: DesignTokens.Radii.md)
    }
}

private struct StorageUsageCard: View {
    let label: String
    let progress: Double

    var body: some View {
        VStack(spacing: DesignTokens.Spacing.sm) {
            HStack(spacing: DesignTokens.Spacing.sm) {
                Image(systemName: "icloud")
                    .font(.system(size: 17, weight: .medium))

                Text("Storage")
                    .font(DesignTokens.Typography.labelMd)

                Spacer()

                Text(label)
                    .font(DesignTokens.Typography.labelSm)
                    .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
            }
            .foregroundColor(DesignTokens.Colors.onBackground)

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(DesignTokens.Colors.surfaceContainerHighest)

                    Capsule()
                        .fill(DesignTokens.Colors.primary)
                        .frame(
                            width: geometry.size.width * progress
                        )
                        .shadow(
                            color: DesignTokens.Colors.primary.opacity(0.4),
                            radius: 5
                        )
                }
            }
            .frame(height: 6)
        }
        .padding(DesignTokens.Spacing.md)
        .glassSurface(.regular, cornerRadius: DesignTokens.Radii.md)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Storage, \(label)")
    }
}

// MARK: - Actions

private struct ProjectActionDivider: View {
    var body: some View {
        Rectangle()
            .fill(DesignTokens.Colors.specular(0.1))
            .frame(height: 1)
    }
}

private struct ProjectActionRow: View {
    let label: String
    let iconName: String
    var role: ButtonRole?
    var showsChevron = true
    let action: () -> Void

    private var color: Color {
        role == .destructive
            ? DesignTokens.Colors.error
            : DesignTokens.Colors.onBackground
    }

    var body: some View {
        Button(role: role, action: action) {
            HStack(spacing: DesignTokens.Spacing.gutter) {
                Image(systemName: iconName)
                    .font(.system(size: 19, weight: .medium))
                    .foregroundColor(
                        role == .destructive
                            ? DesignTokens.Colors.error
                            : DesignTokens.Colors.onSurfaceVariant
                    )
                    .frame(width: 24)

                Text(label)
                    .font(DesignTokens.Typography.bodyLg)
                    .foregroundColor(color)

                Spacer()

                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                }
            }
            .padding(DesignTokens.Spacing.md)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
