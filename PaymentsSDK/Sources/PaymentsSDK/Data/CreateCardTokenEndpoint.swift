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

extension PaymentClient {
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
}
