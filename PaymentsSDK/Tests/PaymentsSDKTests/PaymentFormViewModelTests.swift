@testable import PaymentsSDK
import XCTest
import Combine

enum MockScenario: String {
    case success
    case tokenApiFailure
    case paymentApiFailure
}

@MainActor
final class PaymentFormViewModelTests: XCTestCase {
    private func scenario(_ mockScenario: MockScenario) -> PaymentFormViewModel {
        let config = PaymentConfig(
            publicApiKey: "pk_test_123",
            secretApiKey: "sk_test_456",
            baseURL: "https://api.test.com",
            deepLinkScheme: "paymentgateway"
        )

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        configuration.httpAdditionalHeaders = [
            "X-Mock-Scenario": mockScenario.rawValue
        ]
        let mockSession = URLSession(configuration: configuration)

        let viewModel = PaymentFormViewModel(config: config, session: mockSession)
        return viewModel
    }

    func testPerformPaymentWithSuccessDeepLink() async {
        // Arrange
        var cancellables = Set<AnyCancellable>()
        let viewModel = scenario(.success)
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

        defer { cancellables.removeAll() }

        // Act & Assert
        viewModel.cardNumber = "4242 4242 4242 4242"
        viewModel.expiryDate = Self.nextYearExpiryDate()
        viewModel.cvv = "123"

        XCTAssertTrue(viewModel.isFormValid, "Form should be valid with test data")

        viewModel.performPayment()

        await fulfillment(of: [browserUrlExpectation], timeout: 2)

        XCTAssertNotNil(viewModel.browserUrl, "browserUrl should be set for 3DS redirect")
        XCTAssertFalse(viewModel.showSuccessSheet, "showSuccessSheet should be false before deep link")

        viewModel.handleCustomURL(successDeepLink)

        XCTAssertTrue(viewModel.showSuccessSheet, "showSuccessSheet should be true after success deep link")
    }

    func testPerformPaymentWithFailureDeepLink() async {
        // Arrange
        var cancellables = Set<AnyCancellable>()
        let viewModel = scenario(.success)
        let failureDeepLink = URL(string: "paymentgateway:///payments/fail")!

        let browserUrlExpectation = XCTestExpectation(description: "browserUrl is set")
        viewModel.$browserUrl
            .dropFirst()
            .sink { url in
                if url != nil {
                    browserUrlExpectation.fulfill()
                }
            }
            .store(in: &cancellables)

        defer { cancellables.removeAll() }

        viewModel.cardNumber = "4242 4242 4242 4242"
        viewModel.expiryDate = Self.nextYearExpiryDate()
        viewModel.cvv = "123"

        // Act
        viewModel.performPayment()

        await fulfillment(of: [browserUrlExpectation], timeout: 2)

        XCTAssertNotNil(viewModel.browserUrl, "browserUrl should be set for 3DS redirect")
        XCTAssertFalse(viewModel.showErrorSheet, "showErrorSheet should be false before deep link")

        viewModel.handleCustomURL(failureDeepLink)

        // Assert
        XCTAssertTrue(viewModel.showErrorSheet, "showErrorSheet should be true after failure deep link")
        XCTAssertFalse(viewModel.showSuccessSheet, "showSuccessSheet should be false on failure")
    }

    func testPerformPaymentWithTokenApiFailure() async {
        // Arrange
        var cancellables = Set<AnyCancellable>()
        let viewModel = scenario(.tokenApiFailure)

        let errorAlertExpectation = XCTestExpectation(description: "errorAlert is shown")
        viewModel.$showErrorAlert
            .dropFirst()
            .sink { showError in
                if showError {
                    errorAlertExpectation.fulfill()
                }
            }
            .store(in: &cancellables)

        defer { cancellables.removeAll() }

        // Act
        viewModel.cardNumber = "4242 4242 4242 4242"
        viewModel.expiryDate = Self.nextYearExpiryDate()
        viewModel.cvv = "123"

        viewModel.performPayment()

        // Assert
        await fulfillment(of: [errorAlertExpectation], timeout: 2)

        XCTAssertTrue(viewModel.showErrorAlert, "showErrorAlert should be true on token API failure")
        XCTAssertNil(viewModel.browserUrl, "browserUrl should not be set on failure")
        XCTAssertFalse(viewModel.showSuccessSheet, "showSuccessSheet should be false on failure")
    }

    func testPerformPaymentWithPaymentApiFailure() async {
        // Arrange
        var cancellables = Set<AnyCancellable>()
        let viewModel = scenario(.paymentApiFailure)

        let errorAlertExpectation = XCTestExpectation(description: "errorAlert is shown")
        viewModel.$showErrorAlert
            .dropFirst()
            .sink { showError in
                if showError {
                    errorAlertExpectation.fulfill()
                }
            }
            .store(in: &cancellables)

        defer { cancellables.removeAll() }

        // Act
        viewModel.cardNumber = "4242 4242 4242 4242"
        viewModel.expiryDate = Self.nextYearExpiryDate()
        viewModel.cvv = "123"

        viewModel.performPayment()

        // Assert
        await fulfillment(of: [errorAlertExpectation], timeout: 2)

        XCTAssertTrue(viewModel.showErrorAlert, "showErrorAlert should be true on payment API failure")
        XCTAssertNil(viewModel.browserUrl, "browserUrl should not be set on failure")
        XCTAssertFalse(viewModel.showSuccessSheet, "showSuccessSheet should be false on failure")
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
        let scenarioString = request.value(forHTTPHeaderField: "X-Mock-Scenario") ?? MockScenario.success.rawValue
        let scenario = MockScenario(rawValue: scenarioString) ?? .success

        do {
            let statusCode: Int
            var data: Data?

            if request.url?.path.contains("tokens") == true {
                statusCode = scenario == .tokenApiFailure ? 500 : 200
                if statusCode == 200 {
                    data = try JSONEncoder().encode(CardTokenResponse(token: "card_tok_123"))
                }
            } else {
                statusCode = scenario == .paymentApiFailure ? 500 : 200
                if statusCode == 200 {
                    data = try JSONEncoder().encode(PaymentResponse(
                        status: .pending,
                        links: Links(redirect: Redirect(href: "https://3ds.example.com/auth"))
                    ))
                }
            }

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: statusCode,
                httpVersion: nil,
                headerFields: nil
            )!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            if let data {
                client?.urlProtocol(self, didLoad: data)
            }
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
