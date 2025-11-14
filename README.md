# L2 ENS Registrar - Evolution

## V1: First Custodial Attempt (Current)

**ENS Name:** septest2.eth
**Network:** Base Sepolia
**Registry:** `0xaa42515f3b51cb7ba06e88bddda95f0485da4db7`
**Registrar:** `0xC44573F65192AEB53095E29dE971c0B89217e152`
**Status:** ❌ BROKEN - revoke() doesn't work

### Architecture

```
Custodial Registration Flow:
├─ Service calls register(label, userAddress)
├─ NFT minted to nftOwner (service wallet 0x8299...)
├─ Address resolution set to userAddress
└─ Problem: Contract loses setAddr() permission after NFT mint
```

### What Changed from V0

**New Features:**
- Added `nftOwner` parameter - service wallet that owns all NFTs
- NFTs now minted to service wallet instead of user
- Added kill switch (`globalKillSwitch`) for emergency stop
- Added mass operations (`massRevoke()`)
- Added tracking arrays (`registeredLabels[]`, `registered` mapping)
- Comprehensive events for all operations

**Architecture Goal:**
- Service owns subdomain NFTs
- Users get resolution rights only
- Service can revoke permanently

### The Bug Discovered

**Problem:** `revoke()` function fails with "Unauthorized" error

**Root Cause:**
After `createSubnode()` mints the NFT to `nftOwner`, the L2Registry's permission system changes:
- BEFORE mint: Contract can call `setAddr()` (initial permission)
- AFTER mint: Only NFT owner can call `setAddr()`
- Contract LOST permission to call `setAddr()`

**Impact:**
- `register()` works ✅
- `revoke()` FAILS ❌ - cannot clear addresses
- Requires manual transactions from service wallet to revoke

**Workaround:**
Service wallet must directly call:
```solidity
registry.setAddr(node, coinType, bytes(""));  // Clear address
```

### Deployment Information

- **Registry:** 0xaa42515f3b51cb7ba06e88bddda95f0485da4db7
- **Registrar:** 0xC44573F65192AEB53095E29dE971c0B89217e152
- **NFT Owner:** 0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0 (service wallet)

### Key Characteristics

- **NFT Owner:** Service wallet (nftOwner parameter)
- **Permission Model:** Standard ERC721 ownership
- **Problem:** Contract can't revoke after NFT mint

---

## Evolution History

### V0: Durin Basic Example
- Non-custodial baseline
- Users own NFTs
- Template from Durin framework

### V1: First Custodial Attempt (Current)
- NFTs minted to service wallet
- Added emergency features (kill switch, mass revoke)
- **Bug:** revoke() fails - permission issue

---

## Next Steps

The next version will attempt to fix the permission bug by having the contract own the NFTs instead of an external wallet, hoping this will maintain permission to call `setAddr()`.
