# L2 ENS Registrar - Evolution

## V2: Contract Ownership Attempt (Current)

**ENS Name:** septest3.eth
**Network:** Base Sepolia
**Registry:** `0x6b893d619c4b3f64bde958c957285838d5f86cfb`
**Status:** ❌ BROKEN - register() doesn't work

### Architecture

```
Contract Ownership Flow:
├─ Service calls register(label, userAddress)
├─ NFT minted to address(this) (contract itself)
├─ OpenZeppelin checks: Does contract implement IERC721Receiver?
└─ ❌ FAILS: ERC721InvalidReceiver(0x6017...)
```

### What Changed from V1

**Key Change:**
- Removed `nftOwner` parameter from constructor
- NFTs now minted to `address(this)` (contract itself) instead of external wallet
- Cleaner constructor (2 parameters instead of 3)

**Reasoning:**
"If the contract owns the NFT, then the contract should have permission to call setAddr() on L2Registry. This should fix the V1 permission bug."

### The Bug Discovered

**Problem:** `register()` function fails with `ERC721InvalidReceiver(0x6017...)` error

**Root Cause:**
OpenZeppelin's ERC721 implementation has a safety feature in `_safeMint()`:
- When minting to a contract address, it checks if the contract implements `onERC721Received()`
- This prevents accidental token loss to contracts that can't handle NFTs
- Our registrar contract doesn't implement `IERC721Receiver` interface
- The `_safeMint()` call reverts before the NFT is even minted

**Code Reference:**
```solidity
// Line 212 in register()
registry.createSubnode(
    registry.baseNode(),
    label,
    address(this),  // ← Contract address, triggers ERC721Receiver check
    new bytes[](0)
);
// This fails because we don't implement onERC721Received()
```

**Impact:**
- `register()` FAILS ❌ - cannot create subdomains at all
- Never got to test `revoke()` - couldn't get past registration
- Worse than V1 (at least V1 could register)

**Solution Attempted But Not Pursued:**
Could implement IERC721Receiver:
```solidity
function onERC721Received(
    address,
    address,
    uint256,
    bytes memory
) public pure returns (bytes4) {
    return this.onERC721Received.selector;
}
```

### Deployment Information

- **Registry:** 0x6b893d619c4b3f64bde958c957285838d5f86cfb
- **Status:** Never fully deployed (failed in testing)
- **NFT Owner:** Would be contract (address(this)) if it worked

### Key Characteristics

- **NFT Owner:** Contract itself (address(this))
- **Permission Model:** Contract ownership = contract permission (theory)
- **Problem:** Can't receive NFTs without IERC721Receiver implementation

---

## Evolution History

### V0: Durin Basic Example
- Non-custodial baseline
- Users own NFTs
- Template from Durin framework

### V1: First Custodial Attempt
- NFTs minted to service wallet
- **Bug:** revoke() fails - permission issue after NFT mint

### V2: Contract Ownership Attempt (Current)
- NFTs minted to contract itself
- **Bug:** register() fails - ERC721InvalidReceiver error
- Never deployed to production

---

## Next Steps

After failing with contract ownership, the next version will take a different approach:
- Discovered L2Registry has a `registrars` mapping for approved registrars
- Registrar permission is checked BEFORE NFT ownership
- Hybrid model: Service wallet owns NFTs + Contract is approved registrar
- This gives contract permanent `setAddr()` permission regardless of NFT ownership
