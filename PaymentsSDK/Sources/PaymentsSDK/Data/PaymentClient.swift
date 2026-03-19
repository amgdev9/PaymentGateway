import Foundation

enum PaymentClientError: Error {
    case invalidURL
    case networkError(Error)
    case invalidResponse(statusCode: Int)
    case decodingError(Error)
    
    var localizedDescription: String {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .invalidResponse(let statusCode):
            return "Invalid response from server (status code: \(statusCode))"
        case .decodingError(let error):
            return "Failed to decode response: \(error.localizedDescription)"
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
