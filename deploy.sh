#!/bin/bash
set -e

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}L2 Registrar Custodial V3 Deployment${NC}"
echo -e "${GREEN}    (Final Fixed Version)${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""

# Check if registry address is provided
if [ -z "$1" ]; then
    echo -e "${RED}Error: L2 Registry address required${NC}"
    echo ""
    echo "Usage: ./deploy.sh <L2_REGISTRY_ADDRESS>"
    echo "Example: ./deploy.sh 0xaa42515f3b51cb7ba06e88bddda95f0485da4db7"
    echo ""
    exit 1
fi

L2_REGISTRY=$1
OWNER=0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0
NFT_OWNER=0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0

echo -e "${YELLOW}Configuration:${NC}"
echo "  L2 Registry: $L2_REGISTRY"
echo "  Owner (Ownable): $OWNER"
echo "  NFT Owner (Service): $NFT_OWNER"
echo ""
echo -e "${BLUE}V3 Architecture:${NC}"
echo "  ✓ Service wallet owns NFTs"
echo "  ✓ Contract is approved registrar"
echo "  ✓ Registrar permission enables revoke"
echo ""

echo -e "${YELLOW}Building contract...${NC}"
forge build

echo ""
echo -e "${YELLOW}Deploying L2RegistrarCustodialV3...${NC}"

forge create \
  --rpc-url https://sepolia.base.org \
  --mnemonic-path ../production-test/mnemonic.txt \
  --mnemonic-index 0 \
  --broadcast \
  src/L2RegistrarCustodialV3.sol:L2RegistrarCustodialV3 \
  --constructor-args \
    $L2_REGISTRY \
    $OWNER \
    $NFT_OWNER

echo ""
echo -e "${GREEN}✅ Deployment complete!${NC}"
echo ""
echo -e "${YELLOW}========================================${NC}"
echo -e "${YELLOW}CRITICAL NEXT STEPS (DO NOT SKIP!)${NC}"
echo -e "${YELLOW}========================================${NC}"
echo ""
echo -e "${RED}⚠️  STEP 1: Add contract as approved registrar${NC}"
echo -e "${BLUE}This step is REQUIRED for the contract to work!${NC}"
echo ""
echo "cast send $L2_REGISTRY \\"
echo "  'addRegistrar(address)' \\"
echo "  <REGISTRAR_ADDRESS> \\"
echo "  --rpc-url https://sepolia.base.org \\"
echo "  --mnemonic \"\$(cat ../production-test/mnemonic.txt)\" \\"
echo "  --mnemonic-index 0"
echo ""
echo -e "${YELLOW}STEP 2: Authorize deployer wallet (for testing)${NC}"
echo ""
echo "cast send <REGISTRAR_ADDRESS> \\"
echo "  'authorizeAddress(address)' \\"
echo "  0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0 \\"
echo "  --rpc-url https://sepolia.base.org \\"
echo "  --mnemonic \"\$(cat ../production-test/mnemonic.txt)\" \\"
echo "  --mnemonic-index 0"
echo ""
echo -e "${YELLOW}STEP 3: Authorize Privy wallet (for production)${NC}"
echo ""
echo "cast send <REGISTRAR_ADDRESS> \\"
echo "  'authorizeAddress(address)' \\"
echo "  0x0AE507b2dEE375d126Ed65034ecdf6DC7a4d18FB \\"
echo "  --rpc-url https://sepolia.base.org \\"
echo "  --mnemonic \"\$(cat ../production-test/mnemonic.txt)\" \\"
echo "  --mnemonic-index 0"
echo ""
echo -e "${GREEN}After completing these steps, both register() and revoke() will work!${NC}"
