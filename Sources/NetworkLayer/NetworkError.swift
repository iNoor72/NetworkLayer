//
//  NetworkError.swift
//  NetworkLayer
//
//  Created by Noor El-Din Walid on 15/06/2024.
//

import Foundation

public enum NetworkError: Error, Hashable {
    case invalidURL
    case offline
    case timeout
    case transport(URLError)
    case rateLimited
    case httpStatus(Int)
    case invalidResponse
    case decodingError
    case noData
    case unknown
}

extension NetworkError {
    init(transportError error: Error) {
        guard let error = error as? URLError else {
            self = .unknown
            return
        }

        switch error.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed:
            self = .offline
        case .timedOut:
            self = .timeout
        default:
            self = .transport(error)
        }
    }
}
