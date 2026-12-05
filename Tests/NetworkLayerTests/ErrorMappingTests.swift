//
//  ErrorMappingTests.swift
//  NetworkLayerTests
//
//  Created by Noor El-Din Walid on 05/12/2026.
//

import XCTest
@testable import NetworkLayer

final class ErrorMappingTests: XCTestCase {
    private lazy var manager: NetworkManager = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return NetworkManager(session: URLSession(configuration: configuration))
    }()

    override func tearDown() {
        StubURLProtocol.stub = nil
        super.tearDown()
    }

    func test_success() async {
        StubURLProtocol.stub = .response(status: 200, body: #"{"id":1,"name":"Noor","body":"Test"}"#)
        await assertBothVariants(nil)
    }

    func test_offline() async {
        for code in [URLError.Code.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed] {
            StubURLProtocol.stub = .failure(URLError(code))
            await assertBothVariants(.offline)
        }
    }

    func test_timeout() async {
        StubURLProtocol.stub = .failure(URLError(.timedOut))
        await assertBothVariants(.timeout)
    }

    func test_other_transport_failure() async {
        StubURLProtocol.stub = .failure(URLError(.cannotFindHost))
        let results = await bothVariants()
        for result in results {
            guard case .failure(.transport(let error)) = result else {
                XCTFail("Expected .transport, got \(result)")
                continue
            }
            XCTAssertEqual(error.code, .cannotFindHost)
        }
    }

    func test_rate_limited() async {
        StubURLProtocol.stub = .response(status: 429, body: "")
        await assertBothVariants(.rateLimited)
    }

    func test_other_http_status_keeps_code() async {
        for status in [404, 500] {
            StubURLProtocol.stub = .response(status: status, body: "")
            await assertBothVariants(.httpStatus(status))
        }
    }

    func test_decoding_failure() async {
        StubURLProtocol.stub = .response(status: 200, body: "not json")
        await assertBothVariants(.decodingError)
    }

    private func bothVariants() async -> [Result<MockModel, NetworkError>] {
        let asyncResult: Result<MockModel, NetworkError> = await manager.request(with: MockEndpoint.mock)
        let completionResult: Result<MockModel, NetworkError> = await withCheckedContinuation { continuation in
            manager.request(with: MockEndpoint.mock) { continuation.resume(returning: $0) }
        }
        return [asyncResult, completionResult]
    }

    private func assertBothVariants(_ expected: NetworkError?, file: StaticString = #filePath, line: UInt = #line) async {
        let results = await bothVariants()
        for (variant, result) in zip(["async", "completion"], results) {
            switch result {
            case .success(let model):
                XCTAssertNil(expected, "\(variant) succeeded", file: file, line: line)
                XCTAssertEqual(model.id, 1, variant, file: file, line: line)
            case .failure(let error):
                XCTAssertEqual(error, expected, variant, file: file, line: line)
            }
        }
    }
}

private final class StubURLProtocol: URLProtocol {
    enum Stub {
        case response(status: Int, body: String)
        case failure(URLError)
    }

    nonisolated(unsafe) static var stub: Stub?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        switch Self.stub {
        case .response(let status, let body):
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        case .failure(let error):
            client?.urlProtocol(self, didFailWithError: error)
        case nil:
            client?.urlProtocol(self, didFailWithError: URLError(.unknown))
        }
    }
}
