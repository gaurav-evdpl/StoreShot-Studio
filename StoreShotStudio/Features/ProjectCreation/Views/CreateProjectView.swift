import SwiftUI

// MARK: - Create Project View

/// Create New Project view matching Stitch export 12_create_new_project.html
public struct CreateProjectView: View {
    @Environment(\.appEnvironment) private var env
    
    @State private var projectName = ""
    @State private var hasPreparedProjectName = false
    @State private var selectedPlatform: TargetPlatform = .appStore
    @State private var selectedPreset: CanvasPreset = .iphone15Pro
    @State private var isCustomPreset = false
    @State private var customWidthString = "1290"
    @State private var customHeightString = "2796"

    private let defaultProjectName = "My App Screenshots"
    
    public init() {}

    private var cleanedProjectName: String {
        env.cleanedProjectName(projectName)
    }

    private var projectNameError: String? {
        guard !cleanedProjectName.isEmpty else { return nil }
        if env.projectNameExists(cleanedProjectName) {
            return "A project with this name already exists."
        }
        return nil
    }
    
    private var isValid: Bool {
        if cleanedProjectName.isEmpty || projectNameError != nil { return false }
        if isCustomPreset {
            guard let w = Int(customWidthString), let h = Int(customHeightString), w > 0, h > 0 else {
                return false
            }
        }
        return true
    }
    
    private var effectivePreset: CanvasPreset {
        if isCustomPreset {
            let w = Int(customWidthString) ?? 1290
            let h = Int(customHeightString) ?? 2796
            return CanvasPreset(
                id: "custom_\(w)x\(h)",
                name: "Custom (\(w)x\(h))",
                platform: selectedPlatform,
                pixelWidth: w,
                pixelHeight: h,
                descriptionText: "Custom user dimension"
            )
        }
        return selectedPreset
    }
    
