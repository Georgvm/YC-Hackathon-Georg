//
//  VoiceControlManager.swift
//  YC-Hackathon-Georg
//
//  Voice control integration with Pipecat voice-to-voice server
//

import Foundation
import AVFoundation
import Combine
import Daily

// MARK: - Voice Control Manager

@MainActor
class VoiceControlManager: ObservableObject {
    @Published var isConnected: Bool = false
    @Published var isRecording: Bool = false
    @Published var connectionStatus: String = "Disconnected"
    @Published var errorMessage: String?
    
    private var dailyRoomURL: String?
    private var dailyToken: String?
    private var callClient: CallClient?
    
    // Pipecat Cloud configuration
    private let botStartURL = "https://api.pipecat.daily.co/v1/public/hackathon/start"
    private let botStartAPIKey = "pk_cb28dc75-f05d-42a7-b7b9-83a276c9674b"
    private let hardcodedSessionID = "rocket_12345"
    
    init() {
        // No parameters needed - using Pipecat Cloud hosted service
    }
    
    // MARK: - Connection Management
    
    func connect() async {
        print("🎤 Starting voice control connection to Pipecat Cloud...")
        connectionStatus = "Connecting to bot..."
        
        do {
            // Request microphone permission
            let granted = await requestMicrophonePermission()
            guard granted else {
                errorMessage = "Microphone permission denied"
                connectionStatus = "Permission Denied"
                return
            }
            
            // Start Pipecat bot session and get Daily room
            connectionStatus = "Starting AI bot..."
            try await startPipecatBot()
            
            guard let sessionId = dailyRoomURL else {
                throw VoiceControlError.connectionFailed
            }
            
            print("✅ Pipecat bot started")
            print("📋 Session ID: \(sessionId)")
            
            // Join Daily room using Pipecat Client
            connectionStatus = "Joining voice room..."
            try await joinDailyRoom(sessionId: sessionId)
            
            print("✅ Joined Daily room - voice active!")
            print("💡 Commands will be processed via Convex DB with session: \(hardcodedSessionID)")
            
            isConnected = true
            isRecording = true
            connectionStatus = "Connected - Listening"
            
        } catch {
            print("❌ Voice control connection failed: \(error)")
            errorMessage = error.localizedDescription
            connectionStatus = "Connection Failed"
            disconnect()
        }
    }
    
    func disconnect() {
        print("🛑 Disconnecting voice control...")
        
        // Leave Daily room (async operation)
        Task {
            do {
                try await callClient?.leave()
                print("✅ Left Daily room")
            } catch {
                print("⚠️ Error leaving room: \(error)")
            }
        }
        callClient = nil
        
        // Clear session info
        dailyRoomURL = nil
        dailyToken = nil
        
        isConnected = false
        isRecording = false
        connectionStatus = "Disconnected"
        print("✅ Voice control disconnected")
    }
    
    // MARK: - Microphone Permission
    
    private func requestMicrophonePermission() async -> Bool {
        return await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }
    
    // MARK: - Pipecat Cloud Bot Start
    
