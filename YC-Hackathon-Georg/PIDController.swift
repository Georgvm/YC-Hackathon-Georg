//
//  PIDController.swift
//  YC-Hackathon-Georg
//
//  PID and PD controller implementations
//

import Foundation
import simd

// MARK: - PID Controller

struct PID {
    var kp: Float
    var ki: Float
    var kd: Float
    
    private var integral: simd_float3 = .zero
    private var prevError: simd_float3 = .zero
    
    init(kp: Float, ki: Float, kd: Float) {
        self.kp = kp
        self.ki = ki
        self.kd = kd
    }
    
    mutating func out(error: simd_float3, dt: Float) -> simd_float3 {
        // Proportional
        let P = error * kp
        
        // Integral with anti-windup
        integral += error * dt
        let maxIntegral: Float = 10.0
        // Clamp each component
        integral.x = clamp(integral.x, min: -maxIntegral, max: maxIntegral)
        integral.y = clamp(integral.y, min: -maxIntegral, max: maxIntegral)
        integral.z = clamp(integral.z, min: -maxIntegral, max: maxIntegral)
        let I = integral * ki
        
        // Derivative
        let derivative = (error - prevError) / max(dt, 1e-4)
        let D = derivative * kd
        
        prevError = error
        
        return P + I + D
    }
    
    mutating func reset() {
        integral = .zero
        prevError = .zero
    }
}

// MARK: - PD Controller (Simplified)

struct PD1 {
    var kp: Float
    var kd: Float
    
    private var prevError: Float = 0
    
    init(kp: Float, kd: Float) {
        self.kp = kp
        self.kd = kd
    }
    
    mutating func out(error: Float, dt: Float) -> Float {
        // Proportional
        let P = error * kp
        
        // Derivative
        let derivative = (error - prevError) / max(dt, 1e-4)
        let D = derivative * kd
        
        prevError = error
        
        return P + D
    }
    
    mutating func reset() {
        prevError = 0
    }
}

