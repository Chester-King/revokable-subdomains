#!/bin/bash
set -e

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

echo -e "${GREEN}════════════════════════════════════════════════${NC}"
echo -e "${GREEN}   L2 Registrar Custodial V3 FINAL              ${NC}"
echo -e "${GREEN}   Bug Fixed - Production Ready                 ${NC}"
echo -e "${GREEN}════════════════════════════════════════════════${NC}"
echo ""

# Check if registry address is provided
if [ -z "$1" ]; then
    echo -e "${RED}❌ Error: L2 Registry address required${NC}"
    echo ""
    echo "Usage: ./deploy.sh <L2_REGISTRY_ADDRESS>"
    echo "Example: ./deploy.sh 0xa6edd5caa1f64e3090754988cab95cda73cc9231"
    echo ""
    exit 1
fi

L2_REGISTRY=$1
OWNER=0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0
NFT_OWNER=0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0

echo -e "${CYAN}📋 Configuration:${NC}"
echo "  ├─ L2 Registry:    $L2_REGISTRY"
echo "  ├─ Contract Owner: $OWNER"
echo "  └─ NFT Owner:      $NFT_OWNER"
echo ""
echo -e "${BLUE}🏗️  V3 Architecture:${NC}"
echo "  ✓ Service wallet owns NFTs (clean ERC-721 ownership)"
echo "  ✓ Contract is approved registrar (permanent permission)"
echo "  ✓ Registrar permission enables register & revoke"
echo "  ✓ Bug fix: Correct setAddr() signatures for all chains"
echo ""
echo -e "${CYAN}🔧 Where NFTs Go:${NC}"
echo "  → All subdomain NFTs minted to: $NFT_OWNER"
echo "  → NOT to contract (no ERC721Receiver needed)"
echo "  → Service maintains ultimate control over assets"
echo ""
echo -e "${CYAN}🔐 How Resolution Works:${NC}"
echo "  1. User requests: alice.septest5.eth → 0xAlice"
echo "  2. Contract calls createSubnode() → NFT to service wallet"
echo "  3. Contract calls setAddr() → Works via registrar permission"
echo "  4. Result: alice.septest5.eth resolves to 0xAlice ✅"
echo ""

echo -e "${YELLOW}🔨 Building contract...${NC}"
forge build

if [ $? -ne 0 ]; then
    echo -e "${RED}❌ Build failed!${NC}"
    exit 1
fi

echo ""
echo -e "${YELLOW}🚀 Deploying L2RegistrarCustodialV3...${NC}"
echo ""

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

if [ $? -ne 0 ]; then
    echo -e "${RED}❌ Deployment failed!${NC}"
    exit 1
fi

echo ""
echo -e "${GREEN}✅ Deployment complete!${NC}"
echo ""
echo -e "${YELLOW}════════════════════════════════════════════════${NC}"
echo -e "${YELLOW}   ⚠️  CRITICAL NEXT STEPS (DO NOT SKIP!)      ${NC}"
echo -e "${YELLOW}════════════════════════════════════════════════${NC}"
echo ""
echo -e "${RED}📍 STEP 1: Add contract as approved registrar${NC}"
echo -e "${CYAN}   (This is MANDATORY - without it, nothing works!)${NC}"
echo ""
echo "cast send $L2_REGISTRY \\"
echo "  'addRegistrar(address)' \\"
echo "  <REGISTRAR_ADDRESS> \\"
echo "  --rpc-url https://sepolia.base.org \\"
echo "  --mnemonic \"\$(cat ../production-test/mnemonic.txt)\" \\"
echo "  --mnemonic-index 0"
echo ""
echo -e "${BLUE}📍 STEP 2: Authorize deployer wallet (testing)${NC}"
echo ""
echo "cast send <REGISTRAR_ADDRESS> \\"
echo "  'authorizeAddress(address)' \\"
echo "  0x8299caf68cB76c6A5139dDFB8D229F5A3F560Bf0 \\"
echo "  --rpc-url https://sepolia.base.org \\"
echo "  --mnemonic \"\$(cat ../production-test/mnemonic.txt)\" \\"
echo "  --mnemonic-index 0"
echo ""
echo -e "${BLUE}📍 STEP 3: Authorize Privy wallet (production)${NC}"
echo ""
echo "cast send <REGISTRAR_ADDRESS> \\"
echo "  'authorizeAddress(address)' \\"
echo "  0x0AE507b2dEE375d126Ed65034ecdf6DC7a4d18FB \\"
echo "  --rpc-url https://sepolia.base.org \\"
echo "  --mnemonic \"\$(cat ../production-test/mnemonic.txt)\" \\"
echo "  --mnemonic-index 0"
echo ""
echo -e "${GREEN}🎉 After these steps, both register() and revoke() will work!${NC}"
echo ""
