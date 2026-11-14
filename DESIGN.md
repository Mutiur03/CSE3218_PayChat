# PayChat: system design

Peer-to-peer payment simulator with chat. iOS (SwiftUI) client, Firebase backend (Spark free plan). No server code. Money is fake: every account starts with ৳1,000.

## Architecture

```mermaid
flowchart LR
  subgraph iOS["iOS app (SwiftUI)"]
    V[Views] --> S[Stores<br/>live listeners]
    V --> SV[Services<br/>Auth, Chat, Payment]
  end
  SV --> FA[Firebase Auth]
  SV --> FS[(Cloud Firestore)]
  S --> FS
  FS --- R[Security rules<br/>validate every write]
```

Three layers, nothing more:

- **Views**: screens and reusable components.
- **Stores** (`ObservableObject`): hold live data from Firestore snapshot listeners. UI updates by itself when data changes, on both phones.
- **Services**: one-shot actions (sign up, send message, transfer money).

Security rules are the "backend". Since there is no server, the rules check every balance change against a transaction record.

## Data model

| Collection | Doc id | Fields |
|---|---|---|
| `users` | uid | name, email (lowercase), balance (int), lastTxId |
| `users/{uid}/private` | `security` | pinHash (SHA-256 of uid+PIN) |
| `chats` | `uidA_uidB` (sorted) | members[2], names{uid: name}, lastMessage, updatedAt |
| `chats/{id}/messages` | auto | senderId, type (text, payment, request), text, amount, status (pending, paid, declined), txId, createdAt |
| `txns` | auto | from, to, fromName, toName, amount, participants[2], createdAt |

Amounts are whole taka (int). No floating point.

Chat id is built from both uids sorted, so two people always share exactly one chat.

## Key flows

**Sign up**: Firebase Auth account → `users/{uid}` with balance 1000 → PIN hash in private subdoc.

**Send money** (one atomic Firestore transaction):

1. Read sender balance. Abort if too low.
2. Sender: `balance -= amount`, `lastTxId = txId`.
3. Receiver: `balance += amount`, `lastTxId = txId`.
4. Create `txns/{txId}`.
5. Create payment message in chat.
6. Update chat preview.
7. If paying a request: set that request to `paid`.

All seven writes succeed together or none do. If two payments race, Firestore retries the transaction with fresh data.

**Request money**: post a `request` message with status `pending`. The other person sees Pay / Decline. Pay runs the send flow above with step 7.

**Confirm payment**: 4-digit PIN (hash compared with Firestore) or Face ID.

## Security rules summary

- Balance changes only allowed if a new `txns` doc is created in the same write, the caller is the sender, and the delta equals the txn amount. Sender balance can't go below 0.
- A user doc can only be created once, with balance exactly 1000.
- Chats and messages readable only by the 2 members.
- Only the person asked can pay or decline a request, and only while pending.
- PIN hash readable only by its owner.

## Screens

1. Auth: log in / sign up (name, email, password, PIN)
2. Chats: list with last message and time; pencil button → find user by email
3. Chat: text bubbles, payment cards, request cards with Pay/Decline; "+" menu for send/request
4. Send/Request sheet: amount, note, then PIN pad with Face ID
5. Wallet: gradient balance card, transaction history, sign out

## Visual design

Idea: chat is plain ink on paper. Money is the only colored thing, so a payment is the first thing the eye finds in a thread. Gold is a nod to Sonar Bangla and to paper money.

| Role | Light | Dark |
|---|---|---|
| Paper (background) | `#F1F3EE` | `#0F1311` |
| Surface (cards, fields) | `#FFFFFF` | `#1A201C` |
| Ink (text, my bubbles, main buttons) | `#17211C` | `#ECF1EC` |
| Ink soft (secondary text) | `#5C685F` | `#93A097` |
| Rule (hairlines) | `#D9DED6` | `#2B332E` |
| Gold (money only) | `#F4B71F` | same |
| Incoming (+৳) | `#1E7A4F` | `#5CC48E` |
| Danger | `#B3402E` | `#E2705D` |

Type: New York serif for amounts and headings, SF for everything else. Amounts use tabular digits.

Components:

- **Slip**: a payment is a solid gold slip with a perforated tear line and notched sides. A request is the same slip outlined with a dashed gold border until paid.
- **Gold button**: the only gold controls are the ৳ button in the chat bar and buttons that move money (Continue on send, Pay, Request).
- **Number pad**: one pad for amounts and PINs, with light haptics. Success and error haptics on payment.
- **Fields**: a line on the page, not a grey box.
- **Lists**: hairline-separated rows, no cards.

Dark mode is built in: all colors are dynamic.

## Known limits (fine for academic scope)

- Client-side transfers are protected by rules, but a real payment app would run transfers on a server.
- No push notifications (needs Cloud Functions, which needs the paid Blaze plan).
- PIN hash uses uid as salt. Real apps use a slow hash (bcrypt/argon2) on a server.
