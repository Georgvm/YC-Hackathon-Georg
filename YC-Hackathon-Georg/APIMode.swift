//
//  APIMode.swift
//  YC-Hackathon-Georg
//
//  API mode management and command processing
//

import Foundation
import SwiftUI
import Combine
import simd

// MARK: - Control Mode

enum ControlMode: String, CaseIterable {
    case standalone = "standalone"
    case apiControlled = "api_controlled"
    
    var displayName: String {
        switch self {
        case .standalone:
            return "Standalone"
        case .apiControlled:
            return "API Controlled"
        }
    }
    
    var description: String {
        switch self {
        case .standalone:
            return "Full manual control with UI"
        case .apiControlled:
            return "Controlled via web app"
        }
    }
}

// MARK: - API Controller

@MainActor
class APIController: ObservableObject {
    @Published var mode: ControlMode = .standalone
    @Published var isConnected: Bool = false
    @Published var connectionStatus: String = "Disconnected"
    @Published var lastCommandReceived: String = ""
    @Published var commandsProcessed: Int = 0
    
    private let convexClient: ConvexClient
    private var rocketController: RocketController?
    private var rocketScene: RocketScene?
    private var aiBridge: AIWebSocketBridge?
    
    // Heartbeat timer for API mode
    private var heartbeatTimer: Timer?
    private let heartbeatInterval: TimeInterval = 5.0 // Every 5 seconds
    
    init() {
        self.convexClient = ConvexClient()
        
        // Set up command processing callback
        convexClient.onCommandReceived = { [weak self] command in
            Task { @MainActor in
                self?.processIncomingCommand(command)
            }
        }
    }
    
    deinit {
        let timer = heartbeatTimer
        Task { @MainActor in
            timer?.invalidate()
        }
    }
    
    // MARK: - Mode Management
    
    func switchToAPIMode(existingSessionId: String? = nil) async {
        guard mode != .apiControlled else { return }
        
        print("🔄 Switching to API controlled mode...")
        
        // Try to join an existing active session first
        let sessionId: String?
        if let existingId = existingSessionId {
            // Explicitly provided session ID
            sessionId = existingId
            convexClient.sessionId = existingId
            convexClient.isConnected = true
            // Start command polling for existing session
            convexClient.startCommandPolling()
            convexClient.connectWebSocket()
            print("🔗 Joined existing session: \(existingId)")
        } else {
            // Try to find and join an active session from web app
            if let activeSession = await convexClient.findActiveSession() {
                sessionId = activeSession
                convexClient.sessionId = activeSession
                convexClient.isConnected = true
                convexClient.startCommandPolling()
                convexClient.connectWebSocket()
                print("🔗 Joined active web session: \(activeSession)")
            } else {
                // No active session found, create new one
                sessionId = await convexClient.createSession(mode: .api_controlled)
                print("✨ Created new session: \(sessionId ?? "failed")")
            }
        }
        
        if let sessionId = sessionId {
            mode = .apiControlled
            isConnected = true
            connectionStatus = "Connected (Session: \(sessionId))"
            startHeartbeat()
            print("✅ API mode activated - Session: \(sessionId)")

            // Connect AI WebSocket bridge to receive engine commands
            if let controller = rocketController, let scene = rocketScene {
                aiBridge = AIWebSocketBridge(controller: controller, scene: scene)
                aiBridge?.connect()
            } else {
                print("⚠️ Delaying AI WS connection until controller/scene available")
            }
        } else {
            connectionStatus = "Failed to connect"
            print("❌ Failed to switch to API mode")
        }
    }
    
    func switchToStandaloneMode() async {
        guard mode != .standalone else { return }
        
        print("🔄 Switching to standalone mode...")
        
        // End API session
        await convexClient.endSession(finalStatus: "switched_to_standalone")
        
        mode = .standalone
        isConnected = false
        connectionStatus = "Disconnected"
        stopHeartbeat()
        // Disconnect AI bridge
        aiBridge?.disconnect()
        aiBridge = nil
        
        print("✅ Standalone mode activated")
    }
    
    // MARK: - Command Processing
    
    func processIncomingCommand(_ command: Command) {
        print("📨 Processing command: \(command.command)")
        lastCommandReceived = "\(command.command) at \(Date().formatted(.dateTime.hour().minute().second()))"
        commandsProcessed += 1
        
        guard let controller = rocketController,
              let scene = rocketScene else {
            print("⚠️ No rocket controller or scene available")
            return
        }
        
        switch command.commandType {
        case .preset:
            processPresetCommand(command, controller: controller, scene: scene)
        case .parameter_adjustment:
            processParameterAdjustment(command, controller: controller)
        }
    }
    
