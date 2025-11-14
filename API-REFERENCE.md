# L2 Registrar Custodial V3 - API Reference

**Contract Address:** `0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C`
**Network:** Base Sepolia (Chain ID: 84532)
**RPC URL:** `https://sepolia.base.org`

---

## Contract ABI

```json
[
  {
    "inputs": [
      { "internalType": "string", "name": "label", "type": "string" },
      { "internalType": "address", "name": "userAddress", "type": "address" }
    ],
    "name": "register",
    "outputs": [],
    "stateMutability": "nonpayable",
    "type": "function"
  },
  {
    "inputs": [
      { "internalType": "string", "name": "label", "type": "string" }
    ],
    "name": "revoke",
    "outputs": [],
    "stateMutability": "nonpayable",
    "type": "function"
  },
  {
    "inputs": [
      { "internalType": "string", "name": "label", "type": "string" },
      { "internalType": "address", "name": "newAddress", "type": "address" }
    ],
    "name": "updateAddress",
    "outputs": [],
    "stateMutability": "nonpayable",
    "type": "function"
  },
  {
    "inputs": [
      { "internalType": "string", "name": "label", "type": "string" }
    ],
    "name": "getResolvedAddress",
    "outputs": [
      { "internalType": "address", "name": "", "type": "address" }
    ],
    "stateMutability": "view",
    "type": "function"
  },
  {
    "inputs": [
      { "internalType": "string", "name": "label", "type": "string" }
    ],
    "name": "available",
    "outputs": [
      { "internalType": "bool", "name": "", "type": "bool" }
    ],
    "stateMutability": "view",
    "type": "function"
  }
]
```

---

## Register Subdomain

**Function:** `register(string label, address userAddress)`

**Purpose:** Register a new subdomain (e.g., `alice.septest5.eth`)

**Parameters:**
- `label` - Subdomain name (e.g., `"alice"` for `alice.septest5.eth`)
- `userAddress` - Ethereum address the subdomain will resolve to

**Access:** Only authorized addresses

**Example (cast):**
```bash
cast send 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "register(string,address)" \
  "alice" 0xAliceWalletAddress \
  --rpc-url https://sepolia.base.org \
  --private-key $AUTHORIZED_PRIVATE_KEY
```

**Example (ethers.js):**
```javascript
const tx = await contract.register("alice", "0xAliceWalletAddress");
await tx.wait();
```

**Example (web3.py):**
```python
tx_hash = contract.functions.register(
    "alice",
    "0xAliceWalletAddress"
).transact({'from': authorized_address})

receipt = web3.eth.wait_for_transaction_receipt(tx_hash)
```

**Result:**
- NFT minted to service wallet
- Subdomain resolves to specified address
- Works on both Base Sepolia and ETH Mainnet

---

## Revoke Subdomain

**Function:** `revoke(string label)`

**Purpose:** Revoke a subdomain (clears address, user cannot restore)

**Parameters:**
- `label` - Subdomain name to revoke (e.g., `"alice"`)

**Access:** Only authorized addresses

**Example (cast):**
```bash
cast send 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "revoke(string)" \
  "alice" \
  --rpc-url https://sepolia.base.org \
  --private-key $AUTHORIZED_PRIVATE_KEY
```

**Example (ethers.js):**
```javascript
const tx = await contract.revoke("alice");
await tx.wait();
```

**Example (web3.py):**
```python
tx_hash = contract.functions.revoke("alice").transact({
    'from': authorized_address
})

receipt = web3.eth.wait_for_transaction_receipt(tx_hash)
```

**Result:**
- Subdomain no longer resolves (returns 0x0)
- NFT remains with service wallet (not burned)
- User CANNOT restore

---

## Update Address

**Function:** `updateAddress(string label, address newAddress)`

**Purpose:** Change the address a subdomain resolves to

**Parameters:**
- `label` - Subdomain name
- `newAddress` - New address to set

**Access:** Only authorized addresses

**Example (cast):**
```bash
cast send 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "updateAddress(string,address)" \
  "alice" 0xNewWalletAddress \
  --rpc-url https://sepolia.base.org \
  --private-key $AUTHORIZED_PRIVATE_KEY
```

**Example (ethers.js):**
```javascript
const tx = await contract.updateAddress("alice", "0xNewWalletAddress");
await tx.wait();
```

**Example (web3.py):**
```python
tx_hash = contract.functions.updateAddress(
    "alice",
    "0xNewWalletAddress"
).transact({'from': authorized_address})

receipt = web3.eth.wait_for_transaction_receipt(tx_hash)
```

---

## Check Resolved Address

**Function:** `getResolvedAddress(string label) returns (address)`

**Purpose:** Get the current address a subdomain resolves to

**Parameters:**
- `label` - Subdomain name

**Access:** Public (read-only)

**Example (cast):**
```bash
cast call 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "getResolvedAddress(string)(address)" \
  "alice" \
  --rpc-url https://sepolia.base.org
```

**Example (ethers.js):**
```javascript
const address = await contract.getResolvedAddress("alice");
console.log(address); // 0xAliceWalletAddress or 0x0 if revoked
```

**Returns:**
- Address if registered
- `0x0000000000000000000000000000000000000000` if revoked or not registered

---

## Check Availability

**Function:** `available(string label) returns (bool)`

**Purpose:** Check if a subdomain is available for registration

**Parameters:**
- `label` - Subdomain name to check

**Access:** Public (read-only)

**Example (cast):**
```bash
cast call 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "available(string)(bool)" \
  "alice" \
  --rpc-url https://sepolia.base.org
```

**Example (ethers.js):**
```javascript
const isAvailable = await contract.available("alice");
console.log(isAvailable); // true or false
```

**Returns:**
- `true` - Subdomain is available (minimum 3 characters)
- `false` - Already registered or too short

---

## Authorization

**Required:** Only addresses authorized by the contract owner can call:
- `register()`
- `revoke()`
- `updateAddress()`

**Currently Authorized:**
- Service Wallet: `0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0`
- Privy Admin Wallet: `0x0AE507b2dEE375d126Ed65034ecdf6DC7a4d18FB`

**View functions** (`getResolvedAddress`, `available`) can be called by anyone.

---

## Quick Reference

| Operation | Function | Gas Estimate | Access |
|-----------|----------|--------------|--------|
| **Register** | `register(string, address)` | ~230k | Authorized only |
| **Revoke** | `revoke(string)` | ~65k | Authorized only |
| **Update** | `updateAddress(string, address)` | ~70k | Authorized only |
| **Check Address** | `getResolvedAddress(string)` | Free (view) | Public |
| **Check Availability** | `available(string)` | Free (view) | Public |

---

**Network:** Base Sepolia
**Contract:** [0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C](https://sepolia.basescan.org/address/0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C)
**Registry:** [0xa6edd5caa1f64e3090754988cab95cda73cc9231](https://sepolia.basescan.org/address/0xa6edd5caa1f64e3090754988cab95cda73cc9231)
