import Lottie
import SwiftUI
#if os(iOS)
import UIKit
#endif

// MARK: - Export Success View

public struct ExportSuccessView: View {
    @Environment(\.appEnvironment) private var env
    @Environment(\.dismiss) private var dismiss

    public let result: ExportBatchResult?
    public let onDone: (() -> Void)?

    @State private var isSavingToPhotos = false
    @State private var savedPhotoCount = 0
    @State private var photoSaveError: String?

    public init(result: ExportBatchResult? = nil, onDone: (() -> Void)? = nil) {
        self.result = result
        self.onDone = onDone
    }

    static var bundledBadgeAnimation: LottieAnimation? {
        LottieAnimation.named(
            "ExportSuccess",
            bundle: StoreShotResourceBundle.current
        )
    }

    static var hasBundledBadgeAnimation: Bool {
        bundledBadgeAnimation != nil
    }

    private var exportedURLs: [URL] {
        result?.exportedURLs ?? []
    }

    private var exportSummary: String {
        let count = result?.pageCount ?? 0
        let noun = count == 1 ? "image" : "images"
        return "\(count) \(noun) exported successfully"
    }

    private var resizeNotice: String? {
        guard let count = result?.resizedPageCount, count > 0 else { return nil }
        return "\(count) \(count == 1 ? "image was" : "images were") made smaller than the size you chose to stay under 5 MB."
    }

    private func handleDone() {
        if let onDone {
            onDone()
        } else {
            env.router.returnToProjectsHome()
            dismiss()
        }
    }

    @MainActor
    private func saveToPhotos() async {
        guard let result else {
            photoSaveError = PhotoLibraryExportError.noImages.localizedDescription
            return
        }

        isSavingToPhotos = true
        photoSaveError = nil

        do {
            let savedCount = try await PhotoLibraryExportService()
                .saveImages(at: result.exportedURLs)
            withAnimation {
                savedPhotoCount = savedCount
            }
            isSavingToPhotos = false
            await LocalNotificationService().notifyPhotosSaved(count: savedCount)
        } catch {
            photoSaveError = error.localizedDescription
            isSavingToPhotos = false
        }
    }

