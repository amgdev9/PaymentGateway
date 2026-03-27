import Foundation

typealias RequestInterceptor = @Sendable (inout URLRequest) async throws -> (Data, URLResponse)?

final class NetworkClient: @unchecked Sendable {
    private let session: URLSession
    private let interceptors: [RequestInterceptor]

    init(
        session: URLSession,
        interceptors: [RequestInterceptor] = []
    ) {
        self.session = session
        self.interceptors = interceptors
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        var modifiedRequest = request

        for interceptor in interceptors {
            if let (data, response) = try await interceptor(&modifiedRequest) {
                return (data, response)
            }
        }

        return try await session.data(for: modifiedRequest)
    }
}
