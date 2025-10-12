//
//  RocketView.swift
//  YC-Hackathon-Georg
//
//  SwiftUI + SceneKit integration with redesigned HUD
//

import SwiftUI
import SceneKit
import Combine

// MARK: - Camera Mode Enum

enum CameraMode: String, CaseIterable {
    case defaultView = "Default"
    case engineView = "Engine View"
    case followRocket = "Follow Rocket"
    case padView = "Pad View"
    case topDown = "Top Down"
    
    var icon: String {
        switch self {
        case .defaultView: return "video"
        case .engineView: return "arrow.down.to.line"
        case .followRocket: return "arrow.up.forward"
        case .padView: return "scope"
        case .topDown: return "bird"
        }
    }
}

// MARK: - Main Rocket View

struct RocketView: View {
    @StateObject private var viewModel = RocketViewModel()
    @StateObject private var apiController = APIController()
    
    var body: some View {
        ZStack {
            // SceneKit View
            SceneKitView(viewModel: viewModel, apiController: apiController)
                .ignoresSafeArea()
            
            // Left: Telemetry & Status
            HStack(alignment: .top, spacing: 0) {
                telemetryPanel
                    .frame(width: 280)
                    .padding()
                
                Spacer()
                
                // Right: Control Panel
                if apiController.mode == .standalone {
                    controlPanel
                        .frame(width: 320)
                        .padding()
                } else {
                    apiControlPanel
                        .frame(width: 320)
                        .padding()
                }
            }
        }
        .onAppear {
            viewModel.setupAPIController(apiController)
        }
    }
    
    // MARK: - Left Telemetry Panel
    
    private var telemetryPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            Text("🚀 TELEMETRY")
                .font(.system(.title3, design: .monospaced))
                .fontWeight(.bold)
                .foregroundColor(.white)
            
            Divider().background(Color.white)
            
            // Flight Data
            VStack(alignment: .leading, spacing: 8) {
                dataRow(label: "Altitude", value: String(format: "%.2f m", viewModel.controller.rt.altitude), color: altitudeColor)
                dataRow(label: "Vertical Speed", value: String(format: "%.2f m/s", viewModel.controller.rt.verticalSpeed), color: velocityColor)
                dataRow(label: "Horizontal Pos", value: String(format: "%.2f m", viewModel.controller.rt.horizontalPos), color: .cyan)
                dataRow(label: "Horizontal Speed", value: String(format: "%.2f m/s", viewModel.controller.rt.horizontalSpeed), color: horizontalVelocityColor)
                dataRow(label: "Tilt Angle", value: String(format: "%.1f°", viewModel.controller.rt.tiltDeg), color: tiltColor)
                dataRow(label: "Distance to Pad", value: String(format: "%.2f m", viewModel.controller.rt.lateralError), color: lateralColor)
            }
            
            Divider().background(Color.white.opacity(0.5))
            
            // Engine & Fuel
            VStack(alignment: .leading, spacing: 8) {
                dataRow(label: "Total Thrust", value: String(format: "%.0f N (%.0f%%)", viewModel.controller.rt.totalThrustCmd, thrustPercent), color: .cyan)
                
                // Individual engines
                HStack {
                    Text("Engines:")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(.white.opacity(0.8))
                    Spacer()
                }
                
                ForEach(0..<3, id: \.self) { i in
                    let engineThrust = viewModel.controller.rt.engineThrusts[safe: i] ?? 0
                    let engineEnabled = viewModel.rocketScene.engineManager.engines[safe: i]?.isEnabled ?? true
                    let engineLabel = i == 0 ? "L" : (i == 1 ? "C" : "R")
                    let engineStatus = engineEnabled ? String(format: "%.0f N", engineThrust) : "DISABLED"
                    let engineColor: Color = engineEnabled ? (engineThrust > 100 ? .green : .gray) : .red
                    
                    HStack {
                        Text("  \(engineLabel):")
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundColor(.white.opacity(0.6))
                        Spacer()
                        Text(engineStatus)
                            .font(.system(.caption2, design: .monospaced))
                            .fontWeight(.semibold)
                            .foregroundColor(engineColor)
                    }
                }
                
                dataRow(label: "Fuel Remaining", value: String(format: "%.1f%%", fuelPercent), color: fuelColor)
            }
            
            Divider().background(Color.white.opacity(0.5))
            
