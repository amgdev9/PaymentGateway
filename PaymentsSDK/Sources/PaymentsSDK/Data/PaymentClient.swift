import Foundation

enum PaymentClientError: Error {
    case invalidURL
    case networkError(Error)
    case invalidResponse(statusCode: Int)
    case decodingError(Error)

    var localizedDescription: String {
        switch self {
        case .invalidURL:
            return "payment_client.error.invalid_url".localized
        case let .networkError(error):
            return "payment_client.error.network".localized(with: error.localizedDescription)
        case let .invalidResponse(statusCode):
            return "payment_client.error.invalid_response".localized(with: String(statusCode))
        case let .decodingError(error):
            return "payment_client.error.decoding".localized(with: error.localizedDescription)
        }
    }
}

final class PaymentClient {
    let baseURL: String
    let publicApiKey: String
    let secretApiKey: String
    let session: URLSession

    init(baseURL: String, publicApiKey: String, secretApiKey: String, session: URLSession) {
        self.baseURL = baseURL
        self.publicApiKey = publicApiKey
        self.secretApiKey = secretApiKey
        self.session = session
    }
}
