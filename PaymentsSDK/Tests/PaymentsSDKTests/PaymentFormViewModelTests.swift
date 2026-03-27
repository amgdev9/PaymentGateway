@testable import PaymentsSDK
import XCTest
import Combine

@MainActor
final class PaymentFormViewModelTests: XCTestCase {
    private func scenario(_ mockScenario: ScenarioController.Scenario) -> (PaymentFormViewModel, ScenarioController) {
        let config = PaymentConfig(
            publicApiKey: "pk_test_123",
            secretApiKey: "sk_test_456",
            baseURL: "https://api.test.com",
            deepLinkScheme: "paymentgateway"
        )

        let scenarioController = ScenarioController(scenario: mockScenario)

        let interceptor: RequestInterceptor = { request in
            let (data, response) = await scenarioController.response(for: request)
            return (data, response)
        }

        let viewModel = PaymentFormViewModel(
            config: config,
            paymentClient: .init(
                baseURL: config.baseURL,
                publicApiKey: config.publicApiKey,
                secretApiKey: config.secretApiKey,
                networkClient: .init(session: .init(configuration: .ephemeral), interceptors: [interceptor])
            )
        )

        return (viewModel, scenarioController)
    }

    func testPerformPaymentWithSuccessDeepLink() async {
        // Arrange
        let (viewModel, _) = scenario(.success(expectedPaymentToken: "expected_token"))
        let successDeepLink = URL(string: "paymentgateway:///payments/success")!

        // Act & Assert
        viewModel.cardNumber = "4242 4242 4242 4242"
        viewModel.expiryDate = nextYearExpiryDate()
        viewModel.cvv = "123"

        XCTAssertTrue(viewModel.isFormValid, "Form should be valid with test data")

        await viewModel.performPayment(idempotencyKey: UUID().uuidString)

        XCTAssertNotNil(viewModel.browserUrl, "browserUrl should be set for 3DS redirect")
        XCTAssertFalse(viewModel.showSuccessSheet, "showSuccessSheet should be false before deep link")

        viewModel.handleCustomURL(successDeepLink)

        XCTAssertTrue(viewModel.showSuccessSheet, "showSuccessSheet should be true after success deep link")
    }

    func testPerformPaymentWithFailureDeepLink() async {
        // Arrange
        let (viewModel, _) = scenario(.success(expectedPaymentToken: "expected_token"))
        let failureDeepLink = URL(string: "paymentgateway:///payments/fail")!

        viewModel.cardNumber = "4242 4242 4242 4242"
        viewModel.expiryDate = nextYearExpiryDate()
        viewModel.cvv = "123"

        // Act
        await viewModel.performPayment(idempotencyKey: UUID().uuidString)

        XCTAssertNotNil(viewModel.browserUrl, "browserUrl should be set for 3DS redirect")
        XCTAssertFalse(viewModel.showErrorSheet, "showErrorSheet should be false before deep link")

        viewModel.handleCustomURL(failureDeepLink)

        // Assert
        XCTAssertTrue(viewModel.showErrorSheet, "showErrorSheet should be true after failure deep link")
        XCTAssertFalse(viewModel.showSuccessSheet, "showSuccessSheet should be false on failure")
    }

    func testPerformPaymentWithTokenApiFailure() async {
        // Arrange
        let (viewModel, _) = scenario(.tokenApiFailure)

        // Act
        viewModel.cardNumber = "4242 4242 4242 4242"
        viewModel.expiryDate = nextYearExpiryDate()
        viewModel.cvv = "123"

        await viewModel.performPayment(idempotencyKey: UUID().uuidString)

        // Assert
        XCTAssertTrue(viewModel.showErrorAlert, "showErrorAlert should be true on token API failure")
        XCTAssertNil(viewModel.browserUrl, "browserUrl should not be set on failure")
        XCTAssertFalse(viewModel.showSuccessSheet, "showSuccessSheet should be false on failure")
    }

    func testPerformPaymentWithPaymentApiFailure() async {
        // Arrange
        let (viewModel, _) = scenario(.paymentApiFailure)

        // Act
        viewModel.cardNumber = "4242 4242 4242 4242"
        viewModel.expiryDate = nextYearExpiryDate()
        viewModel.cvv = "123"

        await viewModel.performPayment(idempotencyKey: UUID().uuidString)

        // Assert
        XCTAssertTrue(viewModel.showErrorAlert, "showErrorAlert should be true on payment API failure")
        XCTAssertNil(viewModel.browserUrl, "browserUrl should not be set on failure")
        XCTAssertFalse(viewModel.showSuccessSheet, "showSuccessSheet should be false on failure")
    }

    func testPerformPaymentRetriesAndSucceedsUsingCachedToken() async {
        // Arrange
        let expectedPaymentToken = ScenarioController.defaultPaymentToken
        let (viewModel, scenarioController) = scenario(.paymentApiFailure)

        viewModel.cardNumber = "4242 4242 4242 4242"
        viewModel.expiryDate = nextYearExpiryDate()
        viewModel.cvv = "123"

        let idempotencyKey = UUID().uuidString

        // Act & Assert
        await viewModel.performPayment(idempotencyKey: idempotencyKey)

        XCTAssertTrue(viewModel.showErrorAlert, "showErrorAlert should be true on payment API failure")
        XCTAssertNil(viewModel.browserUrl, "browserUrl should not be set on failure")

        viewModel.showErrorAlert = false
        await scenarioController.setScenario(.success(expectedPaymentToken: expectedPaymentToken))

        await viewModel.performPayment(idempotencyKey: idempotencyKey)

        XCTAssertNotNil(viewModel.browserUrl, "browserUrl should be set for 3DS redirect on retry")
        XCTAssertFalse(viewModel.showErrorAlert, "showErrorAlert should be false on retry success")
        XCTAssertFalse(viewModel.showSuccessSheet, "showSuccessSheet should be false before deep link")
    }

