// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../../governance/LinealQorum.sol";

/**
 * Neoquor - Tech Artisan
 * @title LinealEconomicKernel - Lineal Qorum Finternet
 * @notice Low Life, High Tech - Todos los derechos reservados.
 */
contract LinealEconomicKernel is LinealQorum {
    mapping(address => bool) public authorizedIssuers;
    mapping(address => bool) public officialBanks;

    event IssuerAuthorized(address indexed issuer);
    event IssuerDeauthorized(address indexed issuer);
    event BankRegistered(address indexed bank);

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
     * @notice Autoriza a un contrato (ej. un Liquidity Locker) a liberar tokens.
     */
    function authorizeIssuer(address _issuer) external onlyMachines {
        bytes32 txHash = _computeActionHash("authorizeIssuer", abi.encode(_issuer));
        if (!confirmMachines(txHash, "authorizeIssuer")) return;
        authorizedIssuers[_issuer] = true;
        emit IssuerAuthorized(_issuer);
    }

    /**
     * @notice Revoca la autorización de emisión.
     */
    function deauthorizeIssuer(address _issuer) external onlyMachines {
        bytes32 txHash = _computeActionHash("deauthorizeIssuer", abi.encode(_issuer));
        if (!confirmMachines(txHash, "deauthorizeIssuer")) return;
        authorizedIssuers[_issuer] = false;
        emit IssuerDeauthorized(_issuer);
    }

    /**
     * @notice Registra un banco como oficial del sistema.
     */
    function registerBank(address _bank) external onlyMachines {
        bytes32 txHash = _computeActionHash("addDimension", abi.encode(_bank));
        if (!confirmMachines(txHash, "addDimension")) return;
        officialBanks[_bank] = true;
        emit BankRegistered(_bank);
    }

    /**
     * @notice Verifica si un caller está autorizado para operar sobre la economía.
     */
    function isAuthorized(address _account) external view returns (bool) {
        return authorizedIssuers[_account] || officialBanks[_account];
    }
}