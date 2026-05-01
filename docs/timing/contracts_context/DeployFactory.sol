// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "./MultiSigBase.sol";

/**
 * @title DeployFactory
 * @author 0x_Byz
 * @notice "Linear Quorum: A technical wall against the single point of failure.
 *          Digital democracy forged in code, neutralizing centralized power
 *          through the math of many. Secure against the quantum collapse of time." - 0x_Byz Genesis 0
 * @dev Single-use contract for initial infrastructure deployment (Genesis).
 */
contract DeployFactory is MultiSigBase {

    event Deployed(address addr);

    constructor(
        address[] memory _evas,
        uint256 _required
    ) MultiSigBase(_evas, _required, address(1)) {
        // address(1) is a dummy. This contract is used only for deployment and doesn't require recovery.
    }

    /**
     * @notice Consensual deployment using CREATE2.
     * @dev Requires consensus of the Evas (Layer 1).
     */
    function deploy(bytes memory bytecode, bytes32 salt)
        external 
        onlySigner
        returns (address addr)
    {
        // Generate action hash for Eva consensus
        bytes32 txHash = keccak256(abi.encodePacked("deploy", bytecode, salt, actionNonce["deploy"]));

        if (_confirmAction(txHash, "deploy")) {
            assembly {
                addr := create2(0, add(bytecode, 0x20), mload(bytecode), salt)
                if iszero(extcodesize(addr)) {
                    revert(0, 0)
                }
            }
            emit Deployed(addr);
        }
    }
}
