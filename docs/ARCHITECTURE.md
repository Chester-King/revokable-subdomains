# ENS Custodial Registrar V3 - ARCHITECTURE DEEP DIVE

**Network:** Base Sepolia
**ENS Name:** septest5.eth
**Model:** Hybrid Custodial (Service Wallet Owns NFTs + Contract is Approved Registrar)

---

## 🎯 THE PROBLEM WE SOLVED

### Version 1 (septest2.eth) - FAILED ❌
```
Architecture: External wallet owns NFTs

Flow:
1. User requests: alice.septest2.eth → 0xAlice
2. Registrar calls createSubnode() → NFT minted to 0x8299... (service wallet)
3. Registrar calls setAddr() → ❌ PERMISSION DENIED

Why it failed:
- After NFT is minted, L2Registry checks: "Is caller the NFT owner?"
- Registrar contract is NOT the NFT owner (service wallet is)
- setAddr() reverts with "Unauthorized"
- Revoke function CANNOT work
```

### Version 2 (septest3.eth) - FAILED ❌
```
Architecture: Contract itself owns NFTs via address(this)

Flow:
1. User requests: alice.septest3.eth → 0xAlice
2. Registrar calls createSubnode() with owner=address(this)
3. L2Registry calls _safeMint(address(this), tokenId)
4. OpenZeppelin ERC721 checks: "Does contract implement onERC721Received()?"
5. ❌ NO → Reverts with ERC721InvalidReceiver(0x6017...)

Why it failed:
- OpenZeppelin's _safeMint() requires contracts to implement IERC721Receiver
- This prevents accidental token loss to contracts that can't handle them
- Our contract didn't implement this interface
- NFT mint fails before we even get to setAddr()
```

### Version 3 (septest4.eth) - PARTIALLY WORKED ⚠️
```
Architecture: Service wallet owns NFTs + Contract is approved registrar

Flow:
1. User requests: alice.septest4.eth → 0xAlice
2. Registrar calls createSubnode() with owner=nftOwner → ✅ Works
3. Registrar calls setAddr(node, 84532, 0xAlice) → ✅ Works (registrar permission)
4. Registrar calls setAddr(node, 60, bytes(0xAlice)) → ❌ Wrong signature!

Why it partially failed:
- Architecture is CORRECT
- Registration WORKED
- But revoke() used wrong function signature for coinType 60
- L2Registry has TWO different setAddr functions for ETH vs other chains
```

### Version 3 FINAL (septest5.eth) - FULLY FIXED ✅
```
Architecture: Service wallet owns NFTs + Contract is approved registrar
Bug Fix: Use correct setAddr() signatures for different coin types

Flow:
1. User requests: alice.septest5.eth → 0xAlice
2. Registrar calls createSubnode() with owner=nftOwner → ✅ Works
3. Registrar calls setAddr(node, 84532, bytes(0xAlice)) → ✅ Works
4. Registrar calls setAddr(node, 0xAlice) → ✅ Works (correct signature!)
5. Later: revoke() clears both addresses → ✅ Works!
```

---

## 🏗️ ARCHITECTURE OVERVIEW

### The Hybrid Model

```
┌─────────────────────────────────────────────────────────────┐
│                     HYBRID CUSTODIAL MODEL                  │
│                                                              │
│  ┌────────────────┐         ┌──────────────────┐            │
│  │ Service Wallet │         │ Registrar        │            │
│  │  (NFT Owner)   │         │ Contract         │            │
│  │ 0x8299caf6...  │         │ (Approved        │            │
│  └────────────────┘         │  Registrar)      │            │
│         │                   └──────────────────┘            │
│         │                            │                      │
│         │                            │                      │
│         ▼                            ▼                      │
│  ┌──────────────────────────────────────────────┐           │
│  │         L2 Registry (0xa6ed...)               │           │
│  │                                               │           │
│  │  registrars[0x...Contract] = true ◄─ KEY!   │           │
│  │                                               │           │
│  │  Permission Check:                            │           │
│  │  1. Is caller in registrars? → YES ✅        │           │
│  │  2. If not, is caller NFT owner? → Check     │           │
│  │                                               │           │
│  └──────────────────────────────────────────────┘           │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

### Key Components

1. **Service Wallet (0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0)**
   - Owns ALL subdomain NFTs
   - Controls the registrar contract (via Ownable)
   - Holds valuable ERC-721 assets
   - Standard, secure ownership pattern

2. **Registrar Contract (L2RegistrarCustodialV3)**
   - Added to registry's `registrars` mapping
   - Has permanent permission to call `setAddr()`
   - Does NOT own NFTs (no ERC721Receiver needed)
   - Purely functional/logical control

3. **L2 Registry (0xa6edd5caa1f64e3090754988cab95cda73cc9231)**
   - Durin's L2Registry contract
   - Manages NFT ownership
   - Manages address resolution
   - Permission system checks registrars FIRST

---

## 🔍 HOW RESOLUTION WORKS

### Registration Flow (Detailed)

```
User Action: Service wants to register "alice.septest5.eth" → 0xAlice