    public var body: some View {
        NavigationStack {
            ZStack {
                DesignTokens.Colors.background
                    .ignoresSafeArea()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: DesignTokens.Spacing.lg) {
                        // Project Name Field
                        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                            Text("Project Name")
                                .font(DesignTokens.Typography.labelMd)
                                .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                            
                            TextField("Enter project name...", text: $projectName)
                                .font(DesignTokens.Typography.bodyLg)
                                .foregroundColor(DesignTokens.Colors.onBackground)
                                .padding(DesignTokens.Spacing.md)
                                .glassSurface(.input, cornerRadius: DesignTokens.Radii.lg)

                            if let projectNameError {
                                Label(projectNameError, systemImage: "exclamationmark.circle.fill")
                                    .font(DesignTokens.Typography.labelSm)
                                    .foregroundColor(DesignTokens.Colors.error)
                                    .transition(.opacity)
                            }
                        }
                        
                        // Target Platform Section
                        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                            Text("Target Platform")
                                .font(DesignTokens.Typography.headlineSm)
                                .foregroundColor(DesignTokens.Colors.onBackground)
                            
                            VStack(spacing: DesignTokens.Spacing.sm) {
                                PlatformOptionCard(
                                    title: "Apple App Store",
                                    subtitle: "Standard iOS aspect ratios and corner radii presets.",
                                    iconName: "apple.logo",
                                    isSelected: selectedPlatform == .appStore
                                ) {
                                    withAnimation {
                                        selectedPlatform = .appStore
                                        selectedPreset = .iphone15Pro
                                    }
                                }
                                
                                PlatformOptionCard(
                                    title: "Google Play",
                                    subtitle: "Android device presets and flexible layout options.",
                                    iconName: "play.fill",
                                    isSelected: selectedPlatform == .googlePlay
                                ) {
                                    withAnimation {
                                        selectedPlatform = .googlePlay
                                        selectedPreset = .androidPhone
                                    }
                                }
                            }
                        }
                        
                        // Canvas Preset Section
                        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                            Text("Canvas Preset")
                                .font(DesignTokens.Typography.headlineSm)
                                .foregroundColor(DesignTokens.Colors.onBackground)
                            
                            VStack(spacing: DesignTokens.Spacing.sm) {
                                ForEach(CanvasPreset.allPresets.filter { $0.platform == selectedPlatform || selectedPlatform == .custom }) { preset in
                                    PresetOptionCard(
                                        preset: preset,
                                        isSelected: !isCustomPreset && selectedPreset.id == preset.id
                                    ) {
                                        withAnimation {
                                            isCustomPreset = false
                                            selectedPreset = preset
                                        }
                                    }
                                }
                                
                                // Custom Size Card
                                Button {
                                    withAnimation {
                                        isCustomPreset = true
                                    }
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("Custom Dimensions")
                                                .font(DesignTokens.Typography.labelMd)
                                                .foregroundColor(DesignTokens.Colors.onBackground)
                                            Text("Specify pixel width and height manually")
                                                .font(DesignTokens.Typography.labelSm)
                                                .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                                        }
                                        Spacer()
                                        Image(systemName: isCustomPreset ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(isCustomPreset ? DesignTokens.Colors.primary : DesignTokens.Colors.onSurfaceVariant)
                                    }
                                    .padding(DesignTokens.Spacing.md)
                                    .glassSurface(isCustomPreset ? .prominent : .regular, cornerRadius: DesignTokens.Radii.lg)
                                }
                                .buttonStyle(.plain)
                                
                                if isCustomPreset {
                                    HStack(spacing: DesignTokens.Spacing.md) {
                                        VStack(alignment: .leading) {
                                            Text("Width (px)")
                                                .font(DesignTokens.Typography.labelSm)
                                                .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                                            TextField("1290", text: $customWidthString)
                                                .padding(DesignTokens.Spacing.sm)
                                                .glassSurface(.input, cornerRadius: DesignTokens.Radii.md)
                                        }
                                        
                                        VStack(alignment: .leading) {
                                            Text("Height (px)")
                                                .font(DesignTokens.Typography.labelSm)
                                                .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                                            TextField("2796", text: $customHeightString)
                                                .padding(DesignTokens.Spacing.sm)
                                                .glassSurface(.input, cornerRadius: DesignTokens.Radii.md)
                                        }
                                    }
                                    .transition(.move(edge: .top).combined(with: .opacity))
                                }
                            }
                        }
                    }
                    .padding(.horizontal, DesignTokens.Spacing.lg)
                    .padding(.top, DesignTokens.Spacing.md)
                    .padding(.bottom, DesignTokens.Spacing.xl)
                }
            }
            .navigationTitle("New Project")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        env.router.dismissSheet()
                    }
                    .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create Project") {
                        guard let project = env.createProject(
                            name: cleanedProjectName,
                            platform: selectedPlatform,
                            preset: effectivePreset
                        ) else {
                            return
                        }
                        env.router.dismissSheet()
                        env.router.openEditor(for: project)
                    }
                    .font(DesignTokens.Typography.labelMd)
                    .foregroundColor(isValid ? DesignTokens.Colors.primary : DesignTokens.Colors.onSurfaceVariant.opacity(0.5))
                    .disabled(!isValid)
                }
            }
            .onAppear {
                guard !hasPreparedProjectName else { return }
                projectName = env.availableProjectName(for: defaultProjectName)
                hasPreparedProjectName = true
            }
        }
    }
}

// MARK: - Platform Option Card

private struct PlatformOptionCard: View {
    let title: String
    let subtitle: String
    let iconName: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: DesignTokens.Spacing.md) {
                Image(systemName: iconName)
                    .font(.system(size: 24))
                    .foregroundColor(isSelected ? DesignTokens.Colors.primary : DesignTokens.Colors.onSurfaceVariant)
                    .frame(width: 32)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(DesignTokens.Typography.bodyLg)
                        .foregroundColor(DesignTokens.Colors.onBackground)
                    
                    Text(subtitle)
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                }
                
                Spacer()
                
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundColor(isSelected ? DesignTokens.Colors.primary : DesignTokens.Colors.onSurfaceVariant)
            }
            .padding(DesignTokens.Spacing.md)
            .glassSurface(isSelected ? .prominent : .regular, cornerRadius: DesignTokens.Radii.xl)
            .overlay(
                Group {
                    if isSelected {
                        RoundedRectangle(cornerRadius: DesignTokens.Radii.xl)
                            .strokeBorder(DesignTokens.Colors.primary, lineWidth: 1.5)
                    }
                }
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preset Option Card

private struct PresetOptionCard: View {
    let preset: CanvasPreset
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(preset.name)
                        .font(DesignTokens.Typography.labelMd)
                        .foregroundColor(DesignTokens.Colors.onBackground)
                    
                    Text(preset.descriptionText)
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                }
                
                Spacer()
                
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundColor(isSelected ? DesignTokens.Colors.primary : DesignTokens.Colors.onSurfaceVariant)
            }
            .padding(DesignTokens.Spacing.md)
            .glassSurface(isSelected ? .prominent : .regular, cornerRadius: DesignTokens.Radii.lg)
        }
        .buttonStyle(.plain)
    }
}
