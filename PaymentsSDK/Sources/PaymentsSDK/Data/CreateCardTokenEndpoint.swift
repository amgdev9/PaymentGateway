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
    let expiresOn: String

    enum CodingKeys: String, CodingKey {
        case token
        case expiresOn = "expires_on"
    }
}

extension PaymentClient {
    func createCardToken(request: CardTokenRequest) async throws -> PaymentToken {
        guard let url = URL(string: "\(baseURL)/tokens") else {
            throw PaymentClientError.invalidURL
        }

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("Bearer \(publicApiKey)", forHTTPHeaderField: "Authorization")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = try JSONEncoder().encode(request)

        do {
            let (data, response) = try await networkClient.data(for: urlRequest)

            guard let httpResponse = response as? HTTPURLResponse,
                  (200...299).contains(httpResponse.statusCode) else {
                let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
                throw PaymentClientError.invalidResponse(statusCode: statusCode)
            }

            let cardTokenResponse = try JSONDecoder().decode(CardTokenResponse.self, from: data)

            let expiresOn = try parseDate(cardTokenResponse.expiresOn)

            return PaymentToken(
                token: cardTokenResponse.token,
                expiresOn: expiresOn
            )
        } catch let error as PaymentClientError {
            throw error
        } catch let error as DecodingError {
            throw PaymentClientError.decodingError(error)
        } catch {
            throw PaymentClientError.networkError(error)
        }
    }

    private func parseDate(_ dateString: String) throws -> Date {
        let dateFormatter = ISO8601DateFormatter()
        dateFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var expiresOn = dateFormatter.date(from: dateString)

        if expiresOn == nil {
            dateFormatter.formatOptions = [.withInternetDateTime]
            expiresOn = dateFormatter.date(from: dateString)
        }

        guard let validExpiresOn = expiresOn else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(
                    codingPath: [],
                    debugDescription: "Invalid date format for expires_on"
                )
            )
        }

        return validExpiresOn
    }
}
