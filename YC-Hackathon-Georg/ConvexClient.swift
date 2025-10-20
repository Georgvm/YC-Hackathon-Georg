//
//  ConvexClient.swift
//  YC-Hackathon-Georg
//
//  HTTP client for Convex API communication
//

import Foundation
import simd
import Combine

// MARK: - Data Models

struct TelemetryData: Codable {
    let altitude: Float
    let verticalSpeed: Float
    let horizontalSpeed: Float         // X-axis velocity
    let horizontalPosition: Float      // X position relative to pad
    let tiltAngle: Float
    let lateralError: Float
    let thrust: Float
    let windEffect: Bool
    let targetHoverHeight: Float
    let maxEnginePower: Float
    let coordinates: Coordinates
    let phase: String
    let currentMass: Float
    let fuelMass: Float
    let dryMass: Float
    let fuelPercentage: Float
    let engines: [EngineData]          // Detailed per-engine telemetry
    let controlMode: String            // "manual" or "automatic"
    
    struct Coordinates: Codable {
        let x: Float
        let y: Float
        let z: Float
    }
    
    struct EngineData: Codable {
        let id: Int
        let currentThrust: Float
        let targetThrust: Float
        let isEnabled: Bool
        let thrustPercent: Float
    }
}

struct Command: Codable, Identifiable {
    let id: String
    let sessionId: String
    let commandType: CommandType
    let command: String
    let parameters: [String: Any]?
    let executed: Bool
    let timestamp: Double
    
    enum CommandType: String, Codable {
        case preset
        case parameter_adjustment
    }
    
    // Custom coding to handle Any type in parameters
    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case sessionId, commandType, command, parameters, executed, timestamp
    }
    
    // Manual initializer for direct construction
    init(id: String, sessionId: String, commandType: CommandType, command: String, parameters: [String: Any]?, executed: Bool, timestamp: Double) {
        self.id = id
        self.sessionId = sessionId
        self.commandType = commandType
        self.command = command
        self.parameters = parameters
        self.executed = executed
        self.timestamp = timestamp
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        sessionId = try container.decode(String.self, forKey: .sessionId)
        commandType = try container.decode(CommandType.self, forKey: .commandType)
        command = try container.decode(String.self, forKey: .command)
        executed = try container.decode(Bool.self, forKey: .executed)
        timestamp = try container.decode(Double.self, forKey: .timestamp)
        
        // Parameters come as a JSON object, need to decode manually
        parameters = nil // Will be populated from raw JSON
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(sessionId, forKey: .sessionId)
        try container.encode(commandType, forKey: .commandType)
        try container.encode(command, forKey: .command)
        try container.encode(executed, forKey: .executed)
        try container.encode(timestamp, forKey: .timestamp)
        
        if let parameters = parameters {
            let parametersData = try JSONSerialization.data(withJSONObject: parameters)
            try container.encode(parametersData, forKey: .parameters)
        }
    }
}

struct RocketSession: Codable {
    let id: String
    let sessionId: String
    let isActive: Bool
    let mode: ControlMode
    let lastHeartbeat: Double
    let createdAt: Double
    
    enum ControlMode: String, Codable {
        case standalone
        case api_controlled
    }
    
    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case sessionId, isActive, mode, lastHeartbeat, createdAt
    }
}

// MARK: - Convex Client

@MainActor
class ConvexClient: ObservableObject {
    private let baseURL: String
    private let websocketURL: String
    var sessionId: String? // Made public for joining existing sessions
    private var webSocketTask: URLSessionWebSocketTask?
    private let urlSession: URLSession
    
    @Published var isConnected: Bool = false
    @Published var connectionError: String?
    
    // Command polling timer
    private var commandPollingTimer: Timer?
    private let commandPollingInterval: TimeInterval = 1.0 // Poll every second
    
    // Callback for processing commands
    var onCommandReceived: ((Command) -> Void)?
    
    init(baseURL: String = "https://impressive-greyhound-224.convex.cloud", 
         websocketURL: String = "ws://localhost:3001") {
        self.baseURL = baseURL
        self.websocketURL = websocketURL
        self.urlSession = URLSession.shared
    }
    
    deinit {
        let timer = commandPollingTimer
        Task { @MainActor in
            timer?.invalidate()
        }
        webSocketTask?.cancel()
    }
    
