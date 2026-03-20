# PaymentGateway

A secure payment checkout flow with 3D Secure (3DS) authentication built with SwiftUI for Xcode.

## Requirements

- **Minimum iOS**: 15.0
- **Xcode**: 26.1.1

## Architecture

The SDK follows a clean architecture pattern with three main layers:

- **Data**: API clients and network endpoints for card tokenization and payment processing
- **Presentation**: ViewModels and card brand validators for business logic
- **Views**: SwiftUI components for the payment form, success, and error states

## Features

- **3D Secure Authentication**: Complete 3DS flow with redirect handling via deep links
- **Card Brand Detection**: Automatic detection of Visa and Mastercard with visual feedback
- **Input Validation**: Luhn algorithm validation for card numbers, expiry date validation, CVV validation
- **SwiftUI Interface**: Modern declarative UI with native iOS feel
- **Unit Tests**: Comprehensive test coverage for payment flow scenarios
- **Accessibility**: Full VoiceOver support and Dynamic Type compatibility
- **Localization**: English language support with localized strings
- **SwiftLint**: Code quality enforcement

## Usage

```swift
import PaymentsSDK

PaymentFormView(
    config: PaymentConfig(
        publicApiKey: "pk_...",
        secretApiKey: "sk_...",
        baseURL: "https://api.example.com",
        deepLinkScheme: "myapp"
    ),
    onPaymentComplete: { result in
        // Handle result
    }
)
```

## Payment Flow

1. User enters card details (card number, expiry date, CVV)
2. Card brand is automatically detected (Visa/Mastercard)
3. On form submission, a card token is created
4. A payment is initiated with the token
5. If 3DS is required, the user is redirected to the issuer's page
6. On authentication completion, the deep link handles the result
7. Success or error view is displayed
