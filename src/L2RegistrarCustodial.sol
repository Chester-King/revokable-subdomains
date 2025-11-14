// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {StringUtils} from "@ensdomains/ens-contracts/utils/StringUtils.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IL2Registry} from "./interfaces/IL2Registry.sol";

/**
 * @title L2RegistrarCustodial - ENS Subdomain Registrar (Custodial Model)
 * @notice Service-owned ENS subdomains where users only get resolution rights
 * @dev Service owns all NFTs, users only get their address set as resolver record
 *
 * KEY DIFFERENCE FROM V1:
 * - NFTs minted to nftOwner (service), NOT to users
 * - Users cannot update/transfer/restore subdomains
 * - Only authorized addresses (service) can modify records
 * - Revoke is truly permanent (user has no way to restore)
 *
 * USE CASE: Credentials/identity service where usernames are service-managed,
 * similar to Twitter handles (service owns them, users just use them)
 *
 * DEPLOYMENT: Base Sepolia
 * ENS NAME: septest2.eth
 * REGISTRY: 0xaa42515f3b51cb7ba06e88bddda95f0485da4db7
 */
contract L2RegistrarCustodial is Ownable {
    using StringUtils for string;

    /*//////////////////////////////////////////////////////////////
                                 EVENTS
    //////////////////////////////////////////////////////////////*/

    /// @notice Emitted when a subdomain is registered
    /// @param label The subdomain label (e.g., "alice")
    /// @param userAddress The address that the subdomain resolves to
    /// @param nftOwner The address that owns the NFT (always service)
    event NameRegistered(string indexed label, address indexed userAddress, address indexed nftOwner);

    /// @notice Emitted when a subdomain is revoked
    event NameRevoked(string indexed label, address indexed formerAddress);

    /// @notice Emitted when a subdomain's address is updated
    event AddressUpdated(string indexed label, address indexed oldAddress, address indexed newAddress);

    /// @notice Emitted when an address is authorized to register subdomains
    event AddressAuthorized(address indexed authorizedAddress);

    /// @notice Emitted when an address is deauthorized
    event AddressDeauthorized(address indexed deauthorizedAddress);

    /// @notice Emitted when mass revoke is performed
    event MassRevoked(uint256 startIndex, uint256 count);

    /// @notice Emitted when global kill switch is activated
    event KillSwitchActivated(uint256 timestamp);

    /// @notice Emitted when global kill switch is deactivated
    event KillSwitchDeactivated(uint256 timestamp);

    /*//////////////////////////////////////////////////////////////
                            STATE VARIABLES
    //////////////////////////////////////////////////////////////*/

    /// @notice Reference to the L2Registry contract
    IL2Registry public immutable registry;

    /// @notice The address that owns all NFTs (service wallet)
    address public immutable nftOwner;

    /// @notice The chainId for the current chain
    uint256 public chainId;

    /// @notice The coinType for the current chain per ENSIP-11
    uint256 public immutable coinType;

    /// @notice Mapping of authorized addresses that can register subdomains
    mapping(address => bool) public authorizedAddresses;

    /// @notice Array of all registered subdomain labels (for mass operations)
    string[] public registeredLabels;

    /// @notice Mapping to track if a label has been registered
    mapping(bytes32 => bool) public registered;

    /// @notice Emergency kill switch to stop all new registrations
    bool public globalKillSwitch;

    /*//////////////////////////////////////////////////////////////
                               MODIFIERS
    //////////////////////////////////////////////////////////////*/

    /// @notice Restricts function to only authorized addresses
    modifier onlyAuthorized() {
        require(authorizedAddresses[msg.sender], "Address not authorized");
        _;
    }

    /// @notice Prevents action when kill switch is active
    modifier whenNotKilled() {
        require(!globalKillSwitch, "Global kill switch activated");
        _;
    }

    /*//////////////////////////////////////////////////////////////
                              CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Initializes the custodial registrar
     * @param _registry Address of the L2Registry contract
     * @param _initialOwner Initial owner (can be deployer or multisig)
     * @param _nftOwner Address that will own all NFTs (service wallet)
     */
    constructor(
        address _registry,
        address _initialOwner,
        address _nftOwner
    ) Ownable(_initialOwner) {
        require(_nftOwner != address(0), "NFT owner cannot be zero address");

        // Save the chainId
        assembly {
            sstore(chainId.slot, chainid())
        }

        // Calculate coinType per ENSIP-11: (0x80000000 | chainId)
        coinType = (0x80000000 | chainId) >> 0;

        // Save registry and NFT owner addresses
        registry = IL2Registry(_registry);
        nftOwner = _nftOwner;
    }

    /*//////////////////////////////////////////////////////////////
                         OWNER FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Authorizes an address to register subdomains
     * @param _address The address to authorize
     */
    function authorizeAddress(address _address) external onlyOwner {
        require(_address != address(0), "Cannot authorize zero address");
        require(!authorizedAddresses[_address], "Address already authorized");
        authorizedAddresses[_address] = true;
        emit AddressAuthorized(_address);
    }

    /**
     * @notice Deauthorizes an address from registering subdomains
     * @param _address The address to deauthorize
     */
    function deauthorizeAddress(address _address) external onlyOwner {
        require(authorizedAddresses[_address], "Address not authorized");
        authorizedAddresses[_address] = false;
        emit AddressDeauthorized(_address);
    }

    /**
     * @notice Activate global kill switch (stops all new registrations)
     * @dev Use in emergency situations (bug, security issue, etc.)
     */
    function activateKillSwitch() external onlyOwner {
        globalKillSwitch = true;
        emit KillSwitchActivated(block.timestamp);
    }

    /**
     * @notice Deactivate global kill switch (resume registrations)
     */
    function deactivateKillSwitch() external onlyOwner {
        globalKillSwitch = false;
        emit KillSwitchDeactivated(block.timestamp);
    }

    /*//////////////////////////////////////////////////////////////
                      AUTHORIZED USER FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Registers a new subdomain (CUSTODIAL MODEL)
     * @param label The subdomain label (e.g. "alice" for "alice.septest2.eth")
     * @param userAddress The address that the subdomain will resolve to (user's wallet)
     *
     * @dev KEY: NFT is minted to nftOwner (service), NOT to userAddress
     *      User only gets their address set as the resolver record
     *      User has NO control over the subdomain, cannot update/transfer/restore
     */
    function register(string calldata label, address userAddress)
        external
        onlyAuthorized
        whenNotKilled
    {
        require(userAddress != address(0), "User address cannot be zero");

        bytes32 node = _labelToNode(label);
        bytes memory addr = abi.encodePacked(userAddress);

        // Track this subdomain if not already registered
        if (!registered[node]) {
            registeredLabels.push(label);
            registered[node] = true;
        }

        // Set address for current chain (Base Sepolia)
        registry.setAddr(node, coinType, addr);

        // Set address for ETH mainnet (coinType 60)
        registry.setAddr(node, 60, addr);

        // Register subdomain in L2 registry - NFT goes to SERVICE, not user!
        registry.createSubnode(
            registry.baseNode(),
            label,
            nftOwner,  // ← SERVICE owns NFT, NOT user!
            new bytes[](0)
        );

        emit NameRegistered(label, userAddress, nftOwner);
    }

    /**
     * @notice Revokes a subdomain by clearing all address records
     * @param label The subdomain label to revoke
     *
     * @dev This is PERMANENT - user cannot restore because they don't own the NFT
     *      Only service (nftOwner) or authorized addresses can restore
     */
    function revoke(string calldata label) external onlyAuthorized {
        bytes32 node = _labelToNode(label);

        // Get current address before clearing (for event)
        bytes memory currentAddr = registry.addr(node, 60);
        address formerAddress = address(0);
        if (currentAddr.length >= 20) {
            assembly {
                formerAddress := mload(add(currentAddr, 20))
            }
        }

        // Clear all address records
        registry.setAddr(node, coinType, bytes(""));
        registry.setAddr(node, 60, bytes(""));

        emit NameRevoked(label, formerAddress);
    }

    /**
     * @notice Updates the address a subdomain resolves to
     * @param label The subdomain label
     * @param newAddress The new address to set
     *
     * @dev Useful for fixing mistakes or updating when user changes wallet
     */
    function updateAddress(string calldata label, address newAddress)
        external
        onlyAuthorized
    {
        require(newAddress != address(0), "New address cannot be zero");

        bytes32 node = _labelToNode(label);

        // Get old address for event
        bytes memory oldAddrBytes = registry.addr(node, 60);
        address oldAddress = address(0);
        if (oldAddrBytes.length >= 20) {
            assembly {
                oldAddress := mload(add(oldAddrBytes, 20))
            }
        }

        bytes memory addr = abi.encodePacked(newAddress);

        // Update addresses
        registry.setAddr(node, coinType, addr);
        registry.setAddr(node, 60, addr);

        emit AddressUpdated(label, oldAddress, newAddress);
    }

    /**
     * @notice Mass revoke subdomains (for emergency situations)
     * @param startIndex Starting index in registeredLabels array
     * @param count Number of subdomains to revoke
     *
     * @dev Processes in batches to avoid gas limit issues
     *      Example: massRevoke(0, 50) revokes first 50 subdomains
     */
    function massRevoke(uint256 startIndex, uint256 count) external onlyOwner {
        uint256 end = startIndex + count;
        if (end > registeredLabels.length) {
            end = registeredLabels.length;
        }

        for (uint256 i = startIndex; i < end; i++) {
            string memory label = registeredLabels[i];
            bytes32 node = registry.makeNode(registry.baseNode(), label);

            // Clear address records
            registry.setAddr(node, coinType, bytes(""));
            registry.setAddr(node, 60, bytes(""));
        }

        emit MassRevoked(startIndex, end - startIndex);
    }

    /*//////////////////////////////////////////////////////////////
                         PUBLIC VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Checks if a subdomain is available
     * @param label The label to check
     * @return True if available (>= 3 chars and not taken)
     */
    function available(string calldata label) external view returns (bool) {
        bytes32 node = _labelToNode(label);
        uint256 tokenId = uint256(node);

        try registry.ownerOf(tokenId) {
            return false; // Already registered
        } catch {
            return label.strlen() >= 3; // Available if >= 3 chars
        }
    }

    /**
     * @notice Get total number of registered subdomains
     */
    function getTotalRegistered() external view returns (uint256) {
        return registeredLabels.length;
    }

    /**
     * @notice Get batch of registered labels
     * @param startIndex Starting index
     * @param count Number of labels to return
     */
    function getRegisteredLabels(uint256 startIndex, uint256 count)
        external
        view
        returns (string[] memory)
    {
        uint256 end = startIndex + count;
        if (end > registeredLabels.length) {
            end = registeredLabels.length;
        }

        uint256 resultCount = end - startIndex;
        string[] memory result = new string[](resultCount);

        for (uint256 i = 0; i < resultCount; i++) {
            result[i] = registeredLabels[startIndex + i];
        }

        return result;
    }

    /**
     * @notice Get the address a subdomain resolves to
     * @param label The subdomain label
     * @return The address the subdomain resolves to (or zero if not set)
     */
    function getResolvedAddress(string calldata label) external view returns (address) {
        bytes32 node = _labelToNode(label);
        bytes memory addrBytes = registry.addr(node, 60);

        if (addrBytes.length < 20) {
            return address(0);
        }

        address resolvedAddr;
        assembly {
            resolvedAddr := mload(add(addrBytes, 20))
        }
        return resolvedAddr;
    }

    /*//////////////////////////////////////////////////////////////
                        INTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function _labelToNode(string calldata label) private view returns (bytes32) {
        return registry.makeNode(registry.baseNode(), label);
    }
}
