/**
 * Rocket Control API Client
 * Handles communication with Convex backend for rocket simulation control
 */

export interface RocketTelemetry {
  altitude: number;
  verticalSpeed: number;
  tiltAngle: number;
  thrust: number;
  phase: 'approach' | 'descend' | 'hover' | 'touchdown' | 'landed' | 'crashed';
  fuelPercentage: number;
  currentMass: number;
  coordinates: {
    x: number;
    y: number;
    z: number;
  };
}

export interface RocketCommand {
  sessionId: string;
  commandType: 'preset' | 'parameter_adjustment';
  command: string;
  parameters?: Record<string, any>;
}

export class RocketAPI {
  private convexUrl: string;
  private sessionId: string | null = null;

  constructor(convexUrl: string = 'https://impressive-greyhound-224.convex.cloud') {
    this.convexUrl = convexUrl;
  }

  setSessionId(sessionId: string) {
    this.sessionId = sessionId;
  }

  getSessionId(): string | null {
    return this.sessionId;
  }

  private async apiCall(path: string, args: Record<string, any>): Promise<any> {
    try {
      const response = await fetch(`${this.convexUrl}/api/mutation`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          path,
          args,
        }),
      });

      const data = await response.json();

      if (data.status === 'error') {
        throw new Error(data.errorMessage || 'API call failed');
      }

      return data.value;
    } catch (error) {
      console.error(`API Error (${path}):`, error);
      throw error;
    }
  }

  private async apiQuery(path: string, args: Record<string, any>): Promise<any> {
    try {
      const response = await fetch(`${this.convexUrl}/api/query`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          path,
          args,
        }),
      });

      const data = await response.json();

      if (data.status === 'error') {
        throw new Error(data.errorMessage || 'Query failed');
      }

      return data.value;
    } catch (error) {
      console.error(`Query Error (${path}):`, error);
      throw error;
    }
  }

  private async sendCommand(
    commandType: 'preset' | 'parameter_adjustment',
    command: string,
    parameters: Record<string, any> = {}
  ): Promise<void> {
    if (!this.sessionId) {
      throw new Error('No session ID set. Create or join a session first.');
    }

    await this.apiCall('rocket:sendCommand', {
      sessionId: this.sessionId,
      commandType,
      command,
      parameters,
    });
  }

  // Session Management
  async createSession(mode: string = 'api_controlled'): Promise<string> {
    const sessionId = await this.apiCall('rocket:createSession', { mode });
    this.sessionId = sessionId;
    return sessionId;
  }

  async endSession(finalStatus: string = 'completed'): Promise<void> {
    if (!this.sessionId) {
      throw new Error('No active session');
    }

    await this.apiCall('rocket:endSession', {
      sessionId: this.sessionId,
      finalStatus,
    });

    this.sessionId = null;
  }

  // Preset Commands
  async startLandingSequence(): Promise<string> {
    await this.sendCommand('preset', 'start_landing');
    return 'Landing sequence initiated. The rocket is now descending automatically.';
  }

  async abortMission(): Promise<string> {
    await this.sendCommand('preset', 'abort_mission');
    return 'Mission aborted! Engines shut down immediately.';
  }

  async resetSimulation(): Promise<string> {
    await this.sendCommand('preset', 'reset_simulation');
    return 'Simulation reset. Rocket returned to 15 meters altitude.';
  }

  async switchToManualControl(): Promise<string> {
    await this.sendCommand('preset', 'switch_to_manual');
    return 'Switched to manual control mode. You can now directly control thrust.';
  }

  async switchToAutoControl(): Promise<string> {
    await this.sendCommand('preset', 'switch_to_auto');
    return 'Switched to automatic control mode. Autonomous guidance system active.';
  }

  // Parameter Adjustments
  async setStabilityAssist(level: number): Promise<string> {
    level = Math.max(0, Math.min(100, level)); // Clamp to 0-100
    await this.sendCommand('parameter_adjustment', 'set_stability_assist', { level });
    
    if (level > 80) {
      return `Stability assist set to ${level}%. Easy mode activated!`;
    } else if (level < 20) {
      return `Stability assist set to ${level}%. Expert mode - be careful!`;
    } else {
      return `Stability assist set to ${level}%. Balanced mode.`;
    }
  }

  async setHoverHeight(height: number): Promise<string> {
    height = Math.max(2.0, Math.min(8.0, height)); // Clamp to 2-8m
    await this.sendCommand('parameter_adjustment', 'set_hover_height', { height });
    return `Hover height set to ${height.toFixed(1)} meters.`;
  }

  async setMaxThrust(thrust: number): Promise<string> {
    thrust = Math.max(5000, Math.min(12000, thrust)); // Clamp to 5000-12000N
    await this.sendCommand('parameter_adjustment', 'set_max_thrust', { thrust });
    return `Maximum thrust set to ${thrust} Newtons.`;
  }

  async toggleWindEffects(enabled: boolean): Promise<string> {
    await this.sendCommand('parameter_adjustment', 'toggle_wind', { enabled });
    return enabled
      ? 'Wind effects enabled. Landing will be more challenging!'
      : 'Wind effects disabled. Smooth conditions.';
  }

  async setLandingProfile(profile: string): Promise<string> {
    const validProfiles = ['conservative', 'balanced', 'aggressive', 'fuel_efficient'];
    if (!validProfiles.includes(profile)) {
      return `Invalid profile. Choose from: ${validProfiles.join(', ')}`;
    }
    
    await this.sendCommand('parameter_adjustment', 'set_landing_profile', { profile });
    
    const descriptions: Record<string, string> = {
      'conservative': 'Conservative profile selected - slow and safe landing.',
      'balanced': 'Balanced profile selected - good speed and stability.',
      'aggressive': 'Aggressive profile selected - fast landing, expert mode!',
      'fuel_efficient': 'Fuel-efficient profile selected - optimized for minimal fuel use.',
    };
    
    return descriptions[profile] || `Landing profile set to ${profile}.`;
  }

  async setLandingAggressiveness(level: number): Promise<string> {
    level = Math.max(0, Math.min(100, level)); // Clamp to 0-100
    await this.sendCommand('parameter_adjustment', 'set_landing_aggressiveness', { level });
    
    if (level < 30) {
      return `Landing aggressiveness set to ${level}% - very gentle approach.`;
    } else if (level > 70) {
      return `Landing aggressiveness set to ${level}% - fast descent mode!`;
    } else {
      return `Landing aggressiveness set to ${level}% - moderate speed.`;
    }
  }

  // Telemetry
  async getTelemetry(): Promise<any> {
    if (!this.sessionId) {
      console.error('getTelemetry: No active session');
      throw new Error('No active session');
    }

    console.log('getTelemetry: Fetching for session', this.sessionId);

    try {
      const telemetry: RocketTelemetry | null = await this.apiQuery('rocket:getLatestTelemetry', {
        sessionId: this.sessionId,
      });

      console.log('getTelemetry: Received data', telemetry);

      if (!telemetry) {
        return { 
          status: 'no_data',
          message: 'No telemetry data available yet.'
        };
      }

      // Return structured data that Gemini can interpret
      const result = {
        altitude_meters: telemetry.altitude.toFixed(1),
        vertical_speed_mps: telemetry.verticalSpeed.toFixed(1),
        flight_phase: telemetry.phase,
        fuel_percent: telemetry.fuelPercentage.toFixed(0),
        tilt_angle_degrees: telemetry.tiltAngle.toFixed(1),
        thrust_newtons: telemetry.thrust.toFixed(0),
        summary: `Altitude ${telemetry.altitude.toFixed(1)}m, speed ${Math.abs(telemetry.verticalSpeed).toFixed(1)}m/s, phase ${telemetry.phase}, fuel ${telemetry.fuelPercentage.toFixed(0)}%, tilt ${telemetry.tiltAngle.toFixed(1)}°`
      };

      console.log('getTelemetry: Formatted result', result);
      return result;
    } catch (error) {
      console.error('getTelemetry: Error', error);
      throw error;
    }
  }

  async getTelemetryRaw(): Promise<RocketTelemetry | null> {
    if (!this.sessionId) {
      throw new Error('No active session');
    }

    return await this.apiQuery('rocket:getLatestTelemetry', {
      sessionId: this.sessionId,
    });
  }
}

