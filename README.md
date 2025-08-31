# Private Geofence Access (FHE • Zama FHEVM)

A minimal, production‑ready dApp that proves whether a user is **inside a rectangular geofence** without revealing their raw coordinates on‑chain. Coordinates are encrypted in the browser, verified homomorphically in a Solidity smart contract using Zama’s FHEVM, and only a binary access flag is returned.

> **Network:** Sepolia
> **Contract:** `0x53A4c847EbA14AeE9042d20C688e067817Fd2744`
> **Frontend entry:** `frontend/public/index.html`

---

## ✨ Features

* **End‑to‑end private location check** — the contract computes `latMin ≤ lat ≤ latMax && lonMin ≤ lon ≤ lonMax` using FHE (`FHE.ge/le/and`).
* **No plaintext location on chain** — inputs are `euint64` ciphertexts; only an encrypted `ebool` is returned and then decrypted client‑side.
* **Relayer SDK integration** — uses the official `@zama-fhe/relayer-sdk` (`createInstance`, `createEncryptedInput`, `publicDecrypt`).
* **Live contract parameters** — the UI reads `SCALE`, shifts, and signed bounds from the on‑chain contract.
* **Geolocation support** — fill coordinates from the browser (`Use My Location`) or type them manually.
* **Simple ESM server** — Express static server with COOP/COEP headers and a `/healthz` endpoint.

---

## 🧩 How it works

1. **Scale & shift**: the UI converts decimal degrees to scaled integers (`SCALE`, e.g. 1e6 for micro‑degrees) and shifts them to unsigned domain:

   * `latU = round(latDeg * SCALE) + 90 * SCALE`
   * `lonU = round(lonDeg * SCALE) + 180 * SCALE`
2. **Encrypt client‑side** with Relayer SDK: two `euint64` inputs → handles + `inputProof`.
3. **Verify on‑chain**: `checkAccess(latU, lonU, proof)` computes the rectangle predicate over ciphertexts.
4. **Decrypt**: the contract marks result as publicly decryptable; UI calls `publicDecrypt` and renders **Access Granted/Denied**.

---

## 📦 Project structure

```
root/
├─ frontend/
│  └─ public/
│     └─ index.html   # Single-file app (UI + logic)
├─ server.js          # ESM Express static server
├─ package.json
└─ .env               # optional HOST/PORT for the server
```

---

## 🚀 Quick start

### 1) Download

Choose one:

* **Clone**:

  ```bash
  git clone https://github.com/<OWNER>/<REPO>.git
  cd <REPO>
  ```
* **Download ZIP** (replace with your repo slug):
  [https://github.com/](https://github.com/)**<OWNER>/<REPO>**/archive/refs/heads/main.zip

> Put your repository URL above. The frontend lives in `frontend/public/index.html`.

### 2) Install & run the server

Requirements: **Node 18+**, **npm**, a browser wallet (MetaMask), and a small amount of Sepolia ETH.

```bash
npm i
# optional .env
# echo "HOST=0.0.0.0\nPORT=3002" > .env

npm run start
# server prints: "🚀 Server listening on http://0.0.0.0:3002"
```

Open `http://localhost:3002` in your browser.

> You can also serve the frontend with any static server (e.g. `npx serve frontend/public`). If you change servers, keep COOP/COEP headers compatible with the HTML `<meta>` tags.

---

## 🖥️ Using the dApp

1. Click **Connect Wallet** and switch to **Sepolia** when prompted.
2. The right panel shows **Scale**, **Shifts**, and **Signed Bounds** fetched from the contract.
3. Enter coordinates (decimal degrees) or click **📍 Use My Location**.
4. Press **🛰️ Encrypt & Check**. The app encrypts inputs, sends a transaction, waits for mining, and decrypts the access flag.
5. See **✅ Access Granted** or **⛔ Access Denied**. The debug panel shows tx hash and steps.

> Geolocation requires HTTPS or `localhost`.

---

## 🔐 Smart contract (overview)

* Library: `@fhevm/solidity/lib/FHE.sol`
* Types: `euint64` for coordinates, `ebool` for result.
* Access control: `FHE.allow(result, msg.sender)` and `FHE.makePubliclyDecryptable(result)`.
* API (relevant parts):

  * `checkAccess(externalEuint64 latU, externalEuint64 lonU, bytes proof) → ebool`
  * `getSignedBounds() → (int64 latMin, int64 latMax, int64 lonMin, int64 lonMax, uint64 scale)`
  * `getUnsignedShiftedBounds() → (uint64 latMinU, uint64 latMaxU, uint64 lonMinU, uint64 lonMaxU, uint64 shiftLat, uint64 shiftLon)`

> Etherscan (Sepolia): [https://sepolia.etherscan.io/address/0x53A4c847EbA14AeE9042d20C688e067817Fd2744](https://sepolia.etherscan.io/address/0x53A4c847EbA14AeE9042d20C688e067817Fd2744)

---

## ⚙️ Configuration

* **Contract address**: in `frontend/public/index.html`, update `CONTRACT_ADDRESS` if you redeploy.
* **Server**: `HOST`/`PORT` via `.env` or the npm script.

---

## 🧪 Troubleshooting

* **Nothing at `localhost:PORT`** → ensure server prints the listening line; check `HOST=0.0.0.0` and `PORT` not in use.
* **Receipt is null / no logs** → the app uses `await tx.wait()`; if you modify logic, always wait for mining before parsing logs.
* **Stuck ports** after abrupt shutdown → `npx kill-port 3001 3002 3003 3004` and restart.
* **Geolocation denied** → allow browser permission; use HTTPS or `localhost`.
* **Network mismatch** → switch wallet to **Sepolia**.

---

## 🔗 Useful links

* Zama Solidity FHE operations: [https://docs.zama.ai/protocol/solidity-guides/smart-contract/operations/](https://docs.zama.ai/protocol/solidity-guides/smart-contract/operations/)
* Relayer SDK guides: [https://docs.zama.ai/protocol/relayer-sdk-guides/](https://docs.zama.ai/protocol/relayer-sdk-guides/)

---

## 📄 License

MIT — see `LICENSE` (or choose a license appropriate to your repo).

