import Lottie
import SwiftUI

// MARK: - Export Confetti Transition

public struct ExportConfettiView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let onFinished: () -> Void

    @State private var hasFinished = false
    @State private var fallbackScale: CGFloat = 0.72

    public init(onFinished: @escaping () -> Void) {
        self.onFinished = onFinished
    }

    static var bundledAnimation: LottieAnimation? {
        LottieAnimation.named(
            "ExportConfetti",
            bundle: StoreShotResourceBundle.current
        )
    }

    static var bundledSuccessAnimation: LottieAnimation? {
        LottieAnimation.named(
            "success",
            bundle: StoreShotResourceBundle.current
        )
    }

    static var hasBundledAnimation: Bool {
        bundledAnimation != nil
    }

    static var hasBundledSuccessAnimation: Bool {
        bundledSuccessAnimation != nil
    }

    private var confettiAnimation: LottieAnimation? {
        Self.bundledAnimation
    }

    private var successAnimation: LottieAnimation? {
        Self.bundledSuccessAnimation
    }

    public var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    DesignTokens.Colors.surfaceContainerLowest,
                    DesignTokens.Colors.background,
                    DesignTokens.Colors.primaryContainer.opacity(0.22)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: DesignTokens.Spacing.md) {
                if reduceMotion
                    || confettiAnimation == nil
                    || !StoreShotResourceBundle.usesLottieAnimations {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 104, weight: .semibold))
                        .foregroundStyle(
                            DesignTokens.Colors.onPrimaryContainer,
                            DesignTokens.Colors.primaryContainer
                        )
                        .scaleEffect(fallbackScale)
                        .onAppear {
                            withAnimation(.snappy(duration: 0.35)) {
                                fallbackScale = 1
                            }
                        }
                } else if let confettiAnimation {
                    ZStack {
                        LottieView(animation: confettiAnimation)
                            .configuration(StoreShotResourceBundle.animationConfiguration)
                            .playing()
                            .animationDidFinish { completed in
                                if completed && successAnimation == nil {
                                    finishOnce()
                                }
                            }
                            .resizable()
                            .aspectRatio(contentMode: .fit)

                        if let successAnimation {
                            LottieView(animation: successAnimation)
                                .configuration(StoreShotResourceBundle.animationConfiguration)
                                .playing()
                                .animationDidFinish { completed in
                                    if completed {
                                        finishOnce()
                                    }
                                }
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(maxWidth: 230, maxHeight: 206)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 104, weight: .semibold))
                                .foregroundStyle(
                                    DesignTokens.Colors.onPrimaryContainer,
                                    DesignTokens.Colors.primaryContainer
                                )
                        }
                    }
                    .frame(maxWidth: 420, maxHeight: 420)
                    .accessibilityHidden(true)
                }

                Text("Export Ready")
                    .font(DesignTokens.Typography.headlineMd)
                    .foregroundColor(DesignTokens.Colors.onBackground)

                Text("Your selected pages were generated successfully.")
                    .font(DesignTokens.Typography.bodyMd)
                    .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    .multilineTextAlignment(.center)
            }
            .padding(DesignTokens.Spacing.xl)
        }
        .task(
            id: reduceMotion
                || confettiAnimation == nil
                || !StoreShotResourceBundle.usesLottieAnimations
        ) {
            guard reduceMotion
                    || confettiAnimation == nil
                    || !StoreShotResourceBundle.usesLottieAnimations
            else {
                return
            }
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { return }
            finishOnce()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Export ready")
        .accessibilityHint("The export complete screen will appear automatically")
    }

    @MainActor
    private func finishOnce() {
        guard !hasFinished else { return }
        hasFinished = true
        onFinished()
    }
}

enum StoreShotResourceBundle {
    static let usesLottieAnimations: Bool = {
        #if targetEnvironment(simulator)
        // Simulator graphics services do not support every IOSurface
        // notification used by animated framework content. Real devices do.
        false
        #else
        true
        #endif
    }()

    static let animationConfiguration: LottieConfiguration = {
        #if targetEnvironment(simulator)
        // The Simulator can reject IOSurface notifications used by the
        // Core Animation renderer. The main-thread renderer avoids that path.
        LottieConfiguration(renderingEngine: .mainThread)
        #else
        .shared
        #endif
    }()

    static var current: Bundle {
        #if SWIFT_PACKAGE
        return .module
        #else
        return .main
        #endif
    }
}
