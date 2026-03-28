@testable import PaymentsSDK
import XCTest
import Combine

@MainActor
// swiftlint:disable:next type_body_length
final class PaymentFormViewModelTests: XCTestCase {
    var testHarness: TestHarness!
    var viewModel: PaymentFormViewModel!

    override func setUp() async throws {
        testHarness = TestHarness()
        viewModel = testHarness.formViewModel()
    }

    func testPerformPaymentWithSuccessDeepLink() async {
        // Arrange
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
        testHarness.mockNetworkClient.isTokenEndpointAvailable = false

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
        testHarness.mockNetworkClient.isPaymentEndpointAvailable = false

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
        testHarness.mockNetworkClient.isPaymentEndpointAvailable = false

        viewModel.cardNumber = "4242 4242 4242 4242"
        viewModel.expiryDate = nextYearExpiryDate()
        viewModel.cvv = "123"

        let idempotencyKey = UUID().uuidString

        // Act & Assert
        await viewModel.performPayment(idempotencyKey: idempotencyKey)

        XCTAssertTrue(viewModel.showErrorAlert, "showErrorAlert should be true on payment API failure")
        XCTAssertNil(viewModel.browserUrl, "browserUrl should not be set on failure")

        viewModel.showErrorAlert = false
        testHarness.mockNetworkClient.isTokenEndpointAvailable = false  // It shouldn't be called now
        testHarness.mockNetworkClient.isPaymentEndpointAvailable = true

        await viewModel.performPayment(idempotencyKey: idempotencyKey)

        XCTAssertNotNil(viewModel.browserUrl, "browserUrl should be set for 3DS redirect on retry")
        XCTAssertFalse(viewModel.showErrorAlert, "showErrorAlert should be false on retry success")
        XCTAssertFalse(viewModel.showSuccessSheet, "showSuccessSheet should be false before deep link")
    }