    // MARK: - Session Management
    
    func createSession(mode: RocketSession.ControlMode) async -> String? {
        do {
            let url = URL(string: "\(baseURL)/api/mutation")!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            
            let body: [String: Any] = [
                "path": "rocket:createSession",
                "args": ["mode": mode.rawValue]
            ]
            
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            
            let (data, response) = try await urlSession.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200 {
                
                if let result = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let sessionId = result["value"] as? String {
                    self.sessionId = sessionId
                    self.isConnected = true
                    self.connectionError = nil
                    
                    // Start command polling if in API controlled mode
                    if mode == .api_controlled {
                        startCommandPolling()
                        connectWebSocket()
                    }
                    
                    print("✅ Created Convex session: \(sessionId)")
                    return sessionId
                }
            }
            
            print("❌ Failed to create session: Invalid response")
            return nil
            
        } catch {
            print("❌ Failed to create session: \(error)")
            self.connectionError = error.localizedDescription
            return nil
        }
    }
    
    func endSession(finalStatus: String? = nil) async {
        guard let sessionId = sessionId else { return }
        
        stopCommandPolling()
        
        do {
            let url = URL(string: "\(baseURL)/api/mutation")!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            
            var args: [String: Any] = ["sessionId": sessionId]
            if let finalStatus = finalStatus {
                args["finalStatus"] = finalStatus
            }
            
            let body: [String: Any] = [
                "path": "rocket:endSession",
                "args": args
            ]
            
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            
            let (_, response) = try await urlSession.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200 {
                print("✅ Session ended successfully")
            }
            
        } catch {
            print("❌ Failed to end session: \(error)")
        }
        
        self.sessionId = nil
        self.isConnected = false
    }
    
    // MARK: - Telemetry Streaming
    
    func sendTelemetry(_ data: TelemetryData) async {
        guard let sessionId = sessionId else {
            print("⚠️ No active session for telemetry")
            return
        }
        
        do {
            let url = URL(string: "\(baseURL)/api/mutation")!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            
            // Build engines array for JSON
            let enginesData = data.engines.map { engine in
                [
                    "id": engine.id,
                    "currentThrust": engine.currentThrust,
                    "targetThrust": engine.targetThrust,
                    "isEnabled": engine.isEnabled,
                    "thrustPercent": engine.thrustPercent
                ] as [String: Any]
            }
            
            let body: [String: Any] = [
                "path": "rocket:streamTelemetry",
                "args": [
                    "sessionId": sessionId,
                    "telemetryData": [
                        "altitude": data.altitude,
                        "verticalSpeed": data.verticalSpeed,
                        "horizontalSpeed": data.horizontalSpeed,           // NEW
                        "horizontalPosition": data.horizontalPosition,     // NEW
                        "tiltAngle": data.tiltAngle,
                        "lateralError": data.lateralError,
                        "thrust": data.thrust,
                        "windEffect": data.windEffect,
                        "targetHoverHeight": data.targetHoverHeight,
                        "maxEnginePower": data.maxEnginePower,
                        "coordinates": [
                            "x": data.coordinates.x,
                            "y": data.coordinates.y,
                            "z": data.coordinates.z
                        ],
                        "phase": data.phase,
                        "currentMass": data.currentMass,
                        "fuelMass": data.fuelMass,
                        "dryMass": data.dryMass,
                        "fuelPercentage": data.fuelPercentage,
                        "engines": enginesData,                            // NEW
                        "controlMode": data.controlMode                    // NEW
                    ]
                ]
            ]
            
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            
            let (responseData, response) = try await urlSession.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse {
                if httpResponse.statusCode == 200 {
                    print("✅ Telemetry sent successfully")
                } else {
                    print("⚠️ Telemetry upload failed: \(httpResponse.statusCode)")
                    if let responseStr = String(data: responseData, encoding: .utf8) {
                        print("   Response: \(responseStr)")
                    }
                }
            }
            
        } catch {
            print("❌ Failed to send telemetry: \(error)")
        }
    }
    
    // MARK: - Session Discovery
    
