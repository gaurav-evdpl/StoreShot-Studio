import SwiftUI
import UIKit
import XCTest
@testable import StoreShotStudio

final class ThemeRevealTransitionTests: XCTestCase {

    // MARK: Which presentation is used

    private func style(
        _ old: AppearancePreference,
        _ new: AppearancePreference,
        system: ColorScheme,
        reduceMotion: Bool = false
    ) -> ThemeChangeStyle {
        .resolve(from: old, to: new, systemScheme: system, reduceMotion: reduceMotion)
    }

    func testSwitchingBetweenLightAndDarkReveals() {
        for system in [ColorScheme.light, .dark] {
            XCTAssertEqual(style(.dark, .light, system: system), .circularReveal)
            XCTAssertEqual(style(.light, .dark, system: system), .circularReveal)
        }
    }

    func testSystemOnlyRevealsWhenTheAppearanceChanges() {
        XCTAssertEqual(style(.dark, .system, system: .dark), .none)
        XCTAssertEqual(style(.dark, .system, system: .light), .circularReveal)
        XCTAssertEqual(style(.system, .light, system: .light), .none)
        XCTAssertEqual(style(.system, .light, system: .dark), .circularReveal)
        XCTAssertEqual(style(.light, .light, system: .dark), .none)
    }

    func testReduceMotionReplacesTheCircleWithAFade() {
        XCTAssertEqual(style(.dark, .light, system: .dark, reduceMotion: true), .crossfade)
        XCTAssertEqual(style(.dark, .system, system: .dark, reduceMotion: true), .none)
    }

    // MARK: Geometry and timing

    func testCircleCoversEveryCorner() {
        let bounds = CGRect(x: 0, y: 0, width: 402, height: 874)
        let origins = [
            CGPoint(x: 201, y: 437), CGPoint(x: 0, y: 0), CGPoint(x: 330, y: 300),
            CGPoint(x: 60, y: 900)
        ]
        let corners = [
            CGPoint(x: 0, y: 0), CGPoint(x: 402, y: 0),
            CGPoint(x: 0, y: 874), CGPoint(x: 402, y: 874)
        ]
        for origin in origins {
            let radius = ThemeRevealGeometry(origin: origin, bounds: bounds).coveringRadius
            let distances = corners.map { hypot($0.x - origin.x, $0.y - origin.y) }
            XCTAssertEqual(radius, distances.max()!, accuracy: 0.001)
        }
    }

    func testCurveInverseIsBoundedAndIncreasing() {
        let curve = ThemeRevealCurve.standard
        XCTAssertEqual(curve.elapsedFraction(atProgress: 0), 0)
        XCTAssertEqual(curve.elapsedFraction(atProgress: 1), 1)

        let samples = stride(from: 0.0, through: 1.0, by: 0.05).map {
            curve.elapsedFraction(atProgress: $0)
        }
        XCTAssertEqual(samples, samples.sorted())

        let linear = ThemeRevealCurve(c1: CGPoint(x: 0.3, y: 0.3), c2: CGPoint(x: 0.7, y: 0.7))
        XCTAssertEqual(linear.elapsedFraction(atProgress: 0.4), 0.4, accuracy: 0.001)
    }

    // MARK: Overlay lifetime

    @MainActor
    private func makeWindow() throws -> UIWindow {
        let scene = try XCTUnwrap(
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        )
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIViewController()
        window.rootViewController?.view.backgroundColor = .systemBackground
        window.overrideUserInterfaceStyle = .dark
        window.isHidden = false
        window.layoutIfNeeded()
        return window
    }

