import SwiftUI

enum AppPreferenceKeys {
    static let enableSnapping = "enableSnapping"
    static let enableAlignmentGuides = "enableAlignmentGuides"
    static let enableHaptics = "enableHaptics"
    static let defaultExportFormat = "defaultExportFormat"
    static let appearancePreference = "appearancePreference"
}

// MARK: - Appearance Preference

/// The user's chosen interface appearance.
///
/// The app previously forced `.dark` at the scene root. This lets the person pick, while
/// `.system` remains available for people who switch appearance on a schedule.
enum AppearancePreference: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var iconName: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max.fill"
        case .dark: "moon.fill"
        }
    }

    /// The scheme to force, or `nil` to follow the device setting.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

// MARK: - Settings View

public struct SettingsView: View {
    @AppStorage(AppPreferenceKeys.enableSnapping) private var enableSnapping = true
    @AppStorage(AppPreferenceKeys.enableAlignmentGuides) private var enableAlignmentGuides = true
    @AppStorage(AppPreferenceKeys.defaultExportFormat) private var defaultExportFormat = "PNG"
    @AppStorage(AppPreferenceKeys.enableHaptics) private var enableHaptics = true
    @AppStorage(AppPreferenceKeys.appearancePreference) private var appearanceRaw = AppearancePreference.dark.rawValue

    @State private var storageUsageBytes: Int64 = 0
    @State private var isCalculatingStorage = false
    @State private var themePickerAnchor = ThemeRevealAnchor()
    @State private var resetButtonAnchor = ThemeRevealAnchor()

    public init() {}

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? "1.0"
    }

    private var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
            ?? "1"
    }

    private var storageUsageDescription: String {
        ByteCountFormatter.string(
            fromByteCount: storageUsageBytes,
            countStyle: .file
        )
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                SettingsDashboardBackground()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        SettingsDashboardHeader()

                        SettingsAppHero()

                        SettingsSectionHeader(
                            title: "Appearance",
                            subtitle: "How StoreShot Studio looks on this device"
                        )

                        AppearancePreferenceCard(
                            selection: AppearancePreference(rawValue: appearanceRaw) ?? .dark,
                            pickerAnchor: themePickerAnchor,
                            onSelect: selectAppearance
                        )

                        SettingsSectionHeader(
                            title: "Editor Workspace",
                            subtitle: "Precision and interaction preferences"
                        )

                        SettingsSurfaceCard {
                            SettingsToggleRow(
                                icon: "scope",
                                title: "Canvas Snapping",
                                subtitle: "Snap elements to the canvas and nearby objects",
                                isOn: $enableSnapping
                            )

                            SettingsDivider()

                            SettingsToggleRow(
                                icon: "ruler",
                                title: "Alignment Guides",
                                subtitle: "Show guide lines while moving elements",
                                isOn: $enableAlignmentGuides
                            )

                            SettingsDivider()

                            SettingsToggleRow(
                                icon: "hand.tap",
                                title: "Haptic Feedback",
                                subtitle: "Feel a light tap when an element snaps",
                                isOn: $enableHaptics
                            )
                        }

                        SettingsSectionHeader(
                            title: "Export Defaults",
                            subtitle: "Applied when a new export begins"
                        )

                        ExportPreferenceCard(defaultExportFormat: $defaultExportFormat)

                        SettingsSectionHeader(
                            title: "Storage & App",
                            subtitle: "Local project data and app information"
                        )

                        StorageInformationCard(
                            storageUsage: storageUsageDescription,
                            isCalculatingStorage: isCalculatingStorage,
                            version: appVersion,
                            buildNumber: buildNumber,
                            onRefresh: {
                                Task {
                                    await refreshStorageUsage()
                                }
                            }
                        )

                        ResetPreferencesButton(onReset: resetPreferences)
                            .themeRevealAnchor(resetButtonAnchor)
                    }
                    .padding(.horizontal, DesignTokens.Spacing.containerMargin)
                    .padding(.top, 8)
                    .padding(.bottom, 84)
                }
                .scrollIndicators(.hidden)
            }
            .toolbar(.hidden, for: .navigationBar)
            .task {
                await refreshStorageUsage()
            }
        }
    }

    private func resetPreferences() {
        enableSnapping = true
        enableAlignmentGuides = true
        enableHaptics = true
        defaultExportFormat = "PNG"
        changeAppearance(
            to: .dark,
            in: resetButtonAnchor.window,
            origin: resetButtonAnchor.origin()
        )
    }

    /// Reveals the new theme from the segment that was tapped.
    private func selectAppearance(_ preference: AppearancePreference) {
        let options = AppearancePreference.allCases
        changeAppearance(
            to: preference,
            in: themePickerAnchor.window,
            origin: themePickerAnchor.origin(
                segment: options.firstIndex(of: preference) ?? 0,
                of: options.count
            )
        )
    }

    private func changeAppearance(
        to preference: AppearancePreference,
        in window: UIWindow?,
        origin: CGPoint?
    ) {
        ThemeRevealTransition.shared.perform(
            from: AppearancePreference(rawValue: appearanceRaw) ?? .dark,
            to: preference,
            in: window,
            origin: origin
        ) {
            appearanceRaw = preference.rawValue
        }
    }

    @MainActor
    private func refreshStorageUsage() async {
        guard !isCalculatingStorage else { return }
        isCalculatingStorage = true
        storageUsageBytes = await Task.detached(priority: .utility) {
            ProjectFileStore().calculateTotalStorageSize()
        }.value
        isCalculatingStorage = false
    }
}