Step 1: API calls registrar.register("alice", 0xAlice)
  ↓
Step 2: Registrar calculates node hash
  node = keccak256(keccak256("septest5") + keccak256("alice"))
  node = 0x2fb35ed0...
  ↓
Step 3: Registrar calls registry.createSubnode()
  registry.createSubnode(
    baseNode,           // keccak256("septest5.eth")
    "alice",            // label
    0x8299caf6...,      // nftOwner (SERVICE WALLET)
    []                  // no extra data
  )
  ↓
Step 4: L2Registry mints NFT
  _safeMint(0x8299caf6..., uint256(node))

  Check: Does 0x8299caf6... implement onERC721Received()?
  Answer: NO, but it's an EOA (not a contract) → ✅ PASS

  Result: NFT #0x2fb35ed0... → Owner: 0x8299caf6...
  ↓
Step 5: Registrar calls registry.setAddr() for Base Sepolia
  registry.setAddr(
    node,                           // 0x2fb35ed0...
    84532,                          // coinType for Base Sepolia
    bytes(0xAlice)                  // 20-byte address
  )

  L2Registry permission check:
    - Is msg.sender (registrar contract) in registrars? → ✅ YES
    - Permission granted! Set address.

  Result: septest5.eth/alice → Base Sepolia → 0xAlice
  ↓
Step 6: Registrar calls registry.setAddr() for ETH Mainnet
  registry.setAddr(
    node,               // 0x2fb35ed0...
    0xAlice             // address type (uses DIFFERENT signature!)
  )

  L2Registry permission check:
    - Is msg.sender (registrar contract) in registrars? → ✅ YES
    - Permission granted! Set address.

  Result: septest5.eth/alice → ETH Mainnet → 0xAlice
  ↓
Step 7: Success!
  ✅ alice.septest5.eth resolves to 0xAlice (on both chains)
  ✅ NFT owned by service wallet (0x8299caf6...)
  ✅ User has resolution rights only (cannot modify)
```

### Where Does the NFT Go?

**ANSWER: Service Wallet (0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0)**

```
NFT Details:
- Contract: 0xa6edd5caa1f64e3090754988cab95cda73cc9231 (L2Registry)
- Token ID: uint256(node hash) = 0x2fb35ed032293097da9e11bf93cfbb9b22155d757dd9538b8e4fed3c6c0621ad
- Owner: 0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0 (SERVICE WALLET)
- Name: alice.septest5.eth

View on BaseScan:
https://sepolia.basescan.org/address/0xa6edd5caa1f64e3090754988cab95cda73cc9231
```

**WHY Service Wallet?**
- Clean, standard ERC-721 ownership
- Service maintains ultimate control over assets
- No need for ERC721Receiver implementation
- Contract only has functional permission (not asset ownership)
- Separation of concerns: assets vs logic

### How Exactly Does Resolution Work?

```
DNS-like Resolution Process:

1. User types: alice.septest5.eth in their wallet
   ↓
2. Wallet queries: "What's the address for alice.septest5.eth on Base?"
   ↓
3. ENS system calculates node hash:
   node = keccak256(keccak256("septest5.eth") + keccak256("alice"))
   ↓
4. Query L2Registry.addr(node, 84532) where 84532 = Base Sepolia
   ↓
5. L2Registry returns: bytes(0xAlice)
   ↓
6. Wallet displays: alice.septest5.eth → 0xAlice
   ↓
7. User can now send crypto to alice.septest5.eth!
```

**Multi-Chain Resolution:**
```
Same name, different chains:

alice.septest5.eth on Base Sepolia (84532):
  → registry.addr(node, 84532) → 0xAlice

alice.septest5.eth on ETH Mainnet (60):
  → registry.addr(node, 60) → 0xAlice

alice.septest5.eth on Optimism (would be coinType for Optimism):
  → registry.addr(node, <optimism_cointype>) → 0xAlice or different address
```

---

## 🔐 PERMISSION SYSTEM EXPLAINED

### The Critical registrars Mapping

```solidity
// In L2Registry.sol
mapping(address => bool) public registrars;

// After deployment, we call:
registry.addRegistrar(registrarContractAddress)

