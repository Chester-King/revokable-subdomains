# L2 ENS Registrar - Evolution

## V3-FINAL: Production Ready! (Current)

**ENS Name:** septest5.eth
**Network:** Base Sepolia
**Registry:** `0xa6edd5caa1f64e3090754988cab95cda73cc9231`
**Registrar:** `0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C`
**Status:** ✅ FULLY OPERATIONAL - Production Ready

### Architecture

```
Hybrid Custodial Flow (FINAL):
├─ Service calls register(label, userAddress)
├─ NFT minted to nftOwner (service wallet 0x8299...)
├─ Contract is APPROVED REGISTRAR in L2Registry
├─ Correct setAddr() signatures for all chains
└─ ✅ PERFECT! All functions work flawlessly
```

### What Changed from V3

**Critical Fix:** Correct `setAddr()` function signatures

**Before (V3 - WRONG):**
```solidity
// Clears Base Sepolia address - CORRECT
registry.setAddr(node, coinType, bytes(""));

// Clears ETH mainnet - WRONG SIGNATURE!
registry.setAddr(node, 60, bytes(""));
```

**After (V3-FINAL - CORRECT):**
```solidity
// Clears Base Sepolia address
registry.setAddr(node, coinType, bytes(""));

// Clears ETH mainnet - CORRECT SIGNATURE!
registry.setAddr(node, address(0));  // Uses legacy signature
```

**Why Different Signatures?**

L2Registry (Durin) implements TWO `setAddr()` functions for backwards compatibility:

1. **Legacy (ETH only):** `setAddr(bytes32 node, address addr)`
   - Original ENS only supported ETH mainnet
   - coinType 60 hardcoded
   - Takes address parameter

2. **ENSIP-9 (Multi-chain):** `setAddr(bytes32 node, uint256 coinType, bytes calldata a)`
   - Added multi-chain support
   - Explicit coinType parameter
   - Takes bytes parameter

**Applied fix to:**
- `register()` - Lines 226, 229
- `revoke()` - Lines 254, 257
- `updateAddress()` - Lines 283, 286
- `massRevoke()` - Lines 311, 314

### Test Results

**All Functions Tested on septest5.eth:**

✅ `register()` - Creates subdomains successfully
✅ `revoke()` - Clears ALL addresses (Base + ETH)
✅ `updateAddress()` - Updates resolution correctly
✅ `massRevoke()` - Batch operations work
✅ `activateKillSwitch()` - Emergency stop works
✅ User CANNOT restore after revoke (confirmed)

**Test Subdomains:**
- testuser.septest5.eth - Registered and revoked ✅
- testuser2.septest5.eth - Registered, updated, revoked ✅
- testuser3.septest5.eth - Registered and revoked ✅

### Deployment Information

- **ENS Name:** septest5.eth
- **L2 Registry:** 0xa6edd5caa1f64e3090754988cab95cda73cc9231
- **L2 Registrar:** 0xbCE3c4d1223D41F8c65b7F68b4A5044B42b8cE5C
- **Service Wallet:** 0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0
- **Privy Wallet:** 0x0AE507b2dEE375d126Ed65034ecdf6DC7a4d18FB
- **Network:** Base Sepolia (Chain ID: 84532)

### Key Characteristics

- **NFT Owner:** Service wallet (complete control over assets)
- **Permission Model:** Hybrid - registrar permission + NFT ownership
- **Works:** ALL functions operational!
- **Production Ready:** ✅ YES

### Complete Documentation

See comprehensive guides:
- **DEPLOYMENT.md** - Step-by-step deployment instructions
- **COMPLETE-SYSTEM-GUIDE.md** - Full system documentation with flows
- **API-REFERENCE.md** - Contract ABI and function reference
- **docs/ARCHITECTURE.md** - Deep dive into architecture and design

---

## Evolution Summary

### Journey from V0 to V3-FINAL

**V0: Durin Basic Example**
- Non-custodial (users own NFTs)
- Simple authorization
- Starting template

**V1: First Custodial Attempt → septest2.eth**
- Goal: Service owns NFTs
- Bug: revoke() fails - contract loses permission after NFT mint
- Lesson: NFT ownership controls setAddr() permission

**V2: Contract Ownership → septest3.eth**
- Goal: Contract owns NFTs to maintain permission
- Bug: register() fails - ERC721InvalidReceiver error
- Lesson: Contracts need IERC721Receiver to receive NFTs
- **BREAKTHROUGH:** Discovered registrar permission system!

**V3: Hybrid Architecture → septest4.eth**
- Goal: Service owns NFTs + Contract is approved registrar
- Success: Both register() and revoke() work!
- Bug: Wrong setAddr() signature for coinType 60
- Lesson: Two different setAddr() functions for compatibility

**V3-FINAL: Production Ready → septest5.eth**
- Goal: Fix signature bug
- Success: All functions work perfectly!
- Result: Production-ready custodial ENS registrar

---

## Technical Insights Learned

### 1. L2Registry Permission Hierarchy
```
Permission check order:
1. Is caller in registrars mapping? → Grant permission
2. Is caller NFT owner? → Grant permission
3. Is caller approved operator? → Grant permission
4. Otherwise → Deny
```

### 2. ERC721 Safety Mechanism
- `_safeMint()` prevents token loss to contracts
- Contracts must implement `onERC721Received()`
- EOAs (externally owned accounts) don't need this

### 3. ENS Multi-Chain Resolution
- ENSIP-11: coinType calculation for different chains
- ENSIP-9: Multi-chain address resolution
- Legacy vs modern `setAddr()` signatures

### 4. Separation of Concerns
- Assets (NFTs) → Service wallet ownership
- Logic (permissions) → Registrar contract
- Perfect hybrid model for custodial services

---

## Comparison Table

| Version | NFT Owner | Registrar? | register() | revoke() | Production Ready |
|---------|-----------|------------|------------|----------|------------------|
| **V0** | User | No | ✅ | N/A | Template only |
| **V1** | Service Wallet | ❌ No | ✅ | ❌ | No |
| **V2** | Contract | ❌ No | ❌ | N/A | No |
| **V3** | Service Wallet | ✅ Yes | ✅ | ⚠️ Partial | Almost |
| **V3-FINAL** | Service Wallet | ✅ Yes | ✅ | ✅ | ✅ **YES** |

---

## For Production Deployment

Ready to deploy to Base Mainnet:

1. Register production ENS name on Ethereum mainnet
2. Deploy L2Registry via durin.dev on Base Mainnet
3. Deploy L2RegistrarCustodialV3 on Base Mainnet
4. **CRITICAL:** Call `registry.addRegistrar(contractAddress)`
5. Authorize production API wallets
6. Test with dummy names
7. Launch!

See **DEPLOYMENT.md** for complete instructions.

---

**Status:** ✅ Production Ready
**Tested:** Fully tested on septest5.eth
**Documentation:** Complete
**Next Step:** Production deployment on Base Mainnet

---

This repository shows the complete evolution of an ENS L2 custodial registrar, documenting every bug discovered, every lesson learned, and the iterative problem-solving process that led to a production-ready solution.
