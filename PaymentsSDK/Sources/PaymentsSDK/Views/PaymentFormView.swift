import SwiftUI

/// Configuration parameters for the payment form.
/// - Parameter publicApiKey: The public API key for client-side operations.
/// - Parameter secretApiKey: The secret API key for server-side operations.
///   In production, this should be managed by a server, not the SDK.
/// - Parameter baseURL: The base URL for the payment API.
/// - Parameter deepLinkScheme: The URL scheme for deep linking after payment
///   completion. Must be configured in Xcode - supports custom schemes and universal links.
public struct PaymentConfig {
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

/// Represents the outcome of a payment operation.
/// - `success`: The payment was completed successfully.
/// - `failure`: The payment failed due to an error.
/// - `cancelled`: The user cancelled the payment flow.
public enum PaymentResult {
    case success
    case failure
    case cancelled
}

/// A SwiftUI view that presents a payment form for collecting card details.
/// - Parameter config: The payment configuration containing API keys and URLs.
/// - Parameter onPaymentComplete: Callback invoked when the payment flow completes with the result.
public struct PaymentFormView: View {
    @StateObject private var viewModel: PaymentFormViewModel

    private let config: PaymentConfig
    private let onPaymentComplete: (PaymentResult) -> Void

    public init(
        config: PaymentConfig,
        onPaymentComplete: @escaping (PaymentResult) -> Void
    ) {
        self.config = config
        self.onPaymentComplete = onPaymentComplete

        // A proper DI graph should be created for scalability
        // For now we do the object plumbing here
        _viewModel = StateObject(wrappedValue: PaymentFormViewModel(
            config: config,
            paymentClient: .init(
                baseURL: config.baseURL,
                publicApiKey: config.publicApiKey,
                secretApiKey: config.secretApiKey,
                session: .init(configuration: .default)
            )
        ))
    }

    public var body: some View {
        VStack(spacing: 24) {
            HStack {
                Button(
                    action: { onPaymentComplete(.cancelled) },
                    label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 32, height: 32)
                            .background(Color(.systemGray6))
                            .clipShape(Circle())
                    }
                )
                Spacer()
            }
            .padding(.horizontal, 24)

            ScrollView {
                headerSection

                VStack(spacing: 16) {
                    cardNumberField
                    expiryDateField
                    cvvField
                }
                .padding(.horizontal, 24)

                Spacer()
            }
            .onTapGesture {
                UIApplication.shared.sendAction(
                    #selector(UIResponder.resignFirstResponder),
                    to: nil, from: nil, for: nil
                )
            }

            payButton
        }
        .padding(.top, 40)
        .background(Color(red: 0.98, green: 0.98, blue: 0.99))
        .fullScreenCover(isPresented: $viewModel.showSuccessSheet) {
            PaymentSuccessView(onDone: {
                onPaymentComplete(.success)
            })
        }
        .alert(
            "payment_form.error.title".localized,
            isPresented: $viewModel.showErrorAlert,
            actions: {
                Button("payment_form.error.ok_button".localized) {
                    onPaymentComplete(.cancelled)
                }
            },
            message: {
                Text("payment_form.error.generic_message".localized)
            }
        )
        .fullScreenCover(isPresented: $viewModel.showErrorSheet) {
            PaymentErrorView(onClose: {
                onPaymentComplete(.failure)
            })
        }
        .fullScreenCover(isPresented: Binding(
            get: { viewModel.browserUrl != nil },
            set: { if !$0 { viewModel.browserUrl = nil } }
        )) {
            if let url = viewModel.browserUrl {
                SafariView(url: url) {
                    viewModel.browserUrl = nil
                }
                .ignoresSafeArea()
            }
        }
        .onOpenURL(perform: viewModel.handleCustomURL)
    }
}

