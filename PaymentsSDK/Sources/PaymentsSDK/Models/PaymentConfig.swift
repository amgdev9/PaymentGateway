/// Configuration parameters for the payment form.
/// - Parameter publicApiKey: The public API key for client-side operations.
/// - Parameter secretApiKey: The secret API key for server-side operations.
///   In production, this should be managed by a server, not the SDK.
/// - Parameter baseURL: The base URL for the payment API.
/// - Parameter deepLinkScheme: The URL scheme for deep linking after payment
///   completion. Must be configured in Xcode - supports custom schemes and universal links.
public struct PaymentConfig: Sendable {
    public let publicApiKey: String
    public let secretApiKey: String
    public let baseURL: String
    public let deepLinkScheme: String

    public init(
        publicApiKey: String,
        secretApiKey: String,
        baseURL: String,
        deepLinkScheme: String
    ) {
        self.publicApiKey = publicApiKey
        self.secretApiKey = secretApiKey
        self.baseURL = baseURL
        self.deepLinkScheme = deepLinkScheme
    }
}