    private func startPipecatBot() async throws {
        // Call Pipecat Cloud API to start a bot session
        guard let url = URL(string: botStartURL) else {
            throw VoiceControlError.invalidURL
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(botStartAPIKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        // Request body with config
        let requestBody: [String: Any] = [
            "bot_profile": "voice2voice",
            "config": [
                [
                    "service": "llm",
                    "options": [
                        [
                            "name": "initial_messages",
                            "value": [
                                [
                                    "role": "user",
                                    "content": "Introduce yourself as Rocket Control AI and let the user know you're ready to help control the rocket."
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
        
        let jsonData = try JSONSerialization.data(withJSONObject: requestBody)
        request.httpBody = jsonData
        
        print("🚀 Calling Pipecat Cloud API...")
        print("📡 URL: \(botStartURL)")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw VoiceControlError.connectionFailed
        }
        
        print("📊 Response status: \(httpResponse.statusCode)")
        
        guard httpResponse.statusCode == 200 else {
            if let errorText = String(data: data, encoding: .utf8) {
                print("❌ API Error: \(errorText)")
            }
            throw VoiceControlError.connectionFailed
        }
        
        // Parse response
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        
        // Response can have different formats depending on the API
        if let sessionId = json?["sessionId"] as? String {
            // Format 1: Simple session ID response
            print("✅ Bot session created!")
            print("📋 Session ID: \(sessionId)")
            
            // Store session info
            dailyRoomURL = sessionId  // Using session ID for now
            dailyToken = nil
            
        } else if let roomURL = json?["room_url"] as? String {
            // Format 2: Full room URL and token
            let token = json?["token"] as? String
            dailyRoomURL = roomURL
            dailyToken = token
            
            print("✅ Bot session created!")
            print("🔗 Room URL: \(roomURL)")
            if let token = token {
                print("🎫 Token: \(token.prefix(20))...")
            }
        } else {
            print("⚠️ Unexpected response format")
            if let jsonString = String(data: data, encoding: .utf8) {
                print("Response: \(jsonString)")
            }
            throw VoiceControlError.connectionFailed
        }
    }
    
    // MARK: - Daily Room Connection
    
    private func joinDailyRoom(sessionId: String) async throws {
        print("🎧 Creating Daily call client...")
        
        // Create CallClient
        callClient = CallClient()
        
        print("🚀 Joining Daily room with session: \(sessionId)")
        
        // Join the room using the session ID as the room URL
        // Pipecat creates a Daily room with the session ID
        let roomURL = "https://\(sessionId).daily.co/\(sessionId)"
        
        guard let url = URL(string: roomURL) else {
            throw VoiceControlError.invalidURL
        }
        
        try await callClient?.join(url: url)
        
        print("✅ Successfully joined Daily room")
        
        // Configure inputs after joining - disable camera, enable microphone
        var cameraSettings = InputCameraSettings()
        cameraSettings.isEnabled = .set(false)
        
        var microphoneSettings = InputMicrophoneSettings()
        microphoneSettings.isEnabled = .set(true)
        
        var inputSettings = InputSettingsUpdate()
        inputSettings.camera = .set(cameraSettings)
        inputSettings.microphone = .set(microphoneSettings)
        
        try await callClient?.updateInputs(inputSettings)
        
        print("🎤 Microphone enabled - you can now speak!")
    }
    
    // MARK: - Daily.co Integration Notes
    
    // For production, integrate Daily iOS SDK:
    // 1. Add Daily iOS SDK via Swift Package Manager
    //    https://github.com/daily-co/daily-ios
    //
    // 2. Join the room with the token:
    //    let callClient = Daily.CallClient()
    //    callClient.join(url: dailyRoomURL, token: dailyToken)
    //
    // 3. Audio will be automatically handled by Daily SDK
    //
    // 4. The Pipecat bot will be in the room and will:
    //    - Listen to user's microphone
    //    - Process commands via Gemini Live API
    //    - Execute commands via Convex DB
    //    - Speak responses back
    //
    // Example integration:
    // https://docs.daily.co/guides/products/mobile/ios
    //
    // For now, the app successfully:
    // ✅ Starts a Pipecat bot session
    // ✅ Gets Daily room URL and token
    // ⏳ Needs Daily iOS SDK for actual voice streaming
}

// MARK: - Errors

enum VoiceControlError: Error, LocalizedError {
    case invalidURL
    case audioEngineFailure
    case noInputNode
    case invalidAudioFormat
    case permissionDenied
    case connectionFailed
    
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid Pipecat server URL"
        case .audioEngineFailure:
            return "Failed to initialize audio engine"
        case .noInputNode:
            return "No audio input available"
        case .invalidAudioFormat:
            return "Invalid audio format"
        case .permissionDenied:
            return "Microphone permission denied"
        case .connectionFailed:
            return "Failed to connect to voice server"
        }
    }
}

