// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/utils/Pausable.sol";
import "../../governance/LinealQorum.sol";
import "../token/LinealToken.sol";
import "../paymasters/LinealRouter.sol";
import "./LinealMilestones.sol";
import "./LinealDex.sol";
import "./LinealPreSeed.sol";

/**
 * @title Lineal Liquidity by Lineal Qorum Protocol
 * @notice
 */
contract LinealLiquidity is LinealQorum, Pausable {

    LinealToken public immutable qorumToken;
    bool public isSeedLaunched = false;

    uint256 public remainingSupply;
    uint256 public maxUnlockPerPeriod; // Máxima cantidad de tokens a desbloquear en un periodo

    event UnlockExecuted(uint256 amount, uint256 alpha, uint256 idp);
    event BuybackAndBurn(uint256 incomeSpent, uint256 qorumsBurned);

    constructor(
        address[] memory _machines,
        address[] memory _institutions,
        address[] memory _humans,
        uint256 _requiredMachines,
        uint256 _requiredInstitutions,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum,
        uint256 _maxSupply,
        uint256 _maxUnlockPerPeriod
    ) LinealQorum(
    _machines,
    _requiredMachines,
    _institutions,
    _requiredInstitutions,
    _humans,
    _requiredHumans,
    _recoveryQuorum) {
        remainingSupply = _maxSupply;
        maxUnlockPerPeriod = _maxUnlockPerPeriod;
    }

    // --- FUNCIONES DE SEGURIDAD Y ADMINISTRACIÓN ---

    function pause() public onlyQorum {
        bytes32 txHash = _computeActionHash("pause", abi.encode(""));
        if (!confirmServers(txHash, "pause")) return;
        _pause();
    }

    function unpause() public onlyQorum {
        bytes32 txHash = _computeActionHash("pause", abi.encode(""));
        if (!confirmServers(txHash, "pause")) return;
        _unpause();
    }

    function launchSeed(address _linealToken, address _linealIdentity, address _linealPreSeed, address _linealSeed) external onlyServers {
        require(isSeedLaunched == false, "Launched");
        bytes32 txHash = _computeActionHash("launchSeed",
            abi.encode(
                _linealToken,
                _linealIdentity,
                _linealPreSeed,
                _linealSeed
            ));
        if (!confirmServers(txHash, "launchSeed")) return;
        LinealToken(_linealToken).transfer(_linealIdentity, 10000000 * 1e18);
        LinealToken(_linealToken).transfer(_linealPreSeed, 10000000 * 1e18);
        LinealToken(_linealToken).transfer(_linealSeed, 10000000 * 1e18);
        isSeedLaunched = true;
    }

    function withdrawUnsoldTokens(address _linealPreSeed) external onlyServers {
        bytes32 txHash = _computeActionHash("withdrawUnsoldTokens", abi.encode(_linealPreSeed));
        if (!confirmServers(txHash, "withdrawUnsoldTokens")) return;
        LinealPreSeed(_linealPreSeed).withdrawUnsoldTokens(address(this));
    }
    // --- LÓGICA CENTRAL LCL/IDP (CALCULADORA) ---

    /**
     * @notice Implementa la lógica LCL/IDP del documento técnico.
     * @param _alpha Índice Alpha.
     * @param _idp Índice IDP.
     * @param _maxUnlock El límite de desbloqueo del periodo.
     */
    function _calculateUnlock(uint256 _alpha, uint256 _idp, uint256 _maxUnlock)
    internal
    pure
    returns (uint256)
    {
        // 1. Componente IDP (Porcentaje Base de Desbloqueo)
        uint256 idpBasePercent;

        // IDP >= 100 -> 75% | IDP > 66 -> 30% | else -> 0%
        if (_idp >= 100) {
            idpBasePercent = 75;
        } else if (_idp > 66) {
            idpBasePercent = 30;
        } else {
            idpBasePercent = 0;
        }

        // 2. Componente LCL (Factor de Ajuste: 0.8x o 1.0x)
        uint256 lclAdjustment;

        // Alpha < 100 (0.8x) | Alpha >= 100 (1.0x)
        if (_alpha < 93) {
            lclAdjustment = 50; // 0.8x
        } else if (_alpha >= 12) {
            lclAdjustment = 110; // 1.0x
        }

        // Cálculo Final: FinalUnlock = MaxUnlock * (IDP %) * (LCL Adjust)

        // Aplica el factor IDP (dividiendo por 100)
        uint256 rawUnlock = (_maxUnlock * idpBasePercent) / 100;

        // Aplica el factor LCL (dividiendo por 100)
        uint256 finalUnlock = (rawUnlock * lclAdjustment) / 100;

        return finalUnlock;
    }

    /**
     * @notice Ejecuta el cálculo, desbloquea y acuña tokens al destinatario.
     * @dev Requiere validación del LinealQorum Multisig
     */
    function unlockAndMint(address payable _recipient, uint256 _token, address _tokenAddress, address _milestoneAddress,
        address _linealSwap)
    public
    onlyServers
    whenNotPaused
    {
        bytes32 txHash = _computeActionHash("unlockAndMint", abi.encode(_recipient, _token));
        if (!confirmServers(txHash, "unlockAndMint")) return;
        require(remainingSupply > 0, "Vesting completed");

        uint256 _alpha = _calculateAlpha(_linealSwap, _tokenAddress);
        uint256 _idp = LinealMilestones(_milestoneAddress).idp();

        // 2. Aplicar validación de emisión (Condición LCL)
        require(_alpha >= 93, "LCL: Liquidez insuficiente (alpha < 0.93).");
        // 3. Aplicar validación de desbloqueo (Condición IDP)
        require(_idp >= 66, "IDP: Desempeno bajo (IDP < 0.66).");

        // 4. Calcular el monto final de desbloqueo
        uint256 unlockAmount = _calculateUnlock(_alpha, _idp, maxUnlockPerPeriod);

        // Asegurar que no se exceda el suministro restante
        if (unlockAmount > remainingSupply) {
            unlockAmount = remainingSupply;
        }

        // 5. Liberar tokens desde la reserva
        if (unlockAmount > 0) {
            LinealToken(_tokenAddress).mint(_recipient, unlockAmount);
            LinealRouter(_recipient).distributeRevenue(unlockAmount);
            remainingSupply -= unlockAmount;
        }

        emit UnlockExecuted(unlockAmount, _alpha, _idp);
    }


    /**
     * @dev Compra tokens QORUMS y los quema (Buyback & Burn).
     */
    function _executeBuybackAndBurn(uint256 incomeAmount, address _tokenAddress, address dexRouter, address
        _incomeToken)
    internal {
        address[] memory path = new address[](2);
        path[0] = address(_incomeToken);
        path[1] = address(_tokenAddress);

        uint256[] memory amounts = LinealDex(dexRouter).swapExactTokensForTokens(
            incomeAmount,
            1, // amountOutMin (tolerancia de deslizamiento baja para MVP — revisar antes de producción)
            path,
            address(this),
            block.timestamp
        );

        uint256 qorumsToReturn = amounts[amounts.length - 1];

        if (qorumsToReturn > 0) {
            LinealToken(_tokenAddress).burn(address(this), qorumsToReturn);
            emit BuybackAndBurn(incomeAmount, qorumsToReturn);
        }
    }


    function _calculateAlpha(
        address _linealSwap,
        address _linealToken
    ) internal view returns (uint256 _alpha) {
        (
            uint256 reserveIncome,
            uint256 reserveToken,
            uint256 totalShares
        ) = LinealDex(_linealSwap).getTotalLiquidity();

        (
            uint256 cumulative,
            uint256 timestamp
        ) = LinealDex(_linealSwap).currentPriceCumulative();

        uint256 circulatingSupply =
                                LinealToken(_linealToken).getCirculatingSupply();

        // Evitar divisiones por cero.
        if (
            circulatingSupply == 0 ||
            cumulative == 0 ||
            reserveIncome == 0 ||
            reserveToken == 0
        ) {
            return 0;
        }

        // No calcular alpha con un acumulador TWAP sin un periodo
        // de observación definido.
        timestamp;

        uint256 spotPrice =
            (reserveIncome * 1e18) / reserveToken;

        _alpha = (reserveIncome * 1e18) / circulatingSupply;

        // Variables recuperadas para mantener explícita la interfaz.
        totalShares;
        cumulative;
        spotPrice;
    }
}