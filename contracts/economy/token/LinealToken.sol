// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "../../governance/LinealQorum.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title LinealToken - NeoQuor
 * @notice Stablecoin regulada respaldada 1:1 moneda FIAT
 *
 * CUMPLIMIENTO REGULATORIO Y COMPLIANCE:
 * - Gobernanza MultiSig de 3 capas integrada con LinealQorum
 * - Sistema KYC/AML mediante Whitelist y Blacklist
 * - Pausabilidad de emergencia
 * - Límites de transacción diaria para transferencia, mint y burn
 * - Recuperación de fondos por fraude comprobado u orden judicial
 * - Trazabilidad y auditoría on-chain (MintRecord / BurnRecord)
 */
contract LinealToken is ERC20, LinealQorum, Pausable {
    address public reserveBank;
    address public linealLiquidityAddress;
    bool public launched = false;

    bool public seedLaunched;

    // === COMPLIANCE & REGULATORY ===

    mapping(address => bool) public isWhitelisted;
    mapping(address => bool) public isBlacklisted;

    uint256 public dailyTransferLimit = 27_000_000 * 10**18; // 10M CLP
    uint256 public dailyMintLimit = 100_000_000 * 10**18;    // 100M CLP
    uint256 public dailyBurnLimit = 100_000_000 * 10**18;    // 100M CLP

    struct DailyVolume {
        uint256 date;
        uint256 minted;
        uint256 burned;
        mapping(address => uint256) transferred;
    }

    mapping(uint256 => DailyVolume) private _dailyVolumes;

    // === AUDIT TRAIL ===

    struct MintRecord {
        address to;
        uint256 amount;
        uint256 timestamp;
        address authorizedBy;
    }

    struct BurnRecord {
        address from;
        uint256 amount;
        uint256 timestamp;
        address authorizedBy;
    }

    MintRecord[] public mintHistory;
    BurnRecord[] public burnHistory;

    // === EVENTS ===

    event Minted(address indexed to, uint256 amount, address indexed authorizedBy, uint256 timestamp);
    event Burned(address indexed from, uint256 amount,address indexed authorizedBy, uint256 timestamp);
    event ReserveBankSet(address indexed newReserveBank);
    event AddressWhitelisted(address indexed account, bool status);
    event AddressBlacklisted(address indexed account, bool status);
    event DailyLimitsUpdated(uint256 transferLimit, uint256 mintLimit, uint256 burnLimit);
    event FundsRecovered(address indexed from, address indexed to, uint256 amount, string reason);


    constructor(
        string memory name,
        string memory symbol,
        address[] memory _machines,
        address[] memory _institutions,
        address[] memory _humans,
        uint256 _requiredMachines,
        uint256 _requiredInstitutions,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum
    ) LinealQorum(_machines, _requiredMachines, _institutions, _requiredInstitutions, _humans, _requiredHumans, _recoveryQuorum)
    ERC20(name, symbol) {

    }

    // === MODIFIERS ===

    modifier onlyWhitelisted(address account) {
        require(isWhitelisted[account], "CLP: Address not whitelisted (KYC required)");
        _;
    }

    modifier notBlacklisted(address account) {
        require(!isBlacklisted[account], "CLP: Address is blacklisted");
        _;
    }

    // === EMERGENCY CONTROLS ===

    function pause() external onlyQorum {
        bytes32 txHash = _computeActionHash("pause",
            abi.encode(""));
        if (!confirm(txHash, "pause")) return;
        _pause();
    }

    function unpause() external onlyQorum {
        bytes32 txHash = _computeActionHash("unpause",
            abi.encode(""));
        if (!confirm(txHash, "unpause")) return;
        _unpause();
    }

    // === COMPLIANCE MANAGEMENT ===

    function setWhitelist(address account, bool status) external onlyServers {
        bytes32 txHash = _computeActionHash("setWhitelist",
            abi.encode(account, status));
        if (!confirmServers(txHash, "setWhitelist")) return;
        isWhitelisted[account] = status;
        emit AddressWhitelisted(account, status);
    }

    function setBlacklist(address account, bool status) external onlyServers {
        bytes32 txHash = _computeActionHash("setBlacklist",
            abi.encode(account, status));
        if (!confirmServers(txHash, "setBlacklist")) return;
        isBlacklisted[account] = status;
        emit AddressBlacklisted(account, status);
    }

    function launchPreSeed(address _linealLiquidity, uint256 totalAmount) external onlyServers {
        bytes32 txHash = _computeActionHash("launchPreSeed",
            abi.encode(_linealLiquidity, totalAmount));
        if (!confirmServers(txHash, "launchPreSeed")) return;
        require(linealLiquidityAddress == address(0), "Already Launched");
        isWhitelisted[_linealLiquidity] = true;
        linealLiquidityAddress = _linealLiquidity;
        _mint(_linealLiquidity, totalAmount * 1e18);
        emit AddressWhitelisted(_linealLiquidity, true);
    }

    function launchSeed(address _linealLiquidity, uint256 totalAmount) external onlyServers {
        require(launched == false, "Already Launched");
        bytes32 txHash = _computeActionHash("launchSeed",
            abi.encode(_linealLiquidity, totalAmount));
        if (!confirmServers(txHash, "launchSeed")) return;
        launched = true;
        _mint(_linealLiquidity, totalAmount * 1e18);
        emit AddressWhitelisted(_linealLiquidity, true);
    }

    function setDailyLimits(
        uint256 _transferLimit,
        uint256 _mintLimit,
        uint256 _burnLimit
    ) external onlyServers {
        bytes32 txHash = _computeActionHash("setDailyLimits",
            abi.encode(_transferLimit, _mintLimit, _burnLimit));
        if (!confirmServers(txHash, "setDailyLimits")) return;
        dailyTransferLimit = _transferLimit;
        dailyMintLimit = _mintLimit;
        dailyBurnLimit = _burnLimit;
        emit DailyLimitsUpdated(_transferLimit, _mintLimit, _burnLimit);
    }

    // === RESERVE BANK MANAGEMENT ===

    function setReserveBank(address _reserveBank) external onlyServers {
        require(reserveBank == address(0), "CLP: Reserve bank already set");
        require(_reserveBank != address(0), "CLP: Invalid reserve bank address");

        bytes32 txHash = _computeActionHash("setReserveBank",
            abi.encode(_reserveBank));
        if (!confirmServers(txHash, "setReserveBank")) return;
        reserveBank = _reserveBank;
        isWhitelisted[_reserveBank] = true;
        emit ReserveBankSet(_reserveBank);
    }

    // === MINT & BURN (BACKED BY FIAT) ===

    function mint(
        address to,
        uint256 amount
    ) external whenNotPaused onlyWhitelisted(to) notBlacklisted(to) {
        require(reserveBank != address(0), "CLP: Bank not linked");
        require(msg.sender == linealLiquidityAddress, "CLP: Sender is not Authorized Bank");
        require(to != address(0), "CLP: Invalid recipient");
        require(amount > 0, "CLP: Amount must be > 0");

        uint256 today = block.timestamp / 1 days;
        DailyVolume storage volume = _dailyVolumes[today];
        if (volume.date != today) {
            volume.date = today;
            volume.minted = 0;
        }
        require(volume.minted + amount <= dailyMintLimit, "CLP: Daily mint limit exceeded");

        volume.minted += amount;

        mintHistory.push(MintRecord({
            to: to,
            amount: amount,
            timestamp: block.timestamp,
            authorizedBy: msg.sender
        }));

        _mint(to, amount);
        emit Minted(to, amount, msg.sender, block.timestamp);
    }

    function burn(
        address from,
        uint256 amount
    ) external whenNotPaused notBlacklisted(from) {
        require(reserveBank != address(0), "CLP: Reserve bank not set");
        require(msg.sender == linealLiquidityAddress, "CLP: Sender is not Authorized Bank");
        require(from != address(0), "CLP: Invalid address");
        require(amount > 0, "CLP: Amount must be > 0");
        require(balanceOf(from) >= amount, "CLP: Insufficient balance");

        uint256 today = block.timestamp / 1 days;
        DailyVolume storage volume = _dailyVolumes[today];
        if (volume.date != today) {
            volume.date = today;
            volume.burned = 0;
        }
        require(volume.burned + amount <= dailyBurnLimit, "CLP: Daily burn limit exceeded");

        volume.burned += amount;

        burnHistory.push(BurnRecord({
            from: from,
            amount: amount,
            timestamp: block.timestamp,
            authorizedBy: msg.sender
        }));

        _burn(from, amount);
        emit Burned(from, amount, msg.sender, block.timestamp);
    }

    // === FRAUD RECOVERY ===

    function recoverFunds(
        address from,
        address to,
        uint256 amount,
        string memory reason
    ) external whenNotPaused {
        require(from != address(0) && to != address(0), "CLP: Invalid addresses");
        require(msg.sender == reserveBank, "CLP: Sender is not Authorized Bank");
        require(amount > 0 && balanceOf(from) >= amount, "CLP: Invalid amount");
        require(isWhitelisted[to], "CLP: Recipient must be whitelisted");
        _transfer(from, to, amount);
        emit FundsRecovered(from, to, amount, reason);
    }

    // === OVERRIDES FOR COMPLIANCE ===

    function transfer(address to, uint256 amount)
    public
    override
    whenNotPaused
    onlyWhitelisted(msg.sender)
    onlyWhitelisted(to)
    notBlacklisted(msg.sender)
    notBlacklisted(to)
    returns (bool)
    {
        _checkAndRecordDailyTransfer(msg.sender, amount);
        return super.transfer(to, amount);
    }

    function transferFrom(address from, address to, uint256 amount)
    public
    override
    whenNotPaused
    onlyWhitelisted(from)
    onlyWhitelisted(to)
    notBlacklisted(from)
    notBlacklisted(to)
    returns (bool)
    {
        _checkAndRecordDailyTransfer(from, amount);
        return super.transferFrom(from, to, amount);
    }

    function _checkAndRecordDailyTransfer(address account, uint256 amount) internal {
        uint256 today = block.timestamp / 1 days;
        DailyVolume storage volume = _dailyVolumes[today];

        if (volume.date != today) {
            volume.date = today;
        }

        require(
            volume.transferred[account] + amount <= dailyTransferLimit,
            "CLP: Daily transfer limit exceeded"
        );

        volume.transferred[account] += amount;
    }

    // === VIEW FUNCTIONS ===

    function getCirculatingSupply() external view returns (uint256) {
        return totalSupply();
    }

    function getMintHistoryLength() external view returns (uint256) {
        return mintHistory.length;
    }

    function getBurnHistoryLength() external view returns (uint256) {
        return burnHistory.length;
    }

    function getDailyTransferVolume(address account) external view returns (uint256) {
        uint256 today = block.timestamp / 1 days;
        DailyVolume storage volume = _dailyVolumes[today];
        return volume.date == today ? volume.transferred[account] : 0;
    }

    function getDailyMintBurnVolume() external view returns (uint256 minted, uint256 burned) {
        uint256 today = block.timestamp / 1 days;
        DailyVolume storage volume = _dailyVolumes[today];
        if (volume.date == today) {
            return (volume.minted, volume.burned);
        }
        return (0, 0);
    }
}