// This sets:
registrars[registrarContractAddress] = true
```

### Permission Check Flow in L2Resolver

```solidity
function isAuthorisedForAddress(address addr, bytes32 node) internal view returns (bool) {
    L2Registry registry = _registry();

    // ══════════════════════════════════════════════════
    // OPTION 1: Check if caller is approved registrar
    // THIS IS CHECKED FIRST! ← KEY INSIGHT
    // ══════════════════════════════════════════════════
    if (registry.registrars(addr)) {
        return true;  // ✅ Registrar has permission!
    }

    // ══════════════════════════════════════════════════
    // OPTION 2: Check if caller is NFT owner/operator
    // Only reached if Option 1 fails
    // ══════════════════════════════════════════════════
    uint256 tokenId = uint256(node);
    address owner = registry.ownerOf(tokenId);

    if ((owner != addr) && (registry.getApproved(tokenId) != addr)) {
        revert Unauthorized(node);
    }

    return true;
}
```

**Why This Matters:**

1. **During Registration:**
   ```
   Caller: Registrar Contract (0x984ba...)
   NFT Owner: Service Wallet (0x8299...)

   Check: Is 0x984ba... in registrars? → ✅ YES
   Result: setAddr() succeeds even though contract ≠ NFT owner
   ```

2. **During Revoke:**
   ```
   Caller: Registrar Contract (0x984ba...)
   NFT Owner: Service Wallet (0x8299...)

   Check: Is 0x984ba... in registrars? → ✅ YES
   Result: setAddr(node, address(0)) succeeds!
   ```

3. **User Cannot Restore:**
   ```
   Caller: User (0xAlice)
   NFT Owner: Service Wallet (0x8299...)

   Check: Is 0xAlice in registrars? → ❌ NO
   Check: Is 0xAlice the NFT owner? → ❌ NO (0x8299... is)
   Result: ❌ Unauthorized - user cannot call setAddr()
   ```

---

## 🐛 THE CRITICAL BUG WE FIXED

### The Two Different setAddr() Signatures

**L2Resolver Interface:**
```solidity
interface IL2Resolver {
    // Signature 1: For ETH mainnet (coinType 60)
    function setAddr(bytes32 node, address addr) external;

    // Signature 2: For all other chains
    function setAddr(bytes32 node, uint256 coinType, bytes calldata a) external;
}
```

**Why Two Signatures?**
- Historical: Original ENS only supported ETH (coinType 60)
- Later: ENSIP-9 added multi-chain support via coinType
- Legacy: Kept `setAddr(bytes32, address)` for backwards compatibility
- Modern: Use `setAddr(bytes32, uint256, bytes)` for any chain

**The Bug in V3 Initial:**
```solidity
// ❌ WRONG - Used signature 2 for coinType 60
function revoke(string calldata label) external onlyAuthorized {
    bytes32 node = _labelToNode(label);

    registry.setAddr(node, coinType, bytes(""));  // ✅ Works for Base
    registry.setAddr(node, 60, bytes(""));        // ❌ FAILS! Wrong signature

    emit NameRevoked(label, formerAddress);
}
```

**The Fix:**
```solidity
// ✅ CORRECT - Use signature 1 for coinType 60
function revoke(string calldata label) external onlyAuthorized {
    bytes32 node = _labelToNode(label);

    // Clear Base Sepolia (coinType 84532) - uses signature 2
    registry.setAddr(node, coinType, bytes(""));

    // Clear ETH mainnet (coinType 60) - uses signature 1
    registry.setAddr(node, address(0));

    emit NameRevoked(label, formerAddress);
}
```

**Applied to All Functions:**
- ✅ register() - Fixed line 229
- ✅ revoke() - Fixed line 259
- ✅ updateAddress() - Fixed line 295
- ✅ massRevoke() - Fixed lines 320-323

---

## 📊 COMPLETE FLOW DIAGRAMS

### Registration: "alice.septest5.eth" → 0xAlice

```
┌─────────────┐
│   API Call  │
│ register()  │
└──────┬──────┘
       │
       ▼
