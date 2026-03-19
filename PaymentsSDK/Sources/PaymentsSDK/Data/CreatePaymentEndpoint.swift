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
    let `3ds`: ThreeDS
    let successUrl: String
    let failureUrl: String

    enum CodingKeys: String, CodingKey {
        case source
        case amount
        case currency
        case `3ds` = "3ds"
        case successUrl = "success_url"
        case failureUrl = "failure_url"
    }
}

struct PaymentResponse: Codable {
    let status: String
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

extension PaymentClient {
    func createPayment(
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
