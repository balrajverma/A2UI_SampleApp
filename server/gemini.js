// Gemini generates an A2UI message array. The iOS app renders the Basic Catalog.
const catalogId = 'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json';
const instructions = `Create a useful interface answering the user's request. Return only a JSON array of A2UI v1.0 messages, with no Markdown fences. Use this exact catalog and message format:
[{"version":"1.0","createSurface":{"surfaceId":"main","catalogId":"${catalogId}"}},{"version":"1.0","updateComponents":{"surfaceId":"main","components":[{"id":"root","component":"Card","child":"content"},{"id":"content","component":"Column","children":["title","body"]},{"id":"title","component":"Text","text":"## Heading"},{"id":"body","component":"Text","text":"Helpful details"}]}}]
Use only Card, Column, Row, Text, Divider and Icon. Card uses a child ID; Row and Column use arrays of child IDs. Each component needs a unique id and component. Text variant must be body or caption if used. Root component ID must be root. Use no bindings, URLs, functions or buttons. Do not invent live account or product information.`;

async function generateA2UI(prompt, { apiKey, model, signal }) {
  if (!/^[A-Za-z0-9._-]+$/.test(model)) throw new Error('Invalid GEMINI_MODEL in .env.');
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`;
  const response = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'x-goog-api-key': apiKey },
    body: JSON.stringify({
      systemInstruction: { parts: [{ text: instructions }] },
      contents: [{ role: 'user', parts: [{ text: prompt }] }],
      generationConfig: { responseMimeType: 'application/json' }
    }),
    signal
  });
  if (!response.ok) {
    const status = response.status;
    throw new Error(`Gemini request failed (HTTP ${status}). Check your key, model and quota.`);
  }
  const result = await response.json();
  const candidate = result.candidates?.[0];
  if (candidate?.finishReason && candidate.finishReason !== 'STOP') {
    throw new Error(`Gemini could not complete the response (${candidate.finishReason}).`);
  }
  const text = candidate?.content?.parts?.filter(part => !part.thought).map(part => part.text || '').join('');
  if (!text) throw new Error('Gemini returned no content. Try another request.');
  let messages;
  try { messages = JSON.parse(text); } catch { throw new Error('Gemini returned invalid A2UI JSON. Please try again.'); }
  validateMessages(messages);
  return messages;
}

// Basic shape and catalog checks; the SDK performs additional validation on the device.
function validateMessages(messages) {
  if (!Array.isArray(messages) || messages.length !== 2 || messages[0]?.version !== '1.0' ||
      messages[0]?.createSurface?.surfaceId !== 'main' || messages[0]?.createSurface?.catalogId !== catalogId ||
      messages[1]?.version !== '1.0' || messages[1]?.updateComponents?.surfaceId !== 'main') {
    throw new Error('The model returned an unsupported A2UI message sequence. Please try again.');
  }
  const components = messages[1].updateComponents.components;
  const allowed = new Set(['Card', 'Column', 'Row', 'Text', 'Divider', 'Icon']);
  if (!Array.isArray(components) || components.length === 0 || components.length > 50 ||
      !components.some(component => component.id === 'root') ||
      components.some(component => !component || typeof component.id !== 'string' || !allowed.has(component.component))) {
    throw new Error('The model returned unsupported A2UI components. Please try again.');
  }
}

module.exports = { generateA2UI, validateMessages, instructions };
