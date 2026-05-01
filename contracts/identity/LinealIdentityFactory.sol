// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../core/LinealQorum.sol";

/**
 * @title  LinealIdentityFactory
 * @notice Fábrica ultra-ligera (Assembly Create2) para desplegar sistemas de LinealIdentity.
 *         Esta versión no importa el contrato completo de Identidad para cumplir con 
 *         los límites de tamaño de Spurious Dragon.
 */
contract LinealIdentityFactory is LinealQorum {

    // ── ESTADO ────────────────────────────────────────────────────────────────

    address[] public deployedIdentities;

    /// @notice Marca los contratos desplegados por esta fábrica (Crucial para evitar spoofing).
    mapping(address => bool) public isDeployedByFactory;

    /// @notice Previene reutilización de salts (CREATE2) con errores descriptivos.
    mapping(bytes32 => bool) public usedSalts;

    event IdentityContractCreated(address indexed identityAddress, address indexed creator);

    constructor(
        address[] memory _machines,
        uint256 _requiredMachines,
        address[] memory _institutions,
        uint256 _requiredInstitutions,
        address[] memory _humans,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum
    ) LinealQorum(
        _machines,
        _requiredMachines,
        _institutions,
        _requiredInstitutions,
        _humans,
        _requiredHumans,
        _recoveryQuorum
    ) {}

    /**
     * @notice Despliega un nuevo sistema de identidad usando Assembly Create2.
     * @param salt      Semilla para la dirección determinística.
     * @param bytecode  El Creation Bytecode del contrato LinealIdentity (incluyendo args del constructor).
     */
    function createIdentitySystem(
        bytes32 salt,
        bytes memory bytecode
    ) external onlyMachines returns (address identityAddress) {
        bytes32 txHash = _computeActionHash("createIdentitySystem", abi.encode(keccak256(bytecode), salt));
        if (!confirmMachines(txHash, "createIdentitySystem")) return address(0);

        require(!usedSalts[salt], "Factory: salt already used");

        // DESPLIEGUE POR ASSEMBLY (Para evitar embedding del bytecode en la Factory)
        assembly {
            identityAddress := create2(0, add(bytecode, 0x20), mload(bytecode), salt)
            if iszero(extcodesize(identityAddress)) {
                revert(0, 0)
            }
        }

        deployedIdentities.push(identityAddress);
        isDeployedByFactory[identityAddress] = true;
        usedSalts[salt] = true;

        emit IdentityContractCreated(identityAddress, msg.sender);
        return identityAddress;
    }

    // ── VISTAS ────────────────────────────────────────────────────────────────

    function isIdentityDeployed(address identityContract) external view returns (bool) {
        return isDeployedByFactory[identityContract];
    }

    function getDeployedIdentities() external view returns (address[] memory) {
        return deployedIdentities;
    }

    function deployedIdentitiesCount() external view returns (uint256) {
        return deployedIdentities.length;
    }
}
