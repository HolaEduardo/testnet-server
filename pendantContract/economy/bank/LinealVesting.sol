// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "../../governance/LinealQorum.sol";
import "../../interfaces/IQorumsToken.sol";
import "../../interfaces/IMetricsAdapter.sol";
import "../../interfaces/ILinealIdentity.sol";

/**
 * @title  LinealVesting
 * @author NeoQuor — Lineal Qorum Protocol
 *
 * @notice Vesting controlado por las condiciones LCL/IDP con distribución
 *         de tokenomics en tres partes iguales:
 *
 *         ┌─────────────────────────────────────────────────────────────┐
 *         │  1/3  →  Creador      (dirección fija en el deploy)         │
 *         │  1/3  →  Protocolo    (liquidez y tesorería de reinversión) │
 *         │  1/3  →  Jugadores    (grado Jugador → Anomalía)            │
 *         └─────────────────────────────────────────────────────────────┘
 *
 *         La emisión respeta las condiciones LCL/IDP heredadas de
 *         LinealLiquidityLocker: sin liquidez suficiente o con desempeño
 *         bajo, el vesting no se ejecuta.
 *
 *         La distribución del tercio de jugadores es proporcional al
 *         `overallScore` de cada elegible en LinealIdentity.
 *         Solo reciben wallets con score >= MIN_JUGADOR_SCORE (Jugador+).
 *
 *         La lista de jugadores elegibles se construye off-chain y se
 *         propone junto con la transacción multisig: el hash incluye los
 *         arrays, por lo que cualquier manipulación invalida el consenso.
 *
 * @dev    Requiere que el contrato IQorumsToken haya autorizado a este
 *         contrato como emisor (authorizedIssuers en LinealEconomicKernel).
 */
