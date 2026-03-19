import Foundation

public struct CardTokenRequest: Codable {
    public let type: String
    public let number: String
    public let expiryMonth: Int
    public let expiryYear: Int
    public let cvv: String

    enum CodingKeys: String, CodingKey {
        case type
        case number
        case expiryMonth = "expiry_month"
        case expiryYear = "expiry_year"
        case cvv
    }

    public init(number: String, expiryMonth: Int, expiryYear: Int, cvv: String) {
        self.type = "card"
        self.number = number
        self.expiryMonth = expiryMonth
        self.expiryYear = expiryYear
        self.cvv = cvv
    }
}

public struct CardTokenResponse: Codable {
    public let token: String

    public init(token: String) {
        self.token = token
    }
}

public struct PaymentSource: Codable {
    public let type: String
    public let token: String
}

public struct ThreeDS: Codable {
    public let enabled: Bool
}

public struct PaymentRequest: Codable {
    public let source: PaymentSource
    public let amount: Int
    public let currency: String
    public let `3ds`: ThreeDS
    public let successUrl: String
    public let failureUrl: String

    enum CodingKeys: String, CodingKey {
        case source
        case amount
        case currency
        case `3ds` = "3ds"
        case successUrl = "success_url"
        case failureUrl = "failure_url"
    }
}

public struct PaymentResponse: Codable {
    public let status: String
    public let links: Links?

    enum CodingKeys: String, CodingKey {
        case status
        case links = "_links"
    }
}

public struct Links: Codable {
    public let redirect: Redirect?

    enum CodingKeys: String, CodingKey {
        case redirect = "redirect"
    }
}

public struct Redirect: Codable {
    public let href: String

    enum CodingKeys: String, CodingKey {
        case href = "href"
    }
}

public enum PaymentClientError: Error {
    case invalidURL
    case networkError(Error)
    case invalidResponse(statusCode: Int, body: String?)
    case decodingError(Error)
    
    public var localizedDescription: String {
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

public final class PaymentClient {
    private let baseURL: String
    private let session: URLSession
    private let publicApiKey: String
    private let secretApiKey: String

    public init(baseURL: String, publicApiKey: String, secretApiKey: String, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.publicApiKey = publicApiKey
        self.secretApiKey = secretApiKey
        self.session = session
    }

    public func createCardToken(request: CardTokenRequest) async throws -> CardTokenResponse {
        guard let url = URL(string: "\(baseURL)/tokens") else {
            throw PaymentClientError.invalidURL
        }

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("Bearer \(publicApiKey)", forHTTPHeaderField: "Authorization")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = try JSONEncoder().encode(request)

        do {
            let (data, response) = try await session.data(for: urlRequest)

            guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
                let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
                let bodyString = String(data: data, encoding: .utf8)
                let error = PaymentClientError.invalidResponse(statusCode: statusCode, body: bodyString)
                error.log(endpoint: "createCardToken")
                throw error
            }

            return try JSONDecoder().decode(CardTokenResponse.self, from: data)
        } catch let error as PaymentClientError {
            error.log(endpoint: "createCardToken")
            throw error
        } catch let error as DecodingError {
            let clientError = PaymentClientError.decodingError(error)
            clientError.log(endpoint: "createCardToken")
            throw clientError
        } catch {
            let clientError = PaymentClientError.networkError(error)
            clientError.log(endpoint: "createCardToken")
            throw clientError
        }
    }

    public func createPayment(
        token: String,
        successURL: String,
        failureURL: String,
        price: Int,
        currency: String = "GBP",
        idempotencyKey: String = UUID().uuidString
    ) async throws -> PaymentResponse {
        guard let url = URL(string: "\(baseURL)/payments") else {
            throw PaymentClientError.invalidURL
        }

        let paymentRequest = PaymentRequest(
            source: PaymentSource(type: "token", token: token),
            amount: price,
            currency: currency,
            `3ds`: ThreeDS(enabled: true),
            successUrl: successURL,
            failureUrl: failureURL
        )

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("Bearer \(secretApiKey)", forHTTPHeaderField: "Authorization")
        urlRequest.setValue(idempotencyKey, forHTTPHeaderField: "Cko-Idempotency-Key")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = try JSONEncoder().encode(paymentRequest)

        do {
            let (data, response) = try await session.data(for: urlRequest)

            guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
                let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
                let bodyString = String(data: data, encoding: .utf8)
                let error = PaymentClientError.invalidResponse(statusCode: statusCode, body: bodyString)
                error.log(endpoint: "createPayment")
                throw error
            }

            return try JSONDecoder().decode(PaymentResponse.self, from: data)
        } catch let error as PaymentClientError {
            error.log(endpoint: "createPayment")
            throw error
        } catch let error as DecodingError {
            let clientError = PaymentClientError.decodingError(error)
            clientError.log(endpoint: "createPayment")
            throw clientError
        } catch {
            let clientError = PaymentClientError.networkError(error)
            clientError.log(endpoint: "createPayment")
            throw clientError
        }
    }
}