    public var body: some View {
        ZStack {
            DesignTokens.Colors.background
                .ignoresSafeArea()

            RadialGradient(
                colors: [
                    DesignTokens.Colors.primaryContainer.opacity(0.24),
                    DesignTokens.Colors.background.opacity(0)
                ],
                center: .center,
                startRadius: 12,
                endRadius: 340
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    successBadge
                        .padding(.bottom, DesignTokens.Spacing.xl)

                    VStack(spacing: DesignTokens.Spacing.sm) {
                        Text("Your screenshots are ready")
                            .font(DesignTokens.Typography.displayLgMobile)
                            .foregroundStyle(DesignTokens.Colors.onBackground)
                            .multilineTextAlignment(.center)

                        Text(exportSummary)
                            .font(DesignTokens.Typography.bodyLg)
                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)

                        if let resizeNotice {
                            Text(resizeNotice)
                                .font(DesignTokens.Typography.labelMd)
                                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(.horizontal, DesignTokens.Spacing.md)
                    .padding(.bottom, 36)

                    ExportPreviewStrip(urls: Array(exportedURLs.prefix(3)))
                        .padding(.bottom, 44)

                    actionButtons
                }
                .frame(maxWidth: 440)
                .padding(.horizontal, DesignTokens.Spacing.containerMargin)
                .padding(.top, DesignTokens.Spacing.lg)
                .padding(.bottom, DesignTokens.Spacing.xl)
            }
            .scrollIndicators(.hidden)
        }
        .alert(
            "Unable to Save to Photos",
            isPresented: Binding(
                get: { photoSaveError != nil },
                set: { isPresented in
                    if !isPresented {
                        photoSaveError = nil
                    }
                }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(photoSaveError ?? "Please try again.")
        }
    }

    private var successBadge: some View {
        ZStack {
            Circle()
                .fill(DesignTokens.Colors.primaryContainer.opacity(0.48))
                .frame(width: 156, height: 156)
                .blur(radius: 34)

            if StoreShotResourceBundle.usesLottieAnimations,
               let animation = Self.bundledBadgeAnimation {
                LottieView(animation: animation)
                    .configuration(StoreShotResourceBundle.animationConfiguration)
                    .playing()
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 320, height: 180)
                    .scaleEffect(2.35)
                    .frame(width: 340, height: 160)
                    .clipped()
            } else {
                Color.clear
                    .frame(width: 96, height: 96)
                    .glassSurface(
                        .prominent,
                        cornerRadius: DesignTokens.Radii.full
                    )

                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 48, weight: .semibold))
                    .foregroundStyle(
                        DesignTokens.Colors.primary,
                        DesignTokens.Colors.surfaceContainerHigh
                    )
            }
        }
        .frame(height: 160)
        .accessibilityHidden(true)
    }

    private var actionButtons: some View {
        VStack(spacing: DesignTokens.Spacing.md) {
            Button {
                Task {
                    await saveToPhotos()
                }
            } label: {
                HStack(spacing: DesignTokens.Spacing.sm) {
                    if isSavingToPhotos {
                        ProgressView()
                            .tint(DesignTokens.Colors.onPrimaryContainer)
                    } else {
                        Image(
                            systemName: savedPhotoCount > 0
                                ? "checkmark.circle.fill"
                                : "square.and.arrow.down"
                        )
                    }

                    Text(
                        savedPhotoCount > 0
                            ? "Saved \(savedPhotoCount) to Photos"
                            : "Save to Photos"
                    )
                }
                .font(DesignTokens.Typography.headlineSm)
                .foregroundStyle(DesignTokens.Colors.onPrimaryContainer)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(DesignTokens.Colors.primaryContainer)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl))
                .shadow(
                    color: DesignTokens.Colors.primaryContainer.opacity(0.35),
                    radius: 12,
                    y: 4
                )
            }
            .buttonStyle(.plain)
            .disabled(isSavingToPhotos || savedPhotoCount > 0)
            .opacity(isSavingToPhotos ? 0.82 : 1)

            if exportedURLs.isEmpty {
                exportActionLabel(
                    title: "Share Files",
                    systemImage: "square.and.arrow.up"
                )
                .opacity(0.45)
                .accessibilityHidden(true)
            } else {
                ShareLink(
                    items: exportedURLs,
                    subject: Text("StoreShot Studio Export")
                ) {
                    exportActionLabel(
                        title: "Share Files",
                        systemImage: "square.and.arrow.up"
                    )
                }
                .buttonStyle(.plain)
            }

            Button(action: handleDone) {
                Text("Done")
                    .font(DesignTokens.Typography.headlineSm)
                    .foregroundStyle(DesignTokens.Colors.primary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func exportActionLabel(
        title: String,
        systemImage: String
    ) -> some View {
        HStack(spacing: DesignTokens.Spacing.sm) {
            Image(systemName: systemImage)
            Text(title)
        }
        .font(DesignTokens.Typography.headlineSm)
        .foregroundStyle(DesignTokens.Colors.onBackground)
        .frame(maxWidth: .infinity)
        .frame(height: 56)
        .glassSurface(.regular, cornerRadius: DesignTokens.Radii.xl)
    }
}

private struct ExportPreviewStrip: View {
    let urls: [URL]

    private var itemCount: Int {
        urls.isEmpty ? 3 : urls.count
    }

    private var featuredIndex: Int {
        itemCount == 1 ? 0 : min(1, itemCount - 1)
    }

    var body: some View {
        HStack(spacing: -12) {
            ForEach(0..<itemCount, id: \.self) { index in
                preview(at: index, isFeatured: index == featuredIndex)
                    .zIndex(index == featuredIndex ? 1 : 0)
            }
        }
        .frame(height: 138)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(urls.count) exported image previews")
    }

    @ViewBuilder
    private func preview(at index: Int, isFeatured: Bool) -> some View {
        let width: CGFloat = isFeatured ? 84 : 72
        let height: CGFloat = isFeatured ? 136 : 116

        Group {
            #if os(iOS)
            if urls.indices.contains(index),
               let image = UIImage(contentsOfFile: urls[index].path) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                previewPlaceholder
            }
            #else
            previewPlaceholder
            #endif
        }
        .frame(width: width, height: height)
        .background(DesignTokens.Colors.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.lg))
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.Radii.lg)
                .strokeBorder(
                    isFeatured
                        ? DesignTokens.Colors.primary.opacity(0.55)
                        : DesignTokens.Colors.glassBorderHighlight,
                    lineWidth: 1
                )
        }
        .shadow(
            color: Color.black.opacity(isFeatured ? 0.45 : 0.24),
            radius: isFeatured ? 12 : 6,
            y: 5
        )
        .opacity(isFeatured ? 1 : 0.74)
    }

    private var previewPlaceholder: some View {
        ZStack {
            LinearGradient(
                colors: [
                    DesignTokens.Colors.surfaceContainerHigh,
                    DesignTokens.Colors.surfaceContainerLowest
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Image(systemName: "photo")
                .font(.system(size: 22))
                .foregroundStyle(DesignTokens.Colors.primary.opacity(0.7))
        }
    }
}