contract LinealVesting is LinealQorum, Pausable, ReentrancyGuard {

    // =========================================================================
    // CONSTANTES DE TOKENOMICS
    // =========================================================================

    /// @notice Basis points de cada tercio (suma = 10 000).
    uint256 public constant CREATOR_BPS  = 3_333; // 33.33 %
    uint256 public constant PROTOCOL_BPS = 3_334; // 33.34 % — absorbe el decimal
    uint256 public constant PLAYERS_BPS  = 3_333; // 33.33 %
    uint256 public constant BPS_BASE     = 10_000;

    // =========================================================================
    // UMBRALES DE GRADO (overallScore en escala 0 – 10 000)
    // =========================================================================

    /// @notice Score mínimo para ser considerado grado Jugador.
    uint256 public constant MIN_JUGADOR_SCORE  = 1_000; //  10 % del máximo
    /// @notice Score mínimo para grado Operador.
    uint256 public constant MIN_OPERADOR_SCORE = 3_000; //  30 %
    /// @notice Score mínimo para grado Principal.
    uint256 public constant MIN_PRINCIPAL_SCORE = 6_000; //  60 %
    /// @notice Score mínimo para grado Anomalía (tier más alto).
    uint256 public constant MIN_ANOMALIA_SCORE = 9_000; //  90 %

    // =========================================================================
    // CONTRATOS EXTERNOS
    // =========================================================================

    /// @notice Token del protocolo (QorumETH / QCOIN).
    IQorumsToken    public immutable token;

    /// @notice Adaptador de métricas LCL/IDP.
    IMetricsAdapter public immutable metricsAdapter;

    /// @notice Contrato de identidades LinealIdentity.
    ILinealIdentity public immutable identity;

    // =========================================================================
    // DESTINOS FIJOS
    // =========================================================================

    /// @notice Wallet del creador del protocolo.
    address public immutable creator;

    /// @notice Wallet del protocolo (tesorería / liquidez).
    address public immutable protocol;

    // =========================================================================
    // ESTADO DE VESTING
    // =========================================================================

    /// @notice Tokens restantes pendientes de liberar.
    uint256 public remainingSupply;

    /// @notice Tope máximo de tokens a desbloquear en un solo periodo.
    uint256 public maxUnlockPerPeriod;

    /// @notice Timestamp de la última distribución ejecutada.
    uint256 public lastUnlockTime;

    /// @notice Tiempo mínimo entre distribuciones (en segundos).
    uint256 public unlockCooldown;

    // =========================================================================
    // EVENTOS
    // =========================================================================

    event VestingDistributed(
        uint256 indexed period,
        uint256 totalUnlocked,
        uint256 toCreator,
        uint256 toProtocol,
        uint256 toPlayers,
        uint256 eligibleCount,
        uint256 alpha,
        uint256 idp
    );

    event PlayerShareReleased(
        address indexed player,
        uint256 indexed tokenId,
        uint256 amount,
        uint256 score
    );

    event CooldownUpdated(uint256 oldCooldown, uint256 newCooldown);
    event MaxUnlockUpdated(uint256 oldMax, uint256 newMax);

    // =========================================================================
    // CONSTRUCTOR
    // =========================================================================

    /**
     * @param _signers              Firmadores del multisig LinealQorum.
     * @param _required             Quórum requerido.
     * @param _guardian             Guardian del contrato.
     * @param _zkVerifier           Verificador ZK.
     * @param _tokenAddress         Dirección del token QorumETH.
     * @param _metricsAdapterAddress Dirección del IMetricsAdapter.
     * @param _identityAddress      Dirección del contrato LinealIdentity.
     * @param _creator              Wallet receptora del tercio del creador.
     * @param _protocol             Wallet receptora del tercio del protocolo.
     * @param _initialVestingSupply Supply total asignado a este contrato de vesting.
     * @param _maxUnlockPerPeriod   Tope de tokens por periodo de distribución.
     * @param _unlockCooldown       Segundos mínimos entre distribuciones.
     */
    constructor(
        address[] memory _signers,
        uint256          _required,
        address          _guardian,
        address          _zkVerifier,
        address          _tokenAddress,
        address          _metricsAdapterAddress,
        address          _identityAddress,
        address          _creator,
        address          _protocol,
        uint256          _initialVestingSupply,
        uint256          _maxUnlockPerPeriod,
        uint256          _unlockCooldown
    )
        LinealQorum(_signers, _required, _guardian, _zkVerifier)
        ReentrancyGuard()
    {
        require(_tokenAddress           != address(0), "LV: invalid token");
        require(_metricsAdapterAddress  != address(0), "LV: invalid metricsAdapter");
        require(_identityAddress        != address(0), "LV: invalid identity");
        require(_creator                != address(0), "LV: invalid creator");
        require(_protocol               != address(0), "LV: invalid protocol");
        require(_initialVestingSupply   >  0,          "LV: supply = 0");
        require(_maxUnlockPerPeriod     >  0,          "LV: maxUnlock = 0");

        token              = IQorumsToken(_tokenAddress);
        metricsAdapter     = IMetricsAdapter(_metricsAdapterAddress);
        identity           = ILinealIdentity(_identityAddress);
        creator            = _creator;
        protocol           = _protocol;
        remainingSupply    = _initialVestingSupply;
        maxUnlockPerPeriod = _maxUnlockPerPeriod;
        unlockCooldown     = _unlockCooldown;
    }

    // =========================================================================
    // LÓGICA LCL / IDP  (misma fórmula que LinealLiquidityLocker)
    // =========================================================================

    /**
     * @notice Calcula el monto a liberar según los índices Alpha (LCL) e IDP.
     * @param _alpha  Índice de liquidez (0-∞, umbral ≥ 100 = sano).
     * @param _idp    Índice de desempeño (0-100).
     * @param _maxUnlock Tope del periodo.
     */
    function calculateUnlock(uint256 _alpha, uint256 _idp, uint256 _maxUnlock)
        public
        pure
        returns (uint256)
    {
        // Porcentaje base según IDP
        uint256 idpBasePercent;
        if (_idp >= 100) {
            idpBasePercent = 75;
        } else if (_idp > 66) {
            idpBasePercent = 30;
        } else {
            idpBasePercent = 0;
        }

        // Factor LCL: 0.8× si alpha < 100, 1.0× si alpha >= 100
        uint256 lclAdjustment = (_alpha < 100) ? 80 : 100;

        uint256 rawUnlock   = (_maxUnlock * idpBasePercent) / 100;
        uint256 finalUnlock = (rawUnlock  * lclAdjustment)  / 100;

        return finalUnlock;
    }

    // =========================================================================
    // DISTRIBUCIÓN PRINCIPAL
    // =========================================================================

    /**
     * @notice Libera tokens según LCL/IDP y los distribuye en tres tercios.
     *
     * @dev    La función requiere consenso multisig LinealQorum.
     *         El hash de la transacción incluye `eligiblePlayers` y `tokenIds`
     *         para que ningún firmante pueda manipular la lista sin invalidar
     *         las firmas previas.
     *
     * @param eligiblePlayers  Array de wallets elegibles (grado Jugador → Anomalía).
     *                         Preparado off-chain a partir del estado de LinealIdentity.
     * @param tokenIds         tokenIds correspondientes a cada wallet (tokenIds[i] ↔ eligiblePlayers[i]).
     *
     * Distribución del tercio de jugadores: proporcional al `overallScore` de cada
     * elegible. Wallets con score < MIN_JUGADOR_SCORE son ignoradas aunque estén en el array.
     */
    function vestAndDistribute(
        address[] calldata eligiblePlayers,
        uint256[] calldata tokenIds
    )
        external
        onlySigner
        whenNotPaused
        nonReentrant
    {
        // ── Validaciones de entrada ──────────────────────────────────────────
        require(eligiblePlayers.length == tokenIds.length, "LV: array length mismatch");
        require(eligiblePlayers.length > 0,                "LV: empty players array");
        require(remainingSupply > 0,                       "LV: vesting completed");
        require(
            block.timestamp >= lastUnlockTime + unlockCooldown,
            "LV: cooldown active"
        );

        // ── Consenso multisig ────────────────────────────────────────────────
        // El hash incluye el snapshot completo de jugadores para que sea
        // determinista: cualquier cambio en los arrays rompe el consenso.
        bytes32 txHash = keccak256(abi.encode(
            "vestAndDistribute",
            eligiblePlayers,
            tokenIds,
            actionNonce["vestAndDistribute"]
        ));

        if (!_confirmAction(txHash, "vestAndDistribute")) return;

        // ── Condiciones LCL / IDP ────────────────────────────────────────────
        (uint256 _alpha, uint256 _idp) = metricsAdapter.getMetrics();
        require(_alpha >= 95, "LV: LCL insuficiente (alpha < 0.95)");
        require(_idp   >= 66, "LV: IDP bajo (idp < 0.66)");

        // ── Monto a liberar ──────────────────────────────────────────────────
        uint256 unlockAmount = calculateUnlock(_alpha, _idp, maxUnlockPerPeriod);
        if (unlockAmount > remainingSupply) unlockAmount = remainingSupply;
        require(unlockAmount > 0, "LV: unlock amount = 0");

        // ── División en tercios ──────────────────────────────────────────────
        uint256 creatorShare  = (unlockAmount * CREATOR_BPS)  / BPS_BASE;
        uint256 protocolShare = (unlockAmount * PROTOCOL_BPS) / BPS_BASE;
        // El remanente evita acumulación de dust por redondeo
        uint256 playersPool   = unlockAmount - creatorShare - protocolShare;

        // ── Validar elegibles y calcular pesos ───────────────────────────────
        uint256[] memory scores     = new uint256[](eligiblePlayers.length);
        uint256          totalScore = 0;
        uint256          eligible   = 0;

        for (uint256 i = 0; i < eligiblePlayers.length; i++) {
            // Verificar que el tokenId pertenece a la wallet declarada
            require(
                identity.tokenToWallet(tokenIds[i]) == eligiblePlayers[i],
                "LV: tokenId/wallet mismatch"
            );

            uint256 s = identity.overallScore(tokenIds[i]);

            // Solo wallets con al menos grado Jugador participan
            if (s >= MIN_JUGADOR_SCORE) {
                scores[i]   = s;
                totalScore += s;
                eligible++;
            }
            // Si score < MIN_JUGADOR_SCORE, scores[i] permanece 0 → ignorado
        }

        require(eligible > 0,     "LV: no eligible players (Jugador grade required)");
        require(totalScore > 0,   "LV: totalScore = 0");

        // ── Actualizar estado antes de transferir (Checks-Effects-Interactions) ──
        remainingSupply -= unlockAmount;
        lastUnlockTime   = block.timestamp;

        // ── Liberar tercio del creador ───────────────────────────────────────
        token.releaseFromReserve(creator,  creatorShare);

        // ── Liberar tercio del protocolo ─────────────────────────────────────
        token.releaseFromReserve(protocol, protocolShare);

        // ── Liberar tercio de jugadores (ponderado por score) ────────────────
        uint256 distributed  = 0;
        uint256 lastEligible = _lastEligibleIndex(scores);

        for (uint256 i = 0; i < eligiblePlayers.length; i++) {
            if (scores[i] == 0) continue;

            uint256 share;
            if (i == lastEligible) {
                // El último elegible recibe el remanente exacto para eliminar dust
                share = playersPool - distributed;
            } else {
                share = (playersPool * scores[i]) / totalScore;
            }

            if (share > 0) {
                token.releaseFromReserve(eligiblePlayers[i], share);
                distributed += share;
                emit PlayerShareReleased(eligiblePlayers[i], tokenIds[i], share, scores[i]);
            }
        }

        emit VestingDistributed(
            lastUnlockTime,
            unlockAmount,
            creatorShare,
            protocolShare,
            playersPool,
            eligible,
            _alpha,
            _idp
        );
    }

    // =========================================================================
    // ADMINISTRACIÓN (requiere multisig)
    // =========================================================================

    /**
     * @notice Actualiza el tiempo de cooldown entre distribuciones.
     */
    function updateCooldown(uint256 _newCooldown) external onlySigner {
        bytes32 txHash = keccak256(abi.encode(
            "updateCooldown", _newCooldown, actionNonce["updateCooldown"]
        ));
        if (_confirmAction(txHash, "updateCooldown")) {
            emit CooldownUpdated(unlockCooldown, _newCooldown);
            unlockCooldown = _newCooldown;
        }
    }

    /**
     * @notice Actualiza el tope de tokens por periodo.
     */
    function updateMaxUnlock(uint256 _newMax) external onlySigner {
        require(_newMax > 0, "LV: maxUnlock = 0");
        bytes32 txHash = keccak256(abi.encode(
            "updateMaxUnlock", _newMax, actionNonce["updateMaxUnlock"]
        ));
        if (_confirmAction(txHash, "updateMaxUnlock")) {
            emit MaxUnlockUpdated(maxUnlockPerPeriod, _newMax);
            maxUnlockPerPeriod = _newMax;
        }
    }

    function pause() external onlySigner {
        bytes32 txHash = keccak256(abi.encode("pause", actionNonce["pause"]));
        if (_confirmAction(txHash, "pause")) _pause();
    }

    function unpause() external onlySigner {
        bytes32 txHash = keccak256(abi.encode("unpause", actionNonce["unpause"]));
        if (_confirmAction(txHash, "unpause")) _unpause();
    }

    // =========================================================================
    // VISTAS
    // =========================================================================

    /**
     * @notice Estado actual del vesting.
     */
    function vestingStatus() external view returns (
        uint256 _remaining,
        uint256 _maxPerPeriod,
        uint256 _nextUnlockAt,
        bool    _cooldownActive
    ) {
        uint256 nextUnlock = lastUnlockTime + unlockCooldown;
        return (
            remainingSupply,
            maxUnlockPerPeriod,
            nextUnlock,
            block.timestamp < nextUnlock
        );
    }

    /**
     * @notice Verifica si un tokenId alcanza al menos grado Jugador.
     * @param tokenId Id del NFT de identidad en LinealIdentity.
     */
    function isEligiblePlayer(uint256 tokenId) external view returns (bool) {
        return identity.overallScore(tokenId) >= MIN_JUGADOR_SCORE;
    }

    /**
     * @notice Devuelve el grado de un tokenId según su overallScore.
     * @return grade  0=Usuario, 1=Jugador, 2=Operador, 3=Principal, 4=Anomalía
     */
    function getGrade(uint256 tokenId) external view returns (uint8 grade) {
        uint256 s = identity.overallScore(tokenId);
        if      (s >= MIN_ANOMALIA_SCORE)  return 4;
        else if (s >= MIN_PRINCIPAL_SCORE) return 3;
        else if (s >= MIN_OPERADOR_SCORE)  return 2;
        else if (s >= MIN_JUGADOR_SCORE)   return 1;
        else                               return 0;
    }

    /**
     * @notice Simula cuánto recibiría cada jugador en la próxima distribución.
     * @dev    Llama a metricsAdapter para obtener alpha/idp actuales.
     */
    function previewDistribution(
        address[] calldata players,
        uint256[] calldata tIds
    )
        external
        view
        returns (
            uint256 unlockAmount,
            uint256 creatorShare,
            uint256 protocolShare,
            uint256 playersPool,
            uint256[] memory playerShares
        )
    {
        require(players.length == tIds.length, "LV: array mismatch");

        (uint256 _alpha, uint256 _idp) = metricsAdapter.getMetrics();

        unlockAmount = calculateUnlock(_alpha, _idp, maxUnlockPerPeriod);
        if (unlockAmount > remainingSupply) unlockAmount = remainingSupply;

        creatorShare  = (unlockAmount * CREATOR_BPS)  / BPS_BASE;
        protocolShare = (unlockAmount * PROTOCOL_BPS) / BPS_BASE;
        playersPool   = unlockAmount - creatorShare - protocolShare;

        uint256[] memory scores    = new uint256[](players.length);
        uint256          totalScore = 0;

        for (uint256 i = 0; i < players.length; i++) {
            uint256 s = identity.overallScore(tIds[i]);
            if (s >= MIN_JUGADOR_SCORE) {
                scores[i]   = s;
                totalScore += s;
            }
        }

        playerShares = new uint256[](players.length);
        if (totalScore > 0) {
            uint256 lastIdx = _lastEligibleIndex(scores);
            uint256 distributed = 0;
            for (uint256 i = 0; i < players.length; i++) {
                if (scores[i] == 0) continue;
                uint256 share = (i == lastIdx)
                    ? playersPool - distributed
                    : (playersPool * scores[i]) / totalScore;
                playerShares[i] = share;
                distributed    += share;
            }
        }
    }

    // =========================================================================
    // INTERNOS
    // =========================================================================

    /**
     * @dev Devuelve el último índice del array con score > 0.
     *      Usado para asignar el remanente de dust al último jugador elegible.
     */
    function _lastEligibleIndex(uint256[] memory _scores)
        internal
        pure
        returns (uint256 last)
    {
        for (uint256 i = 0; i < _scores.length; i++) {
            if (_scores[i] > 0) last = i;
        }
    }
}
