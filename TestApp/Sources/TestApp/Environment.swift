import PaymentsSDK

struct Environment {
    let paymentConfig: PaymentConfig
}

// We can define environments for the test app using compilation flags
#if DEBUG
let appConfig = Environment(paymentConfig: .init(
    publicApiKey: "pk_sbox_gnrjo6pl5azfmgdnrfrbbejo7ev",
    secretApiKey: "sk_sbox_bvzfhwhivsgi33smfjjeb6t64i4",
    baseURL: "https://khiiqvnx.api.sandbox.checkout.com",
    deepLinkScheme: "paymentgateway"
))
#else
let appConfig = Environment(paymentConfig: .init(
    publicApiKey: "pk_sbox_other",
    secretApiKey: "sk_sbox_other",
    baseURL: "https://production.api.sandbox.checkout.com",
    deepLinkScheme: "paymentgateway"
))
#endif
