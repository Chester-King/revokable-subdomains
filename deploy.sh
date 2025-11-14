#!/bin/bash
set -e

echo "Deploying L2RegistrarCustodial..."

forge create \
  --rpc-url https://sepolia.base.org \
  --mnemonic-path ../production-test/mnemonic.txt \
  --mnemonic-index 0 \
  --broadcast \
  src/L2RegistrarCustodial.sol:L2RegistrarCustodial \
  --constructor-args \
    0xaa42515f3b51cb7ba06e88bddda95f0485da4db7 \
    0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0 \
    0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0

echo "Deployment complete!"