    private func processPresetCommand(_ command: Command, controller: RocketController, scene: RocketScene) {
        switch command.command {
        case "start_landing":
            if controller.rt.phase == .boostback || controller.rt.phase == .entry {
                print("🚀 Starting landing sequence via API")
                // Landing sequence is automatic, just ensure we're not in manual mode
                controller.rt.controlMode = .automatic
            }
            
        case "abort_mission":
            print("🛑 Mission abort via API")
            controller.rt.phase = .landed
            controller.rt.totalThrustCmd = 0
            controller.rt.controlMode = .automatic
            
        case "reset_simulation":
            print("🔄 Resetting simulation via API")
            controller.reset(rocket: scene.rocket, engineManager: scene.engineManager, initialPosition: [0, 15, 0])
            
        case "switch_to_manual":
            print("🔧 Switching to manual control via API")
            controller.rt.controlMode = .manual
            
        case "switch_to_auto":
            print("🤖 Switching to auto control via API")
            controller.rt.controlMode = .automatic
            
        default:
            print("⚠️ Unknown preset command: \(command.command)")
        }
    }
    
    private func processParameterAdjustment(_ command: Command, controller: RocketController) {
        guard let parameters = command.parameters else {
            print("⚠️ No parameters provided for adjustment command")
            return
        }
        
        switch command.command {
        case "set_stability_assist":
            // Handle both Int and Double from JSON
            if let levelValue = parameters["level"] {
                let level = extractNumericValue(levelValue)
                let clampedLevel = Float(max(0, min(100, level)))
                controller.cfg.stabilityAssist = clampedLevel
                print("🛡️ Stability assist set to \(clampedLevel)% via API")
            } else {
                print("⚠️ Missing 'level' parameter")
            }
            
        case "set_hover_height":
            // Handle both Int and Double from JSON
            if let heightValue = parameters["height"] {
                let height = extractNumericValue(heightValue)
                let clampedHeight = Float(max(2, min(8, height)))
                controller.cfg.hoverAltitude = clampedHeight
                print("📏 Hover height set to \(clampedHeight)m via API")
            } else {
                print("⚠️ Missing 'height' parameter")
            }
            
        case "set_max_thrust":
            // Handle both Int and Double from JSON
            if let thrustValue = parameters["thrust"] {
                let thrust = extractNumericValue(thrustValue)
                // With multi-engine system, divide by number of engines to get per-engine thrust
                let totalThrust = Float(max(5000, min(12000, thrust)))
                let perEngineThrust = totalThrust / Float(controller.cfg.numEngines)
                controller.cfg.engineMaxThrust = perEngineThrust
                print("🔥 Max thrust set to \(totalThrust)N total (\(perEngineThrust)N per engine) via API")
            } else {
                print("⚠️ Missing 'thrust' parameter")
            }
            
        case "toggle_wind":
            if let enabled = parameters["enabled"] as? Bool {
                controller.cfg.windEnabled = enabled
                print("💨 Wind effects \(enabled ? "enabled" : "disabled") via API")
            } else {
                print("⚠️ Missing or invalid 'enabled' parameter")
            }
            
        case "set_manual_thrust":
            // Handle both Int and Double from JSON
            if let thrustValue = parameters["thrust"] {
                let thrust = extractNumericValue(thrustValue)
                let clampedThrust = Float(max(0, min(controller.cfg.maxThrust, Float(thrust))))
                // Distribute evenly across all engines
                let perEngineThrust = clampedThrust / Float(controller.cfg.numEngines)
                controller.rt.manualEngineThrusts = Array(repeating: perEngineThrust, count: controller.cfg.numEngines)
                print("🎛️ Manual thrust set to \(clampedThrust)N total (\(perEngineThrust)N per engine) via API")
            } else {
                print("⚠️ Missing 'thrust' parameter")
            }
            
        case "set_landing_profile":
            if let profileName = parameters["profile"] as? String {
                controller.cfg.trajectoryProfile = profileName
                controller.rt.trajectoryGuidance.setProfile(profileName)
                print("📊 Landing profile set to '\(profileName)' via API")
            } else {
                print("⚠️ Missing or invalid 'profile' parameter")
            }
            
        case "set_landing_aggressiveness":
            if let levelValue = parameters["level"] {
                let level = extractNumericValue(levelValue)
                let clampedLevel = Float(max(0, min(100, level)))
                controller.cfg.landingAggressiveness = clampedLevel
                controller.rt.trajectoryGuidance.setAggressiveness(clampedLevel)
                print("📊 Landing aggressiveness set to \(clampedLevel)% via API")
            } else {
                print("⚠️ Missing 'level' parameter")
            }
            
        case "set_engine_thrust":
            // Set individual engine thrust (manual mode only)
            if let engineIdValue = parameters["engine_id"], let thrustValue = parameters["thrust"] {
                let engineId = Int(extractNumericValue(engineIdValue))
                let thrust = Float(extractNumericValue(thrustValue))
                
                if engineId >= 0 && engineId < controller.cfg.numEngines {
                    let clampedThrust = clamp(thrust, min: 0, max: controller.cfg.engineMaxThrust)
                    controller.rt.manualEngineThrusts[engineId] = clampedThrust
                    print("🔥 Engine \(engineId) thrust set to \(clampedThrust)N via API")
                } else {
                    print("⚠️ Invalid engine ID: \(engineId). Valid range: 0-\(controller.cfg.numEngines - 1)")
                }
            } else {
                print("⚠️ Missing 'engine_id' or 'thrust' parameter")
            }
            
        case "disable_engine":
            if let engineIdValue = parameters["engine_id"],
               let scene = rocketScene {
                let engineId = Int(extractNumericValue(engineIdValue))
                
                if engineId >= 0 && engineId < controller.cfg.numEngines {
                    scene.engineManager.engines[engineId].isEnabled = false
                    print("🚫 Engine \(engineId) disabled via API")
                } else {
                    print("⚠️ Invalid engine ID: \(engineId)")
                }
            } else {
                print("⚠️ Missing 'engine_id' parameter or scene not available")
            }
            
        case "enable_engine":
            if let engineIdValue = parameters["engine_id"],
               let scene = rocketScene {
                let engineId = Int(extractNumericValue(engineIdValue))
                
                if engineId >= 0 && engineId < controller.cfg.numEngines {
                    scene.engineManager.engines[engineId].isEnabled = true
                    print("✅ Engine \(engineId) enabled via API")
                } else {
                    print("⚠️ Invalid engine ID: \(engineId)")
                }
            } else {
                print("⚠️ Missing 'engine_id' parameter or scene not available")
            }
            
        default:
            print("⚠️ Unknown parameter adjustment: \(command.command)")
        }
    }
    