    @MainActor
    private func waitUntilIdle(_ transition: ThemeRevealTransition) async throws {
        for _ in 0..<200 where transition.overlayWindow != nil {
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    @MainActor
    func testRapidSwitchingKeepsOneOverlayAndEndsClean() async throws {
        let window = try makeWindow()
        defer { window.isHidden = true }
        // Lets the window reach the screen so there is something to capture.
        try await Task.sleep(for: .milliseconds(200))

        let scene = try XCTUnwrap(window.windowScene)
        let windowsBefore = scene.windows.filter { !$0.isHidden }.count
        let transition = ThemeRevealTransition()
        var current = AppearancePreference.dark

        for step in 0..<7 {
            let next: AppearancePreference = current == .dark ? .light : .dark
            transition.perform(
                from: current,
                to: next,
                in: window,
                origin: CGPoint(x: 200, y: 300),
                reduceMotion: step == 3
            ) {
                current = next
                window.overrideUserInterfaceStyle = next == .light ? .light : .dark
            }
            XCTAssertEqual(current, next, "The preference is stored synchronously")
            XCTAssertNotNil(transition.overlayWindow)
            XCTAssertEqual(scene.windows.filter { !$0.isHidden }.count, windowsBefore + 1)
            try await Task.sleep(for: .milliseconds(90))
        }

        try await waitUntilIdle(transition)
        XCTAssertNil(transition.overlayWindow)
        XCTAssertEqual(scene.windows.filter { !$0.isHidden }.count, windowsBefore)
        XCTAssertEqual(current, .light)
        XCTAssertEqual(window.traitCollection.userInterfaceStyle, .light)
    }

    @MainActor
    func testInterruptedRevealReusesTheOverlayWindow() async throws {
        let window = try makeWindow()
        defer { window.isHidden = true }
        let transition = ThemeRevealTransition()
        defer { transition.finish() }

        transition.perform(
            from: .dark, to: .light, in: window, origin: .zero, reduceMotion: false
        ) { window.overrideUserInterfaceStyle = .light }
        let overlay = try XCTUnwrap(transition.overlayWindow)
        try await Task.sleep(for: .milliseconds(200))

        transition.perform(
            from: .light, to: .dark, in: window, origin: .zero, reduceMotion: false
        ) { window.overrideUserInterfaceStyle = .dark }

        // Replacing the window would uncover the interface for a frame.
        XCTAssertTrue(transition.overlayWindow === overlay)
        XCTAssertFalse(overlay.isHidden)
        XCTAssertNil(overlay.rootViewController?.view.layer.mask, "The old circle is gone")
        XCTAssertEqual(overlay.rootViewController?.view.subviews.count, 1)
    }

    @MainActor
    func testDeviceStyleIgnoresTheThemeForcedByTheApp() async throws {
        let window = try makeWindow()
        let scene = try XCTUnwrap(window.windowScene)
        defer {
            window.isHidden = true
            scene.traitOverrides.remove(UITraitUserInterfaceStyle.self)
        }
        let deviceStyle = UIScreen.main.traitCollection.userInterfaceStyle

        for forced in [UIUserInterfaceStyle.light, .dark] {
            scene.traitOverrides.userInterfaceStyle = forced
            window.overrideUserInterfaceStyle = forced
            try await Task.sleep(for: .milliseconds(50))
            XCTAssertEqual(ThemeRevealTransition.deviceStyle(for: window), deviceStyle)
        }
    }

    @MainActor
    func testInterruptedRevealKeepsTheStatusBarReadable() async throws {
        let window = try makeWindow()
        defer { window.isHidden = true }
        let transition = ThemeRevealTransition()

        func change(from old: AppearancePreference, to new: AppearancePreference) {
            transition.perform(
                from: old,
                to: new,
                in: window,
                origin: CGPoint(x: 200, y: 400),
                reduceMotion: false
            ) {
                window.overrideUserInterfaceStyle = new == .light ? .light : .dark
            }
        }
        var statusBarStyle: UIStatusBarStyle? {
            transition.overlayWindow?.rootViewController?.preferredStatusBarStyle
        }

        change(from: .light, to: .dark)
        XCTAssertEqual(statusBarStyle, .darkContent, "The top of the screen is still light")

        // Switched back before the dark circle could reach the top.
        change(from: .dark, to: .light)
        XCTAssertEqual(statusBarStyle, .darkContent)

        try await waitUntilIdle(transition)
        XCTAssertNil(transition.overlayWindow)
    }

    @MainActor
    func testChangeIsStillAppliedWithoutAWindow() {
        let transition = ThemeRevealTransition()
        var changes = 0
        transition.perform(from: .dark, to: .light, in: nil, origin: nil) { changes += 1 }
        XCTAssertEqual(changes, 1)
        XCTAssertNil(transition.overlayWindow)
    }
}
