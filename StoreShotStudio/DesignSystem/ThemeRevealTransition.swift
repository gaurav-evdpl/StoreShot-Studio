import SwiftUI

// MARK: - Theme Change Style

/// How a theme change should be presented.
enum ThemeChangeStyle: Equatable {
    /// Nothing visible changes, so the preference is only stored.
    case none
    /// Reduce Motion is on: fade between the two themes instead of expanding a circle.
    case crossfade
    /// The new theme grows out of the control that was tapped.
    case circularReveal

    static func resolve(
        from oldPreference: AppearancePreference,
        to newPreference: AppearancePreference,
        systemScheme: ColorScheme,
        reduceMotion: Bool
    ) -> ThemeChangeStyle {
        let oldScheme = oldPreference.colorScheme ?? systemScheme
        let newScheme = newPreference.colorScheme ?? systemScheme

        guard oldScheme != newScheme else { return .none }
        return reduceMotion ? .crossfade : .circularReveal
    }
}

// MARK: - Reveal Geometry

/// The circle that uncovers the new theme.
struct ThemeRevealGeometry: Equatable {
    let origin: CGPoint
    let bounds: CGRect

    /// The smallest radius that reaches every corner of `bounds` from `origin`.
    var coveringRadius: CGFloat {
        let dx = max(abs(origin.x - bounds.minX), abs(origin.x - bounds.maxX))
        let dy = max(abs(origin.y - bounds.minY), abs(origin.y - bounds.maxY))
        return hypot(dx, dy)
    }

    /// The share of the full radius at which the circle's edge reaches the height `y`.
    func fraction(reachingY y: CGFloat) -> CGFloat {
        guard coveringRadius > 0 else { return 1 }
        return min(abs(origin.y - y) / coveringRadius, 1)
    }
}

/// The cubic Bézier curve that drives the circle, with an inverse so that work can be timed to
/// the moment the circle reaches a given size.
struct ThemeRevealCurve {
    let c1: CGPoint
    let c2: CGPoint

    static let standard = ThemeRevealCurve(
        c1: CGPoint(x: 0.45, y: 0),
        c2: CGPoint(x: 0.4, y: 1)
    )

    /// The share of the duration (0...1) that has elapsed when progress reaches `progress`.
    func elapsedFraction(atProgress progress: CGFloat) -> CGFloat {
        guard progress > 0 else { return 0 }
        guard progress < 1 else { return 1 }

        var low: CGFloat = 0
        var high: CGFloat = 1
        for _ in 0..<24 {
            let mid = (low + high) / 2
            if Self.bezier(mid, c1.y, c2.y) < progress {
                low = mid
            } else {
                high = mid
            }
        }
        return Self.bezier((low + high) / 2, c1.x, c2.x)
    }

    private static func bezier(_ t: CGFloat, _ p1: CGFloat, _ p2: CGFloat) -> CGFloat {
        let inverse = 1 - t
        return 3 * inverse * inverse * t * p1 + 3 * inverse * t * t * p2 + t * t * t
    }
}

#if os(iOS)
import UIKit

// MARK: - Theme Reveal Anchor

/// Remembers where a control sits on screen so a theme change can start from it.
@MainActor
final class ThemeRevealAnchor {
    fileprivate weak var view: UIView?

    init() {}

    var window: UIWindow? { view?.window }

    /// The centre of the control, or of one of its equally wide segments, in window coordinates.
    func origin(segment: Int = 0, of segmentCount: Int = 1) -> CGPoint? {
        guard let view, let window = view.window, segmentCount > 0 else { return nil }

        let isRightToLeft = view.effectiveUserInterfaceLayoutDirection == .rightToLeft
        let visualIndex = isRightToLeft ? segmentCount - 1 - segment : segment
        let segmentWidth = view.bounds.width / CGFloat(segmentCount)
        let point = CGPoint(
            x: view.bounds.minX + segmentWidth * (CGFloat(visualIndex) + 0.5),
            y: view.bounds.midY
        )
        return view.convert(point, to: window)
    }
}

private struct ThemeRevealAnchorView: UIViewRepresentable {
    let anchor: ThemeRevealAnchor

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        anchor.view = view
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        anchor.view = uiView
    }
}

extension View {
    /// Marks this control as a place a theme change can grow from.
    func themeRevealAnchor(_ anchor: ThemeRevealAnchor) -> some View {
        background(ThemeRevealAnchorView(anchor: anchor).accessibilityHidden(true))
    }
}

// MARK: - Theme Reveal Transition