    // Helper function to extract numeric values from Any type (handles Int, Double, Float, NSNumber)
    private func extractNumericValue(_ value: Any) -> Double {
        if let intValue = value as? Int {
            return Double(intValue)
        } else if let doubleValue = value as? Double {
            return doubleValue
        } else if let floatValue = value as? Float {
            return Double(floatValue)
        } else if let numberValue = value as? NSNumber {
            return numberValue.doubleValue
        } else {
            print("⚠️ Unable to convert value to numeric: \(value)")
            return 0
        }
    }
    
    // MARK: - Telemetry Streaming
    
    func streamTelemetry(from runtime: RocketRuntime, config: RocketConfig, coordinates: simd_float3, engines: [Engine]) async {
        guard mode == .apiControlled && isConnected else { 
            print("⚠️ Telemetry blocked - Mode: \(mode), Connected: \(isConnected)")
            return 
        }
        
        print("📊 Creating telemetry data with \(engines.count) engines")
        
        let telemetryData = convexClient.createTelemetryData(
            from: runtime,
            config: config,
            coordinates: coordinates,
            engines: engines
        )
        
        print("📤 Sending telemetry to Convex...")
        await convexClient.sendTelemetry(telemetryData)
    }
    
    // MARK: - Heartbeat Management
    
    private func startHeartbeat() {
        stopHeartbeat()
        
        heartbeatTimer = Timer.scheduledTimer(withTimeInterval: heartbeatInterval, repeats: true) { _ in
            Task {
                await self.convexClient.updateHeartbeat()
            }
        }
        
        print("💓 Started heartbeat timer")
    }
    
    private func stopHeartbeat() {
        heartbeatTimer?.invalidate()
        heartbeatTimer = nil
        print("💔 Stopped heartbeat timer")
    }
    
    // MARK: - Setup Methods
    
    nonisolated func setRocketController(_ controller: RocketController) {
        Task { @MainActor in
            self.rocketController = controller
            // If already in API mode and scene exists, ensure bridge is connected
            if self.mode == .apiControlled, self.aiBridge == nil, let scene = self.rocketScene {
                self.aiBridge = AIWebSocketBridge(controller: controller, scene: scene)
                self.aiBridge?.connect()
            }
        }
    }
    
    nonisolated func setRocketScene(_ scene: RocketScene) {
        Task { @MainActor in
            self.rocketScene = scene
            // If already in API mode and controller exists, ensure bridge is connected
            if self.mode == .apiControlled, self.aiBridge == nil, let controller = self.rocketController {
                self.aiBridge = AIWebSocketBridge(controller: controller, scene: scene)
                self.aiBridge?.connect()
            }
        }
    }
    
    // MARK: - Status Information
    
    var statusColor: Color {
        switch mode {
        case .standalone:
            return .blue
        case .apiControlled:
            return isConnected ? .green : .red
        }
    }
    
    var statusIcon: String {
        switch mode {
        case .standalone:
            return "ipad"
        case .apiControlled:
            return isConnected ? "wifi" : "wifi.slash"
        }
    }
}
