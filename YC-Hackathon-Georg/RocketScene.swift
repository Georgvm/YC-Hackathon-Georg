//
//  RocketScene.swift
//  YC-Hackathon-Georg
//
//  SceneKit scene construction with rocket, pad, and physics
//

import Foundation
import SceneKit
import UIKit
import simd

// MARK: - Rocket Scene Builder

final class RocketScene {
    let scene: SCNScene
    let rocket: SCNNode
    let pad: SCNNode
    let camera: SCNNode
    let nozzle: SCNNode
    
    init(config: RocketConfig) {
        print("🚀 Initializing RocketScene...")
        scene = SCNScene()
        
        // Configure physics world
        scene.physicsWorld.timeStep = 1/120.0
        scene.physicsWorld.gravity = SCNVector3(0, -9.81, 0)
        print("✓ Physics world configured")
        
        // === CAMERA ===
        camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.zNear = 0.1
        camera.camera?.zFar = 1000
        camera.camera?.fieldOfView = 75  // Wider field of view
        camera.position = SCNVector3(25, 15, 25)  // Much further back and higher
        camera.look(at: SCNVector3(0, 5, 0))
        scene.rootNode.addChildNode(camera)
        
        // === LIGHTING (BRIGHT) ===
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.color = UIColor.white
        ambient.light?.intensity = 1000  // Bright ambient
        scene.rootNode.addChildNode(ambient)
        
        let directional = SCNNode()
        directional.light = SCNLight()
        directional.light?.type = .directional
        directional.light?.color = UIColor.white
        directional.light?.intensity = 1500  // Strong directional
        directional.eulerAngles = SCNVector3(-Float.pi/4, Float.pi/4, 0)
        scene.rootNode.addChildNode(directional)
        
        // Add a second light from the other side
        let fill = SCNNode()
        fill.light = SCNLight()
        fill.light?.type = .directional
        fill.light?.color = UIColor(white: 0.8, alpha: 1.0)
        fill.light?.intensity = 800
        fill.eulerAngles = SCNVector3(-Float.pi/6, -Float.pi/3, 0)
        scene.rootNode.addChildNode(fill)
        
        // === PAD (Landing Platform) ===
        let padGeometry = SCNBox(width: 4.0, height: 0.3, length: 4.0, chamferRadius: 0.05)
        padGeometry.firstMaterial?.diffuse.contents = UIColor.darkGray
        pad = SCNNode(geometry: padGeometry)
        pad.position = SCNVector3(0, -0.15, 0)
        pad.name = "pad"
        
        // Pad physics
        let padShape = SCNPhysicsShape(geometry: padGeometry, options: nil)
        pad.physicsBody = SCNPhysicsBody(type: .static, shape: padShape)
        pad.physicsBody?.friction = 1.0
        pad.physicsBody?.restitution = 0.1
        pad.physicsBody?.categoryBitMask = 2
        pad.physicsBody?.contactTestBitMask = 1
        
        scene.rootNode.addChildNode(pad)
        
        // === ROCKET ===
        let rocketHeight: CGFloat = 3.0
        let rocketRadius: CGFloat = 0.3
        let rocketGeometry = SCNCylinder(radius: rocketRadius, height: rocketHeight)
        
        // Make rocket VERY visible with bright material
        let rocketMaterial = SCNMaterial()
        rocketMaterial.diffuse.contents = UIColor.white
        rocketMaterial.emission.contents = UIColor(white: 0.5, alpha: 1.0)  // Strong glow
        rocketMaterial.isDoubleSided = true
        rocketGeometry.materials = [rocketMaterial]
        
        rocket = SCNNode(geometry: rocketGeometry)
        rocket.position = SCNVector3(0, 15, 0)  // Start at 15m altitude
        rocket.name = "rocket"
        print("✓ Rocket created at position: \(rocket.position)")
        
        // Rocket physics
        let rocketShape = SCNPhysicsShape(geometry: rocketGeometry, options: [.keepAsCompound: false])
        rocket.physicsBody = SCNPhysicsBody(type: .dynamic, shape: rocketShape)
        rocket.physicsBody?.mass = CGFloat(config.dryMass + config.fuelMass0)
        rocket.physicsBody?.angularDamping = 0.35
        rocket.physicsBody?.damping = 0.05
        rocket.physicsBody?.categoryBitMask = 1
        rocket.physicsBody?.contactTestBitMask = 2
        rocket.physicsBody?.continuousCollisionDetectionThreshold = 0.5
        rocket.physicsBody?.allowsResting = false  // Prevent physics sleep
        rocket.physicsBody?.isAffectedByGravity = true
        
        // Increase moment of inertia for stability (long thin body)
        // Higher values = harder to tip over (more stable)
        rocket.physicsBody?.momentOfInertia = SCNVector3(15.0, 3.0, 15.0)  // 3x more resistant to tipping
        
        print("✓ Rocket physics: mass=\(rocket.physicsBody?.mass ?? 0)kg, gravity=\(rocket.physicsBody?.isAffectedByGravity ?? false)")
        
        scene.rootNode.addChildNode(rocket)
        
        // === NOZZLE (Engine) ===
        let nozzleHeight: CGFloat = 0.5
        let nozzleRadius: CGFloat = 0.25
        let nozzleGeometry = SCNCone(topRadius: 0.1, bottomRadius: nozzleRadius, height: nozzleHeight)
        nozzleGeometry.firstMaterial?.diffuse.contents = UIColor(red: 0.3, green: 0.3, blue: 0.35, alpha: 1.0)
        nozzleGeometry.firstMaterial?.metalness.contents = 0.8
        
        nozzle = SCNNode(geometry: nozzleGeometry)
        nozzle.position = SCNVector3(0, -Float(rocketHeight/2 + nozzleHeight/2), 0)
        nozzle.name = "nozzle"
        rocket.addChildNode(nozzle)
        
        // === LANDING LEGS ===
        let legWidth: CGFloat = 0.1
        let legHeight: CGFloat = 0.15
        let legLength: CGFloat = 0.8
        let legGeometry = SCNBox(width: legWidth, height: legHeight, length: legLength, chamferRadius: 0.02)
        legGeometry.firstMaterial?.diffuse.contents = UIColor(white: 0.2, alpha: 1.0)
        
        // Calculate leg positions (break down for compiler)
        let legOffset = Float(rocketRadius + legLength/2)
        let legY = -Float(rocketHeight/2) + 0.1
        
        let legPositions: [SCNVector3] = [
            SCNVector3(legOffset, legY, 0),
            SCNVector3(-legOffset, legY, 0),
            SCNVector3(0, legY, legOffset),
            SCNVector3(0, legY, -legOffset)
        ]
        
        let legRotations: [Float] = [0, 0, Float.pi/2, Float.pi/2]
        
        for (index, position) in legPositions.enumerated() {
            let leg = SCNNode(geometry: legGeometry)
            leg.position = position
            leg.eulerAngles = SCNVector3(0, legRotations[index], 0)
            leg.name = "leg\(index)"
            rocket.addChildNode(leg)
        }
        
        // === PARTICLE SYSTEM (Engine Plume) ===
        let plume = SCNParticleSystem()
        plume.birthRate = 0  // Start off, controlled by thrust
        plume.particleLifeSpan = 0.4
        plume.particleSize = 0.2
        plume.emissionDuration = 0
        plume.emitterShape = SCNCone(topRadius: 0.05, bottomRadius: 0.3, height: 0.4)
        plume.particleColor = UIColor(red: 1.0, green: 0.7, blue: 0.3, alpha: 0.9)
        plume.particleColorVariation = SCNVector4(0.1, 0.1, 0.1, 0.2)
        plume.blendMode = .additive
        
        // Make particles shoot DOWNWARD (opposite of thrust direction)
        plume.emittingDirection = SCNVector3(0, -1, 0)  // Down in local space
        plume.particleVelocity = 12.0  // Faster for more realistic exhaust
        plume.particleVelocityVariation = 3.0
        plume.spreadingAngle = 20  // Wider cone
        
        // Add acceleration for realistic exhaust behavior
        plume.acceleration = SCNVector3(0, -2, 0)  // Gravity-like effect on exhaust
        
        nozzle.addParticleSystem(plume)
        
        // === GROUND PLANE (solid floor) ===
        let groundGeometry = SCNPlane(width: 50, height: 50)
        groundGeometry.firstMaterial?.diffuse.contents = UIColor(red: 0.3, green: 0.4, blue: 0.3, alpha: 1.0)
        let ground = SCNNode(geometry: groundGeometry)
        ground.eulerAngles = SCNVector3(-Float.pi/2, 0, 0)
        ground.position = SCNVector3(0, -0.31, 0)
        ground.name = "ground"
        
        // Add physics body to make it solid (prevents falling through)
        let groundShape = SCNPhysicsShape(geometry: groundGeometry, options: nil)
        ground.physicsBody = SCNPhysicsBody(type: .static, shape: groundShape)
        ground.physicsBody?.friction = 0.8
        ground.physicsBody?.restitution = 0.05
        ground.physicsBody?.categoryBitMask = 4
        
        scene.rootNode.addChildNode(ground)
        
        print("✓ Ground floor physics added - solid barrier at y = -0.31")
        
        print("✓ Scene fully initialized")
        print("  - Camera at: \(camera.position)")
        print("  - Rocket at: \(rocket.position)")
        print("  - Pad at: \(pad.position)")
        print("  - Total child nodes: \(scene.rootNode.childNodes.count)")
    }
    
    func updatePlume(thrustPercent: Float) {
        guard let plume = nozzle.particleSystems?.first else { return }
        
        // Particle intensity reflects engine power
        // Completely stop particles when thrust is zero (landed)
        if thrustPercent <= 0.001 {
            plume.birthRate = 0
        } else {
            // More particles when thrust is higher
            let baseBirthRate: CGFloat = 80
            plume.birthRate = baseBirthRate * CGFloat(thrustPercent)
            
            // Particle speed also scales with thrust
            let baseVelocity: CGFloat = 12.0
            plume.particleVelocity = baseVelocity * (0.5 + CGFloat(thrustPercent) * 0.5)
        }
    }
}