            // Status & Modes
            VStack(alignment: .leading, spacing: 8) {
                statusRow(label: "Phase", value: viewModel.controller.rt.phase.rawValue.uppercased(), color: phaseColor)
                
                statusRow(label: "Control Mode", value: viewModel.controller.rt.controlMode.rawValue.uppercased(), 
                         color: viewModel.controller.rt.controlMode == .manual ? .orange : .green)
                
                if viewModel.windEnabled {
                    statusRow(label: "Wind", value: "ON", color: .orange)
                }
                
                statusRow(label: "Stability Assist", value: "\(Int(viewModel.stabilityAssist))%", color: assistColor(viewModel.stabilityAssist))
                
                // API Status
                statusRow(label: "Control Mode", value: apiController.mode.displayName, color: apiController.statusColor)
                
                if apiController.mode == .apiControlled {
                    statusRow(label: "API Status", value: apiController.isConnected ? "CONNECTED" : "DISCONNECTED", color: apiController.isConnected ? .green : .red)
                    
                    if !apiController.lastCommandReceived.isEmpty {
                        statusRow(label: "Last Command", value: apiController.lastCommandReceived, color: .cyan)
                    }
                    
                    statusRow(label: "Commands", value: "\(apiController.commandsProcessed)", color: .blue)
                }
            }
            
            Spacer()
            
            // Camera Settings Button
            Menu {
                ForEach(CameraMode.allCases, id: \.self) { mode in
                    Button(action: {
                        viewModel.cameraMode = mode
                    }) {
                        HStack {
                            Image(systemName: mode.icon)
                            Text(mode.rawValue)
                            if viewModel.cameraMode == mode {
                                Spacer()
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
                
                Divider()
                
                Button(action: {
                    viewModel.resetCamera()
                }) {
                    HStack {
                        Image(systemName: "arrow.counterclockwise")
                        Text("Reset Camera Position")
                    }
                }
            } label: {
                HStack {
                    Image(systemName: "video")
                    Text("CAMERA")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.purple)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
            
            // Reset Button
            Button(action: { viewModel.resetSimulation() }) {
                HStack {
                    Image(systemName: "arrow.clockwise")
                    Text("RESET FLIGHT")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.blue)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
        }
        .padding()
        .background(Color.black.opacity(0.85))
        .cornerRadius(12)
    }
    
    private func dataRow(label: String, value: String, color: Color) -> some View {
        HStack {
            Text(label)
                .font(.system(.caption, design: .monospaced))
                .foregroundColor(.white.opacity(0.8))
            Spacer()
            Text(value)
                .font(.system(.body, design: .monospaced))
                .fontWeight(.semibold)
                .foregroundColor(color)
        }
    }
    
    private func statusRow(label: String, value: String, color: Color) -> some View {
        HStack {
            Text(label)
                .font(.system(.caption, design: .monospaced))
                .fontWeight(.medium)
                .foregroundColor(.white)
            Spacer()
            Text(value)
                .font(.system(.caption, design: .monospaced))
                .fontWeight(.bold)
                .foregroundColor(color)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(color.opacity(0.2))
                .cornerRadius(4)
        }
    }
    
    // MARK: - Right Control Panel
    
    private var controlPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Header
                Text("CONTROLS")
                    .font(.system(.title3, design: .monospaced))
                    .fontWeight(.bold)
                
                Divider()
                
                // API Mode Toggle
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: apiController.statusIcon)
                            .foregroundColor(apiController.statusColor)
                        Text("Control Mode")
                            .fontWeight(.semibold)
                        Spacer()
                        Text(apiController.mode.displayName)
                            .font(.caption)
                            .foregroundColor(apiController.statusColor)
                    }
                    
                    HStack(spacing: 12) {
                        Button(action: {
                            Task {
                                await apiController.switchToStandaloneMode()
                            }
                        }) {
                            Text("Local")
                                .font(.caption)
                                .fontWeight(.semibold)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(apiController.mode == .standalone ? Color.blue : Color.gray.opacity(0.3))
                                .foregroundColor(apiController.mode == .standalone ? .white : .primary)
                                .cornerRadius(6)
                        }
                        .disabled(apiController.mode == .standalone)
                        
                        Button(action: {
                            Task {
                                await apiController.switchToAPIMode()
                            }
                        }) {
                            Text("API Mode")
                                .font(.caption)
                                .fontWeight(.semibold)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(apiController.mode == .apiControlled ? Color.green : Color.gray.opacity(0.3))
                                .foregroundColor(apiController.mode == .apiControlled ? .white : .primary)
                                .cornerRadius(6)
                        }
                        .disabled(apiController.mode == .apiControlled)
                    }
                    
                    if apiController.mode == .apiControlled {
                        Text("✓ Connected to web app - Voice control active")
                            .font(.caption2)
                            .foregroundColor(.green)
                    } else {
                        Text("Tap 'API Mode' to enable voice control")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
                .background(Color.gray.opacity(0.05))
                .cornerRadius(8)
                
                Divider()
                
                // Stability Assist - Most Important!
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: viewModel.controlMode == .manual ? "hand.raised.fill" : "cpu")
                            .foregroundColor(viewModel.controlMode == .manual ? .orange : .green)
                        Text("Control Mode")
                            .fontWeight(.semibold)
                        Spacer()
                        Picker("", selection: $viewModel.controlMode) {
                            Text("Manual").tag(ThrustControlMode.manual)
                            Text("Auto").tag(ThrustControlMode.automatic)
                        }
                        .pickerStyle(SegmentedPickerStyle())
                        .frame(width: 150)
                    }
                    
                    if viewModel.controlMode == .manual {
                        Text("⚠️ You control each engine directly")
                            .font(.caption2)
                            .foregroundColor(.orange)
                    } else {
                        Text("✓ AI controls engines automatically")
                            .font(.caption2)
                            .foregroundColor(.green)
                    }
                }
                .padding()
                .background((viewModel.controlMode == .manual ? Color.orange : Color.green).opacity(0.1))
                .cornerRadius(8)
                
