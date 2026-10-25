// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "../token/LinealToken.sol";

/**
 * @title LinealBank
 * @author NeoQuor - Lineal Qorum Protocol
 * @notice Custodia de un token ERC20 por subcuentas para una Institución.
 * Cada transferencia interna paga un fee (en bps) que se acredita a la subcuenta de rewards.
 * Las cuentas personales de ciudadanos solo pueden ser movidas por su dueño.
 */
contract LinealBank is Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    uint256 public constant BPS_DENOMINATOR = 10000;

    // Institución dueña de este banco
    address public immutable institutionAddress;
    LinealToken public immutable qorumTokenAddress;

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

    // accountId => true si es la cuenta personal de un ciudadano (la directiva no puede moverla)
    mapping(bytes32 => bool) public personalAccount;

    address public transactionManager;

    event TokenDeposited(bytes32 indexed accountId, address indexed depositor, uint256 amount);
    event RewardsFeeCharged(bytes32 indexed fromAccount, bytes32 indexed rewardsAccount, uint256 fee);
    event RewardsAccountSet(bytes32 indexed accountId);
    event TokenReleased(bytes32 indexed accountId, address caller, address indexed to, uint256 amount, bytes32 reason);
    event InternalTransfer(bytes32 indexed fromAccount, bytes32 indexed toAccount, uint256 amount);
    event SubAccountCreated(bytes32 indexed accountId, string accountName);
    event PersonalAccountCreated(bytes32 indexed accountId);
    event TransactionManagerSet(address indexed manager);
    event CitizenTransfer(
        address indexed citizen,
        bytes32 indexed fromAccount,
        bytes32 indexed toAccount,
        uint256 amount
    );
    event BankTransfer(
        bytes32 indexed fromAccount,
        address indexed destBank,
        bytes32 indexed toAccount,
        uint256 amount,
        uint256 fee
    );

    error InvalidSubAccount();
    error Bank_Unauthorized();
    error Bank_InvalidAccount();
    error Bank_InvalidAddress();
    error Bank_InvalidToken();
    error Bank_InvalidBps();
    error Bank_ZeroAmount();
    error Bank_InsufficientBalance();
    error Bank_TransactionNotExecuted();
    error Bank_IdentityNotLinked();
    error Bank_NoAccount();
    error Bank_PersonalAccount();
    error Bank_TokenMismatch();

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

    // ───────────── Creación de cuentas ─────────────

    /// @notice Crea una subcuenta de la institución (movible por el quórum).
    function createSubAccount(string calldata accountName) external onlyOwner returns (bytes32 accountId) {
        return _createSubAccount(accountName);
    }

    /// @notice Crea la cuenta personal de un ciudadano (solo su dueño puede moverla).
    function createCitizenAccount(string calldata accountName) external onlyOwner returns (bytes32 accountId) {
        accountId = _createSubAccount(accountName);
        personalAccount[accountId] = true;
        emit PersonalAccountCreated(accountId);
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

    // ───────────── Configuración ─────────────

    /**
     * @notice Cambia la subcuenta que recibe los rewards (debe existir y no ser personal).
     */
    function setRewardsAccount(bytes32 accountId) external onlyOwner {
        if (!activeSubAccounts[accountId]) revert InvalidSubAccount();
        if (personalAccount[accountId]) revert Bank_PersonalAccount();
        rewardsAccountId = accountId;
        emit RewardsAccountSet(accountId);
    }

    function setTransactionManager(address _manager) external onlyOwner {
        if (_manager == address(0)) revert Bank_InvalidAddress();
        transactionManager = _manager;
        emit TransactionManagerSet(_manager);
    }

    // ───────────── Depósitos ─────────────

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

    // ───────────── Retiros ─────────────

    /**
     * @notice Libera tokens de una subcuenta de la institución hacia el exterior.
     * El quórum ya se valida en LinealInstitution.releaseFromBank.
     * No puede usarse sobre cuentas personales de ciudadanos.
     */
    function release(
        bytes32 accountId,
        address to,
        uint256 amount,
        bytes32 reason
    ) external onlyOwner nonReentrant {
        if (!activeSubAccounts[accountId]) revert InvalidSubAccount();
        if (personalAccount[accountId]) revert Bank_PersonalAccount();
        _release(accountId, to, amount, reason);
    }

    /// @notice El ciudadano retira desde SU subcuenta hacia cualquier address.
    function releaseFromMyAccount(address to, uint256 amount) external nonReentrant {
        bytes32 accountId = accountOf(msg.sender);
        _release(accountId, to, amount, bytes32("citizen"));
    }

    function _release(
        bytes32 accountId,
        address to,
        uint256 amount,
        bytes32 reason
    ) internal {
        if (to == address(0)) revert Bank_InvalidAddress();
        if (amount == 0) revert Bank_ZeroAmount();
        if (accountBalances[accountId] < amount) revert Bank_InsufficientBalance();

        accountBalances[accountId] -= amount;

        token.safeTransfer(to, amount);

        emit TokenReleased(accountId, msg.sender, to, amount, reason);
    }

    // ───────────── Transferencias internas ─────────────

    /**
     * @notice Mueve tokens entre dos subcuentas, ordenado por la Institución (multisig).
     * @dev Cobra `rewardsBps` sobre `amount`: la cuenta destino recibe `amount - fee` y la
     * cuenta de rewards recibe `fee`. No se cobra fee si origen o destino es la cuenta de rewards.
     * El origen no puede ser una cuenta personal.
     */
    function internalTransfer(
        bytes32 fromAccount,
        bytes32 toAccount,
        uint256 amount
    ) external onlyOwner {
        if (personalAccount[fromAccount]) revert Bank_PersonalAccount();
        _internalTransfer(fromAccount, toAccount, amount);
    }

    /**
     * @notice El ciudadano mueve fondos desde SU subcuenta (la de su perfil NFT).
     * @dev Aplica el mismo fee de rewards que `internalTransfer`.
     */
    function moveFromMyAccount(bytes32 toAccount, uint256 amount) external nonReentrant {
        bytes32 fromAccount = accountOf(msg.sender);
        _internalTransfer(fromAccount, toAccount, amount);
        emit CitizenTransfer(msg.sender, fromAccount, toAccount, amount);
    }

    /// @notice Subcuenta del perfil de `wallet`, leída desde LinealCitizens.
    function accountOf(address wallet) public view returns (bytes32) {
        address identity = IInstitutionIdentity(institutionAddress).getIdentity();
        if (identity == address(0)) revert Bank_IdentityNotLinked();
        bytes32 id = ICitizensAccounts(identity).subAccountOf(wallet);
        if (id == bytes32(0)) revert Bank_NoAccount();
        return id;
    }

    function _internalTransfer(
        bytes32 fromAccount,
        bytes32 toAccount,
        uint256 amount
    ) internal {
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

    // ───────────── Transferencias entre bancos ─────────────

    /**
     * @notice Envía fondos de una subcuenta de ESTE banco a una subcuenta de OTRO banco.
     * @dev Ordenado por la Institución (multisig). El otro banco debe custodiar el MISMO token.
     * Se cobra el mismo fee de rewards que en una transferencia interna (queda en este banco);
     * el banco destino recibe `amount - fee` mediante su `deposit`, que acredita lo realmente
     * recibido. No requiere ningún cambio ni permiso en el banco destino.
     * El origen no puede ser una cuenta personal.
     * @param fromAccount Subcuenta de origen en este banco.
     * @param destBank    Dirección del contrato LinealQorumBank destino.
     * @param toAccount   Subcuenta de destino en `destBank`.
     * @param amount      Monto bruto a debitar de `fromAccount`.
     */
    function transferToBank(
        bytes32 fromAccount,
        address destBank,
        bytes32 toAccount,
        uint256 amount
    ) external onlyOwner nonReentrant {
        if (destBank == address(0) || destBank == address(this)) revert Bank_InvalidAddress();
        if (!activeSubAccounts[fromAccount]) revert InvalidSubAccount();
        if (personalAccount[fromAccount]) revert Bank_PersonalAccount();
        if (amount == 0) revert Bank_ZeroAmount();
        if (accountBalances[fromAccount] < amount) revert Bank_InsufficientBalance();
        if (IBankDeposit(destBank).token() != address(token)) revert Bank_TokenMismatch();

        uint256 fee = 0;
        if (fromAccount != rewardsAccountId) {
            fee = (amount * rewardsBps) / BPS_DENOMINATOR;
        }
        uint256 net = amount - fee;
        if (net == 0) revert Bank_ZeroAmount();

        // Efectos primero
        accountBalances[fromAccount] -= amount;
        if (fee > 0) {
            accountBalances[rewardsAccountId] += fee;
            emit RewardsFeeCharged(fromAccount, rewardsAccountId, fee);
        }

        // Interacción: aprobar solo `net`, depositar en el banco destino y limpiar la aprobación
        token.forceApprove(destBank, net);
        IBankDeposit(destBank).deposit(toAccount, net);
        token.forceApprove(destBank, 0);

        emit BankTransfer(fromAccount, destBank, toAccount, amount, fee);
    }

    // ───────────── Gestor de transacciones ─────────────

    /**
     * @notice Ejecuta la liberación basada en una transacción validada por el gestor.
     * Solo puede ser llamada por el transactionManager.
     * No puede mover fondos de cuentas personales.
     */
    function executeTransactionRelease(bytes32 txId) external nonReentrant {
        if (msg.sender != transactionManager) revert Bank_Unauthorized();

        (address to, uint256 amount, bool executed, bytes32 fromAccount) =
                                ILinealTransactions(transactionManager).getTransactionForBank(txId);

        if (!executed) revert Bank_TransactionNotExecuted();
        if (personalAccount[fromAccount]) revert Bank_PersonalAccount();
        if (to == address(0)) revert Bank_InvalidAddress();
        if (accountBalances[fromAccount] < amount) revert Bank_InsufficientBalance();

        accountBalances[fromAccount] -= amount;

        token.safeTransfer(to, amount);

        emit TokenReleased(fromAccount, msg.sender, to, amount, txId);
    }

    // ───────────── Vistas ─────────────

    function accountBalance(bytes32 accountId) external view returns (uint256) {
        return accountBalances[accountId];
    }

    /// @notice Total de tokens que custodia el banco.
    function totalReserveBalance() external view returns (uint256) {
        return token.balanceOf(address(this));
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

/// @notice Mínima interfaz de LinealInstitution para resolver la identidad vinculada.
interface IInstitutionIdentity {
    function getIdentity() external view returns (address);
}

/// @notice Mínima interfaz de LinealCitizens para resolver la subcuenta de un perfil.
interface ICitizensAccounts {
    function subAccountOf(address wallet) external view returns (bytes32);
}

/// @notice Mínima interfaz de otro LinealQorumBank para recibir fondos.
interface IBankDeposit {
    function token() external view returns (address);
    function deposit(bytes32 accountId, uint256 amount) external;
}
