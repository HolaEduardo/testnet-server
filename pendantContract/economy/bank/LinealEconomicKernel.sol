// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../governance/LinealQorum.sol";

/**
 * @Author Neoquor - Tech Artisan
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
    function authorizeIssuer(address _issuer) external onlySigner {
        bytes32 txHash = keccak256(abi.encode("authorizeIssuer", _issuer, actionNonce["authorizeIssuer"]));
        if (_confirmAction(txHash, "authorizeIssuer")) {
            authorizedIssuers[_issuer] = true;
            emit IssuerAuthorized(_issuer);
        }
    }

    /**
     * @notice Revoca la autorización de emisión.
     */
    function deauthorizeIssuer(address _issuer) external onlySigner {
        bytes32 txHash = keccak256(abi.encode("deauthorizeIssuer", _issuer, actionNonce["deauthorizeIssuer"]));
        if (_confirmAction(txHash, "deauthorizeIssuer")) {
            authorizedIssuers[_issuer] = false;
            emit IssuerDeauthorized(_issuer);
        }
    }

    /**
     * @notice Registra un banco como oficial del sistema.
     */
    function registerBank(address _bank) external onlySigner {
        bytes32 txHash = keccak256(abi.encode("registerBank", _bank, actionNonce["registerBank"]));
        if (_confirmAction(txHash, "registerBank")) {
            officialBanks[_bank] = true;
            emit BankRegistered(_bank);
        }
    }

    /**
     * @notice Verifica si un caller está autorizado para operar sobre la economía.
     */
    function isAuthorized(address _account) external view returns (bool) {
        return authorizedIssuers[_account] || officialBanks[_account];
    }
}
