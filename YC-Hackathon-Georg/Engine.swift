//
//  Engine.swift
//  YC-Hackathon-Georg
//
//  Individual rocket engine state and control
//

import Foundation
import SceneKit
import simd

// MARK: - Engine State

final class Engine {
    let id: Int
    let position: simd_float3  // Position relative to rocket center
    var currentThrust: Float = 0  // Current thrust in Newtons
    var targetThrust: Float = 0   // Target thrust (for smooth ramping)
    var maxThrust: Float
    var isEnabled: Bool = true  // Can be disabled to simulate failures
    
    // Visual components
    let node: SCNNode
    let nozzleNode: SCNNode
    var particleSystem: SCNParticleSystem?
    var ambientBurningParticles: SCNParticleSystem?  // Always-on "fuel burning" visual
    var isFuelBurningEnabled: Bool = true  // Toggle for ambient burning effect
    
    init(id: Int, position: simd_float3, maxThrust: Float, rocketNode: SCNNode) {
        self.id = id
        self.position = position
        self.maxThrust = maxThrust
        
        // Create nozzle visual
        let nozzleHeight: CGFloat = 0.5
        let nozzleRadius: CGFloat = 0.2
        let nozzleGeometry = SCNCone(topRadius: 0.08, bottomRadius: nozzleRadius, height: nozzleHeight)
        nozzleGeometry.firstMaterial?.diffuse.contents = UIColor(red: 0.3, green: 0.3, blue: 0.35, alpha: 1.0)
        nozzleGeometry.firstMaterial?.metalness.contents = 0.8
        
        nozzleNode = SCNNode(geometry: nozzleGeometry)
        nozzleNode.position = SCNVector3(position.x, position.y, position.z)
        nozzleNode.name = "engine_\(id)_nozzle"
        
        // Container node for the entire engine assembly
        node = SCNNode()
        node.name = "engine_\(id)"
        node.addChildNode(nozzleNode)
        
        // Create particle system for engine plume
        let plume = SCNParticleSystem()
        plume.birthRate = 0  // Start off
        plume.particleLifeSpan = 0.4
        plume.particleSize = 0.15
        plume.emissionDuration = 0
        plume.emitterShape = SCNCone(topRadius: 0.05, bottomRadius: 0.25, height: 0.4)
        plume.particleColor = UIColor(red: 0.8, green: 0.5, blue: 0.2, alpha: 0.6)
        plume.particleColorVariation = SCNVector4(0.1, 0.1, 0.1, 0.2)
        plume.blendMode = .additive
        
        // Particles shoot downward from below the nozzle
        plume.emittingDirection = SCNVector3(0, -1, 0)
        plume.emissionDurationVariation = 0
        plume.particleVelocity = 12.0
        plume.particleVelocityVariation = 3.0
        plume.spreadingAngle = 20
        plume.acceleration = SCNVector3(0, -2, 0)
        
        // Offset particles downward so they spawn from engine nozzle exit
        let plumeOffset = SCNNode()
        plumeOffset.position = SCNVector3(0, -0.55, 0)  // Move spawn point down
        plumeOffset.addParticleSystem(plume)
        nozzleNode.addChildNode(plumeOffset)
        self.particleSystem = plume
        
        // Create ambient "fuel burning" particle system (always visible)
        let ambientBurning = SCNParticleSystem()
        ambientBurning.birthRate = 100  // High particle rate for strong effect
        ambientBurning.particleLifeSpan = 0.5  // Longer lifespan for more visible plume
        ambientBurning.particleSize = 0.18  // Larger particles
        ambientBurning.emissionDuration = 0  // Continuous
        ambientBurning.emitterShape = SCNCone(topRadius: 0.06, bottomRadius: 0.25, height: 0.4)
        ambientBurning.particleColor = UIColor(red: 0.8, green: 0.55, blue: 0.2, alpha: 0.5)  // Less bright and intense
        ambientBurning.particleColorVariation = SCNVector4(0.1, 0.15, 0.1, 0.2)
        ambientBurning.blendMode = .additive
        
        // Particles shoot downward with strong velocity from below the nozzle
        ambientBurning.emittingDirection = SCNVector3(0, -1, 0)
        ambientBurning.particleVelocity = 14.0  // Much faster for powerful look
        ambientBurning.particleVelocityVariation = 4.0
        ambientBurning.spreadingAngle = 18
        ambientBurning.acceleration = SCNVector3(0, -2.5, 0)  // Stronger downward acceleration
        
        // Offset particles downward so they spawn from engine nozzle exit
        let ambientOffset = SCNNode()
        ambientOffset.position = SCNVector3(0, -0.55, 0)  // Move spawn point down
        ambientOffset.addParticleSystem(ambientBurning)
        nozzleNode.addChildNode(ambientOffset)
        self.ambientBurningParticles = ambientBurning
        
        // Add engine to rocket
        rocketNode.addChildNode(node)
        
        print("🔥 Engine \(id) created at position \(position) with ambient fuel burning")
    }
    
