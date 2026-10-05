// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title LinealQorumBank
 * @author NeoQuor - Lineal Qorum Protocol
 * @notice Custodia de ETH por subcuentas para una Institución.
 */
contract LinealQorumBank is Ownable, ReentrancyGuard {
    // Institución dueña de este banco
    address public immutable institutionAddress;

    // accountId => balance en wei
    mapping(bytes32 => uint256) public accountBalances;

    mapping(bytes32 => bool) public activeSubAccounts;
    bytes32[] public subAccountIds;

    address public transactionManager;

    event EthDeposited(bytes32 indexed accountId, address indexed depositor, uint256 amount);
    event EthReleased(bytes32 indexed accountId, address caller, address indexed to, uint256 amount, bytes32 reason);
    event InternalTransfer(bytes32 indexed fromAccount, bytes32 indexed toAccount, uint256 amount);
    event SubAccountCreated(bytes32 indexed accountId, string accountName);
    event TransactionManagerSet(address indexed manager);

    error InvalidSubAccount();
    error Bank_Unauthorized();
    error Bank_InvalidAccount();
    error Bank_InvalidAddress();
    error Bank_ZeroAmount();
    error Bank_InsufficientBalance();
    error Bank_TransferFailed();
    error Bank_TransactionNotExecuted();

    constructor(address _institutionAddress) Ownable(_institutionAddress) {
        if (_institutionAddress == address(0)) revert Bank_InvalidAddress();
        institutionAddress = _institutionAddress;
    }

    function createSubAccount(string calldata accountName) external onlyOwner returns (bytes32 accountId) {
        accountId = keccak256(
            abi.encodePacked(accountName, address(this), block.timestamp, subAccountIds.length)
        );
        require(!activeSubAccounts[accountId], "Account ID collision");
        activeSubAccounts[accountId] = true;
        subAccountIds.push(accountId);
        emit SubAccountCreated(accountId, accountName);
    }

    function setTransactionManager(address _manager) external onlyOwner {
        if (_manager == address(0)) revert Bank_InvalidAddress();
        transactionManager = _manager;
        emit TransactionManagerSet(_manager);
    }

    /**
     * @notice Deposita ETH (msg.value) en una subcuenta del banco.
     */
    function deposit(bytes32 accountId) external payable {
        if (!activeSubAccounts[accountId]) revert InvalidSubAccount();
        if (msg.value == 0) revert Bank_ZeroAmount();

        accountBalances[accountId] += msg.value;
        emit EthDeposited(accountId, msg.sender, msg.value);
    }

    /**
     * @notice Libera ETH de una subcuenta hacia el exterior.
     * El quórum ya se valida en LinealInstitution.releaseFromBank.
     */
    function release(
        bytes32 accountId,
        address payable to,
        uint256 amount,
        bytes32 reason
    ) external onlyOwner nonReentrant {
        if (!activeSubAccounts[accountId]) revert InvalidSubAccount();
        if (to == address(0)) revert Bank_InvalidAddress();
        if (amount == 0) revert Bank_ZeroAmount();
        if (accountBalances[accountId] < amount) revert Bank_InsufficientBalance();

        accountBalances[accountId] -= amount;

        (bool ok, ) = to.call{value: amount}("");
        if (!ok) revert Bank_TransferFailed();

        emit EthReleased(accountId, msg.sender, to, amount, reason);
    }

    /**
     * @notice Mueve ETH entre dos subcuentas del mismo banco.
     */
    function internalTransfer(
        bytes32 fromAccount,
        bytes32 toAccount,
        uint256 amount
    ) external onlyOwner {
        if (!activeSubAccounts[fromAccount] || !activeSubAccounts[toAccount]) revert InvalidSubAccount();
        require(fromAccount != toAccount, "ReserveBank: same account");
        if (amount == 0) revert Bank_ZeroAmount();
        if (accountBalances[fromAccount] < amount) revert Bank_InsufficientBalance();

        accountBalances[fromAccount] -= amount;
        accountBalances[toAccount] += amount;

        emit InternalTransfer(fromAccount, toAccount, amount);
    }

    /**
     * @notice Ejecuta la liberación basada en una transacción validada por el gestor.
     * Solo puede ser llamada por el transactionManager.
     */
    function executeTransactionRelease(bytes32 txId) external nonReentrant {
        if (msg.sender != transactionManager) revert Bank_Unauthorized();

        (address to, uint256 amount, bool executed, bytes32 fromAccount) =
                                ILinealTransactions(transactionManager).getTransactionForBank(txId);

        if (!executed) revert Bank_TransactionNotExecuted();
        if (to == address(0)) revert Bank_InvalidAddress();
        if (accountBalances[fromAccount] < amount) revert Bank_InsufficientBalance();

        accountBalances[fromAccount] -= amount;

        (bool ok, ) = payable(to).call{value: amount}("");
        if (!ok) revert Bank_TransferFailed();

        emit EthReleased(fromAccount, msg.sender, to, amount, txId);
    }

    function accountBalance(bytes32 accountId) external view returns (uint256) {
        return accountBalances[accountId];
    }

    /// @notice ETH total que custodia el banco.
    function totalReserveBalance() external view returns (uint256) {
        return address(this).balance;
    }
}

interface ILinealTransactions {
    function getTransactionForBank(bytes32 txId) external view returns (
        address to,
        uint256 amount,
        bool executed,
        bytes32 fromAccount
    );
}