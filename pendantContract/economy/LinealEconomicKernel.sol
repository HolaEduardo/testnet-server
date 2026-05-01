// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../governance/LinealQorum.sol";

/**
 * @title LinealEconomicKernel
 * @notice El "Cerebro" económico del sistema. Centraliza la autorización de emisión,
 *         vincula los bancos institucionales y establece las invariantes globales.
 */
contract LinealEconomicKernel is LinealQorum {

    // Registro de contratos autorizados para emitir/liberar tokens (Lockers, etc)
    mapping(address => bool) public authorizedIssuers;
    
    // Registro de bancos institucionales oficiales
    mapping(address => bool) public officialBanks;

    event IssuerAuthorized(address indexed issuer);
    event IssuerDeauthorized(address indexed issuer);
    event BankRegistered(address indexed bank);

    constructor(
        address[] memory _signers,
        uint256 _required,
        address _guardian,
        address _zkVerifier
    ) LinealQorum(_signers, _required, _guardian, _zkVerifier) {}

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
