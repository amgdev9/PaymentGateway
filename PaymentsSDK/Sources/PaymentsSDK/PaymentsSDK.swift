import Foundation

@MainActor
public struct PaymentsSDK {

    /// A SwiftUI view that presents a payment form for collecting card details.
    /// - Parameter config: The payment configuration containing API keys and URLs.
    /// - Parameter idempotencyKey: Unique key for idempotent requests.
    /// - Parameter onPaymentComplete: Callback invoked when the payment flow completes with the result.
    public static func formView(
        config: PaymentConfig,
        idempotencyKey: String,
        onPaymentComplete: @escaping (PaymentResult) -> Void
    ) -> PaymentFormView {
        .init(
            viewModel: formViewModel(config: config),
            idempotencyKey: idempotencyKey,
            onPaymentComplete: onPaymentComplete
        )
    }

    static func formViewModel(config: PaymentConfig) -> PaymentFormViewModel {
        .init(config: config, paymentClient: paymentClient(config: config))
    }

    static func paymentClient(config: PaymentConfig) -> PaymentClient {
        .init(
            baseURL: config.baseURL,
            publicApiKey: config.publicApiKey,
            secretApiKey: config.secretApiKey,
            networkClient: networkClient()
        )
    }

    static func networkClient() -> NetworkClient {
        .init(session: .shared)
    }
}
