// SPDX-License-Identifier: UNLICENSEDpragma solidity ^0.8.30;

import "../../../contracts/governance/LinealQorum.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "../interfaces/IQorumsToken.sol";
import "../interfaces/IIncomeToken.sol";
import "../interfaces/IDEXRouter.sol"; // Interfaz para el DEX (ej. Uniswap V2/V3)

/**
 * @title PaymentRouter
 * @notice Distribuye los ingresos de la plataforma (ej. USDC) según las reglas 30/20/30/20.
 * Este contrato debe tener el BURNER_ROLE en QorumsToken.
 */
contract LinealPayMaster is LinealQorum, Pausable {
    
    IQorumsToken public immutable QORUM;
    IIncomeToken public immutable QRM; // Ej. USDC
    IDEXRouter public immutable DEX_ROUTER; 

    // Direcciones de destino
    address public feeSplitter; // Contrato autorizado para enviar fondos
    address public treasuryAddress;
    address public rewardsPoolAddress;
    address public immutable lpPoolAddress; // Dirección del Pool QORUMS/USDC

    // Porcentajes de distribución (Total = 100)
    uint256 private constant PROTOCOL_PERCENT = 34;   // 34% Protocolo.
    uint256 private constant FOUNDER_PERCENT = 33;  // 33% Fundador.
    uint256 private constant CITIZENS_PERCENT = 33;   // 33% Incentivo para usuarios.

    event RevenueDistributed(uint256 incomeAmount, uint256 lpAmount, uint256 buybackAmount, uint256 founderAmount, uint256 rewardsAmount);
    event BuybackAndBurn(uint256 incomeSpent, uint256 qorumsBurned);

    constructor(
        address[] memory _machines,
        uint256 _requiredMachines,
        address[] memory _institutions,
        uint256 _requiredInstitutions,
        address[] memory _humans,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum,
        address _qorumsTokenAddress,
        address _incomeTokenAddress,
        address _rewardsPoolAddress,
        address _dexRouterAddress, 
        address _lpPoolAddress // El pool de liquidez
    ) LinealQorum(_machines, _requiredMachines, _institutions, _requiredInstitutions, _humans, _requiredHumans, _recoveryQuorum) {
        require(LP_PERCENT + BUYBACK_PERCENT + FOUNDER_PERCENT + REWARDS_PERCENT == 100, "Invalid percentages");
        
        QORUMS = IQorumsToken(_qorumsTokenAddress);
        INCOME_TOKEN = IIncomeToken(_incomeTokenAddress);
        DEX_ROUTER = IDEXRouter(_dexRouterAddress);
        
        founderAddress = msg.sender;
        rewardsPoolAddress = _rewardsPoolAddress;
        lpPoolAddress = _lpPoolAddress;
        
        // El ADMIN debe haber otorgado el BURNER_ROLE a este contrato en QorumsToken.sol
        // El ADMIN debe haber dado allowance a este contrato para gastar el INCOME_TOKEN en el DEX Router
    }

    // --- SEGURIDAD Y ADMINISTRACIÓN MULTISIG ---
    
    function setFeeSplitter(address _feeSplitter) public onlySigner {
        bytes32 txHash = keccak256(abi.encodePacked("setFeeSplitter", _feeSplitter, actionNonce["setFeeSplitter"]));
        if (_confirmAction(txHash, "setFeeSplitter")) {
            feeSplitter = _feeSplitter;
        }
    }

    function pause() public onlySigner { 
        bytes32 txHash = keccak256(abi.encodePacked("pause", actionNonce["pause"]));
        if (_confirmAction(txHash, "pause")) {
            _pause(); 
        }
    }
    
    function unpause() public onlySigner { 
        bytes32 txHash = keccak256(abi.encodePacked("unpause", actionNonce["unpause"]));
        if (_confirmAction(txHash, "unpause")) {
            _unpause(); 
        }
    }
    
    /**
     * @notice Permite a los guardianes aprobar al DEXRouter para gastar INCOME_TOKEN
     * @dev Necesario para que _executeBuybackAndBurn pueda hacer swaps
     */
    function approveDEXRouter(uint256 amount) public onlySigner {
        bytes32 txHash = keccak256(abi.encodePacked("approveDEXRouter", amount, actionNonce["approveDEXRouter"]));
        if (_confirmAction(txHash, "approveDEXRouter")) {
            INCOME_TOKEN.approve(address(DEX_ROUTER), amount);
        }
    }
    
    // --- LÓGICA CENTRAL DE DISTRIBUCIÓN ---

    /**
     * @notice Recibe una cantidad de tokens de ingreso y ejecuta la distribución.
     * @dev Asume que los tokens de ingreso ya han sido transferidos al PaymentRouter,
     * usualmente desde el FeeSplitter o directamente por el Admin.
     */
    function distributeRevenue(uint256 incomeAmount) public whenNotPaused {
        require(msg.sender == feeSplitter, "PaymentRouter: Only authorized FeeSplitter");
        
        // 1. Verificar saldo y pre-cálculo
        require(INCOME_TOKEN.balanceOf(address(this)) >= incomeAmount, "Insufficient income balance");

        uint256 lpAmount = (incomeAmount * LP_PERCENT) / 100;
        uint256 buybackAmount = (incomeAmount * CREATOR_FEE) / 100;
        uint256 treasuryAmount = (incomeAmount * FOUNDER_PERCENT) / 100;
        uint256 rewardsAmount = (incomeAmount * REWARDS_PERCENT) / 100;

        // 2. Ejecutar las acciones
        _addLiquidity(lpAmount);        // 30%
        _executeBuybackAndBurn(buybackAmount); // 20%
        _sendToTreasury(treasuryAmount); // 30%
        _sendToRewards(rewardsAmount);   // 20%

        emit RevenueDistributed(incomeAmount, lpAmount, buybackAmount, treasuryAmount, rewardsAmount);
    }

    // --- FUNCIONES INTERNAS ---

    /**
     * @dev Inyección directa del 30% al Pool de Liquidez (Línea 1 del doc.).
     */
    function _addLiquidity(uint256 incomeAmount) internal {
        // En la práctica: Se envía el USDC a la dirección del pool (ej. Uniswap V3 Pool)
        // para reforzar el lado de la liquidez USDC.
        INCOME_TOKEN.transfer(lpPoolAddress, incomeAmount); 
    }

    /**
     * @dev Compra tokens QORUMS y los quema (Buyback & Burn).
     */
    function _executeBuybackAndBurn(uint256 incomeAmount) internal {
        // 1. Aprobación y Swap: USDC -> QORUMS
        // El router debe tener allowance para gastar el INCOME_TOKEN
        
        address[] memory path = new address[](2);
        path[0] = address(INCOME_TOKEN);
        path[1] = address(QORUMS);

        // Swap: gastar 'incomeAmount' de USDC por la máxima cantidad de QORUMS posible (amountOutMin = 1)
        uint256[] memory amounts = DEX_ROUTER.swapExactTokensForTokens(
            incomeAmount,
            1, // amountOutMin (tolerancia de deslizamiento baja para MVP)
            path,
            address(this), // Los QORUMS resultantes van a este contrato
            block.timestamp // Deadline: transacción debe ser minada en este bloque
        );

        uint256 qorumsToReturn = amounts[amounts.length - 1];
        
        // 2. Retornar QORUMS a la reserva (simula "burn" retirando de circulación)
        if (qorumsToReturn > 0) {
            // Transferir los QORUMS comprados a la wallet de reserva
            // Esto retira los tokens de circulación sin cambiar el supply total
            QORUMS.returnToReserve(qorumsToReturn);
            emit BuybackAndBurn(incomeAmount, qorumsToReturn);
        }
    }

    /**
     * @dev Envía el 30% a la Tesorería Operativa.
     */
    function _sendToTreasury(uint256 incomeAmount) internal {
        INCOME_TOKEN.transfer(treasuryAddress, incomeAmount);
    }

    /**
     * @dev Envía el 20% al Rewards Pool.
     */
    function _sendToRewards(uint256 incomeAmount) internal {
        INCOME_TOKEN.transfer(rewardsPoolAddress, incomeAmount);
    }

     receive() external payable {}
}