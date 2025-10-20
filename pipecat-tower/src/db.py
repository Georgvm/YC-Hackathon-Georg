"""
Database wrapper for rocket control operations using Convex.
This module provides a Python interface to Convex database operations.
"""

import time
import os
from typing import Dict, List, Optional, Any
from convex import ConvexClient
from config import DEBUG_LOGS


class DatabaseWrapper:
    """
    Python wrapper for Convex database operations.
    Uses ConvexClient to interact with the database directly.
    """

    def __init__(self, convex_url: Optional[str] = None):
        """
        Initialize the database wrapper.

        Args:
            convex_url: Convex deployment URL. If not provided, will try to get from environment.
        """
        self.convex_url = convex_url or os.getenv("CONVEX_URL")
        if not self.convex_url:
            raise ValueError("CONVEX_URL environment variable must be set or provided as parameter")

        # Initialize Convex client
        self.client = ConvexClient(self.convex_url)

    # Session Management

    def create_session(self, mode: str = "api_controlled") -> str:
        """Create a new rocket session and return the session ID."""
        return self.client.mutation("rocket:createSession", {"mode": mode})

    def update_heartbeat(self, session_id: str) -> None:
        """Update session heartbeat to keep it alive."""
        self.client.mutation("rocket:updateHeartbeat", {"sessionId": session_id})

    def end_session(self, session_id: str, final_status: Optional[str] = None) -> None:
        """End a rocket session."""
        params = {"sessionId": session_id}
        if final_status:
            params["finalStatus"] = final_status
        self.client.mutation("rocket:endSession", params)

    def get_session(self, session_id: str) -> Optional[Dict[str, Any]]:
        """Get session information."""
        return self.client.query("rocket:getSession", {"sessionId": session_id})

    # Command Management

    def send_command(self, session_id: str, command_type: str, command: str, parameters: Dict[str, Any]) -> None:
        """
        Send a command to be executed by the rocket simulation.

        Args:
            session_id: Session ID for the rocket
            command_type: Type of command ("preset" or "parameter_adjustment")
            command: Command name
            parameters: Command parameters
        """
        start = time.time()
        self.client.mutation("rocket:sendCommand", {
            "sessionId": session_id,
            "commandType": command_type,
            "command": command,
            "parameters": parameters
        })
        end = time.time()
        if DEBUG_LOGS:
            print(f"[DB-DEBUG]: send-command-time: {end - start}ms")

    def get_pending_commands(self, session_id: str) -> List[Dict[str, Any]]:
        """Get all pending commands for a session."""
        return self.client.query("rocket:getPendingCommands", {"sessionId": session_id})

    def mark_command_executed(self, command_id: str, success: bool = True, error_message: Optional[str] = None) -> None:
        """Mark a command as executed."""
        params = {"commandId": command_id, "success": success}
        if error_message:
            params["errorMessage"] = error_message
        self.client.mutation("rocket:markCommandExecuted", params)

    # Telemetry Management

    def stream_telemetry(self, session_id: str, telemetry_data: Dict[str, Any]) -> None:
        """Stream telemetry data to the database."""
        self.client.mutation("rocket:streamTelemetry", {
            "sessionId": session_id,
            "telemetryData": telemetry_data
        })

    def get_latest_telemetry(self, session_id: str) -> Optional[Dict[str, Any]]:
        """Get the latest telemetry data for a session."""
        return self.client.query("rocket:getLatestTelemetry", {"sessionId": session_id})

    def get_telemetry_history(self, session_id: str, limit: Optional[int] = None) -> List[Dict[str, Any]]:
        """Get telemetry history for a session."""
        params = {"sessionId": session_id}
        if limit:
            params["limit"] = limit
        return self.client.query("rocket:getTelemetryHistory", params)

    # Convenience methods for specific rocket control operations

    def start_landing_sequence(self, session_id: str) -> None:
        """Start the autonomous landing sequence."""
        self.send_command(session_id, "preset", "start_landing_sequence", {})

    def abort_mission(self, session_id: str) -> None:
        """Abort the mission - emergency stop."""
        self.send_command(session_id, "preset", "abort_mission", {})

    def reset_simulation(self, session_id: str) -> None:
        """Reset the simulation to initial state."""
        self.send_command(session_id, "preset", "reset_simulation", {})

    def set_stability_assist(self, session_id: str, level: int) -> None:
        """Set stability assist level (0-100)."""
        self.send_command(session_id, "parameter_adjustment", "set_stability_assist", {"level": level})

    def set_hover_height(self, session_id: str, height: float) -> None:
        """Set target hover height in meters."""
        self.send_command(session_id, "parameter_adjustment", "set_hover_height", {"height": height})

    def set_max_thrust(self, session_id: str, thrust: int) -> None:
        """Set maximum thrust in Newtons."""
        self.send_command(session_id, "parameter_adjustment", "set_max_thrust", {"thrust": thrust})

    def toggle_wind_effects(self, session_id: str, enabled: bool) -> None:
        """Enable or disable wind effects."""
        self.send_command(session_id, "parameter_adjustment", "toggle_wind_effects", {"enabled": enabled})

    def switch_to_manual_control(self, session_id: str) -> None:
        """Switch to manual control mode."""
        self.send_command(session_id, "preset", "switch_to_manual_control", {})

    def switch_to_auto_control(self, session_id: str) -> None:
        """Switch to automatic control mode."""
        self.send_command(session_id, "preset", "switch_to_auto_control", {})

    def set_landing_profile(self, session_id: str, profile: str) -> None:
        """Set landing profile (conservative, balanced, aggressive, fuel_efficient)."""
        self.send_command(session_id, "parameter_adjustment", "set_landing_profile", {"profile": profile})

    def set_landing_aggressiveness(self, session_id: str, level: int) -> None:
        """Set landing aggressiveness level (0-100)."""
        self.send_command(session_id, "parameter_adjustment", "set_landing_aggressiveness", {"level": level})

    def set_engine_thrust(self, session_id: str, engine_id: int, thrust: int) -> None:
        """Set individual engine thrust."""
        self.send_command(session_id, "parameter_adjustment", "set_engine_thrust", {
            "engine_id": engine_id,
            "thrust": thrust
        })

    def disable_engine(self, session_id: str, engine_id: int) -> None:
        """Disable a specific engine."""
        self.send_command(session_id, "parameter_adjustment", "disable_engine", {"engine_id": engine_id})

    def enable_engine(self, session_id: str, engine_id: int) -> None:
        """Enable a specific engine."""
        self.send_command(session_id, "parameter_adjustment", "enable_engine", {"engine_id": engine_id})


# Convenience function to create a database instance
def create_database(convex_url: Optional[str] = None) -> DatabaseWrapper:
    """
    Create a new database wrapper instance.

    Args:
        convex_url: Convex deployment URL. If not provided, will try to get from environment.

    Returns:
        DatabaseWrapper instance
    """
    return DatabaseWrapper(convex_url)
