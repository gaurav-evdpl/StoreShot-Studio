import Foundation
import Observation

// MARK: - Undo / Redo Command Transaction Stack

@Observable
@MainActor
public final class UndoManagerService {
    private var undoStack: [StoreProject] = []
    private var redoStack: [StoreProject] = []
    private let maxHistoryCount: Int = 30
    
    public init() {}
    
    public var canUndo: Bool {
        !undoStack.isEmpty
    }
    
    public var canRedo: Bool {
        !redoStack.isEmpty
    }
    
    /// Capture project state snapshot before mutation
    public func registerSnapshot(_ project: StoreProject) {
        undoStack.append(project)
        if undoStack.count > maxHistoryCount {
            undoStack.removeFirst()
        }
        redoStack.removeAll()
    }
    
    /// Perform Undo operation
    public func undo(currentProject: StoreProject) -> StoreProject? {
        guard let previous = undoStack.popLast() else { return nil }
        redoStack.append(currentProject)
        return previous
    }
    
    /// Perform Redo operation
    public func redo(currentProject: StoreProject) -> StoreProject? {
        guard let next = redoStack.popLast() else { return nil }
        undoStack.append(currentProject)
        return next
    }
    
    public func clear() {
        undoStack.removeAll()
        redoStack.removeAll()
    }
}
