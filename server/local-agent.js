// Generate A2UI locally via Ollama's chat API. No Gemini key is used.
const { instructions, validateMessages } = require('./gemini');

async function generateLocalA2UI(prompt, { model, baseURL, signal }) {
  let url;
  try {
    url = new URL('/api/chat', baseURL);
    if (!['http:', 'https:'].includes(url.protocol)) throw new Error();
  } catch {
    throw new Error('Invalid OLLAMA_URL in .env.');
  }
  let response;
  try {
    response = await fetch(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        model,
        stream: false,
        format: 'json',
        messages: [
          { role: 'system', content: `${instructions.replace("Return only a JSON array of A2UI v1.0 messages, with no Markdown fences.", "Return only a JSON object with a messages property containing an array of A2UI v1.0 messages, with no Markdown fences.")}` },
          { role: 'user', content: prompt }
        ]
      }),
      signal
    });
  } catch (error) {
    if (error.name === 'AbortError') throw error;
    throw new Error('Could not connect to the local model. Start Ollama and check OLLAMA_URL.');
  }
  if (!response.ok) {
    throw new Error(`Local model request failed (HTTP ${response.status}). Check OLLAMA_MODEL and that the model is installed.`);
  }
  const result = await response.json();
  let output;
  try {
    output = JSON.parse(result.message?.content || '');
  } catch {
    throw new Error('The local model returned invalid JSON. Try another request or model.');
  }
  const messages = Array.isArray(output) ? output : output.messages;
  validateMessages(messages);
  return messages;
}

module.exports = { generateLocalA2UI };
