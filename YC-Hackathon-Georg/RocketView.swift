//
//  RocketView.swift
//  YC-Hackathon-Georg
//
//  SwiftUI + SceneKit integration with redesigned HUD
//

import SwiftUI
import SceneKit
import Combine

// MARK: - Main Rocket View

struct RocketView: View {
    @StateObject private var viewModel = RocketViewModel()
    
    var body: some View {
        ZStack {
            // SceneKit View
            SceneKitView(viewModel: viewModel)
                .ignoresSafeArea()
            
            // Left: Telemetry & Status
            HStack(alignment: .top, spacing: 0) {
                telemetryPanel
                    .frame(width: 280)
                    .padding()
                
                Spacer()
                
                // Right: Control Panel
                controlPanel
                    .frame(width: 320)
                    .padding()
            }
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
                dataRow(label: "Tilt Angle", value: String(format: "%.1f°", viewModel.controller.rt.tiltDeg), color: tiltColor)
                dataRow(label: "Lateral Error", value: String(format: "%.2f m", viewModel.controller.rt.lateralError), color: lateralColor)
            }
            
            Divider().background(Color.white.opacity(0.5))
            
            // Engine & Fuel
            VStack(alignment: .leading, spacing: 8) {
                dataRow(label: "Thrust", value: String(format: "%.0f N (%.0f%%)", viewModel.controller.rt.thrustCmdN, thrustPercent), color: .cyan)
                dataRow(label: "Fuel Remaining", value: String(format: "%.1f%%", fuelPercent), color: fuelColor)
            }
            
            Divider().background(Color.white.opacity(0.5))
            
            // Status & Modes
            VStack(alignment: .leading, spacing: 8) {
                statusRow(label: "Phase", value: viewModel.controller.rt.phase.rawValue.uppercased(), color: phaseColor)
                
                if viewModel.controller.rt.tiltDeg > emergencyThreshold {
                    statusRow(label: "⚠️ RECOVERY MODE", value: "ACTIVE (\(Int(viewModel.stabilityAssist))%)", color: .red)
                }
                
                if viewModel.manualMode {
                    statusRow(label: "🔧 ENGINE MANUAL", value: "ACTIVE", color: .orange)
                }
                
                if viewModel.stabilityAssist >= 99 {
                    statusRow(label: "🔒 GYRO LOCK", value: "LOCKED UPRIGHT", color: .cyan)
                }
                
                if viewModel.windEnabled {
                    statusRow(label: "Wind", value: "ON", color: .orange)
                }
                
                statusRow(label: "Stability Assist", value: "\(Int(viewModel.stabilityAssist))%", color: assistColor(viewModel.stabilityAssist))
            }
            
            Spacer()
            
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
                
                // Stability Assist - Most Important!
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "shield.fill")
                            .foregroundColor(.blue)
                        Text("Stability Assist")
                            .fontWeight(.semibold)
                        Spacer()
                        Text("\(Int(viewModel.stabilityAssist))%")
                            .font(.system(.body, design: .monospaced))
                            .fontWeight(.bold)
                            .foregroundColor(assistColor(viewModel.stabilityAssist))
                    }
                    
                    Slider(value: $viewModel.stabilityAssist, in: 0...100)
                        .tint(.blue)
                    
                    Text(assistHelpText(viewModel.stabilityAssist))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .padding()
                .background(Color.blue.opacity(0.1))
                .cornerRadius(8)
                
                Divider()
                
                // Engine Control Panel
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "flame.fill")
                            .foregroundColor(.orange)
                        Text("Engine Control")
                            .fontWeight(.semibold)
                        Spacer()
                        Toggle("Manual", isOn: $viewModel.manualMode)
                            .labelsHidden()
                            .tint(.orange)
                    }
                    
                    // Live thrust display
                    HStack {
                        Text("Current Thrust")
                            .font(.caption)
                        Spacer()
                        Text(String(format: "%.0f N (%.0f%%)", 
                                  viewModel.controller.rt.thrustCmdN,
                                  thrustPercent))
                            .font(.system(.caption, design: .monospaced))
                            .fontWeight(.bold)
                            .foregroundColor(thrustPercent > 0 ? .orange : .gray)
                    }
                    
                    // Thrust slider (shows auto thrust in auto mode, controllable in manual mode)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("0")
                                .font(.caption2)
                                .foregroundColor(.gray)
                            
                            if viewModel.manualMode {
                                Slider(value: $viewModel.manualThrust, in: 0...viewModel.maxThrust)
                                    .tint(.orange)
                            } else {
                                // Read-only slider showing auto thrust
                                Slider(value: .constant(viewModel.controller.rt.thrustCmdN), in: 0...viewModel.maxThrust)
                                    .tint(.green)
                                    .disabled(true)
                            }
                            
                            Text(String(format: "%.0f", viewModel.maxThrust))
                                .font(.caption2)
                                .foregroundColor(.gray)
                        }
                        
                        if viewModel.manualMode {
                            Text("⚠️ Manual mode - drag slider to control thrust")
                                .font(.caption2)
                                .foregroundColor(.orange)
                        } else {
                            Text("✓ Auto mode - slider shows live automatic thrust")
                                .font(.caption2)
                                .foregroundColor(.green)
                        }
                    }
                }
                .padding()
                .background(Color.orange.opacity(0.1))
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
                            Text("Max Engine Power")
                            Spacer()
                            Text(String(format: "%.0f N", viewModel.maxThrust))
                                .font(.system(.caption, design: .monospaced))
                        }
                        .font(.caption)
                        
                        Slider(value: $viewModel.maxThrust, in: 5000...12000)
                            .tint(.orange)
                        
                        Text("Higher = more power but harder to control")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Target Hover Height")
                            Spacer()
                            Text(String(format: "%.1f m", viewModel.hoverAltitude))
                                .font(.system(.caption, design: .monospaced))
                        }
                        .font(.caption)
                        
                        Slider(value: $viewModel.hoverAltitude, in: 2...8)
                            .tint(.green)
                        
                        Text("Lower = faster landing approach")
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
    
    // MARK: - Helper Functions
    
    private func assistHelpText(_ assist: Float) -> String {
        if assist < 20 {
            return "🔥 Expert - Very challenging, realistic physics"
        } else if assist < 50 {
            return "⚡ Hard - Some recovery assistance"
        } else if assist < 80 {
            return "✅ Balanced - Good for learning"
        } else {
            return "🛡️ Easy - Maximum stabilization, hard to fail"
        }
    }
    
    private func assistColor(_ assist: Float) -> Color {
        if assist < 20 { return .red }
        else if assist < 50 { return .orange }
        else if assist < 80 { return .green }
        else { return .blue }
    }
    
    private var emergencyThreshold: Float {
        let assistLevel = viewModel.stabilityAssist / 100.0
        return assistLevel > 0.01 ? (20.0 - assistLevel * 10.0) : 1000.0
    }
    
    private var fuelPercent: Float {
        (viewModel.controller.rt.fuelMass / viewModel.controller.cfg.fuelMass0) * 100
    }
    
    private var thrustPercent: Float {
        (viewModel.controller.rt.thrustCmdN / viewModel.controller.cfg.maxThrust) * 100
    }
    
    private var phaseColor: Color {
        switch viewModel.controller.rt.phase {
        case .approach: return .cyan
        case .descend: return .yellow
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
}

// MARK: - View Model

class RocketViewModel: ObservableObject {
    @Published var windEnabled = false {  // OFF by default
        didSet { controller.cfg.windEnabled = windEnabled }
    }
    
    @Published var manualMode = false {
        didSet {
            controller.rt.manualMode = manualMode
            // When switching to manual, start at current auto thrust
            if manualMode {
                manualThrust = controller.rt.thrustCmdN
                print("🔧 Switched to MANUAL mode - Thrust: \(manualThrust)N")
            } else {
                print("✓ Switched to AUTO mode")
            }
        }
    }
    
    @Published var manualThrust: Float = 0 {
        didSet { controller.rt.manualThrust = manualThrust }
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
    
    @Published var maxThrust: Float = 9000 {
        didSet { controller.cfg.maxThrust = maxThrust }
    }
    @Published var hoverAltitude: Float = 4.0 {
        didSet { controller.cfg.hoverAltitude = hoverAltitude }
    }
    
    @Published var stabilityAssist: Float = 100 {  // 100% by default
        didSet { controller.cfg.stabilityAssist = stabilityAssist }
    }
    
    let controller = RocketController()
    var rocketScene: RocketScene!
    
    init() {
        print("🎯 Initializing RocketViewModel...")
        rocketScene = RocketScene(config: controller.cfg)
        // Sync initial values
        windEnabled = controller.cfg.windEnabled
        stabilityAssist = controller.cfg.stabilityAssist
        print("✓ RocketViewModel initialized")
    }
    
    func resetSimulation() {
        // Turn off manual mode before reset
        manualMode = false
        manualThrust = 0
        
        controller.reset(rocket: rocketScene.rocket, initialPosition: [0, 15, 0])
        
        print("🔄 Reset complete - Manual mode disabled, Auto mode active")
    }
}

// MARK: - SceneKit View

struct SceneKitView: UIViewRepresentable {
    @ObservedObject var viewModel: RocketViewModel
    
    func makeUIView(context: Context) -> SCNView {
        let scnView = SCNView()
        scnView.scene = viewModel.rocketScene.scene
        scnView.allowsCameraControl = true
        scnView.autoenablesDefaultLighting = false
        scnView.backgroundColor = UIColor(red: 0.85, green: 0.9, blue: 0.95, alpha: 1.0)  // Bright sky blue
        scnView.delegate = context.coordinator
        scnView.isPlaying = true
        
        // Set the camera as point of view
        scnView.pointOfView = viewModel.rocketScene.camera
        
        // Show FPS stats
        scnView.showsStatistics = true
        
        print("✓ SCNView configured - isPlaying: \(scnView.isPlaying), scene has \(scnView.scene?.rootNode.childNodes.count ?? 0) children")
        
        return scnView
    }
    
    func updateUIView(_ uiView: SCNView, context: Context) {
        // Update view if needed
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(viewModel: viewModel)
    }
    
    // MARK: - Coordinator (Scene Renderer Delegate)
    
    class Coordinator: NSObject, SCNSceneRendererDelegate {
        let viewModel: RocketViewModel
        var lastUpdateTime: TimeInterval?
        
        init(viewModel: RocketViewModel) {
            self.viewModel = viewModel
        }
        
        func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
            guard let lastTime = lastUpdateTime else {
                lastUpdateTime = time
                print("🎮 Renderer started")
                return
            }
            
            let dt = time - lastTime
            lastUpdateTime = time
            
            // Update controller
            viewModel.controller.update(
                rocket: viewModel.rocketScene.rocket,
                target: viewModel.rocketScene.pad,
                dt: dt
            )
            
            // Update visual effects (particles reflect thrust level)
            let thrustPercent = viewModel.controller.rt.thrustCmdN / viewModel.controller.cfg.maxThrust
            viewModel.rocketScene.updatePlume(thrustPercent: thrustPercent)
            
            // Force SwiftUI update for telemetry
            DispatchQueue.main.async {
                self.viewModel.objectWillChange.send()
            }
        }
    }
}

// MARK: - Preview

#Preview {
    RocketView()
        .frame(width: 1200, height: 800)
}