    private struct InvalidFormCase {
        let name: String
        let cardNumber: String
        let expiryDate: String
        let cvv: String
    }

    func testPerformPaymentNotCalledWhenFormInvalid() async {
        let testCases: [InvalidFormCase] = [
            InvalidFormCase(name: "emptyField", cardNumber: "", expiryDate: "", cvv: ""),
            InvalidFormCase(
                name: "invalidCardNumber", cardNumber: "123",
                expiryDate: nextYearExpiryDate(), cvv: "123"
            ),
            InvalidFormCase(
                name: "tooShortCVV", cardNumber: "4242 4242 4242 4242",
                expiryDate: nextYearExpiryDate(), cvv: "12"
            ),
            InvalidFormCase(
                name: "expiredCard", cardNumber: "4242 4242 4242 4242",
                expiryDate: lastYearExpiryDate(), cvv: "123"
            )
        ]

        for testCase in testCases {
            await runInvalidFormTest(testCase)
        }
    }

    private func runInvalidFormTest(_ testCase: InvalidFormCase) async {
        // Arrange
        let (viewModel, _) = scenario(.success(expectedPaymentToken: "expected_token"))

        viewModel.cardNumber = testCase.cardNumber
        viewModel.expiryDate = testCase.expiryDate
        viewModel.cvv = testCase.cvv

        // Act
        await viewModel.performPayment(idempotencyKey: UUID().uuidString)

        // Assert
        XCTAssertFalse(viewModel.isFormValid, "Form should be invalid for case: \(testCase.name)")
        XCTAssertNil(viewModel.browserUrl, "browserUrl should be nil for case: \(testCase.name)")
    }

    private struct CardBrandTestCase {
        let name: String
        let cardNumber: String
        let expectedBrand: CardBrand
    }

    func testCardBrandDetection() async {
        let testCases: [CardBrandTestCase] = [
            CardBrandTestCase(name: "visa", cardNumber: "4242 4242 4242 4242", expectedBrand: .visa),
            CardBrandTestCase(name: "mastercard", cardNumber: "5555 5555 5555 4444", expectedBrand: .mastercard),
            CardBrandTestCase(name: "unknown", cardNumber: "1234 5678 9012 3456", expectedBrand: .unknown)
        ]

        for testCase in testCases {
            await runCardBrandTest(testCase)
        }
    }

    private func runCardBrandTest(_ testCase: CardBrandTestCase) async {
        // Arrange
        let (viewModel, _) = scenario(.success(expectedPaymentToken: "expected_token"))
        viewModel.cardNumber = testCase.cardNumber

        // Assert
        XCTAssertEqual(
            viewModel.cardBrand, testCase.expectedBrand,
            "Card brand should be \(testCase.expectedBrand) for case: \(testCase.name)"
        )
    }
}

private func nextYearExpiryDate() -> String {
    let calendar = Calendar.current
    let nextYear = calendar.component(.year, from: Date()) + 1
    return "12/\(String(nextYear).suffix(2))"
}

private func lastYearExpiryDate() -> String {
    let calendar = Calendar.current
    let lastYear = calendar.component(.year, from: Date()) - 1
    return "12/\(String(lastYear).suffix(2))"
}

private actor ScenarioController {
    enum Scenario: Equatable {
        case success(expectedPaymentToken: String)
        case tokenApiFailure
        case paymentApiFailure
    }

    static let defaultPaymentToken = "card_tok_123"

    private var scenario: Scenario

    init(scenario: Scenario) {
        self.scenario = scenario
    }

    func setScenario(_ scenario: Scenario) {
        self.scenario = scenario
    }

    func getScenario() -> Scenario {
        scenario
    }

    func response(for request: URLRequest) -> (Data, URLResponse) {
        let statusCode: Int
        var data: Data?

        if request.url?.path.contains("tokens") == true {
            statusCode = scenario == .tokenApiFailure ? 500 : 200
            if statusCode == 200 {
                let expectedToken: String
                if case .success(let token) = scenario {
                    expectedToken = token
                } else {
                    expectedToken = Self.defaultPaymentToken
                }
                let dateFormatter = ISO8601DateFormatter()
                dateFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                let futureDate = Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()
                let expiresOn = dateFormatter.string(from: futureDate)
                data = try? JSONEncoder().encode(CardTokenResponse(token: expectedToken, expiresOn: expiresOn))
            }
        } else {
            if case .success(let expectedToken) = scenario {
                if let requestBody = request.httpBody,
                   let json = try? JSONSerialization.jsonObject(with: requestBody) as? [String: Any],
                   let source = json["source"] as? [String: Any],
                   let token = source["token"] as? String,
                   token == expectedToken {
                    statusCode = 200
                    data = try? JSONEncoder().encode(PaymentResponse(
                        status: .pending,
                        links: Links(redirect: Redirect(href: "https://3ds.example.com/auth"))
                    ))
                } else {
                    statusCode = 401
                }
            } else {
                statusCode = 500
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
