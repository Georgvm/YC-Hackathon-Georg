//
//  ControlRoomView.swift
//  YC-Hackathon-Georg
//
//  Control Room view with multiple camera feeds and video streams
//

import SwiftUI
import SceneKit

struct ControlRoomView: View {
    @ObservedObject var viewModel: RocketViewModel
    @Binding var isPresented: Bool
    @StateObject private var voiceControl = VoiceControlManager()
    @State private var showingVoiceError = false
    
    var body: some View {
        ZStack {
            // Background
            Color.black.opacity(0.95)
                .ignoresSafeArea()
            
            VStack(spacing: 20) {
                // Header with telemetry
                HStack(alignment: .top, spacing: 20) {
                    Text("🚀 CONTROL ROOM")
                        .font(.system(.title, design: .monospaced))
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    // Telemetry data
                    HStack(spacing: 16) {
                        telemetryItem(label: "Phase", value: viewModel.controller.rt.phase.rawValue.uppercased(), color: phaseColor)
                        
                        telemetryItem(label: "Control", value: viewModel.controller.rt.controlMode.rawValue.uppercased(), 
                                     color: viewModel.controller.rt.controlMode == .manual ? .orange : .green)
                        
                        let enabledCount = viewModel.rocketScene.engineManager.getEnabledEngineCount()
                        let engineStatusColor: Color = enabledCount == 3 ? .green : (enabledCount == 2 ? .yellow : .red)
                        telemetryItem(label: "Engines", value: "\(enabledCount)/3", color: engineStatusColor)
                        
                        telemetryItem(label: "Tilt", value: String(format: "%.1f°", viewModel.controller.rt.tiltDeg), color: tiltColor)
                    }
                    
                    // Voice Connection Button
                    VStack(spacing: 4) {
                        Button(action: { 
                            Task {
                                if voiceControl.isConnected {
                                    voiceControl.disconnect()
                                } else {
                                    await voiceControl.connect()
                                    if let error = voiceControl.errorMessage {
                                        showingVoiceError = true
                                    }
                                }
                            }
                        }) {
                            HStack {
                                Image(systemName: voiceControl.isConnected ? "mic.fill" : "mic.slash")
                                Text("Microphone")
                                    .fontWeight(.semibold)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(voiceControl.isConnected ? Color.green : Color.clear)
                            .foregroundColor(voiceControl.isConnected ? .white : .red)
                            .cornerRadius(8)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(voiceControl.isConnected ? Color.clear : Color.red, lineWidth: 2)
                            )
                        }
                        
                        // Status indicator
                        Text(voiceControl.connectionStatus)
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundColor(voiceControl.isConnected ? .green : .gray)
                    }
                    .alert("Voice Control Error", isPresented: $showingVoiceError) {
                        Button("OK", role: .cancel) { 
                            voiceControl.errorMessage = nil
                        }
                    } message: {
                        Text(voiceControl.errorMessage ?? "Unknown error")
                    }
                    
                    Button(action: { isPresented = false }) {
                        HStack {
                            Image(systemName: "xmark.circle.fill")
                            Text("CLOSE")
                                .fontWeight(.semibold)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.red)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                    }
                }
                .padding()
                
                // 6-tile grid layout
                GeometryReader { geometry in
                    let tileWidth = (geometry.size.width - 60) / 3  // 3 columns with spacing
                    let tileHeight = (geometry.size.height - 40) / 2  // 2 rows with spacing
                    
                    VStack(spacing: 20) {
                        // Top row: 3 camera views
                        HStack(spacing: 20) {
                            // Tile 1: Elevated side view of landing pad
                            CameraTile(
                                title: "LANDING PAD VIEW",
                                viewModel: viewModel,
                                cameraType: .topDown
                            )
                            .frame(width: tileWidth, height: tileHeight)
                            
                            // Tile 2: Side view of engines
                            CameraTile(
                                title: "ENGINE VIEW",
                                viewModel: viewModel,
                                cameraType: .engineView
                            )
                            .frame(width: tileWidth, height: tileHeight)
                            
                            // Tile 3: Side view of rocket
                            CameraTile(
                                title: "ROCKET SIDE VIEW",
                                viewModel: viewModel,
                                cameraType: .sideView
                            )
                            .frame(width: tileWidth, height: tileHeight)
                        }
                        
                        // Bottom row: 3 video feed placeholders
                        HStack(spacing: 20) {
                            VideoFeedTile(feedNumber: 1)
                                .frame(width: tileWidth, height: tileHeight)
                            
                            VideoFeedTile(feedNumber: 2)
                                .frame(width: tileWidth, height: tileHeight)
                            
                            VideoFeedTile(feedNumber: 3)
                                .frame(width: tileWidth, height: tileHeight)
                        }
                    }
                }
                .padding()
            }
        }
    }
    
    // MARK: - Telemetry Item
    
