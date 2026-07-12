// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../governance/LinealQorum.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "../interfaces/IIncomeToken.sol";
import "./paymasters/LinealPayMaster.sol"; // Para interactuar con el router
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title FeeSplitter
 * @notice Recoge los ingresos brutos de los productos del ecosistema y los envía
 * al PaymentRouter para su distribución (30/20/30/20).
 * Este es el contrato que los productos (ej: VaultFactory) llaman para pagar tarifas.
 */
contract LinealRewardsRouter is LinealQorum, ReentrancyGuard {
    
    // El token de ingreso principal (ej. USDC, IIncomeToken)
    IIncomeToken public immutable INCOME_TOKEN; 
    
    // Dirección del PaymentRouter que ejecuta la distribución de ingresos
    // El tipo debe ser 'PaymentRouter' (contrato) o 'address payable'
    LinealPayMaster public immutable paymentRouter; // Ahora es immutable
    
    // Registro de productos autorizados para depositar tarifas
    mapping(address => bool) public isProductSender;

    event FeesCollected(address indexed sender, uint256 amount);
    event ProductSenderAdded(address indexed sender);
    event ProductSenderRevoked(address indexed sender);
    
    constructor(
        address[] memory _signers,
        uint256 _required,
        address _guardian,
        address _zkVerifier,
        address _incomeTokenAddress,
        address payable _paymentRouterAddress // <--- CORRECCIÓN 1: Se requiere 'address payable'
    ) LinealQorum(_signers, _required, _guardian, _zkVerifier) {
        
        INCOME_TOKEN = IIncomeToken(_incomeTokenAddress);
        // CORRECCIÓN 2: El tipo de dirección 'address payable' permite la conversión al tipo de contrato
        paymentRouter = LinealPayMaster(_paymentRouterAddress);
    }

    /**
     * @notice Permite a un contrato de producto enviar tarifas y dispara la distribución.
     * @param amount La cantidad de INCOME_TOKEN a distribuir.
     */
    function collectAndRouteFees(uint256 amount) public nonReentrant {
        require(isProductSender[msg.sender], "FeeSplitter: Unauthorized product");
        
        // 1. Transferir los tokens al FeeSplitter desde el contrato de producto
        // Asume que el contrato que llama ya tiene los tokens y otorga allowance
        // bool success = INCOME_TOKEN.transfer(msg.sender, address(this), amount);
        // bool success = INCOME_TOKEN.transfer(address(paymentRouter), amount);

        // require(success, "Transfer failed");

        // 2. Ejecutar la distribución a través del PaymentRouter
        // Transferir los tokens al PaymentRouter. 
        // Nota: Si la transferencia falla aquí, se revertirá toda la transacción.
        INCOME_TOKEN.transfer(address(paymentRouter), amount);
        
        // 3. Llamar a la función de distribución en el PaymentRouter
        // Asumimos que el FeeSplitter tiene el DEFAULT_ADMIN_ROLE del PaymentRouter
        paymentRouter.distributeRevenue(amount); 
        
        emit FeesCollected(msg.sender, amount);
    }

    /**
     * @notice Función CRÍTICA que el VAULTFACTORY llama para dar permisos a un nuevo Vault.
     * @param _sender Dirección del nuevo contrato Vault.
     */
    function grantProductSenderRole(address _sender) public onlySigner {
        bytes32 txHash = keccak256(abi.encodePacked("grantProductSenderRole", _sender, actionNonce["grantProductSenderRole"]));
        if (_confirmAction(txHash, "grantProductSenderRole")) {
            isProductSender[_sender] = true;
            emit ProductSenderAdded(_sender);
        }
    }

    /**
     * @notice Revoca los permisos de un producto para enviar tarifas.
     */
    function revokeProductSenderRole(address _sender) public onlySigner {
        bytes32 txHash = keccak256(abi.encodePacked("revokeProductSenderRole", _sender, actionNonce["revokeProductSenderRole"]));
        if (_confirmAction(txHash, "revokeProductSenderRole")) {
            isProductSender[_sender] = false;
            emit ProductSenderRevoked(_sender);
        }
    }
}