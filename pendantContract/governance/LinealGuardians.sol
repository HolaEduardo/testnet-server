// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "./LinealQorum.sol";

/**
 * @title GuardianCouncil
 * @notice Contrato "Cold Storage" para recuperación de desastres.
 * Controlado por servidores internos (4, 5, 6) en red aislada.
 * Su único propósito es ejecutar transacciones de rescate (recoverSigners).
 */
contract LinealGuardians is LinealQorum {

    // Targets autorizados: solo los contratos del sistema que puede rescatar
    mapping(address => bool) public authorizedTargets;

    constructor(
        address[] memory _signers,
        uint256 _required,
        address _zkVerifier,
        address[] memory _authorizedTargets  // ← definidos en deploy, inmutables
    ) LinealQorum(_signers, _required, address(1), _zkVerifier) {
        for (uint i = 0; i < _authorizedTargets.length; i++) {
            authorizedTargets[_authorizedTargets[i]] = true;
        }
    }

    // Bloquear explícitamente — autoridad terminal
    function recoverSigners(address[] memory, uint256) external override onlyGuardian {
        revert("GuardianCouncil: terminal authority");
    }

    function setGuardian(address) external override onlyGuardian {
        revert("GuardianCouncil: immutable");
    }

    function executeTransaction(
        address target,
        uint256 value,
        bytes memory data,
        ZKProof memory proof          // ← ZK requerido incluso en bóveda
    ) public onlySigner returns (bytes memory) {

        require(authorizedTargets[target], "Guardian: target not authorized");

        // ← _computeActionHash en lugar de encodePacked
        bytes32 txHash = _computeActionHash(
            "executeTransaction",
            abi.encode(target, value, keccak256(data))
        );

        if (_confirmWithZKFor(txHash, msg.sender, "executeTransaction", proof)) {
            (bool success, bytes memory result) = target.call{value: value}(data);
            require(success, "Guardian: call failed");
            return result;
        }
        return "";
    }
}
