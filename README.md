# Provider adapter

Implement a server-only adapter that maps a licensed provider's response into:
- clubs
- registered players + position
- fixtures + kickoff/status
- match events and player match statistics

Before integration verify:
1. Malaysian Super League 2026/27 is explicitly covered.
2. Goals, assists, minutes, cards, saves and clean sheets are supplied reliably.
3. Data refresh latency and corrections are documented.
4. API terms permit storing and displaying the data in a public fantasy game.

For a zero-cost launch, use an admin-only verified CSV import. Never expose provider API keys in browser/mobile code.
