import SwiftUI

extension SpaceRole {
    var label: LocalizedStringKey {
        switch self {
        case .owner: "Owner"
        case .editor: "Editor"
        case .viewer: "Viewer"
        }
    }
}
