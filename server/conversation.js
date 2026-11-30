// Guided, per-session conversation. Financial examples never perform real actions.
const { examples } = require('./finance-surfaces');
const sessions = new Map();
const ttl = 30 * 60 * 1000;
const maxSessions = 500;
const mainMenu = ['Accounts & spending', 'Rewards', 'Schedule a meeting', 'Cards & payments', 'Explore UI catalogue'];
const menus = {
  accounts: { title: 'Accounts & spending', items: ['Check balance', 'Recent transactions', 'Spending overview', 'Main menu'] },
  payments: { title: 'Cards & payments', items: ['My cards', 'Transfer money', 'Pay a bill', 'Main menu'] },
  rewards: { title: 'Rewards', items: ['Reward balance', 'Explore rewards', 'Main menu'] }
};

function getSession(id) {
  const now = Date.now();
  for (const [key, value] of sessions) if (now - value.updated > ttl) sessions.delete(key);
  if (!sessions.has(id) && sessions.size >= maxSessions) sessions.delete(sessions.keys().next().value);
  const session = sessions.get(id) || { stage: 'choose', pending: null, cataloguePage: 0 };
  session.updated = now;
  sessions.set(id, session);
  return session;
}
function home(session, reply = 'What would you like to explore?') {
  session.stage = 'choose'; session.pending = null;
  return { reply, options: mainMenu };
}
function catalogue(session, catalogIndex) {
  const sorted = [...catalogIndex].sort((a, b) => a.title.localeCompare(b.title));
  const pages = Math.max(1, Math.ceil(sorted.length / 8));
  session.cataloguePage = Math.max(0, Math.min(session.cataloguePage, pages - 1));
  session.stage = 'catalogue';
  const items = sorted.slice(session.cataloguePage * 8, session.cataloguePage * 8 + 8).map(item => item.title);
  if (session.cataloguePage > 0) items.push('Previous examples');
  if (session.cataloguePage < pages - 1) items.push('More examples');
  items.push('Main menu');
  return { reply: `Choose a UI example (page ${session.cataloguePage + 1} of ${pages}).`, options: items };
}
function resolveFinance(text) {
  if (/reward|points|cashback|cash back/i.test(text)) return 'rewards';
  if (/meeting|appointment|advisor|adviser|reservation|reserve|booking/i.test(text)) return 'meeting';
  if (/transaction|activity|history/i.test(text)) return 'transactions';
  if (/spend|budget/i.test(text)) return 'spending';
  if (/transfer|send money/i.test(text)) return 'transfer';
  if (/bill|pay a bill|payment/i.test(text)) return 'bills';
  if (/my cards|credit card|debit card|card control/i.test(text)) return 'cards';
  if (/balance|account/i.test(text)) return 'balance';
  return null;
}
function respond(sessionId, input, selectExample, catalogIndex) {
  const session = getSession(sessionId);
  const text = input.trim().toLowerCase();
  if (/^(restart|start over|reset)( chat| session)?[.!]?$/i.test(text)) {
    sessions.delete(sessionId);
    return { reply: 'Your chat has restarted. What would you like to explore?', options: mainMenu };
  }
  if (/^(main menu|home|back|cancel)[.! ]*$/i.test(text)) return home(session);
  if (/^(hi|hello|hey|start)[!. ]*$/i.test(text)) {
    if (session.stage === 'confirm') return { reply: `Would you like to see interactive details for ${session.pending.title}?`, options: ['Yes', 'No', 'Main menu'] };
    return home(session, 'Hello! What would you like to explore?');
  }
  if (session.stage === 'confirm') {
    if (/^(yes|y|sure|okay|ok|show|show me|yes please)[!. ]*$/i.test(text)) {
      const selected = session.pending;
      session.stage = 'choose'; session.pending = null;
      return { reply: `Here are the ${selected.title} details. This is a demo; no real action is performed.`, ...selected.payload, options: mainMenu };
    }
    if (/^(no|n|no thanks|not now)[!. ]*$/i.test(text)) return home(session, 'No problem. What would you like to explore instead?');
    return { reply: `I didn’t understand. Would you like interactive details for ${session.pending.title}?`, options: ['Yes', 'No', 'Main menu'] };
  }
  if (/^(explore( the)? (ui )?catalogue|ui catalogue|catalogue|catalog|help|options)[!. ]*$/i.test(text)) { session.cataloguePage = 0; return catalogue(session, catalogIndex); }
  if (session.stage === 'catalogue' && text === 'more examples') { session.cataloguePage++; return catalogue(session, catalogIndex); }
  if (session.stage === 'catalogue' && text === 'previous examples') { session.cataloguePage--; return catalogue(session, catalogIndex); }
  if (session.stage !== 'catalogue') {
    if (text === 'accounts & spending') return { reply: 'Which account detail would you like to explore?', options: menus.accounts.items };
    if (text === 'cards & payments') return { reply: 'What would you like to explore?', options: menus.payments.items };
    if (text === 'rewards') return { reply: 'What would you like to know about rewards?', options: menus.rewards.items };
  }
  const exact = session.stage === 'catalogue' ? catalogIndex.find(item => item.title.toLowerCase() === text) : null;
  const finance = exact ? null : resolveFinance(text);
  const exampleId = exact?.id || (!finance && selectExample(input));
  if (!finance && !exampleId) return { reply: 'I couldn’t understand that. What would you like to explore?', options: mainMenu };
  const title = finance ? examples[finance].title : (exact?.title || exampleId.replace(/-/g, ' '));
  session.stage = 'confirm';
  session.pending = { title, payload: finance ? { finance } : { example: exampleId } };
  return { reply: `Would you like me to show interactive details for ${title}?`, options: ['Yes', 'No', 'Main menu'] };
}
module.exports = { respond };
