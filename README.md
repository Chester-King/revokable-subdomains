# L2 ENS Registrar - Evolution

## V0: Durin Basic Example (Current)

**Source:** Durin Framework Template
**Status:** Non-custodial baseline

### Architecture

```
User Registration Flow:
├─ User calls register(label, userAddress)
├─ NFT minted to USER address
├─ User owns the subdomain
└─ User has full control
```

### Key Features

- Simple authorization model (`onlyAuthorized` modifier)
- Users own their NFT subdomains
- Basic availability checking (minimum 3 characters)
- Multi-chain address resolution (ENSIP-11)

### Characteristics

- **NFT Owner:** User (the person requesting the subdomain)
- **Permission Model:** Standard ownership - whoever owns NFT controls it
- **Use Case:** Decentralized naming (like traditional ENS)

### Why This Doesn't Work for Custodial Model

In a custodial service (like Twitter handles), the SERVICE should:
- Own all subdomains
- Be able to revoke at any time
- Prevent users from modifying or restoring after revocation

This basic model gives users full control, which is incompatible with a custodial service.

---

## Next Steps

The evolution of this code will show attempts to create a truly custodial model where:
- Service owns all subdomain NFTs
- Service can revoke permanently
- Users get resolution rights only (address pointing)
- Users cannot restore after revocation

See future commits for how this problem was solved through iterative development.
