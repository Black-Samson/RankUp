# Deploying RankUp (Windows-friendly)

Deploy **testnet first, then mainnet, with the same wallet**. The Gnome Tavern GNOT batch goes to the address that deployed on testnet.

| Network | Chain ID | RPC | Explorer page for your realm |
|---|---|---|---|
| Onyx testnet | `onyx-1` | `https://rpc.onyx.testnets.gno.land:443` | `https://latest.testnets.gno.land/r/<g1-address>/rankup` |
| Mainnet | `gnoland-1` | `https://rpc.gno.land:443` | `https://gno.land/r/<g1-address>/rankup` |

> 🔐 **Never** paste your recovery phrase (mnemonic) into chat, code, GitHub or any website other than the wallet itself.

---

## Key deadlines (Gnome Tavern)

| What | UTC | Lagos (WAT) |
|---|---|---|
| Live on testnet + submitted on DoraHacks (to get free mainnet GNOT) | **16 Dec, 01:00** | 16 Dec, 02:00 |
| Second GNOT batch sent | 16 Dec, 13:00 | 16 Dec, 14:00 |
| Mainnet link added to DoraHacks, final deadline | **18 Dec, 01:00** | 18 Dec, 02:00 |

---

## Step 1 — Create a wallet (Adena)

1. In Chrome, install the **Adena** extension from https://adena.app.
2. Click **Create new wallet**. Write the 12/24 recovery words **on paper** and keep them safe.
3. Click your account and **copy your address**. It starts with `g1…`. This is `<g1-address>` below.

## Step 2 — Put your address into the code

Open `gnomod.toml` and change the module line to:

```toml
module = "gno.land/r/<g1-address>/rankup"
gno = "0.9"
```

⚠️ Mainnet package paths are **permanent**. Double-check the address.

## Step 3 — Get free testnet tokens

1. Go to https://faucet.gno.land and choose the **Onyx** testnet.
2. Paste your `g1…` address and solve the captcha. One request is enough.

## Step 4 — Deploy to testnet (Gno Playground)

1. Open https://play.gno.land.
2. Make **three files** with the **+** button and paste in the contents: `gnomod.toml`, `rankup.gno` and `render.gno`. Delete the default `package.gno`. You don't need `rankup_test.gno` on-chain, and leaving it out saves storage deposit.
3. Top right, **Network**: pick the Onyx testnet. If it isn't listed, add a custom RPC: `https://rpc.onyx.testnets.gno.land:443`.
4. Click **Deploy**. For the package path, enter `gno.land/r/<g1-address>/rankup`.
5. Adena pops up and shows the fee and storage deposit. Approve it.
6. Wait about 10 seconds, then open `https://latest.testnets.gno.land/r/<g1-address>/rankup`.
   - If it says the package is waiting for approval, wait a minute.
   - If it was refused, the reason is at https://gpas.latest.testnets.gno.land: search for your exact package path.

## Step 5 — Smoke test on testnet

On your realm page, connect Adena and click through:

1. **Awaken** → name `YourName`, class `1`
2. **Create a Guild** → any name
3. **Add a quest** → e.g. `Finish RankUp demo`, difficulty `3`, stat `1`
4. Open your Hunter page (`…/rankup:hunter/<g1-address>`) → **✅ Complete**
5. Check that XP went up and the Guild boss HP went down.

## Step 6 — GitHub + DoraHacks (before 16 Dec 01:00 UTC)

1. Push this folder to a **public** GitHub repo named `rankup`.
2. On DoraHacks → Gnome Tavern → **Submit Build**: add the repo link, the testnet link, a description and the demo video.

## Step 7 — Mainnet (after the GNOT arrives)

1. In Adena, check that your **same address** received mainnet GNOT. If none arrives by 16 Dec 13:00 UTC, say so in the Discord channel before buying any.
2. Playground → **Network**: mainnet. If needed, add a custom RPC `https://rpc.gno.land:443`, chain `gnoland-1`.
3. Deploy the **same three files** to the **same path** `gno.land/r/<g1-address>/rankup`.
4. Open `https://gno.land/r/<g1-address>/rankup` and repeat the smoke test.
5. DoraHacks → My BUIDLs → RankUp → Edit → **Details**. Add these two lines **at the very top**:

```
Mainnet deployment link: https://gno.land/r/<g1-address>/rankup
Mainnet realm or package path: gno.land/r/<g1-address>/rankup
```

Save before **18 Dec 01:00 UTC**.

---

## Fallback: deploy with gnokey (WSL or Linux)

There are no Windows builds of `gnokey`, but the Linux build works inside WSL.

```bash
# from https://github.com/gnolang/gno/releases (v1.8.1, gnokey_linux_amd64)
chmod +x gnokey_linux_amd64 && sudo mv gnokey_linux_amd64 /usr/local/bin/gnokey
gnokey add rankup --recover   # type your Adena recovery words to use the SAME address
gnokey list                   # confirm the g1 address matches Adena

# testnet
gnokey maketx addpkg -pkgpath "gno.land/r/<g1-address>/rankup" -pkgdir . \
  -gas-fee 100000ugnot -gas-wanted 60000000 -max-deposit 8000000ugnot \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 rankup

# mainnet (same command, different chain)
gnokey maketx addpkg -pkgpath "gno.land/r/<g1-address>/rankup" -pkgdir . \
  -gas-fee 100000ugnot -gas-wanted 60000000 -max-deposit 8000000ugnot \
  -chainid gnoland-1 -remote https://rpc.gno.land:443 rankup
```

Cost guide: the code is about 35 KB, and the storage deposit is 100 ugnot per byte, so expect roughly **3.5–6 GNOT locked** plus a small gas fee. Before deploying to mainnet, check the current gas price with `gnokey query auth/gasprice -remote https://rpc.gno.land:443`.
