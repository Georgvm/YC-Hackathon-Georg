//
//  VoiceControlManager.swift
//  YC-Hackathon-Georg
//
//  Voice control integration with Pipecat voice-to-voice server
//

import Foundation
import AVFoundation
import Combine

// MARK: - Voice Control Manager

@MainActor
class VoiceControlManager: ObservableObject {
    @Published var isConnected: Bool = false
    @Published var isRecording: Bool = false
    @Published var connectionStatus: String = "Disconnected"
    @Published var errorMessage: String?
    
    private var audioEngine: AVAudioEngine?
    private var inputNode: AVAudioInputNode?
    private var webSocketTask: URLSessionWebSocketTask?
    private var pipecatServerURL: String
    
    // Audio format for Daily.co / Pipecat
    private let sampleRate: Double = 16000 // 16kHz for voice
    private let channels: AVAudioChannelCount = 1 // Mono
    
    init(pipecatServerURL: String = "ws://localhost:7860") {
        self.pipecatServerURL = pipecatServerURL
    }
    
    // MARK: - Connection Management
    
    func connect() async {
        print("🎤 Starting voice control connection...")
        connectionStatus = "Connecting..."
        
        do {
            // Request microphone permission
            let granted = await requestMicrophonePermission()
            guard granted else {
                errorMessage = "Microphone permission denied"
                connectionStatus = "Permission Denied"
                return
            }
            
            // Connect to Pipecat WebSocket
            try await connectToWebSocket()
            
            // Start audio capture
            try setupAudioEngine()
            
            isConnected = true
            isRecording = true
            connectionStatus = "Connected - Listening"
            print("✅ Voice control connected and recording")
            
        } catch {
            print("❌ Voice control connection failed: \(error)")
            errorMessage = error.localizedDescription
            connectionStatus = "Connection Failed"
            disconnect()
        }
    }
    
    func disconnect() {
        print("🛑 Disconnecting voice control...")
        
        // Stop audio engine
        audioEngine?.stop()
        audioEngine = nil
        inputNode = nil
        
        // Close WebSocket
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        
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
    
    // MARK: - WebSocket Connection
    
    private func connectToWebSocket() async throws {
        // For Daily.co integration with Pipecat, we need to:
        // 1. Get a Daily room URL from the Pipecat server
        // 2. Connect to that room using Daily iOS SDK
        
        // For now, using direct WebSocket to Pipecat (will need Daily SDK for production)
        guard let url = URL(string: pipecatServerURL) else {
            throw VoiceControlError.invalidURL
        }
        
        let session = URLSession(configuration: .default)
        webSocketTask = session.webSocketTask(with: url)
        webSocketTask?.resume()
        
        // Start receiving messages
        receiveMessage()
        
        print("🔌 WebSocket connected to Pipecat")
    }
    
    private func receiveMessage() {
        webSocketTask?.receive { [weak self] result in
            Task { @MainActor in
                switch result {
                case .success(let message):
                    self?.handleWebSocketMessage(message)
                    // Continue receiving
                    self?.receiveMessage()
                    
                case .failure(let error):
                    print("❌ WebSocket receive error: \(error)")
                    self?.errorMessage = "Connection lost"
                    self?.disconnect()
                }
            }
        }
    }
    
    private func handleWebSocketMessage(_ message: URLSessionWebSocketTask.Message) {
        switch message {
        case .string(let text):
            print("📨 Received text: \(text)")
            // Handle text messages (e.g., status updates)
            
        case .data(let data):
            // Handle binary audio data from Pipecat (AI speech output)
            playAudioData(data)
            
        @unknown default:
            break
        }
    }
    
    // MARK: - Audio Engine Setup
    
    private func setupAudioEngine() throws {
        audioEngine = AVAudioEngine()
        guard let engine = audioEngine else { throw VoiceControlError.audioEngineFailure }
        
        inputNode = engine.inputNode
        guard let input = inputNode else { throw VoiceControlError.noInputNode }
        
        // Configure audio format for Pipecat (16kHz, mono, PCM16)
        let inputFormat = input.inputFormat(forBus: 0)
        let recordingFormat = AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: sampleRate,
            channels: channels,
            interleaved: true
        )
        
        guard let format = recordingFormat else {
            throw VoiceControlError.invalidAudioFormat
        }
        
        // Install tap to capture audio
        input.installTap(onBus: 0, bufferSize: 4096, format: inputFormat) { [weak self] buffer, time in
            Task { @MainActor in
                self?.processAudioBuffer(buffer, originalFormat: inputFormat, targetFormat: format)
            }
        }
        
        // Start audio engine
        try engine.start()
        print("🎤 Audio engine started - capturing at \(sampleRate)Hz")
    }
    
    // MARK: - Audio Processing
    
    private func processAudioBuffer(_ buffer: AVAudioPCMBuffer, originalFormat: AVAudioFormat, targetFormat: AVAudioFormat) {
        // Convert to target format if needed
        guard let converter = AVAudioConverter(from: originalFormat, to: targetFormat) else {
            print("⚠️ Failed to create audio converter")
            return
        }
        
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * targetFormat.sampleRate / originalFormat.sampleRate)
        guard let convertedBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else {
            return
        }
        
        var error: NSError?
        let inputBlock: AVAudioConverterInputBlock = { inNumPackets, outStatus in
            outStatus.pointee = .haveData
            return buffer
        }
        
        converter.convert(to: convertedBuffer, error: &error, withInputFrom: inputBlock)
        
        if let error = error {
            print("⚠️ Audio conversion error: \(error)")
            return
        }
        
        // Send audio data to Pipecat via WebSocket
        sendAudioData(convertedBuffer)
    }
    
    private func sendAudioData(_ buffer: AVAudioPCMBuffer) {
        guard let channelData = buffer.int16ChannelData else { return }
        
        let frameLength = Int(buffer.frameLength)
        let data = Data(bytes: channelData[0], count: frameLength * MemoryLayout<Int16>.size)
        
        // Send as binary WebSocket message
        webSocketTask?.send(.data(data)) { error in
            if let error = error {
                print("❌ Failed to send audio: \(error)")
            }
        }
    }
    
    private func playAudioData(_ data: Data) {
        // TODO: Implement audio playback for AI responses
        // This would play the PCM16 audio received from Pipecat/Gemini
        print("🔊 Received \(data.count) bytes of audio from AI")
    }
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