    func findActiveSession() async -> String? {
        do {
            let url = URL(string: "\(baseURL)/api/query")!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            
            let body: [String: Any] = [
                "path": "rocket:getActiveSessions",
                "args": [:]
            ]
            
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            
            let (data, response) = try await urlSession.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200 {
                
                if let result = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let sessions = result["value"] as? [[String: Any]],
                   let firstSession = sessions.first,
                   let sessionId = firstSession["sessionId"] as? String {
                    print("🔍 Found active session: \(sessionId)")
                    return sessionId
                }
            }
            
            print("🔍 No active sessions found")
            return nil
            
        } catch {
            print("❌ Failed to find active session: \(error)")
            return nil
        }
    }
    
    // MARK: - Command Management
    
    public func startCommandPolling() {
        stopCommandPolling() // Stop any existing timer
        
        commandPollingTimer = Timer.scheduledTimer(withTimeInterval: commandPollingInterval, repeats: true) { _ in
            Task {
                await self.pollCommands()
            }
        }
        
        print("🔄 Started command polling")
    }
    
    private func stopCommandPolling() {
        commandPollingTimer?.invalidate()
        commandPollingTimer = nil
        print("⏹️ Stopped command polling")
    }
    
    private func pollCommands() async {
        guard let sessionId = sessionId else { return }
        
        print("🔍 Polling for commands...")
        
        do {
            let url = URL(string: "\(baseURL)/api/query")!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            
            let body: [String: Any] = [
                "path": "rocket:getPendingCommands",
                "args": ["sessionId": sessionId]
            ]
            
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            
            let (data, response) = try await urlSession.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200 {
                
                if let result = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let commandsData = result["value"] as? [[String: Any]] {
                    
                    print("📥 Found \(commandsData.count) pending command(s)")
                    
                    for commandData in commandsData {
                        // Manually parse command with parameters
                        guard let id = commandData["_id"] as? String,
                              let sessionId = commandData["sessionId"] as? String,
                              let commandTypeStr = commandData["commandType"] as? String,
                              let commandName = commandData["command"] as? String,
                              let executed = commandData["executed"] as? Bool,
                              let timestamp = commandData["timestamp"] as? Double,
                              let commandType = Command.CommandType(rawValue: commandTypeStr) else {
                            continue
                        }
                        
                        // Extract parameters if present
                        let parameters = commandData["parameters"] as? [String: Any]
                        
                        // Create command manually
                        let command = Command(
                            id: id,
                            sessionId: sessionId,
                            commandType: commandType,
                            command: commandName,
                            parameters: parameters,
                            executed: executed,
                            timestamp: timestamp
                        )
                        
                        print("📨 Processing command: \(commandName) (ID: \(id))")
                        
                        // Process the command
                        onCommandReceived?(command)
                        
                        // Mark as executed
                        await markCommandExecuted(commandId: command.id, success: true)
                    }
                }
            }
            
        } catch {
            print("❌ Failed to poll commands: \(error)")
        }
    }
    
    func markCommandExecuted(commandId: String, success: Bool, errorMessage: String? = nil) async {
        do {
            let url = URL(string: "\(baseURL)/api/mutation")!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            
            var args: [String: Any] = [
                "commandId": commandId,
                "success": success
            ]
            
            if let errorMessage = errorMessage {
                args["errorMessage"] = errorMessage
            }
            
            let body: [String: Any] = [
                "path": "rocket:markCommandExecuted",
                "args": args
            ]
            
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            
            let (data, response) = try await urlSession.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse {
                if httpResponse.statusCode == 200 {
                    // Check if there was actually an error
                    if let result = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let status = result["status"] as? String {
                        if status == "error" {
                            print("❌ Failed to mark command executed: \(result["errorMessage"] ?? "unknown error")")
                            return
                        }
                    }
                    print("✅ Command marked as executed: \(commandId)")
                } else {
                    print("❌ markCommandExecuted failed with status: \(httpResponse.statusCode)")
                }
            }
            
        } catch {
            print("❌ Failed to mark command as executed: \(error)")
        }
    }
    
    // MARK: - WebSocket Methods
    