// MARK: - Header and App Summary

private struct SettingsDashboardHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Settings")
                .font(DesignTokens.Typography.displayLg)
                .foregroundStyle(DesignTokens.Colors.onBackground)

            Text("Personalize your creative workspace")
                .font(DesignTokens.Typography.bodyMd)
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.78))
        }
    }
}

private struct SettingsAppHero: View {
    var body: some View {
        HStack(spacing: 16) {
            Image("SplashIcon")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 64, height: 64)
                .clipShape(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(DesignTokens.Colors.specular(0.12), lineWidth: 1)
                }
                .appShadow(DesignTokens.Shadows.cardShadow)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {
                Text("StoreShot Studio")
                    .font(DesignTokens.Typography.headlineSm)
                    .foregroundStyle(DesignTokens.Colors.onBackground)

                Text("Professional store screenshots, built locally.")
                    .font(DesignTokens.Typography.bodyMd)
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    .lineLimit(2)

            }

            Spacer(minLength: 0)
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: [
                    DesignTokens.Colors.primaryContainer.opacity(0.24),
                    DesignTokens.Colors.surfaceContainerHigh.opacity(0.84)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2))
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2)
                .strokeBorder(
                    DesignTokens.Colors.primary.opacity(0.28),
                    lineWidth: 1
                )
        }
    }
}

// MARK: - Settings Sections

private struct SettingsSectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(DesignTokens.Typography.headlineSm)
                .foregroundStyle(DesignTokens.Colors.onBackground)

            Text(subtitle)
                .font(DesignTokens.Typography.labelMd)
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.72))
        }
    }
}

private struct SettingsSurfaceCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .padding(.horizontal, 16)
        .background(DesignTokens.Colors.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl))
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.Radii.xl)
                .strokeBorder(
                    DesignTokens.Colors.outlineVariant.opacity(0.56),
                    lineWidth: 0.8
                )
        }
    }
}

private struct SettingsToggleRow: View {
    let icon: String
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 13) {
            SettingsIconWell(systemName: icon)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(DesignTokens.Colors.onBackground)

                Text(subtitle)
                    .font(DesignTokens.Typography.labelSm)
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.74))
                    .lineLimit(2)
            }

            Spacer(minLength: 10)

            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(DesignTokens.Colors.primaryAction)
        }
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }
}

private struct AppearancePreferenceCard: View {
    let selection: AppearancePreference
    let pickerAnchor: ThemeRevealAnchor
    let onSelect: @MainActor (AppearancePreference) -> Void

    var body: some View {
        SettingsSurfaceCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 13) {
                    SettingsIconWell(systemName: selection.iconName)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Theme")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(DesignTokens.Colors.onBackground)

                        Text("Applies to the app interface, not your screenshots")
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.74))
                            .lineLimit(2)
                    }

                    Spacer(minLength: 8)
                }

                Picker("Theme", selection: Binding(get: { selection }, set: { onSelect($0) })) {
                    ForEach(AppearancePreference.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .themeRevealAnchor(pickerAnchor)
            }
            .padding(.vertical, 14)
        }
    }
}