/// Changes the theme behind a frozen picture of the old one, then opens a circular hole in that
/// picture.
///
/// Only the outgoing theme is a picture. The incoming one is the live interface, so its materials
/// and glass render normally throughout.
///
/// The picture sits in its own window rather than on top of the app's root view. That covers the
/// tab bar and safe areas, and lets the status bar keep its old colour until the circle gets there.
@MainActor
final class ThemeRevealTransition {
    static let shared = ThemeRevealTransition()

    static let revealDuration: TimeInterval = 0.65
    static let crossfadeDuration: TimeInterval = 0.25

    private(set) var overlayWindow: UIWindow?
    private var transitionTask: Task<Void, Never>?
    private var statusBarTask: Task<Void, Never>?

    /// Applies `change` and animates to the theme it selects.
    ///
    /// - Parameters:
    ///   - origin: The circle's centre in window coordinates.
    ///   - change: Stores the new preference. Always called exactly once, synchronously.
    func perform(
        from oldPreference: AppearancePreference,
        to newPreference: AppearancePreference,
        in window: UIWindow?,
        origin: CGPoint?,
        reduceMotion: Bool = UIAccessibility.isReduceMotionEnabled,
        change: () -> Void
    ) {
        guard let window, let origin, let scene = window.windowScene else {
            finish()
            change()
            return
        }

        let systemStyle = Self.deviceStyle(for: window)
        let style = ThemeChangeStyle.resolve(
            from: oldPreference,
            to: newPreference,
            systemScheme: systemStyle == .light ? .light : .dark,
            reduceMotion: reduceMotion
        )

        // An unrelated reveal may still be running; it is already heading to the right theme.
        guard style != .none else {
            change()
            return
        }

        let targetStyle = newPreference.colorScheme.map(UIUserInterfaceStyle.init) ?? systemStyle
        transitionTask?.cancel()
        statusBarTask?.cancel()

        let picture = makePicture(of: window)
        let overlay: UIWindow
        if let current = overlayWindow, current.windowScene === scene {
            // A second window would reach the screen after the first one left it, which showed the
            // whole interface for a moment. Swapping the picture in place happens in one frame.
            overlay = current
            replacePicture(in: overlay, with: picture)
        } else {
            overlayWindow?.isHidden = true
            overlay = makeOverlay(
                showing: picture,
                over: window,
                in: scene,
                statusBarStyle: targetStyle == .light ? .lightContent : .darkContent
            )
            overlayWindow = overlay
        }

        change()

        transitionTask = Task { [weak self] in
            await Self.waitForTheme(targetStyle, in: window)
            guard !Task.isCancelled, let self else { return }

            switch style {
            case .circularReveal:
                await self.reveal(
                    overlay,
                    geometry: ThemeRevealGeometry(origin: origin, bounds: window.bounds),
                    statusBarHeight: scene.statusBarManager?.statusBarFrame.height ?? 0,
                    targetStyle: targetStyle
                )
            case .crossfade, .none:
                await self.crossfade(overlay, targetStyle: targetStyle)
            }

            guard !Task.isCancelled else { return }
            self.finish()
        }
    }

    /// The appearance set on the device, whatever theme the app is forcing.
    ///
    /// SwiftUI's `preferredColorScheme` also changes what the window and its scene report, so only
    /// the screen still knows what the System option will resolve to.
    static func deviceStyle(for window: UIWindow) -> UIUserInterfaceStyle {
        window.screen.traitCollection.userInterfaceStyle
    }

    /// Ends any running transition and uncovers the interface.
    func finish() {
        transitionTask?.cancel()
        transitionTask = nil
        statusBarTask?.cancel()
        statusBarTask = nil
        overlayWindow?.isHidden = true
        overlayWindow = nil
    }

    // MARK: Picture

    /// Captures exactly what is on screen, including a reveal that is still running, so switching
    /// again mid-animation continues from the current frame instead of jumping.
    ///
    /// This asks the screen rather than the window: capturing a window renders Liquid Glass with
    /// too little blur, which made the tab bar visibly sharpen when the picture appeared.
    private func makePicture(of window: UIWindow) -> UIView {
        let screen = window.screen
        let picture = screen.snapshotView(afterScreenUpdates: false)
        picture.frame = window.convert(screen.bounds, from: screen.coordinateSpace)
        return picture
    }

    private func makeOverlay(
        showing picture: UIView,
        over window: UIWindow,
        in scene: UIWindowScene,
        statusBarStyle: UIStatusBarStyle
    ) -> UIWindow {
        let controller = ThemeRevealOverlayController(statusBarStyle: statusBarStyle)
        controller.onResize = { [weak self] in self?.finish() }
        controller.view.backgroundColor = .clear
        controller.view.addSubview(picture)

        let overlay = UIWindow(windowScene: scene)
        overlay.frame = window.frame
        overlay.windowLevel = window.windowLevel + 1
        overlay.backgroundColor = .clear
        // Taps go through to the live interface, so the theme can be switched again mid-reveal.
        overlay.isUserInteractionEnabled = false
        overlay.accessibilityElementsHidden = true
        overlay.rootViewController = controller
        overlay.isHidden = false
        return overlay
    }

