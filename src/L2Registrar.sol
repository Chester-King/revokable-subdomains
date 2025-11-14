// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {StringUtils} from "@ensdomains/ens-contracts/utils/StringUtils.sol";

import {IL2Registry} from "./interfaces/IL2Registry.sol";

/// @dev This is an example registrar contract that is mean to be modified.
contract L2Registrar {
    using StringUtils for string;

    /// @notice Emitted when a new name is registered
    /// @param label The registered label (e.g. "name" in "name.eth")
    /// @param owner The owner of the newly registered name
    event NameRegistered(string indexed label, address indexed owner);

    /// @notice Emitted when an address is authorized to register names
    /// @param authorizedAddress The address that was authorized
    event AddressAuthorized(address indexed authorizedAddress);

    /// @notice Emitted when an address is deauthorized from registering names
    /// @param deauthorizedAddress The address that was deauthorized
    event AddressDeauthorized(address indexed deauthorizedAddress);

    /// @notice Reference to the target registry contract
    IL2Registry public immutable registry;

    /// @notice The chainId for the current chain
    uint256 public chainId;

    /// @notice The coinType for the current chain (ENSIP-11)
    uint256 public immutable coinType;

    /// @notice The owner of the registrar contract (deployer)
    address public owner;

    /// @notice Mapping of addresses authorized to register subdomains
    mapping(address => bool) public authorizedAddresses;

    /// @notice Modifier to restrict access to only the owner
    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner can call this function");
        _;
    }

    /// @notice Modifier to restrict access to only authorized addresses
    modifier onlyAuthorized() {
        require(authorizedAddresses[msg.sender], "Address not authorized to register");
        _;
    }

    /// @notice Initializes the registrar with a registry contract
    /// @param _registry Address of the L2Registry contract
    constructor(address _registry) {
        // Save the chainId in memory (can only access this in assembly)
        assembly {
            sstore(chainId.slot, chainid())
        }

        // Calculate the coinType for the current chain according to ENSIP-11
        coinType = (0x80000000 | chainId) >> 0;

        // Save the registry address
        registry = IL2Registry(_registry);

        // Set the deployer as the owner
        owner = msg.sender;
    }

    /// @notice Authorizes an address to register subdomains
    /// @param _address The address to authorize
    function authorizeAddress(address _address) external onlyOwner {
        require(_address != address(0), "Cannot authorize zero address");
        require(!authorizedAddresses[_address], "Address already authorized");
        authorizedAddresses[_address] = true;
        emit AddressAuthorized(_address);
    }

    /// @notice Deauthorizes an address from registering subdomains
    /// @param _address The address to deauthorize
    function deauthorizeAddress(address _address) external onlyOwner {
        require(authorizedAddresses[_address], "Address not authorized");
        authorizedAddresses[_address] = false;
        emit AddressDeauthorized(_address);
    }

    /// @notice Registers a new name
    /// @param label The label to register (e.g. "name" for "name.eth")
    /// @param owner The address that will own the name
    function register(string calldata label, address owner) external onlyAuthorized {
        bytes32 node = _labelToNode(label);
        bytes memory addr = abi.encodePacked(owner); // Convert address to bytes

        // Set the forward address for the current chain. This is needed for reverse resolution.
        // E.g. if this contract is deployed to Base, set an address for chainId 8453 which is
        // coinType 2147492101 according to ENSIP-11.
        registry.setAddr(node, coinType, addr);

        // Set the forward address for mainnet ETH (coinType 60) for easier debugging.
        registry.setAddr(node, 60, addr);

        // Register the name in the L2 registry
        registry.createSubnode(
            registry.baseNode(),
            label,
            owner,
            new bytes[](0)
        );
        emit NameRegistered(label, owner);
    }

    /// @notice Checks if a given label is available for registration
    /// @dev Uses try-catch to handle the ERC721NonexistentToken error
    /// @param label The label to check availability for
    /// @return available True if the label can be registered, false if already taken
    function available(string calldata label) external view returns (bool) {
        bytes32 node = _labelToNode(label);
        uint256 tokenId = uint256(node);

        try registry.ownerOf(tokenId) {
            return false;
        } catch {
            if (label.strlen() >= 3) {
                return true;
            }
            return false;
        }
    }

    function _labelToNode(
        string calldata label
    ) private view returns (bytes32) {
        return registry.makeNode(registry.baseNode(), label);
    }
}
