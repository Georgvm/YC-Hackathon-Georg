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
    let engineManager: EngineManager
    
    init(config: RocketConfig) {
        print("🚀 Initializing RocketScene...")
        scene = SCNScene()
        
        // Configure physics world
        scene.physicsWorld.timeStep = 1/120.0
        scene.physicsWorld.gravity = SCNVector3(0, -9.81, 0)
        
        // Apply time scale to slow down entire scene (affects both auto and manual modes)
        scene.physicsWorld.speed = CGFloat(config.timeScale)
        print("✓ Physics world configured with time scale: \(config.timeScale)x speed")
        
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
        
        // === PAD (Landing Platform) - FIXED ON X-Y PLANE ===
        let padGeometry = SCNBox(width: 4.0, height: 0.3, length: 4.0, chamferRadius: 0.05)
        padGeometry.firstMaterial?.diffuse.contents = UIColor.darkGray
        pad = SCNNode(geometry: padGeometry)
        pad.position = SCNVector3(20, -0.15, 0)  // X=20m away, Z=0 (2D plane)
        pad.name = "pad"
        
        // Pad physics
        let padShape = SCNPhysicsShape(geometry: padGeometry, options: nil)
        pad.physicsBody = SCNPhysicsBody(type: .static, shape: padShape)
        pad.physicsBody?.friction = 1.0
        pad.physicsBody?.restitution = 0.1
        pad.physicsBody?.categoryBitMask = 2
        pad.physicsBody?.contactTestBitMask = 1
        
        scene.rootNode.addChildNode(pad)
        
        // === CATCHER (mounted on landing pad) ===
        if let catcherURL = Bundle.main.url(forResource: "catcher", withExtension: "obj"),
           let catcherScene = try? SCNScene(url: catcherURL, options: nil) {
            let catcher = SCNNode()
            
            // Add all child nodes from the loaded scene
            for childNode in catcherScene.rootNode.childNodes {
                catcher.addChildNode(childNode)
            }
            
            // Position catcher on top of the pad
            catcher.position = SCNVector3(0.6, 0.3, 0)  // Moved down and to the right
            catcher.name = "catcher"
            
            // Scale down to appropriate size
            catcher.scale = SCNVector3(0.012, 0.012, 0.012)
            
            // Rotate 90 degrees upwards (pitch), 90 degrees left + 180 degrees around (yaw), 180 degrees roll to flip right-side up
            // Euler angles: X = pitch, Y = yaw, Z = roll
            catcher.eulerAngles = SCNVector3(Float.pi/2, Float.pi/2 + Float.pi, Float.pi)  // 90° up, 270° yaw (90° + 180°), 180° flip
            
            // No physics body - static visual only
            pad.addChildNode(catcher)
            print("✓ Catcher mounted on landing pad")
        } else {
            print("⚠️ Failed to load catcher.obj")
        }
        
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
        rocket.position = SCNVector3(-10, 25, 0)  // Start at 25m altitude, 10m to the left, Z=0 (2D plane)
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
        
        // === 2D PHYSICS CONSTRAINTS - LOCK Z-AXIS ===
        // Lock Z position and prevent rotation around X and Y axes (only allow rotation around Z)
        // This keeps the rocket in the 2D plane
        rocket.physicsBody?.angularVelocityFactor = SCNVector3(0, 0, 1)  // Only rotate around Z-axis
        rocket.physicsBody?.velocityFactor = SCNVector3(1, 1, 0)  // Only move in X and Y, not Z
        
        print("✓ Rocket physics: mass=\(rocket.physicsBody?.mass ?? 0)kg, gravity=\(rocket.physicsBody?.isAffectedByGravity ?? false)")
        print("✓ 2D constraints applied: Movement locked to X-Y plane (velocityFactor and angularVelocityFactor)")
        
        scene.rootNode.addChildNode(rocket)
        
        // === MULTI-ENGINE SYSTEM (Differential Thrust Control) ===
        engineManager = EngineManager()
        engineManager.createEngines(rocketNode: rocket, config: config)
        print("✓ Engine system initialized with \(config.numEngines) engines")
        
        // === TOP BARS (Two short bars at the top of the rocket) ===
        let barWidth: CGFloat = 0.08
        let barHeight: CGFloat = 0.12
        let barLength: CGFloat = 0.5  // Shorter than the old legs
        let barGeometry = SCNBox(width: barLength, height: barHeight, length: barWidth, chamferRadius: 0.02)
        barGeometry.firstMaterial?.diffuse.contents = UIColor(white: 0.2, alpha: 1.0)
        
        // Position bars at the top of the rocket
        let barY = Float(rocketHeight/2) - 0.55  // Near the top
        let barOffset = Float(barLength/2 + 0.05)  // Small offset from center
        
        let barPositions: [SCNVector3] = [
            SCNVector3(0, barY, barOffset),   // Right bar (positive Z)
            SCNVector3(0, barY, -barOffset)   // Left bar (negative Z)
        ]
        
        for (index, position) in barPositions.enumerated() {
            let bar = SCNNode(geometry: barGeometry)
            bar.position = position
            bar.name = "topBar\(index)"
            rocket.addChildNode(bar)
        }
        
        // Note: Particle systems are now created per-engine in EngineManager
        
        // === GROUND PLANE (solid floor) - MUCH LARGER ===
        let groundGeometry = SCNPlane(width: 200, height: 200)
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
    
    // Update all engine visuals (called from renderer)
    func updateEngines(dt: Float) {
        engineManager.update(dt: dt)
    }
}

