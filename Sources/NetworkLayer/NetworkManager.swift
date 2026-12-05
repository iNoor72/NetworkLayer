//
//  NetworkManager.swift
//  NetworkLayer
//
//  Created by Noor El-Din Walid on 15/06/2024.
//

import Foundation

public class NetworkManager: NetworkServiceProtocol {
    public static let shared = NetworkManager()
    private let session: URLSession

    private convenience init() {
        self.init(session: .shared)
    }

    init(session: URLSession) {
        self.session = session
    }

    public func request<T: Decodable>(with endpoint: Endpoint, completion: @escaping (Result<T, NetworkError>) -> Void) {
        do {
            let request = try endpoint.asURLRequest()
            let task = session.dataTask(with: request) { data, response, error in
                if let error = error {
                    completion(.failure(NetworkError(transportError: error)))
                    return
                }

                guard let data = data else {
                    completion(.failure(.noData))
                    return
                }

                completion(Self.result(from: data, response: response))
            }
            task.resume()
        } catch {
            completion(.failure(.invalidURL))
        }
    }

    public func request<T: Decodable>(with endpoint: Endpoint) async -> Result<T, NetworkError> {
        do {
            let request = try endpoint.asURLRequest()

            do {
                let (data, response) = try await session.data(for: request)
                return Self.result(from: data, response: response)
            } catch {
                return .failure(NetworkError(transportError: error))
            }

        } catch {
            return .failure(.invalidURL)
        }
    }

    private static func result<T: Decodable>(from data: Data, response: URLResponse?) -> Result<T, NetworkError> {
        guard let response = response as? HTTPURLResponse else {
            return .failure(.invalidResponse)
        }

        guard 200..<300 ~= response.statusCode else {
            return .failure(response.statusCode == 429 ? .rateLimited : .httpStatus(response.statusCode))
        }

        do {
            return .success(try JSONDecoder().decode(T.self, from: data))
        } catch {
            return .failure(.decodingError)
        }
    }
}
