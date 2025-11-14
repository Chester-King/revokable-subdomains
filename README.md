# L2 ENS Registrar - Evolution

## V3: Hybrid Architecture - Breakthrough! (Current)

**ENS Name:** septest4.eth
**Network:** Base Sepolia
**Registry:** `0x110e977cb6fd472f725b332e6d4eaecbe9aa3b36`
**Status:** ⚠️ MOSTLY WORKS - minor signature bug in revoke()

### Architecture

```
Hybrid Custodial Flow:
├─ Service calls register(label, userAddress)
├─ NFT minted to nftOwner (service wallet 0x8299...)
├─ Contract is APPROVED REGISTRAR in L2Registry
├─ Contract calls setAddr() via registrar permission
└─ ✅ WORKS! Both register() and revoke() functional
```

### The Breakthrough Discovery

**Key Insight:** L2Registry has a permission system independent of NFT ownership!

```solidity
// Inside L2Registry.isAuthorisedForAddress()
function isAuthorisedForAddress(address addr, bytes32 node) internal view returns (bool) {
    // Check 1: Is caller an approved registrar? (CHECKED FIRST!)
    if (registrars[addr]) {
        return true;  // ← Permission granted!
    }

    // Check 2: Is caller NFT owner/operator? (only if Check 1 fails)
    // ...
}
```

**This means:**
- Approved registrars have PERMANENT `setAddr()` permission
- NFT ownership is irrelevant for approved registrars
- Perfect for our use case!

### What Changed from V2

**Critical Change:**
- Brought back `nftOwner` parameter (3 constructor params again)
- NFTs minted to service wallet (like V1)
- **NEW:** Contract added as approved registrar via `registry.addRegistrar(contractAddress)`

**Architecture Benefits:**
- Service wallet owns NFTs (clean ERC-721 ownership)
- No ERC721Receiver needed (NFTs go to EOA, not contract)
- Contract has permanent registrar permission
- Perfect separation: Assets (NFTs) vs Logic (contract permissions)

### Deployment Steps

**CRITICAL STEP added:**
After deploying contract, must call:
```bash
cast send $REGISTRY_ADDRESS \
  "addRegistrar(address)" \
  $REGISTRAR_ADDRESS \
  --rpc-url https://sepolia.base.org \
  --mnemonic "$(cat ../production-test/mnemonic.txt)"
```

This adds contract to `registrars` mapping, granting permanent permission.

### Results

**What Works:**
- ✅ `register()` - Creates subdomains successfully
- ✅ `revoke()` - Clears addresses (mostly)
- ✅ `updateAddress()` - Updates resolution
- ✅ No permission errors!

**Remaining Issue:**
Minor bug in `revoke()` - uses wrong `setAddr()` signature for coinType 60 (ETH mainnet)

### The Signature Bug

**Problem:**
L2Registry has TWO different `setAddr()` functions:

```solidity
// Signature 1: Legacy - for ETH mainnet (coinType 60)
function setAddr(bytes32 node, address addr) external;

// Signature 2: ENSIP-9 - for other chains
function setAddr(bytes32 node, uint256 coinType, bytes calldata a) external;
```

**Current V3 Code (WRONG):**
```solidity
// Line 254 - Clears Base Sepolia - CORRECT
registry.setAddr(node, coinType, bytes(""));

// Line 257 - Clears ETH mainnet - WRONG SIGNATURE!
registry.setAddr(node, 60, bytes(""));  // Should use signature 1, not 2
```

**Should Be:**
```solidity
registry.setAddr(node, address(0));  // Use legacy signature for coinType 60
```

### Deployment Information

- **Registry:** 0x110e977cb6fd472f725b332e6d4eaecbe9aa3b36
- **NFT Owner:** 0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0 (service wallet)
- **Status:** Deployed for testing, signature bug discovered

### Key Characteristics

- **NFT Owner:** Service wallet (nftOwner parameter)
- **Permission Model:** Hybrid - registrar permission + NFT ownership
- **Works:** Both register() and revoke() functional!
- **Issue:** Wrong setAddr() signature for ETH mainnet

---

## Evolution History

### V0: Durin Basic Example
- Non-custodial baseline
- Users own NFTs

### V1: First Custodial Attempt
- NFTs to service wallet
- **Bug:** revoke() fails - permission issue

### V2: Contract Ownership Attempt
- NFTs to contract
- **Bug:** register() fails - ERC721Receiver error

### V3: Hybrid Architecture (Current)
- NFTs to service wallet + Registrar permission
- **Breakthrough:** Both register() and revoke() work!
- **Minor bug:** Wrong setAddr() signature for coinType 60

---

## Next Steps

Fix the signature bug by using correct setAddr() overload:
- For ETH mainnet (coinType 60): `setAddr(node, address)`
- For other chains: `setAddr(node, coinType, bytes)`

This will be V3-FINAL - production ready!
