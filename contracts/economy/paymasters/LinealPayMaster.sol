// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title LinealQorumBank
 * @author NeoQuor - Lineal Qorum Protocol
 * @notice Custodia de un token ERC20 por subcuentas para una Institución.
 * Cada transferencia interna paga un fee (en bps) que se acredita a la subcuenta de rewards.
 */
contract LinealQorumBank is Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    uint256 public constant BPS_DENOMINATOR = 10000;

    // Institución dueña de este banco
    address public immutable institutionAddress;

    // Token ERC20 que custodia este banco
    IERC20 public immutable token;

    // Porcentaje de fee sobre cada transferencia interna (basis points, base 10000)
    uint256 public immutable rewardsBps;

    // Subcuenta que recibe el fee de rewards
    bytes32 public rewardsAccountId;

    // accountId => balance en unidades del token
    mapping(bytes32 => uint256) public accountBalances;

    mapping(bytes32 => bool) public activeSubAccounts;
    bytes32[] public subAccountIds;

    address public transactionManager;

    // Splitter que reparte los rewards (este banco debe ser su owner)
    address public payMaster;

    event PayMasterSet(address indexed payMaster);
    event RewardsReleased(address indexed payMaster, uint256 amount);
    event TokenDeposited(bytes32 indexed accountId, address indexed depositor, uint256 amount);
    event RewardsFeeCharged(bytes32 indexed fromAccount, bytes32 indexed rewardsAccount, uint256 fee);
    event RewardsAccountSet(bytes32 indexed accountId);
    event TokenReleased(bytes32 indexed accountId, address caller, address indexed to, uint256 amount, bytes32 reason);
    event InternalTransfer(bytes32 indexed fromAccount, bytes32 indexed toAccount, uint256 amount);
    event SubAccountCreated(bytes32 indexed accountId, string accountName);
    event TransactionManagerSet(address indexed manager);

    error InvalidSubAccount();
    error Bank_Unauthorized();
    error Bank_InvalidAccount();
    error Bank_InvalidAddress();
    error Bank_InvalidToken();
    error Bank_InvalidBps();
    error Bank_PayMasterNotSet();
    error Bank_PayMasterTokenMismatch();
    error Bank_NoRewards();
    error Bank_ZeroAmount();
    error Bank_InsufficientBalance();
    error Bank_TransactionNotExecuted();

    /**
     * @param _institutionAddress Dueño del banco.
     * @param _token              Token ERC20 custodiado.
     * @param _rewardsBps         Fee de rewards por transferencia interna (ej. 100 = 1%).
     */
    constructor(
        address _institutionAddress,
        address _token,
        uint256 _rewardsBps
    ) Ownable(_institutionAddress) {
        if (_institutionAddress == address(0)) revert Bank_InvalidAddress();
        if (_token == address(0)) revert Bank_InvalidToken();
        if (_rewardsBps > BPS_DENOMINATOR) revert Bank_InvalidBps();

        institutionAddress = _institutionAddress;
        token = IERC20(_token);
        rewardsBps = _rewardsBps;

        // Subcuenta de rewards creada junto con el banco
        bytes32 id = _createSubAccount("Rewards");
        rewardsAccountId = id;
        emit RewardsAccountSet(id);
    }

    function createSubAccount(string calldata accountName) external onlyOwner returns (bytes32 accountId) {
        return _createSubAccount(accountName);
    }

    function _createSubAccount(string memory accountName) internal returns (bytes32 accountId) {
        accountId = keccak256(
            abi.encodePacked(accountName, address(this), block.timestamp, subAccountIds.length)
        );
        require(!activeSubAccounts[accountId], "Account ID collision");
        activeSubAccounts[accountId] = true;
        subAccountIds.push(accountId);
        emit SubAccountCreated(accountId, accountName);
    }

    /**
     * @notice Cambia la subcuenta que recibe los rewards (debe existir).
     */
    function setRewardsAccount(bytes32 accountId) external onlyOwner {
        if (!activeSubAccounts[accountId]) revert InvalidSubAccount();
        rewardsAccountId = accountId;
        emit RewardsAccountSet(accountId);
    }

    /**
     * @notice Define el LinealPayMaster que reparte los rewards.
     * @dev Debe ser un contrato cuyo INCOME_TOKEN sea el mismo token de este banco.
     * El banco debe ser owner del PayMaster para poder llamar a distributeRevenue.
     */
    function setPayMaster(address _payMaster) external onlyOwner {
        if (_payMaster == address(0) || _payMaster.code.length == 0) revert Bank_InvalidAddress();
        if (ILinealPayMaster(_payMaster).INCOME_TOKEN() != address(token)) revert Bank_PayMasterTokenMismatch();
        payMaster = _payMaster;
        emit PayMasterSet(_payMaster);
    }

    /**
     * @notice Envía todo el balance de la subcuenta de rewards al PayMaster y ejecuta
     * `distributeRevenue` para repartirlo según su distribución.
     */
    function releaseRewards() external onlyOwner nonReentrant {
        address pm = payMaster;
        if (pm == address(0)) revert Bank_PayMasterNotSet();

        uint256 amount = accountBalances[rewardsAccountId];
        if (amount == 0) revert Bank_NoRewards();

        accountBalances[rewardsAccountId] = 0;

        token.safeTransfer(pm, amount);
        ILinealPayMaster(pm).distributeRevenue(amount);

        emit RewardsReleased(pm, amount);
    }

    /**
     * @notice Redefine la distribución del PayMaster (el banco es su owner).
     */
    function setRewardsDistribution(
        address[] calldata accounts,
        uint256[] calldata bpsValues,
        string[] calldata labels
    ) external onlyOwner {
        if (payMaster == address(0)) revert Bank_PayMasterNotSet();
        ILinealPayMaster(payMaster).setDistribution(accounts, bpsValues, labels);
    }

    function pausePayMaster() external onlyOwner {
        if (payMaster == address(0)) revert Bank_PayMasterNotSet();
        ILinealPayMaster(payMaster).pause();
    }

    function unpausePayMaster() external onlyOwner {
        if (payMaster == address(0)) revert Bank_PayMasterNotSet();
        ILinealPayMaster(payMaster).unpause();
    }

    function setTransactionManager(address _manager) external onlyOwner {
        if (_manager == address(0)) revert Bank_InvalidAddress();
        transactionManager = _manager;
        emit TransactionManagerSet(_manager);
    }

    /**
     * @notice Deposita tokens ERC20 en una subcuenta del banco.
     * @dev El depositante debe haber hecho `approve` previamente a este contrato.
     * Se acredita la cantidad realmente recibida (soporta tokens con comisión por transferencia).
     * No cobra fee de rewards.
     */
    function deposit(bytes32 accountId, uint256 amount) external nonReentrant {
        if (!activeSubAccounts[accountId]) revert InvalidSubAccount();
        if (amount == 0) revert Bank_ZeroAmount();

        uint256 balanceBefore = token.balanceOf(address(this));
        token.safeTransferFrom(msg.sender, address(this), amount);
        uint256 received = token.balanceOf(address(this)) - balanceBefore;

        if (received == 0) revert Bank_ZeroAmount();

        accountBalances[accountId] += received;
        emit TokenDeposited(accountId, msg.sender, received);
    }

    /**
     * @notice Libera tokens de una subcuenta hacia el exterior.
     * El quórum ya se valida en LinealInstitution.releaseFromBank.
     */
    function release(
        bytes32 accountId,
        address to,
        uint256 amount,
        bytes32 reason
    ) external onlyOwner nonReentrant {
        if (!activeSubAccounts[accountId]) revert InvalidSubAccount();
        if (to == address(0)) revert Bank_InvalidAddress();
        if (amount == 0) revert Bank_ZeroAmount();
        if (accountBalances[accountId] < amount) revert Bank_InsufficientBalance();

        accountBalances[accountId] -= amount;

        token.safeTransfer(to, amount);

        emit TokenReleased(accountId, msg.sender, to, amount, reason);
    }

    /**
     * @notice Mueve tokens entre dos subcuentas del mismo banco.
     * @dev Cobra `rewardsBps` sobre `amount`: la cuenta destino recibe `amount - fee` y la
     * cuenta de rewards recibe `fee`. No se cobra fee si origen o destino es la cuenta de rewards.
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

        uint256 fee = 0;
        if (fromAccount != rewardsAccountId && toAccount != rewardsAccountId) {
            fee = (amount * rewardsBps) / BPS_DENOMINATOR;
        }

        accountBalances[fromAccount] -= amount;
        accountBalances[toAccount] += amount - fee;

        if (fee > 0) {
            accountBalances[rewardsAccountId] += fee;
            emit RewardsFeeCharged(fromAccount, rewardsAccountId, fee);
        }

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

        token.safeTransfer(to, amount);

        emit TokenReleased(fromAccount, msg.sender, to, amount, txId);
    }

    function accountBalance(bytes32 accountId) external view returns (uint256) {
        return accountBalances[accountId];
    }

    /// @notice Total de tokens que custodia el banco.
    function totalReserveBalance() external view returns (uint256) {
        return token.balanceOf(address(this));
    }
}

interface ILinealPayMaster {
    function INCOME_TOKEN() external view returns (address);
    function distributeRevenue(uint256 incomeAmount) external;
    function setDistribution(
        address[] calldata accounts,
        uint256[] calldata bpsValues,
        string[] calldata labels
    ) external;
    function pause() external;
    function unpause() external;
}

interface ILinealTransactions {
    function getTransactionForBank(bytes32 txId) external view returns (
        address to,
        uint256 amount,
        bool executed,
        bytes32 fromAccount
    );
}
