import SwiftUI

// MARK: - App Main Tab Enum

public enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case projects = "Projects"
    case templates = "Templates"
    case settings = "Settings"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .projects: return "folder"
        case .templates: return "square.grid.2x2"
        case .settings: return "slider.horizontal.3"
        }
    }
    
    public var activeIconName: String {
        switch self {
        case .projects: return "folder.fill"
        case .templates: return "square.grid.2x2.fill"
        case .settings: return "slider.horizontal.3"
        }
    }

}

// MARK: - Floating Liquid Glass Tab Bar

public struct GlassTabBar: View {
    @Binding public var selectedTab: AppTab
    
    public init(selectedTab: Binding<AppTab>) {
        self._selectedTab = selectedTab
    }
    
    @ViewBuilder
    public var body: some View {
        #if os(iOS)
        if #available(iOS 26.0, *) {
            tabBarContent
                .padding(4)
                .lightModeGlassUnderlay(cornerRadius: 22, opacity: 0.94)
                .glassEffect(
                    .regular
                        .tint(DesignTokens.Colors.primaryContainer.opacity(0.12))
                        .interactive(),
                    in: .rect(cornerRadius: 22)
                )
                .appShadow(DesignTokens.Shadows.floatingDockShadow)
                .padding(.horizontal, DesignTokens.Spacing.containerMargin)
                .padding(.top, 4)
                .padding(.bottom, 2)
        } else {
            fallbackTabBar
        }
        #else
        fallbackTabBar
        #endif
    }

    private var tabBarContent: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                let isSelected = selectedTab == tab
                
                Button {
                    guard selectedTab != tab else { return }
                    selectedTab = tab
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: isSelected ? tab.activeIconName : tab.iconName)
                            .font(.system(size: 18, weight: .semibold))
                            .symbolRenderingMode(.monochrome)
                            .foregroundColor(
                                isSelected
                                    ? DesignTokens.Colors.primary
                                    : DesignTokens.Colors.onSurfaceVariant.opacity(0.72)
                            )
                            .frame(width: 24, height: 22)

                        Text(tab.rawValue)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundColor(
                                isSelected
                                    ? DesignTokens.Colors.primary
                                    : DesignTokens.Colors.onSurfaceVariant.opacity(0.68)
                            )
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background {
                        RoundedRectangle(cornerRadius: 15)
                            .fill(
                                isSelected
                                    ? DesignTokens.Colors.primaryContainer.opacity(0.22)
                                    : Color.clear
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: 15)
                                    .strokeBorder(
                                        isSelected
                                            ? DesignTokens.Colors.primary.opacity(0.2)
                                            : Color.clear,
                                        lineWidth: 0.8
                                    )
                            }
                            .padding(.horizontal, 3)
                    }
                    .contentShape(
                        RoundedRectangle(cornerRadius: DesignTokens.Radii.xl)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.rawValue)
                .accessibilityValue(isSelected ? "Selected" : "Not selected")
                .accessibilityIdentifier(
                    "main-tab-\(tab.rawValue.lowercased())"
                )
            }
        }
    }

    private var fallbackTabBar: some View {
        tabBarContent
        .padding(4)
        .glassSurface(.prominent, cornerRadius: 24)
        .overlay {
            RoundedRectangle(cornerRadius: 24)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            DesignTokens.Colors.specular(0.28),
                            DesignTokens.Colors.primary.opacity(0.12),
                            DesignTokens.Colors.specular(0.05)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
                .allowsHitTesting(false)
        }
        .appShadow(DesignTokens.Shadows.floatingDockShadow)
        .padding(.horizontal, DesignTokens.Spacing.containerMargin)
        .padding(.top, 4)
        .padding(.bottom, 2)
    }
}
