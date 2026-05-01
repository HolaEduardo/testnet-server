// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "./GenesisZero.sol";

contract GenesisOne is GenesisZero {

    event Deployed(address addr);

    constructor(
        address[] memory _signers,
        uint256 _required,
        address _zkVerifier
    ) GenesisZero(_signers, _required, _zkVerifier) {}

    function deploy(
        bytes memory bytecode,
        bytes32 salt,
        ZKProof calldata proof
    ) external onlySigner returns (address addr) {

        bytes32 txHash = keccak256(abi.encode(
            keccak256(bytes("deploy")),   // actionType hasheado
            keccak256(bytecode),          // bytecode binding
            salt,                         // salt binding
            address(this),                // contrato origen
            block.chainid,                // chain separation
            actionNonce["deploy"]         // anti-replay nonce
        ));

        if (confirmWithZK(txHash, "deploy", proof)) {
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