    // Update engine thrust with smooth ramping (realistic engine response)
    func update(dt: Float) {
        guard isEnabled else {
            currentThrust = 0
            targetThrust = 0
            updateVisuals()
            return
        }
        
        // Smooth thrust ramping (engines don't change instantly)
        let rampRate: Float = 5000.0  // N/s (can ramp full power in ~0.6s)
        let thrustDiff = targetThrust - currentThrust
        
        if abs(thrustDiff) < rampRate * dt {
            currentThrust = targetThrust
        } else {
            currentThrust += sign(thrustDiff) * rampRate * dt
        }
        
        // Clamp to valid range
        currentThrust = clamp(currentThrust, min: 0, max: maxThrust)
        
        updateVisuals()
    }
    
    // Set target thrust (will ramp smoothly)
    func setThrust(_ thrust: Float) {
        guard isEnabled else {
            targetThrust = 0
            return
        }
        targetThrust = clamp(thrust, min: 0, max: maxThrust)
    }
    
    // Immediately kill engine (emergency shutdown or failure)
    func disable() {
        isEnabled = false
        currentThrust = 0
        targetThrust = 0
        updateVisuals()
        print("❌ Engine \(id) DISABLED")
    }
    
    // Re-enable engine
    func enable() {
        isEnabled = true
        print("✅ Engine \(id) ENABLED")
    }
    
    // Update visual effects based on thrust
    private func updateVisuals() {
        guard let plume = particleSystem else { return }
        
        let thrustPercent = currentThrust / maxThrust
        
        if !isEnabled || thrustPercent <= 0.001 {
            plume.birthRate = 0
            // Dim the nozzle when disabled
            nozzleNode.geometry?.firstMaterial?.emission.contents = UIColor.black
        } else {
            // Particle intensity reflects engine power
            let baseBirthRate: CGFloat = 60
            plume.birthRate = baseBirthRate * CGFloat(thrustPercent)
            
            // Particle speed scales with thrust
            let baseVelocity: CGFloat = 12.0
            plume.particleVelocity = baseVelocity * (0.5 + CGFloat(thrustPercent) * 0.5)
            
            // Nozzle glow based on thrust
            let glowIntensity = thrustPercent * 0.6
            nozzleNode.geometry?.firstMaterial?.emission.contents = UIColor(
                red: CGFloat(glowIntensity),
                green: CGFloat(glowIntensity * 0.5),
                blue: 0,
                alpha: 1
            )
        }
        
        // Update ambient fuel burning particles (independent of thrust)
        updateAmbientBurning()
    }
    
    // Update ambient fuel burning visual effect
    private func updateAmbientBurning() {
        guard let ambient = ambientBurningParticles else { return }
        
        if isFuelBurningEnabled {
            ambient.birthRate = 100  // Strong constant rate
        } else {
            ambient.birthRate = 0  // Turn off if disabled
        }
    }
    
    // Toggle fuel burning visual effect
    func setFuelBurningEnabled(_ enabled: Bool) {
        isFuelBurningEnabled = enabled
        updateAmbientBurning()
        print("🔥 Engine \(id) fuel burning visual: \(enabled ? "ON" : "OFF")")
    }
}

// MARK: - Engine Manager

final class EngineManager {
    var engines: [Engine] = []
    
    func createEngines(rocketNode: SCNNode, config: RocketConfig) {
        engines.removeAll()
        
        // Create 3 engines arranged at the bottom of the rocket
        // Left, Center, Right configuration
        let engineYPos: Float = -1.5  // Bottom of rocket (cylinder is 3m tall, centered at origin)
        let engineSpacing: Float = 0.4
        
        let positions: [simd_float3] = [
            simd_float3(-engineSpacing, engineYPos, 0),  // Left engine (id=0)
            simd_float3(0, engineYPos, 0),                // Center engine (id=1)
            simd_float3(engineSpacing, engineYPos, 0)     // Right engine (id=2)
        ]
        
        for (id, pos) in positions.enumerated() {
            let engine = Engine(
                id: id,
                position: pos,
                maxThrust: config.engineMaxThrust,
                rocketNode: rocketNode
            )
            engines.append(engine)
        }
        
        print("✓ Engine manager created \(engines.count) engines")
    }
    
    func update(dt: Float) {
        for engine in engines {
            engine.update(dt: dt)
        }
    }
    
    func getTotalThrust() -> Float {
        return engines.reduce(0) { $0 + $1.currentThrust }
    }
    
    func getEnabledEngineCount() -> Int {
        return engines.filter { $0.isEnabled }.count
    }
    
    func setAllEngines(thrust: Float) {
        for engine in engines {
            engine.setThrust(thrust)
        }
    }
    
    func disableEngine(_ id: Int) {
        guard id >= 0 && id < engines.count else { return }
        engines[id].disable()
    }
    
    func enableEngine(_ id: Int) {
        guard id >= 0 && id < engines.count else { return }
        engines[id].enable()
    }
    
    func reset() {
        for engine in engines {
            engine.enable()
            engine.currentThrust = 0
            engine.targetThrust = 0
        }
    }
    
    // Control fuel burning visual effect for all engines
    func setAllFuelBurning(enabled: Bool) {
        for engine in engines {
            engine.setFuelBurningEnabled(enabled)
        }
    }
}

// Helper function
private func sign(_ value: Float) -> Float {
    if value > 0 { return 1.0 }
    if value < 0 { return -1.0 }
    return 0
}

