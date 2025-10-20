export type Crew = nav | eng | ops;

const API_HOST = http://127.0.0.1:9000;

export const sendEngineCommand = async (
  engineId: number,
  on: boolean,
  source: Crew
): Promise<void> => {
  const res = await fetch(`${API_HOST}/api/engine`, {
    method: POST,
    headers: { Content-Type: application/json },
    body: JSON.stringify({ engineId, on, source }),
  });
  if (!res.ok) {
    const text = await res.text();
    throw new Error(`Engine command failed: ${res.status} ${text}`);
  }
};
