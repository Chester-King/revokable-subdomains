#!/bin/bash
set -e

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}L2 Registrar Custodial V2 Deployment${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""

# Check if registry address is provided
if [ -z "$1" ]; then
    echo -e "${RED}Error: L2 Registry address required${NC}"
    echo "Usage: ./deploy.sh <L2_REGISTRY_ADDRESS>"
    echo "Example: ./deploy.sh 0xaa42515f3b51cb7ba06e88bddda95f0485da4db7"
    exit 1
fi

L2_REGISTRY=$1
OWNER=0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0

echo -e "${YELLOW}Configuration:${NC}"
echo "  L2 Registry: $L2_REGISTRY"
echo "  Owner: $OWNER"
echo ""

echo -e "${YELLOW}Building contract...${NC}"
forge build

echo ""
echo -e "${YELLOW}Deploying L2RegistrarCustodialV2...${NC}"

forge create \
  --rpc-url https://sepolia.base.org \
  --mnemonic-path ../production-test/mnemonic.txt \
  --mnemonic-index 0 \
  --broadcast \
  src/L2RegistrarCustodialV2.sol:L2RegistrarCustodialV2 \
  --constructor-args \
    $L2_REGISTRY \
    $OWNER

echo ""
echo -e "${GREEN}✅ Deployment complete!${NC}"
echo ""
echo -e "${YELLOW}Next steps:${NC}"
echo "1. Copy the deployed address above"
echo "2. Connect registrar to registry:"
echo "   cast send $L2_REGISTRY 'addRegistrar(address)' <REGISTRAR_ADDRESS> --rpc-url https://sepolia.base.org --mnemonic \"\$(cat ../production-test/mnemonic.txt)\" --mnemonic-index 0"
echo ""
echo "3. Authorize Privy wallet:"
echo "   cast send <REGISTRAR_ADDRESS> 'authorizeAddress(address)' 0x0AE507b2dEE375d126Ed65034ecdf6DC7a4d18FB --rpc-url https://sepolia.base.org --mnemonic \"\$(cat ../production-test/mnemonic.txt)\" --mnemonic-index 0"
