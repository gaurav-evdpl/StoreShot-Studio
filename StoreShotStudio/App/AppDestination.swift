import Foundation
import SwiftUI

// MARK: - App Destination Enum for Navigation & Sheets

public enum AppDestination: Identifiable, Hashable {
    case createProject
    case screenshotImport(project: StoreProject)
    case projectDetails(project: StoreProject)
    case exportSettings(project: StoreProject)
    case exportSuccess
    case templatePreview(templateName: String)
    
    public var id: String {
        switch self {
        case .createProject:
            return "createProject"
        case .screenshotImport(let project):
            return "screenshotImport_\(project.id.uuidString)"
        case .projectDetails(let project):
            return "projectDetails_\(project.id.uuidString)"
        case .exportSettings(let project):
            return "exportSettings_\(project.id.uuidString)"
        case .exportSuccess:
            return "exportSuccess"
        case .templatePreview(let templateName):
            return "templatePreview_\(templateName)"
        }
    }
}