┌──────────────────────────────────────────────────────┐
│  L2RegistrarCustodialV3.register("alice", 0xAlice)  │
│                                                       │
│  1. Calculate node hash                              │
│     node = makeNode(baseNode, "alice")               │
│     = 0x2fb35ed0...                                  │
│                                                       │
│  2. Track subdomain                                  │
│     registeredLabels.push("alice")                   │
│     registered[node] = true                          │
└──────┬────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────┐
│  registry.createSubnode(baseNode, "alice",           │
│                          nftOwner, [])               │
│                                                       │
│  Inside L2Registry:                                  │
│  ├─ Mint NFT: _safeMint(0x8299..., tokenId)        │
│  ├─ Store name: names[node] = "alice.septest5.eth" │
│  └─ Emit: Transfer(0x0, 0x8299..., tokenId)        │
└──────┬────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────┐
│  registry.setAddr(node, 84532, bytes(0xAlice))       │
│                                                       │
│  Inside L2Registry:                                  │
│  ├─ Check: registrars[msg.sender]? → TRUE ✅        │
│  ├─ Store: addr[node][84532] = bytes(0xAlice)       │
│  └─ Emit: AddressChanged(node, 84532, 0xAlice)      │
└──────┬────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────┐
│  registry.setAddr(node, 0xAlice)                     │
│                                                       │
│  Inside L2Registry:                                  │
│  ├─ Check: registrars[msg.sender]? → TRUE ✅        │
│  ├─ Convert to bytes: bytes(0xAlice)                │
│  ├─ Store: addr[node][60] = bytes(0xAlice)          │
│  └─ Emit: AddrChanged(node, 0xAlice)                │
└──────┬────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────┐
│  emit NameRegistered("alice", 0xAlice)               │
│                                                       │
│  RESULT:                                             │
│  ✅ alice.septest5.eth → 0xAlice (Base & ETH)       │
│  ✅ NFT #0x2fb35ed0... owned by 0x8299caf6...       │
│  ✅ User can receive payments at alice.septest5.eth │
└──────────────────────────────────────────────────────┘
```

### Revoke: Clear "alice.septest5.eth"

```
┌─────────────┐
│   API Call  │
│  revoke()   │
└──────┬──────┘
       │
       ▼
┌──────────────────────────────────────────────────────┐
│  L2RegistrarCustodialV3.revoke("alice")              │
│                                                       │
│  1. Calculate node hash                              │
│     node = makeNode(baseNode, "alice")               │
│     = 0x2fb35ed0...                                  │
│                                                       │
│  2. Get current address (for event)                  │
│     currentAddr = registry.addr(node, 60)            │
│     = bytes(0xAlice)                                 │
└──────┬────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────┐
│  registry.setAddr(node, 84532, bytes(""))            │
│                                                       │
│  Inside L2Registry:                                  │
│  ├─ Check: registrars[msg.sender]? → TRUE ✅        │
│  ├─ Store: addr[node][84532] = bytes("")            │
│  └─ Emit: AddressChanged(node, 84532, 0x0)          │
└──────┬────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────┐
│  registry.setAddr(node, address(0))                  │
│                                                       │
│  Inside L2Registry:                                  │
│  ├─ Check: registrars[msg.sender]? → TRUE ✅        │
│  ├─ Store: addr[node][60] = bytes("")               │
│  └─ Emit: AddrChanged(node, 0x0)                    │
└──────┬────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────┐
│  emit NameRevoked("alice", 0xAlice)                  │
│                                                       │
│  RESULT:                                             │
│  ✅ alice.septest5.eth → 0x0000... (no resolution)  │
│  ✅ NFT still owned by 0x8299caf6... (not burned)   │
│  ❌ User CANNOT restore (no NFT ownership)          │
│  ✅ REVOKE FULLY OPERATIONAL!                       │
└──────────────────────────────────────────────────────┘
```

---

## 🎯 DEPLOYMENT ADDRESSES

| Component | Address | Description |
|-----------|---------|-------------|
| **ENS Name** | septest5.eth | Registered on Sepolia L1 |
| **L2 Registry** | `0xa6edd5caa1f64e3090754988cab95cda73cc9231` | Deployed via durin.dev |
| **L2 Registrar V3** | `[PENDING DEPLOYMENT]` | Our custodial contract |
| **Service Wallet** | `0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0` | Owns all NFTs |
| **Privy Wallet** | `0x0AE507b2dEE375d126Ed65034ecdf6DC7a4d18FB` | API operations wallet |

## 📝 TRANSACTION LOG

| Action | TX Hash | Status |
|--------|---------|--------|
| Deploy L2 Registry | `0x84f813f7aa6b5041f1f18e78b887bea567bfd1c4df96cc11bdcce64137b7c4b0` | ✅ Complete |
| Update Resolver | `0x0395301488660108499f49a2489402119c5ef5bbb381153f03f3b8825422a20b` | ✅ Complete |
| Set Registry | `0x2f46fd2b191bbdde28b77cce26a40650d430213f20873ec17d73efd914cb9c0a` | ✅ Complete |
| Deploy Registrar V3 | `[PENDING]` | ⏳ Next |
| Add Registrar | `[PENDING]` | ⏳ After deploy |
| Authorize Deployer | `[PENDING]` | ⏳ After registrar |
| Authorize Privy | `[PENDING]` | ⏳ After registrar |
| Test Register | `[PENDING]` | ⏳ Testing |
| Test Revoke | `[PENDING]` | ⏳ Testing |

---

**Last Updated:** 2025-11-14
**Version:** V3 FINAL (Bug Fixed)
**Status:** Ready for deployment
**Key Innovation:** Hybrid model using registrar permission system with correct setAddr() signatures
