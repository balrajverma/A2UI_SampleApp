// Presentation-only financial examples. No real customer data or operations are used.
const catalogId = 'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json';
const examples = {
  balance: { title: 'Account balance', lines: ['Everyday account •••• 1234', 'Available balance: $2,450.00', 'As of today · Demo data'], action: 'View transactions' },
  rewards: { title: 'Rewards balance', lines: ['Available points: 12,500', 'Estimated value: $125.00', 'Points and value are illustrative.'], action: 'Explore rewards' },
  meeting: { title: 'Schedule a meeting', lines: ['Meet with a financial specialist', 'Choose a preferred date and topic below.'], fields: [{ id: 'meeting_date', label: 'Preferred date', path: '/meeting/date' }, { id: 'meeting_topic', label: 'What would you like to discuss?', path: '/meeting/topic' }], action: 'Review meeting request' },
  transactions: { title: 'Recent transactions', lines: ['Coffee shop · −$5.50', 'Grocery store · −$42.18', 'Salary deposit · +$2,000.00', 'Illustrative transactions only.'], action: 'View spending summary' },
  cards: { title: 'Your cards', lines: ['Everyday debit •••• 1234', 'Status: Active', 'Card information shown is an example.'], action: 'View card controls' },
  transfer: { title: 'Transfer money', lines: ['Prepare a transfer between your accounts.', 'This preview will not move money.'], fields: [{ id: 'transfer_from', label: 'From account', path: '/transfer/from' }, { id: 'transfer_to', label: 'To account', path: '/transfer/to' }, { id: 'transfer_amount', label: 'Amount', path: '/transfer/amount' }], action: 'Review transfer' },
  bills: { title: 'Pay a bill', lines: ['Prepare a payment to a saved biller.', 'This preview will not make a payment.'], fields: [{ id: 'bill_payee', label: 'Biller', path: '/bill/payee' }, { id: 'bill_amount', label: 'Amount', path: '/bill/amount' }], action: 'Review bill payment' },
  spending: { title: 'Spending overview', lines: ['Groceries · $320.00', 'Dining · $145.00', 'Transport · $85.00', 'Illustrative monthly totals.'], action: 'View transactions' }
};

function makeFinanceSurface(id) {
  const example = examples[id];
  if (!example) throw new Error('The requested financial example is unavailable.');
  const children = ['title', 'disclaimer'];
  const components = [
    { id: 'root', component: 'Card', child: 'content' },
    { id: 'content', component: 'Column', children },
    { id: 'title', component: 'Text', text: `## ${example.title}` },
    { id: 'disclaimer', component: 'Text', text: 'Demo only · No account is connected', variant: 'caption' }
  ];
  example.lines.forEach((line, index) => {
    const componentId = `line_${index}`;
    children.push(componentId);
    components.push({ id: componentId, component: 'Text', text: line });
  });
  for (const field of example.fields || []) {
    children.push(field.id);
    components.push({ id: field.id, component: 'TextField', label: field.label, value: { '@path': field.path }, variant: 'shortText' });
  }
  children.push('action_button');
  components.push({ id: 'action_label', component: 'Text', text: example.action });
  components.push({ id: 'action_button', component: 'Button', child: 'action_label', variant: 'primary', action: { event: { name: `demo_${id}`, context: {} } } });
  return [
    { version: '1.0', createSurface: { surfaceId: `finance_${id}`, catalogId } },
    { version: '1.0', updateComponents: { surfaceId: `finance_${id}`, components } }
  ];
}
module.exports = { makeFinanceSurface, examples };
