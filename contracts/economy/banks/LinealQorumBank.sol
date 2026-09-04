// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../../interfaces/IQorumsToken.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable} from "../../../.deps/npm/@openzeppelin/contracts@5.6.1/access/Ownable.sol";
/**
 *
 * @title LinealQorumBank
 * @author NeoQuor - Lineal Qorum Protocol
 * @notice Custodia blindada de activos de reserva para la stablecoin's.
 * Implementa resistencia cuántica y validación de roles administrativos.
 * "Genesis 0: El valor protegido por el tiempo y el consenso."
 */
contract LinealQorumBank is Ownable {
    using SafeERC20 for IERC20;
    // Institución dueña de este banco
    address public immutable institutionAddress;

    // Sistema de Cuentas: accountId (bytes32, coincide con LinealInstitution.subAccountIds) => tokenAddress => balance
    mapping(bytes32 => mapping(address => uint256)) public accountBalances;

    address public transactionManager;

    event TokensDeposited(
        bytes32 indexed accountId,
        address indexed tokenAddress,
        address indexed depositor,
        uint256 amount
    );

    event TokensReleased(
        bytes32 indexed accountId,
        address indexed tokenAddress,
        address caller,
        address indexed to,
        uint256 amount,
        bytes32 reason
    );

    event InternalTransfer(
        bytes32 indexed fromAccount,
        bytes32 indexed toAccount,
        address indexed tokenAddress,
        uint256 amount
    );

    event FundsMovedToSubAccount(bytes32 indexed fromAccount, bytes32 indexed toAccount, uint256 amount);
    event SubAccountCreated(bytes32 indexed accountId, string accountName);
    error InvalidSubAccount();
    error Bank_Unauthorized();
    error Bank_InvalidAccount();
    error Bank_InvalidToken();
    error Bank_ZeroAmount();
    error Bank_InsufficientBalance();

    constructor(
        address _institutionAddress
    ) {
        require(_institutionAddress != address(0), "ReserveBank: Invalid institution");
        Ownable(_institutionAddress);
        institutionAddress = _institutionAddress;
    }

    function createSubAccount(string calldata accountName) external onlyOwner {
        bytes32 txHash = _computeActionHash("createSubAccount", abi.encode(accountName));
        if (confirmMachines(txHash, "createSubAccount")) {
            bytes32 accountId = keccak256(
                abi.encodePacked(accountName, address(this), block.timestamp, subAccountIds.length)
            );
            require(!activeSubAccounts[accountId], "Account ID collision");
            activeSubAccounts[accountId] = true;
            subAccountIds.push(accountId);
            emit SubAccountCreated(accountId, accountName);
        }
    }

    function setTransactionManager(address _manager) external onlyGuardian {
        transactionManager = _manager;
    }

    /**
     * @notice Deposita tokens en una cuenta (subfondo) específica del banco.
     * @dev El llamador debe haber aprobado previamente el gasto (approve) en el contrato del token.
     * @param accountId Identificador de subcuenta (bytes32), generado por LinealInstitution.createSubAccount.
     */
    function deposit(bytes32 accountId, address tokenAddress, uint256 amount) external {
        if (accountId == bytes32(0)) revert Bank_InvalidAccount();
        if (tokenAddress == address(0)) revert Bank_InvalidToken();
        if (amount == 0) revert Bank_ZeroAmount();

        // Transfiere los tokens desde el depositante al banco
        IERC20(tokenAddress).safeTransferFrom(msg.sender, address(this), amount);

        // Acredita los fondos a la subcuenta
        accountBalances[accountId][tokenAddress] += amount;

        emit TokensDeposited(accountId, tokenAddress, msg.sender, amount);
    }

    /**
     * @notice Libera tokens desde una cuenta específica de la reserva hacia el exterior.
     * Requiere MultiSig Post-Cuántico de los guardianes del banco (quorum de máquinas).
     */
    function release(
        bytes32 accountId,
        address tokenAddress,
        address to,
        uint256 amount,
        bytes32 reason
    ) external onlyOwner {
        if (accountId == bytes32(0)) revert Bank_InvalidAccount();
        if (tokenAddress == address(0)) revert Bank_InvalidToken();
        require(to != address(0), "ReserveBank: invalid recipient");
        if (amount == 0) revert Bank_ZeroAmount();
        if (accountBalances[accountId][tokenAddress] < amount) revert Bank_InsufficientBalance();

        bytes32 txHash = _computeActionHash("release", abi.encode(accountId, tokenAddress, to, amount, reason));
        if (!confirmMachines(txHash, "release")) return;

        // Descuenta de la subcuenta antes de transferir para evitar reentrancia lógica
        accountBalances[accountId][tokenAddress] -= amount;

        IERC20(tokenAddress).safeTransfer(to, amount);
        emit TokensReleased(accountId, tokenAddress, msg.sender, to, amount, reason);
    }

    /**
     * @notice Mueve fondos entre dos subcuentas del MISMO banco, sin sacar tokens del contrato.
     * Solo puede ser llamada por la Institución dueña de este banco (que ya exige su propio
     * quorum de signers antes de invocar esta función — ver LinealInstitution.moveFundsToSubAccount).
     * @dev No requiere quorum acá porque el quorum ya se validó en la Institución que llama.
     */
    function internalTransfer(
        bytes32 fromAccount,
        bytes32 toAccount,
        address tokenAddress,
        uint256 amount
    ) external onlyOwner {
        if (msg.sender != institutionAddress) revert Bank_Unauthorized();
        if (fromAccount == bytes32(0) || toAccount == bytes32(0)) revert Bank_InvalidAccount();
        require(fromAccount != toAccount, "ReserveBank: same account");
        if (tokenAddress == address(0)) revert Bank_InvalidToken();
        if (amount == 0) revert Bank_ZeroAmount();
        if (accountBalances[fromAccount][tokenAddress] < amount) revert Bank_InsufficientBalance();

        accountBalances[fromAccount][tokenAddress] -= amount;
        accountBalances[toAccount][tokenAddress] += amount;

        emit InternalTransfer(fromAccount, toAccount, tokenAddress, amount);
    }

    /**
     * @notice Ejecuta la liberación de fondos basada en una transacción validada por el gestor.
     * Solo puede ser llamada por el transactionManager.
     */
    function executeTransactionRelease(bytes32 txId) external onlyOwner {
        require(msg.sender == transactionManager, "ReserveBank: Unauthorized caller");
        (
            address to,
            uint256 amount,
            bool executed,
            bytes32 fromAccount,
            address tokenAddress
        ) = ILinealTransactions(transactionManager).getTransactionForBank(txId);

        require(executed, "ReserveBank: Transaction not executed in manager");
        require(accountBalances[fromAccount][tokenAddress] >= amount, "ReserveBank: Insufficient balance in subaccount");

        accountBalances[fromAccount][tokenAddress] -= amount;

        IERC20(tokenAddress).safeTransfer(to, amount);

        emit TokensReleased(fromAccount, tokenAddress, msg.sender, to, amount, txId);
    }

    /**
     * @notice Devuelve el balance actual de una cuenta (subfondo) específica.
     */
    function accountBalance(bytes32 accountId, address tokenAddress) external view returns (uint256) {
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
        bytes32 fromAccount,
        address tokenAddress
    );
}