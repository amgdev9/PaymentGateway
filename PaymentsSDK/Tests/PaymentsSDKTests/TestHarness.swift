@testable import PaymentsSDK
import Foundation

final class TestHarness: PaymentsSDK {
    let mockNetworkClient = MockNetworkClient()

    init() {
        super.init(
            config: .init(
                publicApiKey: "pk_sbox_test",
                secretApiKey: "sk_sbox_test",
                baseURL: "https://test.api.sandbox.checkout.com",
                deepLinkScheme: "paymentgateway"
            )
        )
    }

    override func networkClient() -> any NetworkClient {
        mockNetworkClient
    }
}

@MainActor
final class MockNetworkClient: NetworkClient {
    var expectedPaymentToken = "expectedPaymentToken"
    var isTokenEndpointAvailable = true
    var isPaymentEndpointAvailable = true

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let statusCode: Int
        var data: Data?

        if request.url?.path.contains("tokens") == true {
            statusCode = isTokenEndpointAvailable ? 200 : 500
            if statusCode == 200 {
                let dateFormatter = ISO8601DateFormatter()
                dateFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                let futureDate = Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()
                let expiresOn = dateFormatter.string(from: futureDate)
                data = try? JSONEncoder().encode(CardTokenResponse(token: expectedPaymentToken, expiresOn: expiresOn))
            }
        } else {
            if !isPaymentEndpointAvailable {
                statusCode = 500
            } else if let requestBody = request.httpBody,
               let json = try? JSONSerialization.jsonObject(with: requestBody) as? [String: Any],
               let source = json["source"] as? [String: Any],
               let token = source["token"] as? String,
               token == expectedPaymentToken {
                statusCode = 200
                data = try? JSONEncoder().encode(PaymentResponse(
                    status: .pending,
                    links: Links(redirect: Redirect(href: "https://3ds.example.com/auth"))
                ))
            } else {
                statusCode = 401
            }
        }

        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: statusCode,
            httpVersion: nil,
            headerFields: nil
        )!

        return (data ?? Data(), response)
    }
}
