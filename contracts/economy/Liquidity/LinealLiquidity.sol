// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../../governance/LinealQorum.sol";
import "../../institution/LinealInstitution.sol";
import "../paymasters/LinealRouter.sol";
import "../token/LinealToken.sol";
import "./LinealDex.sol";
import "./LinealMilestones.sol";
import "./LinealSeed.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import {LinealBank} from "../banks/LinealBank.sol";

/**
 * @title Lineal Liquidity by Lineal Qorum Protocol
 * @notice
 */
contract LinealLiquidity is LinealQorum, Pausable {

    LinealToken public immutable qorumToken;
    LinealBank public immutable institutionalBank;
    LinealInstitution public immutable institutionAddress;
    uint256 public initialPriceToken;
    uint256 public initialPriceNft;
    bool public isSeedLaunched = false;
    bool public isPreSeedLaunched = false;

    event UnlockExecuted(uint256 amount, uint256 alpha, uint256 idp);
    event BuybackAndBurn(uint256 incomeSpent, uint256 qorumsBurned);

    constructor(
        address _institutionAddress,
        address _bankAddress,
        address[] memory _machines,
        address[] memory _institutions,
        address[] memory _humans,
        uint256 _requiredMachines,
        uint256 _requiredInstitutions,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum
    ) LinealQorum(
    _machines,
    _requiredMachines,
    _institutions,
    _requiredInstitutions,
    _humans,
    _requiredHumans,
    _recoveryQuorum) {
        institutionalBank = LinealBank(_bankAddress);
        institutionAddress = LinealInstitution(_institutionAddress);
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

    function launchSeed(
        address _linealSeed
    ) external onlyServers {
        require(isSeedLaunched == false, "Launched");
        bytes32 txHash = _computeActionHash("launchSeed",
            abi.encode(
                _linealSeed
            ));
        if (!confirmServers(txHash, "launchSeed")) return;
        address linealToken = institutionAddress.linealCoin();
        uint256 totalTokenSale = LinealSeed(_linealSeed).totalTokenSale();
        LinealToken(linealToken).approve(_linealSeed, totalTokenSale);
        LinealToken(linealToken).transfer(_linealSeed, totalTokenSale);
        isSeedLaunched = true;
    }

    function launchPreSeed(uint256 totalAmount, uint256 _initialPriceToken, uint256 _initialPriceNft
    ) external onlyServers {
        require(isPreSeedLaunched == false, "Launched");
        bytes32 txHash = _computeActionHash("launchPreSeed",
            abi.encode(totalAmount));
        if (!confirmServers(txHash, "launchPreSeed")) return;
        bytes32 institutionalId = institutionAddress.institutionAccountId();
        address linealToken = institutionAddress.linealCoin();
        initialPriceToken = _initialPriceToken;
        initialPriceNft = _initialPriceNft;
        LinealToken(linealToken).approve(address(institutionalBank), totalAmount * 1e18);
        institutionalBank.deposit(institutionalId, linealToken, totalAmount * 1e18);
        isPreSeedLaunched = true;
    }

    function withdrawUnsoldTokens(address _linealSeed) external onlyServers {
        bytes32 txHash = _computeActionHash("withdrawUnsoldTokens", abi.encode(_linealSeed));
        if (!confirmServers(txHash, "withdrawUnsoldTokens")) return;
        LinealToken saleToken = LinealSeed(_linealSeed).saleToken();
        LinealSeed(_linealSeed).withdrawUnsoldTokens();
        uint256 balance = saleToken.balanceOf(address (this));
        bytes32 id = institutionAddress.institutionAccountId();
        institutionalBank.deposit(id, address(saleToken), balance);
    }
    // --- LÓGICA CENTRAL LCL/IDP (CALCULADORA) ---

    /**
     * @notice Implementa la lógica LCL/IDP del documento técnico.
     * @param _alpha Índice Alpha.
     * @param _idp Índice IDP.
     */
// --- LÓGICA CENTRAL LCL / IDP (CORREGIDA) ---

    /**
     * @notice Implementa la lógica LCL/IDP del documento técnico con precisión escalada.
     * @param _alpha Índice Alpha escalado a 18 decimales (ej. 0.93 = 93e16).
     * @param _idp Índice IDP (porcentaje de desempeño 0-100+).
     * @param _baseEmission Emisión base propuesta para el ciclo.
     */
    function _calculateUnlock(uint256 _baseEmission, uint256 _alpha, uint256 _idp)
        internal
        pure
        returns (uint256)
        {
            // 1. Componente IDP (Porcentaje Base de Desbloqueo)
            uint256 idpBasePercent;
            if (_idp >= 100) {
                idpBasePercent = 75; // 75%
            } else if (_idp > 66) {
                idpBasePercent = 30; // 30%
            } else {
                idpBasePercent = 0;
            }

            // 2. Componente LCL (Factor de Ajuste basado en el documento técnico)
            // Umbrales escalados a 18 decimales: 0.93 = 93e16 | 1.2 = 120e16
            uint256 lclAdjustment = 100; // Neutro (1.0x representado como 100)

            if (_alpha < 93e16) {
                lclAdjustment = 50;  // Reduce emisión al 50% por debajo del umbral de seguridad (alpha < 0.93)
            } else if (_alpha >= 120e16) {
                lclAdjustment = 110; // Aumenta un 10% si la liquidez supera 1.2[cite: 55]
            }

            // 3. Cálculo Final evitando pérdida por división entera: (Base * IDP% * LCL%) / 10000
            // idpBasePercent está en base 100 y lclAdjustment en base 100 -> 100 * 100 = 10000
            uint256 finalUnlock = (_baseEmission * idpBasePercent * lclAdjustment) / 10000;

            return finalUnlock;
        }

    function unlockAndMint(
        address payable _recipient,
        uint256 _baseEmissionAmount,
        address _tokenAddress,
        address _milestoneAddress,
        address _linealSwap,
        address _incomeToken,
        uint256 _availableIncomeForBuyback
    )
    public
    onlyServers
    whenNotPaused
    {
        bytes32 txHash = _computeActionHash("unlockAndMint", abi.encode(_recipient, _baseEmissionAmount));
        if (!confirmServers(txHash, "unlockAndMint")) return;

        uint256 _alpha = _calculateAlpha(_linealSwap, _tokenAddress);
        uint256 _idp = LinealMilestones(_milestoneAddress).idp();

        // 1. Ejecutar política de defensa LCL de forma interna si Alpha es bajo
        if (_alpha < 93e16) {
            _enforceLCLPolicy(_linealSwap, _tokenAddress, _incomeToken, _availableIncomeForBuyback);
        }

        // 2. Validaciones estrictas de emisión y desempeño
        require(_alpha >= 93e16, "LCL: Liquidez insuficiente (alpha < 0.93).");
        require(_idp >= 66, "IDP: Desempeno bajo (IDP < 0.66).");

        // 3. Calcular el monto final de desbloqueo con la escala corregida
        uint256 unlockAmount = _calculateUnlock(_baseEmissionAmount, _alpha, _idp);

        // 4. Liberar tokens si el resultado es mayor a cero
        if (unlockAmount > 0) {
            LinealToken(_tokenAddress).mint(_recipient, unlockAmount);
            LinealRouter(_recipient).distributeRevenue(unlockAmount);
        }

        emit UnlockExecuted(unlockAmount, _alpha, _idp);
    }

    /**
     * @notice Controlador LCL interno: evalúa Alpha y usa el balance del propio contrato como reserva para Buyback & Burn.
     */
    function _enforceLCLPolicy(
        address _linealSwap,
        address _tokenAddress,
        address _incomeToken
    ) internal {
        uint256 _alpha = _calculateAlpha(_linealSwap, _tokenAddress);

        // Si Alpha cae por debajo del umbral crítico (0.93 escalado a 18 decimales: 93e16)[cite: 15]
        if (_alpha < 93e16) {
            // El contrato mismo es la reserva, consultamos su propio balance disponible
            uint256 contractBalance = IERC20(_incomeToken).balanceOf(address(this));

            if (contractBalance > 0) {
                // Opcional: puedes definir un porcentaje de uso del balance (ej. 5% como especifica el LCL Controller en el paper)[cite: 13, 14]
                // o usar el total disponible según la severidad de la caída.
                uint256 incomeToSpend = (contractBalance * 5) / 100; // 5% de la reserva disponible

                if (incomeToSpend > 0) {
                    _executeBuybackAndBurn(incomeToSpend, _tokenAddress, _linealSwap, _incomeToken);
                }
            }
        }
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