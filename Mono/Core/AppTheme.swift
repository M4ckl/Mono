import SwiftUI

enum AppTheme: String, CaseIterable {
    case mono = "Mono"
    case ocean = "Ocean"
    case forest = "Forest"
    case sunset = "Sunset"
    case lavendar = "Lavendar"
    case midnight = "Midnight"

    var accentColor: Color {
        if self == .mono {
            return Color.primary
        }
        return Color("\(self.rawValue)AccentColor")
    }

    var bgImageName: String {
        if self == .mono { return "" }
        return "\(self.rawValue)Image"
    }
}
