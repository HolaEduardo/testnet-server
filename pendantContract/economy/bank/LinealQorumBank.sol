// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../../governance/LinealQorum.sol";
import "../../interfaces/ICLPStablecoin.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
/**
 *
 * @title LinealQorumBank
 * @author NeoQuor - Lineal Qorum Protocol
 * @notice Custodia blindada de activos de reserva para la stablecoin's.
 * Implementa resistencia cuántica y validación de roles administrativos.
 * "Genesis 0: El valor protegido por el tiempo y el consenso."
 */
contract LinealQorumBank is LinealQorum {
    using SafeERC20 for IERC20;
    
    // Institución dueña de este banco
    address public immutable institutionAddress;

    // Sistema de Cuentas: accountId => tokenAddress => balance
    mapping(address => mapping(address => uint256)) public accountBalances;

    address public transactionManager;

    function setTransactionManager(address _manager) external onlyGuardian {
        transactionManager = _manager;
    }

    event TokensDeposited(
        address indexed accountId,
        address indexed tokenAddress,
        address indexed depositor,
        uint256 amount
    );

    event TokensReleased(
        address indexed accountId,
        address indexed tokenAddress,
        address caller,
        address indexed to,
        uint256 amount,
        bytes32 reason
    );

    constructor(
        address[] memory _signers,
        uint256 _required,
        address _guardian,
        address _zkVerifier,
        address _institutionAddress
    ) LinealQorum(_signers, _required, _guardian, _zkVerifier) {
        require(_institutionAddress != address(0), "ReserveBank: Invalid institution");
        institutionAddress = _institutionAddress;
    }

    // Función setToken eliminada para permitir una bóveda multi-activos

    /**
     * @notice Configura el número de firmas requeridas. Requiere MultiSig Post-Cuántico.
     */
    function setRequiredSignatures(uint256 _required) external onlySigner {
        require(_required > 0 && _required <= signers.length, "ReserveBank: invalid threshold");

        bytes32 txHash = _computeActionHash(
            "setRequiredSignatures",
            abi.encode(_required)
        );

        if (_confirmAction(txHash, "setRequiredSignatures")) {
            requiredSignatures = _required;
        }
    }

    /**
     * @notice Deposita tokens en una cuenta (subfondo) específica del banco.
     * @dev El llamador debe haber aprobado previamente el gasto (approve) en el contrato del token.
     */
    function deposit(address accountId, address tokenAddress, uint256 amount) external {
        require(accountId != address(0), "ReserveBank: invalid account");
        require(tokenAddress != address(0), "ReserveBank: invalid token");
        require(amount > 0, "ReserveBank: amount = 0");

        // Transfiere los tokens desde el depositante al banco
        IERC20(tokenAddress).safeTransferFrom(msg.sender, address(this), amount);
        
        // Acredita los fondos a la subcuenta
        accountBalances[accountId][tokenAddress] += amount;

        emit TokensDeposited(accountId, tokenAddress, msg.sender, amount);
    }

    /**
     * @notice Libera tokens desde una cuenta específica de la reserva.
     * Requiere MultiSig Post-Cuántico de los guardianes del banco.
     */
    function release(
        address accountId,
        address tokenAddress,
        address to,
        uint256 amount,
        bytes32 reason
    ) external onlySigner {
        require(accountId != address(0), "ReserveBank: invalid account");
        require(tokenAddress != address(0), "ReserveBank: invalid token");
        require(to != address(0), "ReserveBank: invalid recipient");
        require(amount > 0, "ReserveBank: amount = 0");
        require(accountBalances[accountId][tokenAddress] >= amount, "ReserveBank: insufficient account balance");

        bytes32 txHash = _computeActionHash(
            "release",
            abi.encode(accountId, tokenAddress, to, amount, reason)
        );

        if (_confirmAction(txHash, "release")) {
            // Descuenta de la subcuenta antes de transferir para evitar reentrancia lógica
            accountBalances[accountId][tokenAddress] -= amount;
            
            IERC20(tokenAddress).safeTransfer(to, amount);
            emit TokensReleased(accountId, tokenAddress, msg.sender, to, amount, reason);
        }
    }

    /**
     * @notice Ejecuta la liberación de fondos basada en una transacción validada por el gestor.
     * Solo puede ser llamada por el transactionManager.
     */
    function executeTransactionRelease(bytes32 txId) external {
        require(msg.sender == transactionManager, "ReserveBank: Unauthorized caller");
        
        // Obtener detalles de la transacción desde el gestor
        (
            address to,
            uint256 amount,
            bool executed,
            address fromAccount,
            address tokenAddress
        ) = ILinealTransactions(transactionManager).getTransactionForBank(txId);

        require(executed, "ReserveBank: Transaction not executed in manager");
        require(accountBalances[fromAccount][tokenAddress] >= amount, "ReserveBank: Insufficient balance in subaccount");

        // Descontar balance
        accountBalances[fromAccount][tokenAddress] -= amount;

        // Transferencia Real
        IERC20(tokenAddress).safeTransfer(to, amount);

        emit TokensReleased(fromAccount, tokenAddress, msg.sender, to, amount, txId);
    }

    /**
     * @notice Devuelve el balance actual de una cuenta (subfondo) específica.
     */
    function accountBalance(address accountId, address tokenAddress) external view returns (uint256) {
        return accountBalances[accountId][tokenAddress];
    }

    /**
     * @notice Devuelve el balance total global que el banco custodia de un activo.
     */
    function totalReserveBalance(address tokenAddress) external view returns (uint256) {
        require(tokenAddress != address(0), "ReserveBank: invalid token");
        return IERC20(tokenAddress).balanceOf(address(this));
    }
}

interface ILinealTransactions {
    function getTransactionForBank(bytes32 txId) external view returns (
        address to,
        uint256 amount,
        bool executed,
        address fromAccount,
        address tokenAddress
    );
}