    func testPerformPaymentRetriesAndRenewExpiredToken() async {
        // Arrange
        testHarness.mockNetworkClient.isPaymentEndpointAvailable = false
        testHarness.mockNetworkClient.tokenExpiryDate = Calendar.current.date(byAdding: .day, value: -1, to: Date())

        viewModel.cardNumber = "4242 4242 4242 4242"
        viewModel.expiryDate = nextYearExpiryDate()
        viewModel.cvv = "123"

        let idempotencyKey = UUID().uuidString

        // Act & Assert
        await viewModel.performPayment(idempotencyKey: idempotencyKey)

        XCTAssertTrue(viewModel.showErrorAlert, "showErrorAlert should be true on payment API failure")
        XCTAssertNil(viewModel.browserUrl, "browserUrl should not be set on failure")

        viewModel.showErrorAlert = false
        testHarness.mockNetworkClient.tokenExpiryDate = Calendar.current.date(byAdding: .year, value: 1, to: Date())
        testHarness.mockNetworkClient.expectedPaymentToken = "newRenewedToken"
        testHarness.mockNetworkClient.isPaymentEndpointAvailable = true

        await viewModel.performPayment(idempotencyKey: idempotencyKey)

        XCTAssertNotNil(viewModel.browserUrl, "browserUrl should be set for 3DS redirect on retry")
        XCTAssertFalse(viewModel.showErrorAlert, "showErrorAlert should be false on retry success")
        XCTAssertFalse(viewModel.showSuccessSheet, "showSuccessSheet should be false before deep link")
        XCTAssertEqual(
            testHarness.mockNetworkClient.expectedPaymentToken, "newRenewedToken",
            "Token should be renewed with new value"
        )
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
            // Arrange
            viewModel.cardNumber = testCase.cardNumber
            viewModel.expiryDate = testCase.expiryDate
            viewModel.cvv = testCase.cvv

            // Act
            await viewModel.performPayment(idempotencyKey: UUID().uuidString)

            // Assert
            XCTAssertFalse(viewModel.isFormValid, "Form should be invalid for case: \(testCase.name)")
            XCTAssertNil(viewModel.browserUrl, "browserUrl should be nil for case: \(testCase.name)")
        }
    }

    private struct CardBrandTestCase {
        let name: String
        let cardNumber: String
        let expectedBrand: CardBrand
    }

    // swiftlint:disable:next function_body_length
    func testCardBrandDetection() async {
        let testCases: [CardBrandTestCase] = [
            CardBrandTestCase(
                name: "visa_4prefix",
                cardNumber: "4242 4242 4242 4242",
                expectedBrand: .visa
            ),
            CardBrandTestCase(
                name: "visa_4prefix_alt",
                cardNumber: "4111 1111 1111 1111",
                expectedBrand: .visa
            ),
            CardBrandTestCase(
                name: "mastercard_51prefix",
                cardNumber: "5111 1111 1111 1111",
                expectedBrand: .mastercard
            ),
            CardBrandTestCase(
                name: "mastercard_52prefix",
                cardNumber: "5222 2222 2222 2222",
                expectedBrand: .mastercard
            ),
            CardBrandTestCase(
                name: "mastercard_53prefix",
                cardNumber: "5333 3333 3333 3333",
                expectedBrand: .mastercard
            ),
            CardBrandTestCase(
                name: "mastercard_54prefix",
                cardNumber: "5444 4444 4444 4444",
                expectedBrand: .mastercard
            ),
            CardBrandTestCase(
                name: "mastercard_55prefix",
                cardNumber: "5555 5555 5555 5555",
                expectedBrand: .mastercard
            ),
            CardBrandTestCase(
                name: "mastercard_2221prefix",
                cardNumber: "2221 0000 0000 0000",
                expectedBrand: .mastercard
            ),
            CardBrandTestCase(
                name: "mastercard_2720prefix",
                cardNumber: "2720 9999 9999 9999",
                expectedBrand: .mastercard
            ),
            CardBrandTestCase(
                name: "unknown",
                cardNumber: "1234 5678 9012 3456",
                expectedBrand: .unknown
            ),
            CardBrandTestCase(
                name: "amex",
                cardNumber: "3782 822463 10005",
                expectedBrand: .unknown
            ),
            CardBrandTestCase(
                name: "discover",
                cardNumber: "6011 1111 1111 1117",
                expectedBrand: .unknown
            )
        ]

        for testCase in testCases {
            // Arrange
            viewModel.cardNumber = testCase.cardNumber

            // Assert
            XCTAssertEqual(
                viewModel.cardBrand, testCase.expectedBrand,
                "Card brand should be \(testCase.expectedBrand) for case: \(testCase.name)"
            )
        }
    }

    private struct InputBoundaryTestCase {
        let name: String
        let input: String
        let expectedOutput: String
    }

    func testCardNumberInputBoundaries() async {
        let testCases: [InputBoundaryTestCase] = [
            InputBoundaryTestCase(
                name: "max16Digits",
                input: "42424242424242421234",
                expectedOutput: "4242 4242 4242 4242"
            ),
            InputBoundaryTestCase(
                name: "exact16Digits",
                input: "4242424242424242",
                expectedOutput: "4242 4242 4242 4242"
            ),
            InputBoundaryTestCase(name: "lessThan16Digits", input: "424242424242", expectedOutput: "4242 4242 4242"),
            InputBoundaryTestCase(
                name: "withSpaces",
                input: "4242 4242 4242 4242",
                expectedOutput: "4242 4242 4242 4242"
            ),
            InputBoundaryTestCase(name: "emptyInput", input: "", expectedOutput: "")
        ]

        for testCase in testCases {
            viewModel.cardNumber = testCase.input
            viewModel.formatCardNumber()
            XCTAssertEqual(
                viewModel.cardNumber, testCase.expectedOutput,
                "Card number should be \(testCase.expectedOutput) for case: \(testCase.name)"
            )
        }
    }

    func testExpiryDateInputBoundaries() async {
        let testCases: [InputBoundaryTestCase] = [
            InputBoundaryTestCase(name: "max4Digits", input: "122525", expectedOutput: "12/25"),
            InputBoundaryTestCase(name: "exact4Digits", input: "1225", expectedOutput: "12/25"),
            InputBoundaryTestCase(name: "lessThan4Digits", input: "125", expectedOutput: "12/5"),
            InputBoundaryTestCase(name: "withSlash", input: "12/25", expectedOutput: "12/25"),
            InputBoundaryTestCase(name: "withLetters", input: "12ab", expectedOutput: "12/"),
            InputBoundaryTestCase(name: "withSpecialChars", input: "12!!", expectedOutput: "12/"),
            InputBoundaryTestCase(name: "emptyInput", input: "", expectedOutput: "")
        ]

        for testCase in testCases {
            viewModel.expiryDate = testCase.input
            viewModel.formatExpiryDate()
            XCTAssertEqual(
                viewModel.expiryDate, testCase.expectedOutput,
                "Expiry date should be \(testCase.expectedOutput) for case: \(testCase.name)"
            )
        }
    }

    func testCVVInputBoundaries() async {
        let testCases: [InputBoundaryTestCase] = [
            InputBoundaryTestCase(name: "max4Digits", input: "12345", expectedOutput: "1234"),
            InputBoundaryTestCase(name: "exact4Digits", input: "1234", expectedOutput: "1234"),
            InputBoundaryTestCase(name: "exact3Digits", input: "123", expectedOutput: "123"),
            InputBoundaryTestCase(name: "withLetters", input: "12ab", expectedOutput: "12"),
            InputBoundaryTestCase(name: "withSpecialChars", input: "12!@", expectedOutput: "12"),
            InputBoundaryTestCase(name: "emptyInput", input: "", expectedOutput: "")
        ]

        for testCase in testCases {
            viewModel.cvv = testCase.input
            viewModel.formatCVV()
            XCTAssertEqual(
                viewModel.cvv, testCase.expectedOutput,
                "CVV should be \(testCase.expectedOutput) for case: \(testCase.name)"
            )
        }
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