    /// Restarts a running overlay from `picture`, which already contains everything it was showing.
    /// The status bar keeps its style, because an interrupted circle may not have reached it yet.
    private func replacePicture(in overlay: UIWindow, with picture: UIView) {
        guard let container = overlay.rootViewController?.view else { return }
        container.subviews.forEach { $0.removeFromSuperview() }
        container.addSubview(picture)
        container.layer.mask = nil
        overlay.layer.removeAllAnimations()
        overlay.alpha = 1
    }

    // MARK: Animation

    /// Waits until SwiftUI has moved the interface to `style` and drawn it once.
    private static func waitForTheme(_ style: UIUserInterfaceStyle, in window: UIWindow) async {
        let frame = Duration.milliseconds(16)
        for _ in 0..<20 {
            if Task.isCancelled { return }
            if window.rootViewController?.traitCollection.userInterfaceStyle == style { break }
            try? await Task.sleep(for: frame)
        }
        try? await Task.sleep(for: frame * 2)
    }

    private func reveal(
        _ overlay: UIWindow,
        geometry: ThemeRevealGeometry,
        statusBarHeight: CGFloat,
        targetStyle: UIUserInterfaceStyle
    ) async {
        guard let layer = overlay.rootViewController?.view.layer else { return }

        let curve = ThemeRevealCurve.standard
        let start = Self.holePath(geometry, radius: 0.5)
        // Slightly oversized so an antialiased edge never lingers in the farthest corner.
        let end = Self.holePath(geometry, radius: geometry.coveringRadius + 2)

        let mask = CAShapeLayer()
        mask.frame = geometry.bounds
        mask.fillRule = .evenOdd
        mask.fillColor = UIColor.black.cgColor
        mask.path = end

        let statusBarDelay = Self.revealDuration * curve.elapsedFraction(
            atProgress: geometry.fraction(reachingY: statusBarHeight / 2)
        )
        statusBarTask = Task {
            try? await Task.sleep(for: .seconds(statusBarDelay))
            guard !Task.isCancelled else { return }
            Self.setStatusBar(of: overlay, for: targetStyle)
        }

        await withCheckedContinuation { continuation in
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            // Also called if the system drops the animation, for example in the background.
            CATransaction.setCompletionBlock { continuation.resume() }

            let animation = CABasicAnimation(keyPath: "path")
            animation.fromValue = start
            animation.toValue = end
            animation.duration = Self.revealDuration
            animation.timingFunction = CAMediaTimingFunction(
                controlPoints: Float(curve.c1.x), Float(curve.c1.y),
                Float(curve.c2.x), Float(curve.c2.y)
            )
            layer.mask = mask
            mask.add(animation, forKey: "themeReveal")

            CATransaction.commit()
        }
    }

    private func crossfade(_ overlay: UIWindow, targetStyle: UIUserInterfaceStyle) async {
        await withCheckedContinuation { continuation in
            UIView.animate(withDuration: Self.crossfadeDuration) {
                overlay.alpha = 0
                Self.setStatusBar(of: overlay, for: targetStyle)
            } completion: { _ in
                continuation.resume()
            }
        }
    }

    private static func setStatusBar(of overlay: UIWindow, for style: UIUserInterfaceStyle) {
        let controller = overlay.rootViewController as? ThemeRevealOverlayController
        controller?.statusBarStyle = style == .light ? .darkContent : .lightContent
    }

    private static func holePath(_ geometry: ThemeRevealGeometry, radius: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.addRect(geometry.bounds)
        path.addEllipse(
            in: CGRect(origin: geometry.origin, size: .zero).insetBy(dx: -radius, dy: -radius)
        )
        return path
    }
}

private final class ThemeRevealOverlayController: UIViewController {
    var onResize: (() -> Void)?

    var statusBarStyle: UIStatusBarStyle {
        didSet { setNeedsStatusBarAppearanceUpdate() }
    }

    init(statusBarStyle: UIStatusBarStyle) {
        self.statusBarStyle = statusBarStyle
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { statusBarStyle }

    override func viewWillTransition(
        to size: CGSize,
        with coordinator: any UIViewControllerTransitionCoordinator
    ) {
        super.viewWillTransition(to: size, with: coordinator)
        // The picture no longer matches the interface once the window changes size.
        onResize?()
    }
}
#endif
