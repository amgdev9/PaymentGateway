import Foundation

extension String {
    var localized: String {
        NSLocalizedString(self, bundle: Bundle.module, comment: "")
    }

    func localized(with argument: String) -> String {
        let format = NSLocalizedString(self, bundle: Bundle.module, comment: "")
        return String(format: format, argument)
    }
}
