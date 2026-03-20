@testable import PaymentsSDK
import XCTest
import Combine

@MainActor
final class PaymentFormViewModelTests: XCTestCase {
    private func scenario() -> PaymentFormViewModel {
        let config = PaymentConfig(
            publicApiKey: "pk_test_123",
            secretApiKey: "sk_test_456",
            baseURL: "https://api.test.com",
            deepLinkScheme: "paymentgateway"
        )

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        let mockSession = URLSession(configuration: configuration)

        let viewModel = PaymentFormViewModel(config: config, session: mockSession)
        return viewModel
    }

    func testPerformPaymentWithSuccessDeepLink() async {
        // Arrange
        var cancellables = Set<AnyCancellable>()
        let viewModel = scenario()
        let successDeepLink = URL(string: "paymentgateway:///payments/success")!
        let browserUrlExpectation = XCTestExpectation(description: "browserUrl is set")
        viewModel.$browserUrl
            .dropFirst()
            .sink { url in
                if url != nil {
                    browserUrlExpectation.fulfill()
                }
            }
            .store(in: &cancellables)

        defer {
            cancellables.removeAll()
        }

        // Act & Assert
        viewModel.cardNumber = "4242 4242 4242 4242"
        viewModel.expiryDate = Self.nextYearExpiryDate()
        viewModel.cvv = "123"
        viewModel.performPayment()

        await fulfillment(of: [browserUrlExpectation], timeout: 2)
        XCTAssertNotNil(viewModel.browserUrl, "browserUrl should be set for 3DS redirect")
        XCTAssertFalse(viewModel.showSuccessSheet, "showSuccessSheet should be false before deep link")

        viewModel.handleCustomURL(successDeepLink)

        XCTAssertTrue(viewModel.showSuccessSheet, "showSuccessSheet should be true after success deep link")
    }

    private static func nextYearExpiryDate() -> String {
        let calendar = Calendar.current
        let nextYear = calendar.component(.year, from: Date()) + 1
        return "12/\(String(nextYear).suffix(2))"
    }
}

private class MockURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool {
        return true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        return request
    }

    override func startLoading() {
        do {
            let (response, data) = try handler()
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
    
    private func handler() throws -> (HTTPURLResponse, Data) {
        if request.url?.path.contains("tokens") == true {
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )!
            let body = CardTokenResponse(token: "card_tok_123")
            let data = try JSONEncoder().encode(body)
            return (response, data)
        } else {
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )!
            let paymentResponse = PaymentResponse(
                status: .pending,
                links: Links(redirect: Redirect(href: "https://3ds.example.com/auth"))
            )
            let data = try JSONEncoder().encode(paymentResponse)
            return (response, data)
        }
    }
}
