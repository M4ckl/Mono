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
            return Color(UIColor { traitCollection in
                return traitCollection.userInterfaceStyle == .dark ? .white : .black
            })
        }
        return Color("\(self.rawValue)AccentColor")
    }
    
    // Название картинки в Assets
    var bgImageName: String? {
        if self == .mono { return nil }
        return "\(self.rawValue)Image"
    }
}
