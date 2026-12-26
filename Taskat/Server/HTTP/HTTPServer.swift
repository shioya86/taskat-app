//
//  HTTPServer.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation
import Network

/// Apple の Network フレームワークで動く、小さな HTTP サーバー。
///
/// `127.0.0.1` だけで待ち受けるため、ほかの Mac からはつながらない。
/// 1 つの接続で 1 つの要求だけを受け付け、応答を返したら接続を閉じる。
nonisolated final class HTTPServer: @unchecked Sendable {
    /// サーバーの状態。
    enum State: Sendable, Equatable {
        case starting
        case running(port: UInt16)
        case failed(message: String)
    }

    typealias Handler = @Sendable (HTTPRequest) async -> HTTPResponse

    let port: UInt16
    private let handler: Handler
    private let onStateChange: @Sendable (State) -> Void
    private let queue = DispatchQueue(label: "Taskat.HTTPServer")
    private var listener: NWListener?

    /// - Parameters:
    ///   - handler: 要求を受け取り、応答を返す処理。
    ///   - onStateChange: 状態が変わったときに呼ぶ。設定画面に表示するために使う。
    init(port: UInt16, handler: @escaping Handler, onStateChange: @escaping @Sendable (State) -> Void) {
        self.port = port
        self.handler = handler
        self.onStateChange = onStateChange
    }

    func start() {
        queue.async { [self] in
            onStateChange(.starting)
            do {
                let parameters = NWParameters.tcp
                parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!)
                parameters.allowLocalEndpointReuse = true
                let listener = try NWListener(using: parameters)
                listener.stateUpdateHandler = { [weak self] state in
                    self?.handle(state)
                }
                listener.newConnectionHandler = { [weak self] connection in
                    self?.accept(connection)
                }
                listener.start(queue: queue)
                self.listener = listener
            } catch {
                onStateChange(.failed(message: error.localizedDescription))
            }
        }
    }

    func stop() {
        queue.async { [self] in
            listener?.cancel()
            listener = nil
        }
    }

    private func handle(_ state: NWListener.State) {
        switch state {
        case .ready:
            onStateChange(.running(port: port))
        case .failed(let error):
            onStateChange(.failed(message: Self.describe(error)))
            listener?.cancel()
        case .waiting(let error):
            onStateChange(.failed(message: Self.describe(error)))
        default:
            break
        }
    }

    private static func describe(_ error: NWError) -> String {
        if case .posix(.EADDRINUSE) = error {
            return "ポートがほかのアプリに使われています。"
        }
        return error.localizedDescription
    }

    private func accept(_ connection: NWConnection) {
        connection.start(queue: queue)
        receive(on: connection, buffer: Data())
    }

    /// 要求の終わりまで読み込んでから、処理して応答を返す。
    private func receive(on connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, isComplete, error in
            guard let self else {
                connection.cancel()
                return
            }
            var buffer = buffer
            if let data {
                buffer.append(data)
            }
            switch HTTPParser.parse(buffer) {
            case .incomplete:
                if isComplete || error != nil {
                    connection.cancel()
                } else {
                    receive(on: connection, buffer: buffer)
                }
            case .invalid(let response):
                send(response, on: connection)
            case .complete(let request):
                let handler = handler
                Task {
                    let response = await handler(request)
                    self.send(response, on: connection)
                }
            }
        }
    }

    private func send(_ response: HTTPResponse, on connection: NWConnection) {
        connection.send(content: response.serialized(), completion: .contentProcessed { _ in
            connection.cancel()
        })
    }
}