    private func telemetryItem(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .center, spacing: 4) {
            Text(label)
                .font(.system(.caption2, design: .monospaced))
                .foregroundColor(.white.opacity(0.7))
            Text(value)
                .font(.system(.caption, design: .monospaced))
                .fontWeight(.bold)
                .foregroundColor(color)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(color.opacity(0.2))
                .cornerRadius(4)
        }
    }
    
    // MARK: - Helper Functions for Colors
    
    private var phaseColor: Color {
        switch viewModel.controller.rt.phase {
        case .boostback: return .cyan
        case .entry: return .blue
        case .landing: return .yellow
        case .touchdown: return .orange
        case .landed: return .green
        }
    }
    
    private var tiltColor: Color {
        let tilt = viewModel.controller.rt.tiltDeg
        if tilt > 15 { return .red }
        else if tilt > 8 { return .orange }
        else if tilt > 5 { return .yellow }
        else { return .green }
    }
}

// MARK: - Camera Tile

enum ControlRoomCameraType {
    case topDown
    case engineView
    case sideView
}

struct CameraTile: View {
    let title: String
    let viewModel: RocketViewModel
    let cameraType: ControlRoomCameraType
    
    var body: some View {
        VStack(spacing: 0) {
            // Title bar
            Text(title)
                .font(.system(.caption, design: .monospaced))
                .fontWeight(.bold)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(8)
                .background(Color.blue)
            
            // SceneKit view with dedicated camera
            ControlRoomSceneView(viewModel: viewModel, cameraType: cameraType)
                .background(Color.black)
        }
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.blue, lineWidth: 2)
        )
    }
}

// MARK: - Control Room Scene View

struct ControlRoomSceneView: UIViewRepresentable {
    @ObservedObject var viewModel: RocketViewModel
    let cameraType: ControlRoomCameraType
    
    func makeUIView(context: Context) -> SCNView {
        let scnView = SCNView()
        scnView.scene = viewModel.rocketScene.scene
        scnView.allowsCameraControl = false
        scnView.autoenablesDefaultLighting = false
        scnView.backgroundColor = UIColor(red: 0.85, green: 0.9, blue: 0.95, alpha: 1.0)
        scnView.isPlaying = true
        
        // Create a dedicated camera for this view
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.zNear = 0.1
        camera.camera?.zFar = 1000
        camera.camera?.fieldOfView = 75
        
        // Position camera based on type
        configureCameraPosition(camera: camera)
        
        // Add camera to scene temporarily (it will be used only by this view)
        viewModel.rocketScene.scene.rootNode.addChildNode(camera)
        context.coordinator.dedicatedCamera = camera
        
        scnView.pointOfView = camera
        scnView.delegate = context.coordinator
        
        return scnView
    }
    
    func updateUIView(_ uiView: SCNView, context: Context) {
        // Update camera position each frame
        if let camera = context.coordinator.dedicatedCamera {
            configureCameraPosition(camera: camera)
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(viewModel: viewModel, cameraType: cameraType)
    }
    
    private func configureCameraPosition(camera: SCNNode) {
        let rocket = viewModel.rocketScene.rocket
        let rocketPos = rocket.presentation.position
        let pad = viewModel.rocketScene.pad
        let padPos = pad.position
        
        switch cameraType {
        case .topDown:
            // Elevated side angle view of the landing pad
            camera.position = SCNVector3(padPos.x + 8, 12, padPos.z + 12)
            let lookAt = SCNLookAtConstraint(target: pad)
            lookAt.isGimbalLockEnabled = true
            camera.constraints = [lookAt]
            
        case .engineView:
            // Top-down view onto engines - VERY CLOSE AND SLIGHTLY HIGHER
            camera.position = SCNVector3(rocketPos.x, rocketPos.y + 0.3, rocketPos.z + 1.0)
            camera.eulerAngles = SCNVector3(-Float.pi / 3, 0, 0)  // Angled down towards engines
            camera.constraints = []
            
        case .sideView:
            // Side view of entire rocket
            camera.position = SCNVector3(rocketPos.x - 8, rocketPos.y, rocketPos.z + 12)
            let lookAt = SCNLookAtConstraint(target: rocket)
            lookAt.isGimbalLockEnabled = true
            camera.constraints = [lookAt]
        }
    }
    
    class Coordinator: NSObject, SCNSceneRendererDelegate {
        let viewModel: RocketViewModel
        let cameraType: ControlRoomCameraType
        var dedicatedCamera: SCNNode?
        
        init(viewModel: RocketViewModel, cameraType: ControlRoomCameraType) {
            self.viewModel = viewModel
            self.cameraType = cameraType
        }
        
        func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
            // Camera positions are updated in updateUIView
        }
    }
}

// MARK: - Video Feed Tile

struct VideoFeedTile: View {
    let feedNumber: Int
    
    var body: some View {
        ZStack {
            // Black background
            Color.black
            
            VStack(spacing: 12) {
                // Try to load the test image from assets
                if let image = UIImage(named: "video-stream-test-image") {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .opacity(0.3)
                } else {
                    // Fallback if image not found
                    Image(systemName: "video.slash")
                        .font(.system(size: 60))
                        .foregroundColor(.gray)
                }
                
                Text("LIVE VIDEO FEED NOT ACTIVE")
                    .font(.system(.caption, design: .monospaced))
                    .fontWeight(.bold)
                    .foregroundColor(.red)
                
                Text("Feed #\(feedNumber)")
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundColor(.gray)
            }
            .padding()
        }
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.red, lineWidth: 2)
        )
    }
}

// MARK: - Preview

#Preview {
    ControlRoomView(
        viewModel: RocketViewModel(),
        isPresented: .constant(true)
    )
    .frame(width: 1200, height: 800)
}

