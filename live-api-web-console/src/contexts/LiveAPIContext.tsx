/**
 * LiveAPIContext - Compatibility Wrapper for PipeCat
 * 
 * This wrapper makes existing components work with PipeCat without changes.
 * Components using useLiveAPIContext will get a compatible interface.
 */

import { createContext, useContext, useMemo, useState } from "react";
import { usePipecatContext } from "./PipecatContext";
import { LiveConnectConfig } from "@google/genai";

// Mock client interface for compatibility
class MockLiveClient {
  on(event: string, handler: any) { return this; }
  off(event: string, handler: any) { return this; }
  send(parts: any) { console.log("MockClient.send:", parts); }
  sendRealtimeInput(chunks: any) { console.log("MockClient.sendRealtimeInput:", chunks); }
  sendToolResponse(response: any) { console.log("MockClient.sendToolResponse:", response); }
}

export const useLiveAPIContext = () => {
  // Get PipeCat context
  const pipecatContext = usePipecatContext();
  
  // Create mock client for compatibility
  const mockClient = useMemo(() => new MockLiveClient(), []);
  
  // Create config state for components that need it
  const [config, setConfig] = useState<LiveConnectConfig>({});
  const [model, setModel] = useState("models/gemini-2.0-flash-exp");
  
  // Return compatible interface
  return {
    client: mockClient,
    config,
    setConfig,
    model,
    setModel,
    connected: pipecatContext.connected,
    connect: pipecatContext.connect,
    disconnect: pipecatContext.disconnect,
    volume: pipecatContext.volume,
  };
};

// Legacy exports for compatibility
export { useLiveAPIContext as default };