    public func connectWebSocket() {
        guard let sessionId = sessionId else { return }
        
        let urlString = "\(websocketURL)?sessionId=\(sessionId)"
        guard let url = URL(string: urlString) else {
            print("❌ Invalid WebSocket URL: \(urlString)")
            return
        }
        
        webSocketTask = urlSession.webSocketTask(with: url)
        webSocketTask?.resume()
        
        // Start listening for messages
        Task { @MainActor in
            listenForWebSocketMessages()
        }
        
        print("🔌 WebSocket connected for session: \(sessionId)")
    }
    
    @MainActor
    private func listenForWebSocketMessages() {
        webSocketTask?.receive { [weak self] result in
            guard let self = self else { return }
            
            switch result {
            case .success(let message):
                Task { @MainActor in
                    await self.handleWebSocketMessage(message)
                    // Continue listening
                    self.listenForWebSocketMessages()
                }
                
            case .failure(let error):
                print("❌ WebSocket error: \(error)")
                Task { @MainActor in
                    self.connectionError = error.localizedDescription
                }
            }
        }
    }
    
    private func handleWebSocketMessage(_ message: URLSessionWebSocketTask.Message) async {
        switch message {
        case .string(let text):
            if let data = text.data(using: .utf8),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                
                if let eventType = json["type"] as? String {
                    switch eventType {
                    case "command-sent":
                        if let command = json["command"] as? String {
                            print("📨 Received command via WebSocket: \(command)")
                        }
                    case "telemetry-update":
                        // Handle real-time telemetry updates from other clients
                        break
                    default:
                        print("📡 WebSocket message: \(eventType)")
                    }
                }
            }
            
        case .data(let data):
            print("📡 Received binary WebSocket data: \(data.count) bytes")
            
        @unknown default:
            print("❓ Unknown WebSocket message type")
        }
    }
    
    private func sendWebSocketMessage(_ message: [String: Any]) {
        guard let webSocketTask = webSocketTask else { return }
        
        do {
            let data = try JSONSerialization.data(withJSONObject: message)
            let string = String(data: data, encoding: .utf8) ?? ""
            let message = URLSessionWebSocketTask.Message.string(string)
            
            webSocketTask.send(message) { error in
                if let error = error {
                    print("❌ Failed to send WebSocket message: \(error)")
                }
            }
        } catch {
            print("❌ Failed to serialize WebSocket message: \(error)")
        }
    }
    
    // MARK: - Utility Methods
    
    func updateHeartbeat() async {
        guard let sessionId = sessionId else { return }
        
        do {
            let url = URL(string: "\(baseURL)/api/mutation")!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            
            let body: [String: Any] = [
                "path": "rocket:updateHeartbeat",
                "args": ["sessionId": sessionId]
            ]
            
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            
            let (_, _) = try await urlSession.data(for: request)
            
        } catch {
            print("❌ Failed to update heartbeat: \(error)")
        }
    }
    
    // Convert rocket runtime data to telemetry format
    func createTelemetryData(from runtime: RocketRuntime, config: RocketConfig, coordinates: simd_float3, engines: [Engine]) -> TelemetryData {
        // Build detailed engine data
        let engineData = engines.enumerated().map { (idx, engine) in
            TelemetryData.EngineData(
                id: engine.id,
                currentThrust: engine.currentThrust,
                targetThrust: engine.targetThrust,
                isEnabled: engine.isEnabled,
                thrustPercent: (engine.currentThrust / engine.maxThrust) * 100
            )
        }
        
        return TelemetryData(
            altitude: runtime.altitude,
            verticalSpeed: runtime.verticalSpeed,
            horizontalSpeed: runtime.horizontalSpeed,
            horizontalPosition: runtime.horizontalPos,
            tiltAngle: runtime.tiltDeg,
            lateralError: runtime.lateralError,
            thrust: runtime.totalThrustCmd,
            windEffect: config.windEnabled,
            targetHoverHeight: config.hoverAltitude,
            maxEnginePower: config.maxThrust,
            coordinates: TelemetryData.Coordinates(
                x: coordinates.x,
                y: coordinates.y,
                z: coordinates.z
            ),
            phase: runtime.phase.rawValue,
            currentMass: config.dryMass + runtime.fuelMass,
            fuelMass: runtime.fuelMass,
            dryMass: config.dryMass,
            fuelPercentage: (runtime.fuelMass / config.fuelMass0) * 100,
            engines: engineData,
            controlMode: runtime.controlMode.rawValue
        )
    }
}
