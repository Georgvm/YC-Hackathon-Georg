//
//  SensorSimulation.swift
//  YC-Hackathon-Georg
//
//  IMU and GPS simulation with noise and latency
//

import Foundation
import simd
import SceneKit

// MARK: - Sensor Data Structures

struct IMUSample {
    var gyro: simd_float3
    var accel: simd_float3
}

struct GPSSample {
    var pos: simd_float3
    var alt: Float
}

// MARK: - IMU Simulator

struct IMUSim {
    // White noise std devs
    var gyroStd: Float = 0.01   // rad/s
    var accelStd: Float = 0.5   // m/s^2
    var baroStd: Float = 0.2    // m altitude
    var gpsStd: Float  = 0.35   // m position lateral
    
    // FIFO delay buffers (e.g., 50 ms IMU, 200 ms GPS)
    var imuDelay: [IMUSample] = []
    var gpsDelay: [GPSSample] = []
    let imuLagSteps = 3
    let gpsLagSteps = 12
    
    mutating func read(rocket: SCNNode, body: SCNPhysicsBody, dt: Float) -> (IMUSample, GPSSample?) {
        // True values from physics simulation
        let transform = rocket.presentation.simdWorldTransform
        let _ = simd_float3(transform.columns.1.x, transform.columns.1.y, transform.columns.1.z) // upWorld for future use
        let _ = simd_float3(body.velocity) // velocity for future use
        let p = rocket.presentation.simdPosition
        
        // "Measure" with noise
        // Simple IMU model: gyro with noise, accel ≈ gravity + noise (ignoring thrust acceleration for simplicity)
        let imu = IMUSample(
            gyro: randomVec(std: gyroStd),
            accel: [0, -9.81, 0] + randomVec(std: accelStd)
        )
        
        let gps = GPSSample(
            pos: [p.x, 0, p.z] + randomVec(std: gpsStd),
            alt: p.y + randn() * baroStd
        )
        
        // Delay lines
        imuDelay.append(imu)
        gpsDelay.append(gps)
        
        let imuOut = imuDelay.count > imuLagSteps ? imuDelay.removeFirst() : imu
        let gpsOut = gpsDelay.count > gpsLagSteps ? gpsDelay.removeFirst() : nil
        
        return (imuOut, gpsOut)
    }
}

// MARK: - Random Number Generation

// Box–Muller transform for Gaussian random numbers
@inline(__always) func randn() -> Float {
    let u1 = Float.random(in: 1e-6...1.0)
    let u2 = Float.random(in: 1e-6...1.0)
    return sqrt(-2 * log(u1)) * cos(2 * Float.pi * u2)
}

func randomVec(std: Float) -> simd_float3 {
    [randn() * std, randn() * std, randn() * std]
}

