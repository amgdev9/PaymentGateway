import Foundation

struct CardTokenRequest: Codable {
    let type: String
    let number: String
    let expiryMonth: Int
    let expiryYear: Int
    let cvv: String

    enum CodingKeys: String, CodingKey {
        case type
        case number
        case expiryMonth = "expiry_month"
        case expiryYear = "expiry_year"
        case cvv
    }
}

struct CardTokenResponse: Codable {
    let token: String
}

extension PaymentClient {
    func createCardToken(request: CardTokenRequest) async throws -> CardTokenResponse {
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
