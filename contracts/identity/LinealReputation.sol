// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../governance/LinealQorum.sol";

/**
 * @title  LinealReputation
 * @notice Registro de reputación agregada para wallets, independiente de qué
 *         instancia de LinealIdentity haya emitido el perfil. Permite que
 *         múltiples LinealIdentity (desplegadas por la Factory) compartan
 *         un mismo sistema de puntaje/nivel.
 */
contract LinealReputation is LinealQorum {

    struct Reputation {
        uint256 overall;
        bool exists;
    }

    mapping(address => Reputation) public reputations;

    /// @notice Contratos LinealIdentity autorizados a reportar actividad (opcional, ver nota abajo).
    mapping(address => bool) public authorizedIdentities;

    uint256 public totalGlobalScore;
    uint256 public totalWallets;

    event WalletRegistered(address indexed wallet);
    event ScoreUpdated(address indexed wallet, uint256 newScore, bool positive);
    event IdentityAuthorized(address indexed identityContract, bool authorized);

    error WalletAlreadyRegistered();
    error WalletNotRegistered();
    error InvalidDelta();
    error InvalidWallet();
    error NotAuthorizedIdentity();

    constructor(
        address identityContract,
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
    ) {
        authorizedIdentities[identityContract] = true;
        emit IdentityAuthorized(identityContract, true);
    }

    // ── ADMINISTRACIÓN ───────────────────────────────────────────────────────

    /// @notice Habilita o revoca a un contrato LinealIdentity para reportar actividad.
    function setAuthorizedIdentity(address identityContract, bool authorized) external onlyServers {
        authorizedIdentities[identityContract] = authorized;
        emit IdentityAuthorized(identityContract, authorized);
    }

    // ── REGISTRO ─────────────────────────────────────────────────────────────

    function registerWallet(address wallet) external onlyServers {
        if (wallet == address(0)) revert InvalidWallet();
        if (reputations[wallet].exists) revert WalletAlreadyRegistered();

        reputations[wallet] = Reputation({overall: 0, exists: true});
        totalWallets++;

        emit WalletRegistered(wallet);
    }

    // ── ACTUALIZACIÓN DE SCORE ──────────────────────────────────────────────

    function updateScore(
        address wallet,
        uint256 delta,
        bool positive
    ) external onlyServers {
        _updateScore(wallet, delta, positive);
    }

    /// @notice Igual que updateScore, pero solo callable por una LinealIdentity autorizada,
    ///         para que las instancias hijas puedan reportar actividad directamente.
    function reportScore(
        address wallet,
        uint256 delta,
        bool positive
    ) external {
        if (!authorizedIdentities[msg.sender]) revert NotAuthorizedIdentity();
        _updateScore(wallet, delta, positive);
    }

    function _updateScore(address wallet, uint256 delta, bool positive) internal {
        Reputation storage r = reputations[wallet];
        if (!r.exists) revert WalletNotRegistered();
        if (delta == 0 || delta > 10_000) revert InvalidDelta();

        uint256 oldOverall = r.overall;
        uint256 newOverall;

        if (positive) {
            newOverall = oldOverall + delta;
            if (newOverall > 10_000) newOverall = 10_000;
        } else {
            newOverall = oldOverall >= delta ? oldOverall - delta : 0;
        }

        r.overall = newOverall;
        totalGlobalScore = (totalGlobalScore - oldOverall) + newOverall;

        emit ScoreUpdated(wallet, newOverall, positive);
    }

    // ── VISTAS ────────────────────────────────────────────────────────────────

    function getReputation(address wallet) external view returns (uint256 overall, string memory level) {
        Reputation storage r = reputations[wallet];
        if (!r.exists) revert WalletNotRegistered();
        return (r.overall, _levelOf(r.overall));
    }

    function _levelOf(uint256 _score) internal view returns (string memory) {
        if (totalWallets == 0) return "Ciudadano";

        uint256 average = totalGlobalScore / totalWallets;

        if (_score >= 9500 || (average > 0 && _score >= average * 5)) return "Anomalia";
        if (_score >= 8000) return "Principal";
        if (_score >= 6000) return "Agente";
        if (_score >= 4000) return "Operador";
        if (_score >= 2000) return "Jugador";
        return "Ciudadano";
    }
}