                Divider()
                
                // Individual Engine Control
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: "flame.fill")
                            .foregroundColor(.orange)
                        Text("Individual Engines")
                            .fontWeight(.semibold)
                    }
                    
                    // Engine sliders
                    ForEach(0..<3, id: \.self) { i in
                        let engineLabel = i == 0 ? "Left" : (i == 1 ? "Center" : "Right")
                        let engineEnabled = viewModel.rocketScene.engineManager.engines[safe: i]?.isEnabled ?? true
                        
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(engineLabel)
                                    .font(.caption)
                                    .fontWeight(.medium)
                                Spacer()
                                if viewModel.controlMode == .manual {
                                    Text(String(format: "%.0f N", viewModel.manualEngineThrusts[i]))
                                        .font(.system(.caption, design: .monospaced))
                                        .foregroundColor(engineEnabled ? .orange : .red)
                                } else {
                                    Text(String(format: "%.0f N", viewModel.controller.rt.engineThrusts[safe: i] ?? 0))
                                        .font(.system(.caption, design: .monospaced))
                                        .foregroundColor(engineEnabled ? .green : .red)
                                }
                            }
                            
                            if viewModel.controlMode == .manual && engineEnabled {
                                Slider(value: $viewModel.manualEngineThrusts[i], in: 0...viewModel.engineMaxThrust)
                                    .tint(.orange)
                            } else {
                                Slider(value: .constant(viewModel.controller.rt.engineThrusts[safe: i] ?? 0), in: 0...viewModel.engineMaxThrust)
                                    .tint(engineEnabled ? .green : .red)
                                    .disabled(true)
                            }
                        }
                    }
                    
                    if viewModel.controlMode == .manual {
                        VStack(spacing: 6) {
                            HStack(spacing: 6) {
                                Button("All Full") {
                                    for i in 0..<3 {
                                        viewModel.manualEngineThrusts[i] = viewModel.engineMaxThrust
                                    }
                                }
                                .buttonStyle(.bordered)
                                
                                Button("All Off") {
                                    for i in 0..<3 {
                                        viewModel.manualEngineThrusts[i] = 0
                                    }
                                }
                                .buttonStyle(.bordered)
                            }
                            
                            HStack(spacing: 6) {
                                Button("Center Only") {
                                    viewModel.manualEngineThrusts[0] = 0
                                    viewModel.manualEngineThrusts[1] = viewModel.engineMaxThrust
                                    viewModel.manualEngineThrusts[2] = 0
                                }
                                .buttonStyle(.bordered)
                                
                                Button("L+R Only") {
                                    viewModel.manualEngineThrusts[0] = viewModel.engineMaxThrust
                                    viewModel.manualEngineThrusts[1] = 0
                                    viewModel.manualEngineThrusts[2] = viewModel.engineMaxThrust
                                }
                                .buttonStyle(.bordered)
                            }
                            
                            HStack(spacing: 6) {
                                Button("L+C Only") {
                                    viewModel.manualEngineThrusts[0] = viewModel.engineMaxThrust
                                    viewModel.manualEngineThrusts[1] = viewModel.engineMaxThrust
                                    viewModel.manualEngineThrusts[2] = 0
                                }
                                .buttonStyle(.bordered)
                                
                                Button("R+C Only") {
                                    viewModel.manualEngineThrusts[0] = 0
                                    viewModel.manualEngineThrusts[1] = viewModel.engineMaxThrust
                                    viewModel.manualEngineThrusts[2] = viewModel.engineMaxThrust
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                        .font(.caption2)
                    }
                }
                .padding()
                .background(Color.orange.opacity(0.1))
                .cornerRadius(8)
                
                Divider()
                
                // Engine Failure Simulation
                VStack(alignment: .leading, spacing: 12) {
                    Text("🔥 Failure Simulation")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    
                    Text("Test landing with engine failures")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    
                    HStack(spacing: 8) {
                        Button(action: { viewModel.toggleEngine(0) }) {
                            let enabled = viewModel.rocketScene.engineManager.engines[safe: 0]?.isEnabled ?? true
                            Text("Left")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(enabled ? Color.green : Color.red)
                                .foregroundColor(.white)
                                .cornerRadius(6)
                        }
                        
                        Button(action: { viewModel.toggleEngine(1) }) {
                            let enabled = viewModel.rocketScene.engineManager.engines[safe: 1]?.isEnabled ?? true
                            Text("Center")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(enabled ? Color.green : Color.red)
                                .foregroundColor(.white)
                                .cornerRadius(6)
                        }
                        
                        Button(action: { viewModel.toggleEngine(2) }) {
                            let enabled = viewModel.rocketScene.engineManager.engines[safe: 2]?.isEnabled ?? true
                            Text("Right")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(enabled ? Color.green : Color.red)
                                .foregroundColor(.white)
                                .cornerRadius(6)
                        }
                    }
                    .font(.caption)
                }
                .padding()
                .background(Color.red.opacity(0.1))
                .cornerRadius(8)
                
                Divider()
                
                // Basic Settings
                VStack(alignment: .leading, spacing: 12) {
                    Text("Basic Settings")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    
                    Toggle(isOn: $viewModel.windEnabled) {
                        HStack {
                            Image(systemName: "wind")
                            Text("Wind Effects")
                        }
                    }
                    .tint(.blue)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Max Power Per Engine")
                            Spacer()
                            Text(String(format: "%.0f N", viewModel.engineMaxThrust))
                                .font(.system(.caption, design: .monospaced))
                        }
                        .font(.caption)
                        
                        Slider(value: $viewModel.engineMaxThrust, in: 0...4000)
                            .tint(.orange)
                        
                        Text("Total max = \(String(format: "%.0f", viewModel.engineMaxThrust * 3))N with 3 engines")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
                .background(Color.gray.opacity(0.05))
                .cornerRadius(8)
                
                Divider()
                
                // Advanced PID Tuning (Collapsible)
                DisclosureGroup("Advanced PID Tuning") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("⚠️ Expert Mode - Adjust with caution")
                            .font(.caption)
                            .foregroundColor(.orange)
                        
                        // Attitude Control
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Attitude (Tilt Control)")
                                .font(.caption)
                                .fontWeight(.semibold)
                            
                            HStack {
                                Text("Kp")
                                    .frame(width: 30)
                                Slider(value: $viewModel.attitudeKp, in: 20...200)
                                Text(String(format: "%.0f", viewModel.attitudeKp))
                                    .frame(width: 40)
                                    .font(.caption)
                            }
                            
                            HStack {
                                Text("Kd")
                                    .frame(width: 30)
                                Slider(value: $viewModel.attitudeKd, in: 10...100)
                                Text(String(format: "%.0f", viewModel.attitudeKd))
                                    .frame(width: 40)
                                    .font(.caption)
                            }
                        }
                        
                        Divider()
                        
                        // Lateral Control
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Lateral (Side Position)")
                                .font(.caption)
                                .fontWeight(.semibold)
                            
                            HStack {
                                Text("Kp")
                                    .frame(width: 30)
                                Slider(value: $viewModel.lateralKp, in: 5...50)
                                Text(String(format: "%.0f", viewModel.lateralKp))
                                    .frame(width: 40)
                                    .font(.caption)
                            }
                            
                            HStack {
                                Text("Kd")
                                    .frame(width: 30)
                                Slider(value: $viewModel.lateralKd, in: 2...30)
                                Text(String(format: "%.0f", viewModel.lateralKd))
                                    .frame(width: 40)
                                    .font(.caption)
                            }
                        }
                        
                        Divider()
                        
                        // Vertical Control
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Vertical (Descent Speed)")
                                .font(.caption)
                                .fontWeight(.semibold)
                            
                            HStack {
                                Text("Kp")
                                    .frame(width: 30)
                                Slider(value: $viewModel.verticalKp, in: 100...400)
                                Text(String(format: "%.0f", viewModel.verticalKp))
                                    .frame(width: 40)
                                    .font(.caption)
                            }
                            
                            HStack {
                                Text("Kd")
                                    .frame(width: 30)
                                Slider(value: $viewModel.verticalKd, in: 50...250)
                                Text(String(format: "%.0f", viewModel.verticalKd))
                                    .frame(width: 40)
                                    .font(.caption)
                            }
                        }
                    }
                    .padding(.top, 8)
                }
                .padding()
                .background(Color.gray.opacity(0.05))
                .cornerRadius(8)
                .font(.caption)
            }
            .padding()
        }
        .background(Color.white)
        .cornerRadius(12)
        .shadow(radius: 10)
    }
    
    // MARK: - API Control Panel
    
    private var apiControlPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack {
                Image(systemName: apiController.statusIcon)
                    .foregroundColor(apiController.statusColor)
                Text("API CONTROL")
                    .font(.system(.title3, design: .monospaced))
                    .fontWeight(.bold)
            }
            
            Divider()
            
            // Connection Status
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Status")
                        .fontWeight(.semibold)
                    Spacer()
                    Text(apiController.connectionStatus)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(apiController.statusColor)
                }
                
                Text(apiController.mode.description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding()
            .background(apiController.statusColor.opacity(0.1))
            .cornerRadius(8)
            
            // Mode Toggle
            VStack(alignment: .leading, spacing: 8) {
                Text("Control Mode")
                    .fontWeight(.semibold)
                
                HStack(spacing: 12) {
                    Button(action: {
                        Task {
                            await apiController.switchToStandaloneMode()
                        }
                    }) {
                        HStack {
                            Image(systemName: "ipad")
                            Text("Standalone")
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(apiController.mode == .standalone ? Color.blue : Color.gray.opacity(0.3))
                        .foregroundColor(apiController.mode == .standalone ? .white : .primary)
                        .cornerRadius(8)
                    }
                    .disabled(apiController.mode == .standalone)
                    
                    Button(action: {
                        Task {
                            await apiController.switchToAPIMode()
                        }
                    }) {
                        HStack {
                            Image(systemName: "wifi")
                            Text("API")
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(apiController.mode == .apiControlled ? Color.green : Color.gray.opacity(0.3))
                        .foregroundColor(apiController.mode == .apiControlled ? .white : .primary)
                        .cornerRadius(8)
                    }
                    .disabled(apiController.mode == .apiControlled)
                }
            }
            .padding()
            .background(Color.gray.opacity(0.05))
            .cornerRadius(8)
            
            // API Information
            if apiController.mode == .apiControlled {
                VStack(alignment: .leading, spacing: 8) {
                    Text("API Information")
                        .fontWeight(.semibold)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Commands Processed:")
                            Spacer()
                            Text("\(apiController.commandsProcessed)")
                                .font(.system(.body, design: .monospaced))
                                .fontWeight(.bold)
                        }
                        
                        if !apiController.lastCommandReceived.isEmpty {
                            HStack {
                                Text("Last Command:")
                                Spacer()
                                Text(apiController.lastCommandReceived)
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
                .padding()
                .background(Color.blue.opacity(0.05))
                .cornerRadius(8)
            }
            
            Spacer()
            
            // Instructions
            VStack(alignment: .leading, spacing: 8) {
                Text("Instructions")
                    .fontWeight(.semibold)
                
                if apiController.mode == .standalone {
                    Text("• Use manual controls above\n• Switch to API mode to enable voice control\n• All telemetry is logged locally")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    Text("• Rocket is controlled via web app\n• Voice commands are processed remotely\n• Telemetry is streamed to database\n• Manual controls are disabled")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
            .background(Color.orange.opacity(0.05))
            .cornerRadius(8)
        }
        .padding()
        .background(Color.white)
        .cornerRadius(12)
        .shadow(radius: 10)
    }
    
    // MARK: - Helper Functions
    
    private var fuelPercent: Float {
        (viewModel.controller.rt.fuelMass / viewModel.controller.cfg.fuelMass0) * 100
    }
    
    private var thrustPercent: Float {
        let maxTotal = viewModel.controller.cfg.engineMaxThrust * Float(viewModel.controller.cfg.numEngines)
        return (viewModel.controller.rt.totalThrustCmd / maxTotal) * 100
    }
    
    private var horizontalVelocityColor: Color {
        let v = abs(viewModel.controller.rt.horizontalSpeed)
        if v > 2.0 { return .red }
        else if v > 1.0 { return .yellow }
        else { return .green }
    }
    
    private var phaseColor: Color {
        switch viewModel.controller.rt.phase {
        case .boostback: return .cyan
        case .entry: return .blue
        case .landing: return .yellow
        case .touchdown: return .orange
        case .landed: return .green
        }
    }
    
    private var altitudeColor: Color {
        let alt = viewModel.controller.rt.altitude
        if alt < 0.5 { return .red }
        else if alt < 2.0 { return .yellow }
        else { return .green }
    }
    
    private var velocityColor: Color {
        let v = abs(viewModel.controller.rt.verticalSpeed)
        if v > 1.5 { return .red }
        else if v > 0.5 { return .yellow }
        else { return .green }
    }
    
    private var tiltColor: Color {
        let tilt = viewModel.controller.rt.tiltDeg
        if tilt > 15 { return .red }
        else if tilt > 8 { return .orange }
        else if tilt > 5 { return .yellow }
        else { return .green }
    }
    
    private var lateralColor: Color {
        let lat = viewModel.controller.rt.lateralError
        if lat > 2.0 { return .red }
        else if lat > 1.0 { return .orange }
        else { return .green }
    }
    
    private var fuelColor: Color {
        if fuelPercent < 20 { return .red }
        else if fuelPercent < 50 { return .orange }
        else { return .green }
    }
    
    private func assistColor(_ value: Float) -> Color {
        if value < 30 { return .red }      // Expert mode - difficult
        else if value < 60 { return .orange }  // Moderate assist
        else { return .green }             // Easy mode
    }
}

// MARK: - View Model

class RocketViewModel: ObservableObject {
    @Published var windEnabled = false {  // OFF by default
        didSet { controller.cfg.windEnabled = windEnabled }
    }
    
    @Published var stabilityAssist: Float = 100.0 {
        didSet { controller.cfg.stabilityAssist = stabilityAssist }
    }
    
    @Published var controlMode: ThrustControlMode = .automatic {
        didSet {
            controller.rt.controlMode = controlMode
            if controlMode == .manual {
                // Initialize manual thrusts to current auto values
                manualEngineThrusts = controller.rt.engineThrusts
                // Disable fuel burning visual in manual mode (thrust particles will show instead)
                rocketScene?.engineManager.setAllFuelBurning(enabled: false)
                print("🔧 Switched to MANUAL mode - fuel burning visual OFF")
            } else {
                // Enable fuel burning visual in auto mode for aesthetic effect
                rocketScene?.engineManager.setAllFuelBurning(enabled: true)
                print("✓ Switched to AUTO mode - fuel burning visual ON")
            }
        }
    }
    
    @Published var manualEngineThrusts: [Float] = [0, 0, 0] {
        didSet {
            controller.rt.manualEngineThrusts = manualEngineThrusts
        }
    }
    
    // Controller gains (two-way binding with config)
    @Published var lateralKp: Float = 15 {
        didSet { controller.cfg.lateralPID.kp = lateralKp }
    }
    @Published var lateralKd: Float = 8 {
        didSet { controller.cfg.lateralPID.kd = lateralKd }
    }
    
    @Published var verticalKp: Float = 180 {
        didSet { controller.cfg.verticalPD.kp = verticalKp }
    }
    @Published var verticalKd: Float = 90 {
        didSet { controller.cfg.verticalPD.kd = verticalKd }
    }
    
    @Published var attitudeKp: Float = 80 {
        didSet { controller.cfg.attitudePID.kp = attitudeKp }
    }
    @Published var attitudeKd: Float = 40 {
        didSet { controller.cfg.attitudePID.kd = attitudeKd }
    }
    
    @Published var engineMaxThrust: Float = 3000 {
        didSet { controller.cfg.engineMaxThrust = engineMaxThrust }
    }
    
    @Published var cameraMode: CameraMode = .defaultView
    
    // Camera gesture controls
    var cameraOffset = SCNVector3(0, 0, 0)
    var cameraZoom: Float = 1.0
    
    let controller = RocketController()
    var rocketScene: RocketScene!
    
    init() {
        print("🎯 Initializing RocketViewModel...")
        rocketScene = RocketScene(config: controller.cfg)
        // Sync initial values
        windEnabled = controller.cfg.windEnabled
        engineMaxThrust = controller.cfg.engineMaxThrust
        stabilityAssist = controller.cfg.stabilityAssist
        // Enable fuel burning visual effect for auto mode by default
        rocketScene.engineManager.setAllFuelBurning(enabled: controlMode == .automatic)
        print("✓ RocketViewModel initialized")
        print("🔥 Fuel burning visual effect: \(controlMode == .automatic ? "ON (Auto mode)" : "OFF (Manual mode)")")
    }
    
    func setupAPIController(_ apiController: APIController) {
        apiController.setRocketController(controller)
        apiController.setRocketScene(rocketScene)
    }
    
    func resetSimulation() {
        // Switch to auto mode and reset
        controlMode = ThrustControlMode.automatic
        manualEngineThrusts = [0, 0, 0]
        
        controller.reset(rocket: rocketScene.rocket, engineManager: rocketScene.engineManager, initialPosition: [-10, 25, 0])
        
        // Re-enable fuel burning visual for auto mode
        rocketScene.engineManager.setAllFuelBurning(enabled: true)
        
        print("🔄 Reset complete - Auto mode active")
        print("🔥 Fuel burning visual restarted")
    }
    
    func toggleEngine(_ id: Int) {
        let engine = rocketScene.engineManager.engines[id]
        if engine.isEnabled {
            engine.disable()
        } else {
            engine.enable()
        }
        objectWillChange.send()  // Force UI update
    }
    
    func resetCamera() {
        cameraOffset = SCNVector3(0, 0, 0)
        cameraZoom = 1.0
        print("📹 Camera reset to default position and zoom")
    }
}

// MARK: - SceneKit View

struct SceneKitView: UIViewRepresentable {
    @ObservedObject var viewModel: RocketViewModel
    @ObservedObject var apiController: APIController
    
    func makeUIView(context: Context) -> SCNView {
        let scnView = SCNView()
        scnView.scene = viewModel.rocketScene.scene
        scnView.allowsCameraControl = false  // Disabled so we can control camera programmatically
        scnView.autoenablesDefaultLighting = false
        scnView.backgroundColor = UIColor(red: 0.85, green: 0.9, blue: 0.95, alpha: 1.0)  // Bright sky blue
        scnView.delegate = context.coordinator
        scnView.isPlaying = true
        
        // Set the camera as point of view
        scnView.pointOfView = viewModel.rocketScene.camera
        
        // Show FPS stats
        scnView.showsStatistics = true
        
        // Add gesture recognizers for camera control
        let panGesture = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        scnView.addGestureRecognizer(panGesture)
        
        let pinchGesture = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePinch(_:)))
        scnView.addGestureRecognizer(pinchGesture)
        
        print("✓ SCNView configured - isPlaying: \(scnView.isPlaying), scene has \(scnView.scene?.rootNode.childNodes.count ?? 0) children")
        
        return scnView
    }
    
    func updateUIView(_ uiView: SCNView, context: Context) {
        // Update view if needed
    }
    
    func makeCoordinator() -> Coordinator {
        let coordinator = Coordinator(viewModel: viewModel)
        coordinator.setAPIController(apiController)
        return coordinator
    }
    
    // MARK: - Coordinator (Scene Renderer Delegate)
    
    class Coordinator: NSObject, SCNSceneRendererDelegate {
        let viewModel: RocketViewModel
        var lastUpdateTime: TimeInterval?
        var apiController: APIController?
        
        // Telemetry streaming throttle
        private var lastTelemetryTime: TimeInterval = 0
        private let telemetryInterval: TimeInterval = 0.1 // 10 Hz
        
        init(viewModel: RocketViewModel) {
            self.viewModel = viewModel
        }
        
        func setAPIController(_ controller: APIController) {
            self.apiController = controller
        }
        
        func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
            guard let lastTime = lastUpdateTime else {
                lastUpdateTime = time
                print("🎮 Renderer started")
                return
            }
            
            let dt = time - lastTime
            lastUpdateTime = time
            
            // Update controller (with differential thrust control)
            viewModel.controller.update(
                rocket: viewModel.rocketScene.rocket,
                target: viewModel.rocketScene.pad,
                engineManager: viewModel.rocketScene.engineManager,
                dt: dt
            )
            
            // Update engine visuals (particles, glows, etc.)
            viewModel.rocketScene.updateEngines(dt: Float(dt))
            
            // Update camera position based on camera mode
            updateCamera()
            
            // Stream telemetry to API if in API mode
            if time - lastTelemetryTime >= telemetryInterval {
                if let apiController = apiController {
                    lastTelemetryTime = time
                    
                    let coordinates = viewModel.rocketScene.rocket.presentation.simdPosition
                    let engines = viewModel.rocketScene.engineManager.engines
                    
                    Task { @MainActor in
                        print("📡 Streaming telemetry - Mode: \(apiController.mode), Connected: \(apiController.isConnected)")
                        
                        await apiController.streamTelemetry(
                            from: viewModel.controller.rt,
                            config: viewModel.controller.cfg,
                            coordinates: coordinates,
                            engines: engines
                        )
                    }
                }
            }
            
            // Force SwiftUI update for telemetry
            DispatchQueue.main.async {
                self.viewModel.objectWillChange.send()
            }
        }
        
        func updateCamera() {
            let camera = viewModel.rocketScene.camera
            let rocket = viewModel.rocketScene.rocket
            let pad = viewModel.rocketScene.pad
            let rocketPos = rocket.presentation.position
            let padPos = pad.position
            
            // Get camera offset and zoom from gestures
            let offset = viewModel.cameraOffset
            let zoom = viewModel.cameraZoom
            
            // Remove any existing constraints first
            camera.constraints = []
            
            var basePosition = SCNVector3(0, 0, 0)
            
            switch viewModel.cameraMode {
            case .defaultView:
                // Original static position - overview of entire scene
                basePosition = SCNVector3(25, 15, 25)
                
                // Apply zoom (move camera closer/farther)
                let direction = SCNVector3(
                    basePosition.x - 10,
                    basePosition.y - 5,
                    basePosition.z
                )
                camera.position = SCNVector3(
                    10 + direction.x * zoom + offset.x,
                    5 + direction.y * zoom + offset.y,
                    direction.z * zoom + offset.z
                )
                
                camera.eulerAngles = SCNVector3(
                    -Float.pi / 6,  // Pitch down 30 degrees
                    Float.pi / 4,   // Yaw 45 degrees
                    0               // No roll
                )
                
            case .engineView:
                // Looking UP at engines from ground level, follows rocket
                basePosition = SCNVector3(
                    rocketPos.x - 4,    // Behind the rocket
                    0,                  // Ground level
                    8                   // Z offset for angle
                )
                
                camera.position = SCNVector3(
                    basePosition.x * zoom + offset.x,
                    basePosition.y + offset.y,
                    basePosition.z * zoom + offset.z
                )
                
                // Use constraint to look at rocket's bottom (engines)
                let lookAt = SCNLookAtConstraint(target: rocket)
                lookAt.isGimbalLockEnabled = true
                camera.constraints = [lookAt]
                
            case .followRocket:
                // Follow rocket from behind and to the side
                basePosition = SCNVector3(
                    rocketPos.x - 10,   // Behind the rocket
                    rocketPos.y + 2,    // Slightly above
                    15                  // Z offset for perspective
                )
                
                let direction = SCNVector3(-10, 2, 15)
                camera.position = SCNVector3(
                    rocketPos.x + direction.x * zoom + offset.x,
                    rocketPos.y + direction.y * zoom + offset.y,
                    direction.z * zoom + offset.z
                )
                
                // Use constraint to always look at rocket
                let lookAt = SCNLookAtConstraint(target: rocket)
                lookAt.isGimbalLockEnabled = true
                camera.constraints = [lookAt]
                
            case .padView:
                // Static view from near the landing pad
                basePosition = SCNVector3(
                    padPos.x - 8,       // Behind the pad
                    2,                  // Eye level
                    12                  // Z offset for perspective
                )
                
                let direction = SCNVector3(-8, 2, 12)
                camera.position = SCNVector3(
                    padPos.x + direction.x * zoom + offset.x,
                    direction.y * zoom + offset.y,
                    direction.z * zoom + offset.z
                )
                
                // Look at a point above the pad to see rocket approach
                camera.eulerAngles = SCNVector3(
                    -Float.pi / 12,     // Slight downward angle
                    Float.pi / 6,       // Angled toward pad
                    0
                )
                
            case .topDown:
                // Bird's eye view straight down
                let midX = (0 + padPos.x) / 2
                basePosition = SCNVector3(midX, 35, 0)
                
                camera.position = SCNVector3(
                    midX + offset.x,
                    35 * zoom + offset.y,
                    offset.z
                )
                
                camera.eulerAngles = SCNVector3(
                    -Float.pi / 2,      // Look straight down
                    0,
                    0
                )
            }
        }
        
        // MARK: - Gesture Handlers
        
        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            let translation = gesture.translation(in: gesture.view)
            
            switch gesture.state {
            case .changed:
                // Update camera offset based on pan
                let sensitivity: Float = 0.01
                viewModel.cameraOffset.x += Float(translation.x) * sensitivity
                viewModel.cameraOffset.y -= Float(translation.y) * sensitivity
                gesture.setTranslation(.zero, in: gesture.view)
                
            default:
                break
            }
        }
        
        @objc func handlePinch(_ gesture: UIPinchGestureRecognizer) {
            switch gesture.state {
            case .changed:
                // Update camera zoom
                viewModel.cameraZoom *= Float(gesture.scale)
                viewModel.cameraZoom = clamp(viewModel.cameraZoom, min: 0.5, max: 3.0)
                gesture.scale = 1.0
                
            default:
                break
            }
        }
    }
}

// MARK: - Preview

#Preview {
    RocketView()
        .frame(width: 1200, height: 800)
}

// MARK: - Array Extension for Safe Access

extension Array {
    subscript(safe index: Int) -> Element? {
        return indices.contains(index) ? self[index] : nil
    }
}
