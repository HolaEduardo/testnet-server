// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {LinealQorum} from "../governance/LinealQorum.sol";

contract LinealDeployer is LinealQorum {

    event Deployed(address addr);

    constructor(
        address[] memory _machines,
        uint256 _requiredMachines,
        address[] memory _institutions,
        uint256 _requiredInstitutions,
        address[] memory _humans,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum,
        address[] memory _authorizedTargets
    ) LinealQorum(
    _machines,
    _requiredMachines,
    _institutions,
    _requiredInstitutions,
    _humans,
    _requiredHumans,
    _recoveryQuorum
    ){}

    function deploy(
        bytes memory bytecode,
        bytes32 salt
    ) external onlyServers returns (address addr) {

        bytes32 txHash = keccak256(abi.encode(
            keccak256(bytes("deploy")),   // actionType hasheado
            keccak256(bytecode),          // bytecode binding
            salt,                         // salt binding
            address(this),                // contrato origen
            block.chainid,                // chain separation
            actionNonce["deploy"]         // anti-replay nonce
        ));

        if (confirmServers(txHash, "deploy")) {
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