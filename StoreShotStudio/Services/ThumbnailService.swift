import SwiftUI
import Observation

// MARK: - Thumbnail Service

@Observable
@MainActor
public final class ThumbnailService {
    private var memoryCache: [UUID: Image] = [:]
    private var activeTasks: [UUID: Task<Void, Never>] = [:]
    
    public init() {}
    
    public func cachedThumbnail(for projectId: UUID) -> Image? {
        memoryCache[projectId]
    }
    
    public func requestThumbnail(for project: StoreProject, completion: @escaping @MainActor (Image) -> Void) {
        if let cached = memoryCache[project.id] {
            completion(cached)
            return
        }
        
        // Cancel existing task for project if any
        let projectId = project.id
        
        activeTasks[projectId] = Task {
            // Generate asynchronous placeholder render off main actor
            let renderedImage = await Task.detached(priority: .userInitiated) { () -> Image in
                // Simulates background thumbnail generation
                return Image(systemName: "square.dashed.inset.filled")
            }.value
            
            guard !Task.isCancelled else { return }
            
            self.memoryCache[projectId] = renderedImage
            self.activeTasks.removeValue(forKey: projectId)
            completion(renderedImage)
        }
    }
    
    public func cancelRequest(for projectId: UUID) {
        activeTasks[projectId]?.cancel()
        activeTasks.removeValue(forKey: projectId)
    }
    
    public func clearCache() {
        activeTasks.values.forEach { $0.cancel() }
        activeTasks.removeAll()
        memoryCache.removeAll()
    }
}