private struct ExportPreferenceCard: View {
    @Binding var defaultExportFormat: String

    var body: some View {
        SettingsSurfaceCard {
            HStack(spacing: 13) {
                SettingsIconWell(systemName: "square.and.arrow.up")

                VStack(alignment: .leading, spacing: 3) {
                    Text("Default Format")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(DesignTokens.Colors.onBackground)

                    Text("Used as the initial choice for every new export")
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.74))
                        .lineLimit(2)
                }

                Spacer(minLength: 8)

                Picker("Default Format", selection: $defaultExportFormat) {
                    Text("PNG").tag("PNG")
                    Text("JPEG").tag("JPEG")
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .tint(DesignTokens.Colors.primary)
            }
            .padding(.vertical, 14)
        }
    }
}

private struct StorageInformationCard: View {
    let storageUsage: String
    let isCalculatingStorage: Bool
    let version: String
    let buildNumber: String
    let onRefresh: () -> Void

    var body: some View {
        SettingsSurfaceCard {
            HStack(spacing: 13) {
                SettingsIconWell(systemName: "internaldrive")

                VStack(alignment: .leading, spacing: 3) {
                    Text("Local Storage")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(DesignTokens.Colors.onBackground)

                    Text("Projects, imported images, and previews")
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.74))
                }

                Spacer(minLength: 8)

                Text(isCalculatingStorage ? "Calculating…" : storageUsage)
                    .font(DesignTokens.Typography.labelMd)
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
            }
            .padding(.vertical, 14)

            SettingsDivider()

            Button(action: onRefresh) {
                HStack(spacing: 13) {
                    SettingsIconWell(systemName: "arrow.clockwise")

                    Text("Refresh Storage Usage")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(DesignTokens.Colors.onBackground)

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.58))
                }
                .padding(.vertical, 12)
            }
            .buttonStyle(.plain)
            .disabled(isCalculatingStorage)

            SettingsDivider()

            HStack(spacing: 13) {
                SettingsIconWell(systemName: "info.circle")

                Text("App Version")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(DesignTokens.Colors.onBackground)

                Spacer()

                Text("\(version) (Build \(buildNumber))")
                    .font(DesignTokens.Typography.labelMd)
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
            }
            .padding(.vertical, 14)
        }
    }
}

private struct ResetPreferencesButton: View {
    let onReset: () -> Void

    var body: some View {
        Button(action: onReset) {
            HStack(spacing: 10) {
                Image(systemName: "arrow.counterclockwise")
                Text("Reset Editor & Export Defaults")
                Spacer()
            }
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(DesignTokens.Colors.error)
            .padding(.horizontal, 16)
            .frame(height: 50)
            .background(DesignTokens.Colors.errorContainer.opacity(0.16))
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl))
            .overlay {
                RoundedRectangle(cornerRadius: DesignTokens.Radii.xl)
                    .strokeBorder(
                        DesignTokens.Colors.error.opacity(0.2),
                        lineWidth: 0.8
                    )
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Restores snapping, guides, haptics, and export format defaults")
    }
}

private struct SettingsIconWell: View {
    let systemName: String

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(DesignTokens.Colors.primary)
            .frame(width: 38, height: 38)
            .background(DesignTokens.Colors.primaryContainer.opacity(0.16))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .accessibilityHidden(true)
    }
}

private struct SettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(DesignTokens.Colors.outlineVariant.opacity(0.52))
            .frame(height: 0.8)
            .padding(.leading, 51)
    }
}

// MARK: - Visual Foundation

private struct SettingsDashboardBackground: View {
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
                    DesignTokens.Colors.primaryContainer.opacity(0.14),
                    Color.clear
                ],
                center: .topTrailing,
                startRadius: 18,
                endRadius: 350
            )
        }
        .ignoresSafeArea()
    }
}

private struct SettingsLiquidGlassModifier: ViewModifier {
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
    func settingsLiquidGlass(
        tint: Color,
        cornerRadius: CGFloat,
        interactive: Bool
    ) -> some View {
        modifier(
            SettingsLiquidGlassModifier(
                tint: tint,
                cornerRadius: cornerRadius,
                interactive: interactive
            )
        )
    }
}