private extension PaymentFormView {
    var headerSection: some View {
        VStack(spacing: 8) {
            Image(systemName: "creditcard.fill")
                .font(.system(size: 48))
                .foregroundStyle(
                    .linearGradient(
                        colors: [
                            Color(red: 0.13, green: 0.44, blue: 0.87),
                            Color(red: 0.32, green: 0.67, blue: 0.95)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Text("payment_form.title".localized)
                .font(.title2.bold())
                .foregroundStyle(.primary)
        }
        .padding(.bottom, 24)
    }

    var cardNumberField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("payment_form.card_number.label".localized)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                TextField("payment_form.card_number.placeholder".localized, text: $viewModel.cardNumber)
                    .keyboardType(.numberPad)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(16)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(
                                viewModel.isValidCardNumber ?
                                    Color.green.opacity(0.5) :
                                    Color.gray.opacity(0.2),
                                lineWidth: 1
                            )
                    )
                    .onChange(of: viewModel.cardNumber) { _ in
                        viewModel.formatCardNumber()
                    }

                if let imageName = cardBrandImageName {
                    Image(resource: imageName, ofType: "png")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 48, height: 32)
                        .accessibilityLabel(cardBrandAccessibilityLabel)
                }
            }

            Text("payment_form.card_number.validation_hint".localized)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    var cardBrandImageName: String? {
        switch viewModel.cardBrand {
        case .visa: return "visa"
        case .mastercard: return "mastercard"
        case .unknown: return nil
        }
    }

    var cardBrandAccessibilityLabel: String {
        switch viewModel.cardBrand {
        case .visa: return "payment_form.card_number.brand.visa".localized
        case .mastercard: return "payment_form.card_number.brand.mastercard".localized
        case .unknown: return ""
        }
    }

    var expiryDateField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("payment_form.expiry_date.label".localized)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            TextField("payment_form.expiry_date.placeholder".localized, text: $viewModel.expiryDate)
                .keyboardType(.numberPad)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(16)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(
                            viewModel.isValidExpiryDate ?
                                Color.green.opacity(0.5) :
                                Color.gray.opacity(0.2),
                            lineWidth: 1
                        )
                )
                .onChange(of: viewModel.expiryDate) { _ in
                    viewModel.formatExpiryDate()
                }

            Text("payment_form.expiry_date.validation_hint".localized)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    var cvvField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("payment_form.cvv.label".localized)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            SecureField("payment_form.cvv.placeholder".localized, text: $viewModel.cvv)
                .keyboardType(.numberPad)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(16)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(
                            viewModel.isValidCVV ?
                                Color.green.opacity(0.5) :
                                Color.gray.opacity(0.2),
                            lineWidth: 1
                        )
                )
                .onChange(of: viewModel.cvv) { _ in
                    viewModel.formatCVV()
                }

            Text("payment_form.cvv.validation_hint".localized)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    var payButton: some View {
        Button(action: viewModel.performPayment) {
            HStack(spacing: 8) {
                if viewModel.isProcessing {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                } else {
                    Image(systemName: "lock.fill")
                    Text("payment_form.pay_button".localized)
                        .font(.headline.weight(.semibold))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(
                viewModel.isFormValid ?
                    Color(red: 0.13, green: 0.44, blue: 0.87) :
                    Color.gray.opacity(0.3)
            )
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(
                color: viewModel.isFormValid ?
                    Color(red: 0.13, green: 0.44, blue: 0.87).opacity(0.3) :
                    .clear,
                radius: 8,
                y: 4
            )
        }
        .disabled(!viewModel.isFormValid || viewModel.isProcessing)
        .padding(.horizontal, 24)
        .padding(.bottom, 32)
    }
}

#Preview {
    PaymentFormView(config: PaymentConfig(
        publicApiKey: "pk_sbox_gnrjo6pl5azfmgdnrfrbbejo7ev",
        secretApiKey: "sk_sbox_bvzfhwhivsgi33smfjjeb6t64i4",
        baseURL: "https://khiiqvnx.api.sandbox.checkout.com",
        deepLinkScheme: "paymentgateway"
    ), onPaymentComplete: { _ in })
}
