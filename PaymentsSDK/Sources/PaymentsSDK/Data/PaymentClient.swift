import Foundation

enum PaymentClientError: Error {
    case invalidURL
    case networkError(Error)
    case invalidResponse(statusCode: Int, body: String?)
    case decodingError(Error)
    
    var localizedDescription: String {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .invalidResponse(let statusCode, let body):
            if let body = body, !body.isEmpty {
                return "Invalid response from server (status code: \(statusCode), body: \(body))"
            }
            return "Invalid response from server (status code: \(statusCode))"
        case .decodingError(let error):
            return "Failed to decode response: \(error.localizedDescription)"
        }
    }
    
    func log(endpoint: String) {
        print("[PaymentClient] \(endpoint) failed: \(self.localizedDescription)")
    }
}

final class PaymentClient {
    let baseURL: String
    let session: URLSession = .init(configuration: .default)
    let publicApiKey: String
    let secretApiKey: String
    
    init(baseURL: String, publicApiKey: String, secretApiKey: String) {
        self.baseURL = baseURL
        self.publicApiKey = publicApiKey
        self.secretApiKey = secretApiKey
    }
}
