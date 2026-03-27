import Foundation

struct PaymentSource: Codable {
    let type: String
    let token: String
}

struct ThreeDS: Codable {
    let enabled: Bool
}

struct PaymentRequest: Codable {
    let source: PaymentSource
    let amount: Int
    let currency: String
    let threeDS: ThreeDS
    let successUrl: String
    let failureUrl: String

    enum CodingKeys: String, CodingKey {
        case source
        case amount
        case currency
        case threeDS = "3ds"
        case successUrl = "success_url"
        case failureUrl = "failure_url"
    }
}

enum PaymentStatus: String, Codable {
    case authorized = "Authorized"
    case pending = "Pending"
    case cardVerified = "Card Verified"
    case declined = "Declined"
    case retryScheduled = "Retry Scheduled"
}

struct PaymentResponse: Codable {
    let status: PaymentStatus
    let links: Links?

    enum CodingKeys: String, CodingKey {
        case status
        case links = "_links"
    }
}

struct Links: Codable {
    let redirect: Redirect?
}

struct Redirect: Codable {
    let href: String
}

struct PaymentParams {
    let paymentToken: PaymentToken
    let successURL: String
    let failureURL: String
    let price: Int
    let currency: String
    let idempotencyKey: String
}

extension PaymentClient {
    func createPayment(
        params: PaymentParams
    ) async throws -> PaymentResponse {
        guard let url = URL(string: "\(baseURL)/payments") else {
            throw PaymentClientError.invalidURL
        }

        let paymentRequest = PaymentRequest(
            source: PaymentSource(type: "token", token: params.paymentToken.token),
            amount: params.price,
            currency: params.currency,
            threeDS: ThreeDS(enabled: true),
            successUrl: params.successURL,
            failureUrl: params.failureURL
        )

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("Bearer \(secretApiKey)", forHTTPHeaderField: "Authorization")
        urlRequest.setValue(params.idempotencyKey, forHTTPHeaderField: "Cko-Idempotency-Key")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = try JSONEncoder().encode(paymentRequest)

        do {
            let (data, response) = try await networkClient.data(for: urlRequest)

            guard let httpResponse = response as? HTTPURLResponse,
                  (200...299).contains(httpResponse.statusCode) else {
                let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
                throw PaymentClientError.invalidResponse(statusCode: statusCode)
            }

            return try JSONDecoder().decode(PaymentResponse.self, from: data)
        } catch let error as PaymentClientError {
            throw error
        } catch let error as DecodingError {
            throw PaymentClientError.decodingError(error)
        } catch {
            throw PaymentClientError.networkError(error)
        }
    }
}
