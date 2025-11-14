# ENS Custodial V3 - Complete System Guide

**Network:** Base Sepolia (Testnet) / Base Mainnet (Production)
**ENS Name:** septest5.eth (Test) / Your Production ENS
**Model:** Hybrid Custodial (Service Wallet Owns NFTs + Contract is Approved Registrar)

---

## 📋 Table of Contents

1. [System Overview](#system-overview)
2. [Where NFTs Go - Detailed Explanation](#where-nfts-go---detailed-explanation)
3. [How Registration Works](#how-registration-works)
4. [How Revoke Works - Complete Mechanism](#how-revoke-works---complete-mechanism)
5. [ENS Resolution & CCIP-Read](#ens-resolution--ccip-read)
6. [Contract Functions Reference](#contract-functions-reference)
7. [Deployment Addresses](#deployment-addresses)
8. [Production Migration](#production-migration)

---

## 🎯 System Overview

### The Custodial Model

In this system:
- **Service controls everything** (via ownership and permissions)
- **Users get resolution rights only** (their address is set, but they don't own the NFT)
- **Users CANNOT modify or restore** after revocation
- **Service can revoke anytime** via contract call

### The Three Key Components

```
┌─────────────────────────────────────────────────────────────┐
│                                                               │
│  1. SERVICE WALLET (0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0) │
│     - Owns ALL subdomain NFTs                                │
│     - Controls the registrar contract (via Ownable)          │
│     - Ultimate authority over system                         │
│                                                               │
│  2. REGISTRAR CONTRACT (0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C) │
│     - Approved registrar in L2Registry                       │
│     - Has permanent permission to call setAddr()             │
│     - Handles register/revoke/update operations              │
│                                                               │
│  3. L2 REGISTRY (0xa6edd5caa1f64e3090754988cab95cda73cc9231)   │
│     - Durin's L2Registry contract                            │
│     - Stores NFT ownership (ERC-721)                         │
│     - Stores address resolution data                         │
│     - Manages permissions                                    │
│                                                               │
└─────────────────────────────────────────────────────────────┘
```

---

## 🏠 Where NFTs Go - Detailed Explanation

### The Question: "Who owns the subdomain NFTs?"

**Answer:** The **SERVICE WALLET** (0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0) owns ALL subdomain NFTs.

### Visual Flow

```
User requests: alice.septest5.eth
         ↓
API calls: registrar.register("alice", 0xAliceWallet)
         ↓
Registrar calls: registry.createSubnode(
    parentNode,
    "alice",
    0x8299caf6... ← SERVICE WALLET (nftOwner parameter)
    []
)
         ↓
L2Registry mints NFT:
    _safeMint(
        0x8299caf6..., ← NFT goes to SERVICE WALLET
        tokenId
    )
         ↓
Result:
    NFT Owner: 0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0 (Service)
    Resolved To: 0xAliceWallet (User)
```

### NFT Details Breakdown

When you register `alice.septest5.eth`:

1. **Token ID Calculation:**
   ```solidity
   bytes32 parentNode = keccak256("septest5.eth");
   bytes32 labelHash = keccak256("alice");
   bytes32 node = keccak256(abi.encodePacked(parentNode, labelHash));
   uint256 tokenId = uint256(node);
   ```

2. **NFT Metadata:**
   - **Contract:** 0xa6edd5caa1f64e3090754988cab95cda73cc9231 (L2Registry)
   - **Token ID:** uint256(node hash)
   - **Owner:** 0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0 (Service Wallet)
   - **Name:** "alice.septest5.eth"
   - **Standard:** ERC-721

3. **View on BaseScan:**
   - Go to: https://sepolia.basescan.org/address/0xa6edd5caa1f64e3090754988cab95cda73cc9231
   - Click "Token" tab
   - Filter by owner: 0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0
   - You'll see all subdomain NFTs owned by the service

### Why Service Wallet and NOT the User?

| Aspect | If User Owned NFT | If Service Owns NFT (Our Model) |
|--------|-------------------|----------------------------------|
| **User can restore after revoke** | ✅ YES (can call setAddr) | ❌ NO (no permission) |
| **Service has full control** | ❌ NO (user controls NFT) | ✅ YES (service owns NFT) |
| **Revoke is permanent** | ❌ NO (user can undo) | ✅ YES (truly permanent) |
| **Custodial model** | ❌ NO (user has rights) | ✅ YES (service controls all) |

### Why Service Wallet and NOT the Contract?

| Aspect | If Contract Owned NFT | If Service Owns NFT (Our Model) |
|--------|----------------------|----------------------------------|
| **Requires ERC721Receiver** | ✅ YES (must implement) | ❌ NO (EOA can receive) |
| **Contract complexity** | Higher (more code) | Lower (simpler) |
| **Security risk** | Higher (bug locks NFTs) | Lower (standard wallet) |
| **Flexibility** | Limited (contract logic) | High (wallet can transfer) |
| **Permission to setAddr()** | Via ownership | Via registrar mapping |

### The Key: Separation of Ownership vs Permission

```
┌─────────────────────────────────────────────────────┐
│  OWNERSHIP (Assets)                                  │
│  ├─ Service Wallet owns NFTs                        │
│  └─ Standard ERC-721 ownership pattern              │
│                                                      │
│  PERMISSION (Functionality)                          │
│  ├─ Contract is approved registrar                  │
│  ├─ Can call setAddr() anytime                      │
│  └─ Independent of NFT ownership                    │
└─────────────────────────────────────────────────────┘
```

This separation is the genius of the V3 design!

---

## 📝 How Registration Works

### Complete Registration Flow

```
STEP 1: User Request
  User: "I want alice.septest5.eth to point to my wallet 0xAlice"
  ↓
STEP 2: API Call
  api.register("alice", "0xAlice")
  ↓
STEP 3: Privy Wallet Signs Transaction
  From: 0x0AE507b2dEE375d126Ed65034ecdf6DC7a4d18FB (Privy wallet)
  To: 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C (Registrar)
  Function: register("alice", 0xAlice)
  ↓
STEP 4: Registrar Contract Execution
  ├─ Check: Is msg.sender authorized? ✅ (Privy is authorized)
  ├─ Check: Is globalKillSwitch active? ❌ (not active)
  ├─ Calculate node = makeNode(baseNode, "alice")
  └─ Track in registeredLabels array
  ↓
STEP 5: Mint NFT to Service Wallet
  registry.createSubnode(
      baseNode,               // keccak256("septest5.eth")
      "alice",                // label
      0x8299caf6...,         // nftOwner (SERVICE WALLET)
      []                      // no extra data
  )
  ↓
  Inside L2Registry:
    ├─ Calculate tokenId = uint256(node)
    ├─ _safeMint(0x8299caf6..., tokenId)
    ├─ names[node] = "alice.septest5.eth"
    ├─ Emit Transfer(0x0, 0x8299caf6..., tokenId)
    └─ Return node
  ↓
STEP 6: Set Base Sepolia Address
  registry.setAddr(
      node,                   // 0x424ac8df...
      84532,                  // Base Sepolia coinType
      bytes(0xAlice)         // User's address
  )
  ↓
  Inside L2Registry:
    ├─ Check permission: registrars[msg.sender]? ✅ TRUE
    ├─ Store: _addresses[node][84532] = bytes(0xAlice)
    ├─ Emit AddressChanged(node, 84532, 0xAlice)
    └─ Success
  ↓
STEP 7: Set ETH Mainnet Address
  registry.setAddr(
      node,                   // 0x424ac8df...
      0xAlice                 // User's address (different signature!)
  )
  ↓
  Inside L2Registry:
    ├─ Check permission: registrars[msg.sender]? ✅ TRUE
    ├─ Convert to coinType 60 internally
    ├─ Store: _addresses[node][60] = bytes(0xAlice)
    ├─ Emit AddrChanged(node, 0xAlice)
    └─ Success
  ↓
STEP 8: Emit Event
  emit NameRegistered("alice", 0xAlice)
  ↓
STEP 9: Result
  ✅ alice.septest5.eth is now registered!
  ✅ NFT owned by: 0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0
  ✅ Resolves to: 0xAlice (on Base Sepolia)
  ✅ Resolves to: 0xAlice (on ETH Mainnet)
```

### What Functions Are Called?

| Function | Contract | Called By | Purpose |
|----------|----------|-----------|---------|
| `register(string, address)` | L2RegistrarCustodialV3 | Privy Wallet | Entry point for registration |
| `createSubnode(bytes32, string, address, bytes[])` | L2Registry | Registrar Contract | Mints NFT to service wallet |
| `setAddr(bytes32, uint256, bytes)` | L2Registry | Registrar Contract | Sets Base Sepolia address |
| `setAddr(bytes32, address)` | L2Registry | Registrar Contract | Sets ETH mainnet address |

### Code Reference

**File:** `src/L2RegistrarCustodialV3.sol`

**Lines 197-232:**
```solidity
function register(string calldata label, address userAddress)
    external
    onlyAuthorized
    whenNotKilled
{
    require(userAddress != address(0), "User address cannot be zero");

    bytes32 node = _labelToNode(label);
    bytes memory addr = abi.encodePacked(userAddress);

    // Track subdomain
    if (!registered[node]) {
        registeredLabels.push(label);
        registered[node] = true;
    }

    // Step 1: Mint NFT to SERVICE WALLET
    registry.createSubnode(
        registry.baseNode(),
        label,
        nftOwner,  // ← 0x8299caf6... (SERVICE WALLET)
        new bytes[](0)
    );

    // Step 2: Set Base Sepolia address (coinType 84532)
    registry.setAddr(node, coinType, addr);

    // Step 3: Set ETH address (coinType 60) - different signature!
    registry.setAddr(node, userAddress);

    emit NameRegistered(label, userAddress);
}
```

---

## ❌ How Revoke Works - Complete Mechanism

### The Big Picture: What Does "Revoke" Mean?

**Revoke** means:
1. ❌ Clearing the address resolution (subdomain no longer points to user's wallet)
2. ✅ NFT remains owned by service (NOT burned)
3. ❌ User CANNOT restore (no permission to call setAddr)
4. ✅ Service CAN restore anytime (by calling register again)

### Complete Revoke Flow

```
STEP 1: Service Decision
  Service decides to revoke alice.septest5.eth
  ↓
STEP 2: API Call
  api.revoke("alice")
  ↓
STEP 3: Privy Wallet Signs Transaction
  From: 0x0AE507b2dEE375d126Ed65034ecdf6DC7a4d18FB (Privy wallet)
  To: 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C (Registrar)
  Function: revoke("alice")
  ↓
STEP 4: Registrar Contract Execution
  ├─ Check: Is msg.sender authorized? ✅ (Privy is authorized)
  ├─ Calculate node = makeNode(baseNode, "alice")
  └─ Get current address for event logging
  ↓
STEP 5: Clear Base Sepolia Address
  registry.setAddr(
      node,                   // 0x424ac8df...
      84532,                  // Base Sepolia coinType
      bytes("")              // Empty bytes = clear address
  )
  ↓
  Inside L2Registry:
    ├─ Check permission: registrars[msg.sender]? ✅ TRUE
    ├─ Store: _addresses[node][84532] = bytes("")
    ├─ Emit AddressChanged(node, 84532, 0x0)
    └─ Success
  ↓
STEP 6: Clear ETH Mainnet Address
  registry.setAddr(
      node,                   // 0x424ac8df...
      address(0)              // Zero address = clear (different signature!)
  )
  ↓
  Inside L2Registry:
    ├─ Check permission: registrars[msg.sender]? ✅ TRUE
    ├─ Convert address(0) to bytes internally
    ├─ Store: _addresses[node][60] = bytes("")
    ├─ Emit AddrChanged(node, 0x0)
    └─ Success
  ↓
STEP 7: Emit Event
  emit NameRevoked("alice", 0xAlice)
  ↓
STEP 8: Result
  ✅ alice.septest5.eth no longer resolves!
  ✅ NFT still owned by: 0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0
  ❌ Resolves to: 0x0000... (empty)
  ❌ User cannot restore (no NFT ownership)
```

### What Functions Are Called for Revoke?

| Function | Contract | Called By | Purpose |
|----------|----------|-----------|---------|
| `revoke(string)` | L2RegistrarCustodialV3 | Privy Wallet | Entry point for revocation |
| `setAddr(bytes32, uint256, bytes)` | L2Registry | Registrar Contract | Clears Base Sepolia address |
| `setAddr(bytes32, address)` | L2Registry | Registrar Contract | Clears ETH mainnet address |

### Code Reference

**File:** `src/L2RegistrarCustodialV3.sol`

**Lines 242-262:**
```solidity
function revoke(string calldata label) external onlyAuthorized {
    bytes32 node = _labelToNode(label);

    // Get current address for event
    bytes memory currentAddr = registry.addr(node, 60);
    address formerAddress = address(0);
    if (currentAddr.length >= 20) {
        assembly {
            formerAddress := mload(add(currentAddr, 20))
        }
    }

    // Clear Base Sepolia address (coinType 84532)
    registry.setAddr(node, coinType, bytes(""));

    // Clear ETH address (coinType 60) - uses different signature!
    registry.setAddr(node, address(0));

    emit NameRevoked(label, formerAddress);
}
```

### The Critical Bug We Fixed

**V1/V2 Problem:**
```solidity
// ❌ WRONG - Used same signature for both
registry.setAddr(node, coinType, bytes(""));
registry.setAddr(node, 60, bytes(""));  // ← This fails!
```

**V3 Solution:**
```solidity
// ✅ CORRECT - Different signatures for different coinTypes
registry.setAddr(node, coinType, bytes(""));      // For Base Sepolia
registry.setAddr(node, address(0));                // For ETH mainnet
```

**Why Different Signatures?**

The L2Registry (Durin) implements two different `setAddr()` functions:

```solidity
interface IL2Resolver {
    // Signature 1: For ETH mainnet (coinType 60) - LEGACY
    function setAddr(bytes32 node, address addr) external;

    // Signature 2: For all other chains - ENSIP-9
    function setAddr(bytes32 node, uint256 coinType, bytes calldata a) external;
}
```

This is because:
- **Historical:** Original ENS only supported ETH (coinType 60)
- **ENSIP-9:** Added multi-chain support via coinType parameter
- **Backwards Compatibility:** Kept legacy `setAddr(bytes32, address)` for ETH

### What Causes ENS to Get Revoked? (The Mechanism)

When you call `registry.setAddr(node, coinType, bytes(""))` or `registry.setAddr(node, address(0))`, here's what happens:

1. **Inside L2Registry Storage:**
   ```solidity
   // Before revoke:
   _addresses[node][84532] = 0x14...Alice  (20 bytes)
   _addresses[node][60] = 0x14...Alice      (20 bytes)

   // After revoke:
   _addresses[node][84532] = 0x (empty bytes)
   _addresses[node][60] = 0x     (empty bytes)
   ```

2. **When Someone Queries the Name:**
   ```solidity
   bytes memory result = registry.addr(node, 60);
   // Before revoke: result = 0x14...Alice
   // After revoke: result = 0x (empty)
   ```

3. **In Wallets/Apps:**
   - Wallet queries: "What's the address for alice.septest5.eth?"
   - Registry returns: `0x` (empty bytes)
   - Wallet converts to address: `0x0000000000000000000000000000000000000000`
   - **Result:** Name doesn't resolve, transaction would fail

### Can User Restore After Revoke?

**NO!** Here's why:

```
User tries to restore:
  ↓
User calls: registry.setAddr(node, 60, bytes(0xAlice))
  ↓
L2Registry permission check:
  ├─ Is user in registrars mapping? ❌ NO
  ├─ Does user own the NFT? ❌ NO (service owns it)
  └─ Is user approved operator? ❌ NO
  ↓
Result: ❌ Transaction REVERTS with "Unauthorized"
```

**Only these entities can call setAddr():**
1. ✅ Approved registrars (our contract)
2. ✅ NFT owner (service wallet)
3. ✅ Approved operators (if service approves someone)

**User is NONE of these!**

---

## 🌐 ENS Resolution & CCIP-Read

### How ENS Resolution Works (Standard Flow)

```
STEP 1: User enters name in wallet
  User types: "alice.septest5.eth" in MetaMask
  ↓
STEP 2: Wallet queries ENS
  MetaMask → ENS Registry on Ethereum Mainnet
  Query: "What's the resolver for septest5.eth?"
  Response: Resolver contract address
  ↓
STEP 3: Wallet queries resolver
  MetaMask → Resolver contract
  Query: "What's the address for alice.septest5.eth?"
  ↓
STEP 4: CCIP-Read Redirect (For L2 Names)
  Resolver → Returns CCIP-Read error with:
    ├─ Gateway URL (e.g., https://ccip-gateway.base.org)
    ├─ L2 chain ID (Base Sepolia: 84532)
    └─ Call data for L2 query
  ↓
STEP 5: Wallet queries L2 via gateway
  MetaMask → Gateway → Base Sepolia L2Registry
  Query: registry.addr(node, 60) on Base Sepolia
  ↓
STEP 6: L2Registry returns address
  L2Registry checks: _addresses[node][60]
  Returns: 0xAlice (or 0x if revoked)
  ↓
STEP 7: Gateway signs response
  Gateway → Signs response with proof
  Returns to MetaMask
  ↓
STEP 8: Wallet displays result
  MetaMask shows: alice.septest5.eth → 0xAlice
  (or "Not found" if revoked)
```

### CCIP-Read Explained (Cross-Chain Interoperability Protocol)

**What is CCIP-Read?**

CCIP-Read (EIP-3668) allows ENS resolvers on Ethereum to fetch data from other chains (like Base) without storing it on expensive Ethereum mainnet.

**The Flow:**

```
┌─────────────┐
│  Ethereum   │  1. User queries: alice.septest5.eth
│  Mainnet    │  ↓
│             │  2. Resolver says: "Data is on Base, ask this gateway"
│  Resolver   │  ↓
└──────┬──────┘  3. Returns OffchainLookup error with:
       │            - Gateway URL
       │            - L2 contract address
       │            - Call data
       ↓
┌─────────────┐
│   Gateway   │  4. Wallet queries gateway
│   Server    │  ↓
│             │  5. Gateway queries Base Sepolia L2Registry
│  (CCIP)     │  ↓
└──────┬──────┘  6. Gets address data
       │         ↓
       │         7. Signs response with proof
       ↓
┌─────────────┐
│ Base Sepolia│  8. L2Registry.addr(node, coinType)
│             │  ↓
│ L2Registry  │  9. Returns address bytes
│             │  ↓
└─────────────┘  10. Data goes back through gateway to wallet
```

**Why CCIP-Read?**

| Without CCIP-Read | With CCIP-Read (Our System) |
|-------------------|------------------------------|
| Store all address data on Ethereum | Store on cheap L2 (Base) |
| Very expensive gas costs | Very cheap gas costs |
| Slow updates | Fast updates |
| Limited scalability | High scalability |

### What Happens When You Revoke (CCIP Perspective)

```
BEFORE REVOKE:
  ↓
User wallet queries via CCIP:
  ├─ Gateway → Base Sepolia
  ├─ Query: registry.addr(node, 60)
  ├─ Result: bytes(0xAlice)
  └─ Wallet shows: alice.septest5.eth → 0xAlice
  ↓
AFTER REVOKE:
  ↓
Service calls: registrar.revoke("alice")
  ├─ Clears: _addresses[node][60] = bytes("")
  └─ Clears: _addresses[node][84532] = bytes("")
  ↓
User wallet queries via CCIP:
  ├─ Gateway → Base Sepolia
  ├─ Query: registry.addr(node, 60)
  ├─ Result: bytes("") (empty)
  └─ Wallet shows: alice.septest5.eth → (not found)
```

**CCIP doesn't "revoke" the name - it just returns empty data after we clear the addresses!**

### Multi-Chain Resolution

The same name can resolve to different addresses on different chains:

```
alice.septest5.eth on Base Sepolia (coinType 84532):
  registry.addr(node, 84532) → 0xAlice_BaseWallet

alice.septest5.eth on Ethereum (coinType 60):
  registry.addr(node, 60) → 0xAlice_ETHWallet

alice.septest5.eth on Optimism (coinType 2147483658):
  registry.addr(node, 2147483658) → 0xAlice_OpWallet
```

**Our contract sets:**
- Base Sepolia (84532)
- ETH Mainnet (60)

**To the same address!**

---

## 📚 Contract Functions Reference

### Registration Functions

#### register(string label, address userAddress)

**Purpose:** Registers a new subdomain

**Access:** `onlyAuthorized` (Privy wallet or deployer)

**Parameters:**
- `label` - Subdomain label (e.g., "alice" for "alice.septest5.eth")
- `userAddress` - Address the subdomain will resolve to

**What It Does:**
1. Validates userAddress is not zero
2. Calculates node hash
3. Tracks in `registeredLabels` array
4. Calls `registry.createSubnode()` → Mints NFT to service wallet
5. Calls `registry.setAddr()` twice (Base + ETH) → Sets addresses
6. Emits `NameRegistered` event

**Example:**
```bash
cast send 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "register(string,address)" \
  "alice" 0xAliceWallet \
  --rpc-url https://sepolia.base.org \
  --private-key $PRIVY_PRIVATE_KEY
```

**Events Emitted:**
- `Transfer(address(0), nftOwner, tokenId)` - From L2Registry
- `AddressChanged(node, 84532, userAddress)` - From L2Registry
- `AddrChanged(node, userAddress)` - From L2Registry
- `NameRegistered(label, userAddress)` - From Registrar

---

#### revoke(string label)

**Purpose:** Revokes a subdomain by clearing all address records

**Access:** `onlyAuthorized` (Privy wallet or deployer)

**Parameters:**
- `label` - Subdomain label to revoke

**What It Does:**
1. Calculates node hash
2. Gets current address (for event)
3. Calls `registry.setAddr(node, coinType, bytes(""))` → Clears Base address
4. Calls `registry.setAddr(node, address(0))` → Clears ETH address
5. Emits `NameRevoked` event

**Example:**
```bash
cast send 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "revoke(string)" \
  "alice" \
  --rpc-url https://sepolia.base.org \
  --private-key $PRIVY_PRIVATE_KEY
```

**Events Emitted:**
- `AddressChanged(node, 84532, address(0))` - From L2Registry
- `AddrChanged(node, address(0))` - From L2Registry
- `NameRevoked(label, formerAddress)` - From Registrar

**Important:** NFT is NOT burned! Service wallet still owns it.

---

#### updateAddress(string label, address newAddress)

**Purpose:** Updates the address a subdomain resolves to

**Access:** `onlyAuthorized`

**Parameters:**
- `label` - Subdomain label
- `newAddress` - New address to set

**What It Does:**
1. Validates newAddress is not zero
2. Gets old address (for event)
3. Calls `registry.setAddr()` twice with newAddress
4. Emits `AddressUpdated` event

**Example:**
```bash
cast send 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "updateAddress(string,address)" \
  "alice" 0xNewWallet \
  --rpc-url https://sepolia.base.org \
  --private-key $PRIVY_PRIVATE_KEY
```

**Events Emitted:**
- `AddressChanged(node, 84532, newAddress)` - From L2Registry
- `AddrChanged(node, newAddress)` - From L2Registry
- `AddressUpdated(label, oldAddress, newAddress)` - From Registrar

---

### Emergency Functions

#### massRevoke(uint256 startIndex, uint256 count)

**Purpose:** Batch revoke multiple subdomains

**Access:** `onlyOwner` (Service wallet only)

**Parameters:**
- `startIndex` - Starting index in `registeredLabels` array
- `count` - Number of subdomains to revoke

**What It Does:**
1. Calculates end index
2. Loops through range
3. For each: clears Base and ETH addresses
4. Emits `MassRevoked` event

**Example:**
```bash
# Revoke first 50 subdomains
cast send 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "massRevoke(uint256,uint256)" \
  0 50 \
  --rpc-url https://sepolia.base.org \
  --private-key $SERVICE_WALLET_KEY
```

**Use Case:** Emergency situation, bulk cleanup, service shutdown

---

#### activateKillSwitch()

**Purpose:** Stops all new registrations

**Access:** `onlyOwner`

**What It Does:**
1. Sets `globalKillSwitch = true`
2. All `register()` calls will revert
3. Existing names continue to work
4. `revoke()` and `updateAddress()` still work

**Example:**
```bash
cast send 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "activateKillSwitch()" \
  --rpc-url https://sepolia.base.org \
  --private-key $SERVICE_WALLET_KEY
```

**Use Case:** Security incident, bug discovery, maintenance

---

#### deactivateKillSwitch()

**Purpose:** Resumes registrations after kill switch

**Access:** `onlyOwner`

**Example:**
```bash
cast send 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "deactivateKillSwitch()" \
  --rpc-url https://sepolia.base.org \
  --private-key $SERVICE_WALLET_KEY
```

---

### Admin Functions

#### authorizeAddress(address _address)

**Purpose:** Authorize an address to call register/revoke/update

**Access:** `onlyOwner`

**Parameters:**
- `_address` - Address to authorize (e.g., Privy wallet)

**Example:**
```bash
cast send 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "authorizeAddress(address)" \
  0x0AE507b2dEE375d126Ed65034ecdf6DC7a4d18FB \
  --rpc-url https://sepolia.base.org \
  --private-key $SERVICE_WALLET_KEY
```

---

#### deauthorizeAddress(address _address)

**Purpose:** Remove authorization from an address

**Access:** `onlyOwner`

**Example:**
```bash
cast send 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "deauthorizeAddress(address)" \
  0x0AE507b2dEE375d126Ed65034ecdf6DC7a4d18FB \
  --rpc-url https://sepolia.base.org \
  --private-key $SERVICE_WALLET_KEY
```

---

### View Functions

#### getResolvedAddress(string label) → address

**Purpose:** Get the address a subdomain resolves to

**Access:** Public (anyone can call)

**Returns:** Address (or 0x0 if revoked/not set)

**Example:**
```bash
cast call 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "getResolvedAddress(string)(address)" \
  "alice" \
  --rpc-url https://sepolia.base.org
```

---

#### available(string label) → bool

**Purpose:** Check if a subdomain is available for registration

**Returns:**
- `true` if available (>= 3 chars and not taken)
- `false` if already registered or too short

**Example:**
```bash
cast call 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "available(string)(bool)" \
  "alice" \
  --rpc-url https://sepolia.base.org
```

---

#### getTotalRegistered() → uint256

**Purpose:** Get total number of registered subdomains

**Example:**
```bash
cast call 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "getTotalRegistered()(uint256)" \
  --rpc-url https://sepolia.base.org
```

---

#### getRegisteredLabels(uint256 start, uint256 count) → string[]

**Purpose:** Get a batch of registered labels

**Parameters:**
- `start` - Starting index
- `count` - Number to return

**Example:**
```bash
# Get first 10 labels
cast call 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C \
  "getRegisteredLabels(uint256,uint256)(string[])" \
  0 10 \
  --rpc-url https://sepolia.base.org
```

---

## 📍 Deployment Addresses

### Test Deployment (Base Sepolia)

| Component | Address | Description |
|-----------|---------|-------------|
| **ENS Name** | septest5.eth | Registered on Sepolia L1 |
| **L2 Registry** | `0xa6edd5caa1f64e3090754988cab95cda73cc9231` | Deployed via durin.dev |
| **L2 Registrar V3** | `0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C` | Our custodial contract |
| **Service Wallet (NFT Owner)** | `0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0` | Owns all NFTs |
| **Privy Admin Wallet** | `0x0AE507b2dEE375d126Ed65034ecdf6DC7a4d18FB` | API operations |

### Network Information

| Network | RPC URL | Chain ID | Explorer |
|---------|---------|----------|----------|
| **Base Sepolia** | https://sepolia.base.org | 84532 | https://sepolia.basescan.org |
| **Base Mainnet** | https://mainnet.base.org | 8453 | https://basescan.org |

### Verification Links

**View L2 Registry NFTs:**
```
https://sepolia.basescan.org/address/0xa6edd5caa1f64e3090754988cab95cda73cc9231#nfts
```

**View Registrar Contract:**
```
https://sepolia.basescan.org/address/0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C
```

**View Service Wallet Holdings:**
```
https://sepolia.basescan.org/address/0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0#tokentxnsErc721
```

---

## 🚀 Production Migration

### Pre-Production Checklist

- [ ] Register production ENS name on Ethereum mainnet
- [ ] Deploy L2 Registry on Base Mainnet via durin.dev
- [ ] Update resolver and set registry (via durin.dev)
- [ ] Deploy L2RegistrarCustodialV3 on Base Mainnet
- [ ] **CRITICAL:** Call `registry.addRegistrar(contractAddress)`
- [ ] Authorize production API wallet(s)
- [ ] Test register/revoke on mainnet with dummy names
- [ ] Update API configuration
- [ ] Monitor for 24-48 hours before full launch

### Production Deployment Script

```bash
cd /Users/chesterking/Desktop/ns-ens-ops/ens-custodial-v3-final

# Set environment
export MAINNET_REGISTRY="0x..." # From durin.dev
export SERVICE_WALLET="0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0"
export PRODUCTION_API_WALLET="0x..." # Your production API wallet

# Deploy
forge create \
  --rpc-url https://mainnet.base.org \
  --mnemonic-path ../production/mnemonic.txt \
  --mnemonic-index 0 \
  --broadcast \
  --verify \
  src/L2RegistrarCustodialV3.sol:L2RegistrarCustodialV3 \
  --constructor-args \
    $MAINNET_REGISTRY \
    $SERVICE_WALLET \
    $SERVICE_WALLET

# Save deployed address
export REGISTRAR_ADDRESS="0x..." # From deployment output

# CRITICAL: Add registrar
cast send $MAINNET_REGISTRY \
  "addRegistrar(address)" \
  $REGISTRAR_ADDRESS \
  --rpc-url https://mainnet.base.org \
  --mnemonic "$(cat ../production/mnemonic.txt)" \
  --mnemonic-index 0

# Authorize production API wallet
cast send $REGISTRAR_ADDRESS \
  "authorizeAddress(address)" \
  $PRODUCTION_API_WALLET \
  --rpc-url https://mainnet.base.org \
  --mnemonic "$(cat ../production/mnemonic.txt)" \
  --mnemonic-index 0
```

### API Integration Example (Python/Web3)

```python
from web3 import Web3
from privy import PrivyClient

# Configuration
BASE_RPC = "https://mainnet.base.org"
REGISTRAR_ADDRESS = "0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C"

# Initialize
w3 = Web3(Web3.HTTPProvider(BASE_RPC))
privy = PrivyClient(app_id="your-app-id", app_secret="your-secret")

# Contract ABI (simplified)
REGISTRAR_ABI = [
    {
        "inputs": [
            {"name": "label", "type": "string"},
            {"name": "userAddress", "type": "address"}
        ],
        "name": "register",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function"
    },
    {
        "inputs": [{"name": "label", "type": "string"}],
        "name": "revoke",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function"
    }
]

contract = w3.eth.contract(address=REGISTRAR_ADDRESS, abi=REGISTRAR_ABI)

# Register subdomain
def register_subdomain(username: str, user_wallet: str):
    """
    Register username.yourdomain.eth → user_wallet

    Args:
        username: Subdomain label (e.g., "alice")
        user_wallet: User's wallet address
    """
    # Get Privy embedded wallet
    privy_wallet = privy.get_app_wallet()

    # Build transaction
    txn = contract.functions.register(username, user_wallet).build_transaction({
        'from': privy_wallet.address,
        'nonce': w3.eth.get_transaction_count(privy_wallet.address),
        'gas': 500000,
        'gasPrice': w3.eth.gas_price
    })

    # Sign with Privy
    signed_txn = privy_wallet.sign_transaction(txn)

    # Send
    tx_hash = w3.eth.send_raw_transaction(signed_txn.rawTransaction)

    # Wait for confirmation
    receipt = w3.eth.wait_for_transaction_receipt(tx_hash)

    return {
        'success': receipt.status == 1,
        'tx_hash': tx_hash.hex(),
        'ens_name': f"{username}.yourdomain.eth"
    }

# Revoke subdomain
def revoke_subdomain(username: str):
    """
    Revoke username.yourdomain.eth

    Args:
        username: Subdomain label to revoke
    """
    privy_wallet = privy.get_app_wallet()

    txn = contract.functions.revoke(username).build_transaction({
        'from': privy_wallet.address,
        'nonce': w3.eth.get_transaction_count(privy_wallet.address),
        'gas': 300000,
        'gasPrice': w3.eth.gas_price
    })

    signed_txn = privy_wallet.sign_transaction(txn)
    tx_hash = w3.eth.send_raw_transaction(signed_txn.rawTransaction)
    receipt = w3.eth.wait_for_transaction_receipt(tx_hash)

    return {
        'success': receipt.status == 1,
        'tx_hash': tx_hash.hex()
    }

# Example usage
result = register_subdomain("alice", "0xAliceWallet123...")
print(f"Registered: {result['ens_name']}")
print(f"TX: {result['tx_hash']}")

# Later, revoke
revoke_result = revoke_subdomain("alice")
print(f"Revoked! TX: {revoke_result['tx_hash']}")
```

---

## 📊 Quick Reference Table

### Function Call Summary

| Operation | Function to Call | Who Can Call | NFT Effect | Address Effect |
|-----------|------------------|--------------|------------|----------------|
| **Register** | `register(label, addr)` | Authorized wallets | Mints to service | Sets address |
| **Revoke** | `revoke(label)` | Authorized wallets | None (keeps NFT) | Clears address |
| **Update** | `updateAddress(label, addr)` | Authorized wallets | None | Updates address |
| **Mass Revoke** | `massRevoke(start, count)` | Owner only | None | Clears addresses |
| **Kill Switch On** | `activateKillSwitch()` | Owner only | N/A | N/A |
| **Kill Switch Off** | `deactivateKillSwitch()` | Owner only | N/A | N/A |
| **Authorize** | `authorizeAddress(addr)` | Owner only | N/A | N/A |
| **Deauthorize** | `deauthorizeAddress(addr)` | Owner only | N/A | N/A |

### Permission Matrix

| Entity | Can Register | Can Revoke | Can Update | Can Own NFT | Can Restore |
|--------|-------------|-----------|------------|-------------|-------------|
| **Service Wallet** | ✅ (if authorized) | ✅ (if authorized) | ✅ (if authorized) | ✅ (owns all) | ✅ (via contract) |
| **Privy Wallet** | ✅ (authorized) | ✅ (authorized) | ✅ (authorized) | ❌ | ❌ |
| **Registrar Contract** | N/A (called by wallets) | N/A | N/A | ❌ | N/A |
| **End User** | ❌ | ❌ | ❌ | ❌ | ❌ |

---

**Last Updated:** 2025-11-14
**Version:** V3 FINAL (Production Ready)
**Status:** ✅ Fully Tested and Operational
**Network:** Base Sepolia (Test) / Base Mainnet (Production)
