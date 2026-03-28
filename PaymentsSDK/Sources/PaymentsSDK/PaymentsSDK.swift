import Foundation

@MainActor
public class PaymentsSDK {

    private let config: PaymentConfig

    /// Build a new PaymentsSDK
    /// - Parameter config: The payment configuration containing API keys and URLs.
    public init(config: PaymentConfig) {
        self.config = config
    }

    /// A SwiftUI view that presents a payment form for collecting card details.
    /// - Parameter idempotencyKey: Unique key for idempotent requests.
    /// - Parameter onPaymentComplete: Callback invoked when the payment flow completes with the result.
    public func formView(
        idempotencyKey: String,
        onPaymentComplete: @escaping (PaymentResult) -> Void
    ) -> PaymentFormView {
        .init(
            viewModel: formViewModel(),
            idempotencyKey: idempotencyKey,
            onPaymentComplete: onPaymentComplete
        )
    }

    func formViewModel() -> PaymentFormViewModel {
        .init(config: config, paymentClient: paymentClient())
    }

    func paymentClient() -> PaymentClient {
        .init(
            baseURL: config.baseURL,
            publicApiKey: config.publicApiKey,
            secretApiKey: config.secretApiKey,
            networkClient: networkClient()
        )
    }

    func networkClient() -> NetworkClient {
        ProductionNetworkClient(session: .shared)
    }
}
