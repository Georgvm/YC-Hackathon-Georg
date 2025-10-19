/**
 * PipeCat Client Context
 * Wrapper for RTVI + Daily transport to replace direct Gemini WebSocket
 */

import { createContext, FC, ReactNode, useContext, useEffect, useState } from "react";
import { PipecatClient } from "@pipecat-ai/client-js";
import { DailyTransport } from "@pipecat-ai/daily-transport";

export interface PipecatContextValue {
  client: PipecatClient;
  connected: boolean;
  connect: () => Promise<void>;
  disconnect: () => void;
  volume: number;
  sessionId: string | null;
  setSessionId: (id: string) => void;
}

const PipecatContext = createContext<PipecatContextValue | undefined>(undefined);

export interface PipecatProviderProps {
  children: ReactNode;
  serverUrl?: string;
}

export const PipecatProvider: FC<PipecatProviderProps> = ({
  children,
  serverUrl = "http://localhost:7860",
}) => {
  const [client] = useState(() => 
    new PipecatClient({
      transport: new DailyTransport(),
      enableMic: true,
      enableCam: false,
    })
  );
  
  const [connected, setConnected] = useState(false);
  const [volume, setVolume] = useState(0);
  const [sessionId, setSessionId] = useState<string | null>("rocket_1760226871686_doxdicucp");

  useEffect(() => {
    // Listen for connection state changes
    const handleConnected = () => {
      console.log("✅ RTVI connected");
      setConnected(true);
    };

    const handleDisconnected = () => {
      console.log("❌ RTVI disconnected");
      setConnected(false);
    };

    const handleError = (error: any) => {
      console.error("❌ RTVI error:", error);
    };

    // RTVI event listeners
    client.on("connected", handleConnected);
    client.on("disconnected", handleDisconnected);
    client.on("error", handleError);

    // Cleanup
    return () => {
      client.off("connected", handleConnected);
      client.off("disconnected", handleDisconnected);
      client.off("error", handleError);
      client.disconnect();
    };
  }, [client]);

  // Monitor bot audio level for volume display
  useEffect(() => {
    const handleBotReady = () => {
      console.log("🤖 Bot is ready");
    };

    const handleUserStartedSpeaking = () => {
      console.log("🎤 User started speaking");
    };

    const handleUserStoppedSpeaking = () => {
      console.log("🎤 User stopped speaking");
    };

    const handleBotStartedSpeaking = () => {
      console.log("🔊 Bot started speaking");
      setVolume(0.5); // Visual feedback
    };

    const handleBotStoppedSpeaking = () => {
      console.log("🔊 Bot stopped speaking");
      setVolume(0);
    };

    client.on("botReady", handleBotReady);
    client.on("userStartedSpeaking", handleUserStartedSpeaking);
    client.on("userStoppedSpeaking", handleUserStoppedSpeaking);
    client.on("botStartedSpeaking", handleBotStartedSpeaking);
    client.on("botStoppedSpeaking", handleBotStoppedSpeaking);

    return () => {
      client.off("botReady", handleBotReady);
      client.off("userStartedSpeaking", handleUserStartedSpeaking);
      client.off("userStoppedSpeaking", handleUserStoppedSpeaking);
      client.off("botStartedSpeaking", handleBotStartedSpeaking);
      client.off("botStoppedSpeaking", handleBotStoppedSpeaking);
    };
  }, [client]);

  const connect = async () => {
    try {
      console.log("🔌 Connecting to PipeCat server...");
      console.log("📍 Server URL:", serverUrl);
      console.log("🎯 Session ID:", sessionId);
      
      // Step 1: Get connection info from server
      const endpoint = sessionId 
        ? `${serverUrl}/connect?session_id=${sessionId}`
        : `${serverUrl}/connect`;
      
      const response = await fetch(endpoint, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
      });
      
      const data = await response.json();
      console.log("📥 Server response:", data);
      
      if (!data.room_url || !data.token) {
        throw new Error("Server didn't return room_url or token");
      }
      
      // Step 2: Connect to Daily room directly
      const transport = client.transport as any;
      await transport.connect(data.room_url, data.token);
      
      console.log("✅ Connected to Daily room!");
    } catch (error) {
      console.error("❌ Failed to connect:", error);
      throw error;
    }
  };

  const disconnect = () => {
    console.log("🔌 Disconnecting from PipeCat...");
    client.disconnect();
  };

  const value: PipecatContextValue = {
    client,
    connected,
    connect,
    disconnect,
    volume,
    sessionId,
    setSessionId,
  };

  return (
    <PipecatContext.Provider value={value}>
      {children}
    </PipecatContext.Provider>
  );
};

export const usePipecatContext = () => {
  const context = useContext(PipecatContext);
  if (!context) {
    throw new Error("usePipecatContext must be used within a PipecatProvider");
  }
  return context;
};
