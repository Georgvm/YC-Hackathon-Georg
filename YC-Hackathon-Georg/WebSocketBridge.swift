//
//  WebSocketBridge.swift
//  YC-Hackathon-Georg
//
//  Receives AI engine commands over localhost WebSocket and applies them to the simulation.
//

import Foundation

final class AIWebSocketBridge {
    private let url: URL
    private var task: URLSessionWebSocketTask?
    private let session: URLSession
    private var isClosing = false
    private let reconnectDelaySeconds: TimeInterval = 2.0

    // Weak references are not necessary here; APIController manages lifecycle
    private let rocketController: RocketController
    private let rocketScene: RocketScene

    init(host: String = "127.0.0.1", port: Int = 8765, controller: RocketController, scene: RocketScene) {
        self.url = URL(string: "ws://\(host):\(port)")!
        self.rocketController = controller
        self.rocketScene = scene
        self.session = URLSession(configuration: .default)
    }

    func connect() {
        isClosing = false
        let task = session.webSocketTask(with: url)
        self.task = task
        task.resume()
        listen()
        print("🔗 AI WS connected → \(url.absoluteString)")
    }

    func disconnect() {
        isClosing = true
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        print("🔌 AI WS disconnected")
    }

    private func listen() {
        task?.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .failure(let error):
                print("❌ AI WS receive error: \(error.localizedDescription)")
                self.scheduleReconnectIfNeeded()
            case .success(let message):
                self.handle(message)
                // Continue listening
                self.listen()
            }
        }
    }

    private func scheduleReconnectIfNeeded() {
        guard !isClosing else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + reconnectDelaySeconds) { [weak self] in
            guard let self else { return }
            print("↻ AI WS reconnecting…")
            self.connect()
        }
    }

    private func handle(_ message: URLSessionWebSocketTask.Message) {
        switch message {
        case .string(let text):
            handleText(text)
        case .data(let data):
            if let text = String(data: data, encoding: .utf8) {
                handleText(text)
            }
        @unknown default:
            break
        }
    }

    private struct EngineCommand: Decodable {
        let type: String
        let engineId: Int?
        let on: Bool?
        let source: String?
        let ts: Double?
    }

    private func handleText(_ text: String) {
        guard let data = text.data(using: .utf8) else { return }
        do {
            let cmd = try JSONDecoder().decode(EngineCommand.self, from: data)
            guard cmd.type == "engineCommand" else { return }
            guard let engineId = cmd.engineId, let on = cmd.on else { return }
            applyEngineCommand(engineId: engineId, on: on, source: cmd.source)
            sendAck(ok: true)
        } catch {
            print("⚠️ AI WS decode error: \(error)")
        }
    }

    private func applyEngineCommand(engineId: Int, on: Bool, source: String?) {
        // Map crewmate command to enabling/disabling the engine
        let id = max(0, min(engineId, rocketScene.engineManager.engines.count - 1))
        if on {
            rocketScene.engineManager.enableEngine(id)
            print("✅ [AI:\(source ?? "?")] Engine \(id) → ENABLED")
        } else {
            rocketScene.engineManager.disableEngine(id)
            print("🚫 [AI:\(source ?? "?")] Engine \(id) → DISABLED")
        }
        // Ensure manual mode does not conflict; keep simulation control mode unchanged.
    }

    private func sendAck(ok: Bool) {
        let payload: [String: Any] = ["type": "ack", "ok": ok]
        if let data = try? JSONSerialization.data(withJSONObject: payload, options: []),
           let text = String(data: data, encoding: .utf8) {
            task?.send(.string(text)) { error in
                if let error { print("⚠️ AI WS ack send failed: \(error)") }
            }
        }
    }
}


