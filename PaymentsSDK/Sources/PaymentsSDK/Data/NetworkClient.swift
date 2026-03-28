import Foundation

protocol NetworkClient: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

final class ProductionNetworkClient: NetworkClient {
    private let session: URLSession

    init(
        session: URLSession
    ) {
        self.session = session
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        return try await session.data(for: request)
    }
}
