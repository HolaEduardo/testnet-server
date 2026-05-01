// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "../../governance/LinealQorum.sol";

/**
 * @title CLPStablecoin
 * @author RAJAH-0
 * @notice Stablecoin regulada respaldada 1:1 con Pesos Chilenos (CLP).
 * 
 * CUMPLIMIENTO REGULATORIO:
 * - Implementa resistencia cuántica mediante MultiSig Post-Cuántico
 * - Sistema de KYC/AML con whitelist obligatoria
 * - Pausabilidad para emergencias regulatorias
 * - Límites de transacción configurables
 * - Blacklist para direcciones sancionadas
 * - Auditoría completa con trazabilidad de todas las operaciones
 * - Recuperación de fondos en casos de fraude comprobado
 * - Rol de Compliance Officer para supervisión
 * 
 * MODELO DE RESPALDO:
 * - 1 CLP Token = 1 Peso Chileno en reserva bancaria fiat
 * - Mint: Solo cuando se deposita CLP fiat verificado en cuenta bancaria
 * - Burn: Solo cuando se retira CLP fiat de la cuenta bancaria
 * - Todas las operaciones requieren validación de roles y multisig
 */
contract CLPStablecoin is ERC20, LinealQorum, Pausable {
    // DEPRECATED: RolesContract removido del sistema
    // RolesContract public rolesContract;

    // ...existing code...

    // Dirección de la reserva (ReserveBank)
    address public reserveBank;
    
    // === COMPLIANCE & REGULATORY ===
    
    // Whitelist: Solo direcciones verificadas KYC pueden operar
    mapping(address => bool) public isWhitelisted;
    
    // Blacklist: Direcciones sancionadas o sospechosas
    mapping(address => bool) public isBlacklisted;
    
    // Límites de transacción diarios (en tokens)
    uint256 public dailyTransferLimit = 10_000_000 * 10**18; // 10M CLP default
    uint256 public dailyMintLimit = 100_000_000 * 10**18;    // 100M CLP default
    uint256 public dailyBurnLimit = 100_000_000 * 10**18;    // 100M CLP default
    
    // Tracking de volumen diario
    struct DailyVolume {
        uint256 date;
        uint256 minted;
        uint256 burned;
        mapping(address => uint256) transferred;
    }
    
    mapping(uint256 => DailyVolume) public dailyVolumes; // day => volume
    
    // === AUDIT TRAIL ===
    
    struct MintRecord {
        address to;
        uint256 amount;
        bytes32 depositReference;
        uint256 timestamp;
        address authorizedBy;
    }
    
    struct BurnRecord {
        address from;
        uint256 amount;
        bytes32 withdrawalReference;
        uint256 timestamp;
        address authorizedBy;
    }
    
    MintRecord[] public mintHistory;
    BurnRecord[] public burnHistory;
    
    // === EVENTS ===
    
    event Minted(
        address indexed to,
        uint256 amount,
        bytes32 indexed depositReference,
        address indexed authorizedBy,
        uint256 timestamp
    );
    
    event Burned(
        address indexed from,
        uint256 amount,
        bytes32 indexed withdrawalReference,
        address indexed authorizedBy,
        uint256 timestamp
    );
    
    event ReserveBankSet(address indexed newReserveBank);
    event AddressWhitelisted(address indexed account, bool status);
    event AddressBlacklisted(address indexed account, bool status);
    event DailyLimitsUpdated(uint256 transferLimit, uint256 mintLimit, uint256 burnLimit);
    event FundsRecovered(address indexed from, address indexed to, uint256 amount, string reason);
    
    constructor(
        address[] memory _signers,
        uint256 _required,
        address _guardian,
        address _rolesContract,
        address _zkVerifier
    ) ERC20("Chilean Peso Stablecoin", "CLP") LinealQorum(_signers, _required, _guardian, _zkVerifier) {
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
    
    modifier onlyCompliance() {
        require(
            _isSigner(msg.sender),
            "CLP: Only compliance officer"
        );
        _;
    }
    
    // === EMERGENCY CONTROLS ===
    
    /**
     * @notice Pausa todas las operaciones del token (emergencia regulatoria)
     */
    function pause() external onlySigner {
        bytes32 txHash = keccak256(abi.encodePacked(
            "pause",
            actionNonce["pause"]
        ));
        
        if (_confirmAction(txHash, "pause")) {
            _pause();
        }
    }
    
    /**
     * @notice Reanuda las operaciones del token
     */
    function unpause() external onlySigner {
        bytes32 txHash = keccak256(abi.encodePacked(
            "unpause",
            actionNonce["unpause"]
        ));
        
        if (_confirmAction(txHash, "unpause")) {
            _unpause();
        }
    }
    
    // === COMPLIANCE MANAGEMENT ===
    
    /**
     * @notice Agrega o remueve una dirección de la whitelist (KYC)
     */
    function setWhitelist(address account, bool status) external onlySigner {
        bytes32 txHash = keccak256(abi.encodePacked(
            "setWhitelist",
            account,
            status,
            actionNonce["setWhitelist"]
        ));
        
        if (_confirmAction(txHash, "setWhitelist")) {
            isWhitelisted[account] = status;
            emit AddressWhitelisted(account, status);
        }
    }
    
    /**
     * @notice Agrega o remueve una dirección de la blacklist (sanciones)
     */
    function setBlacklist(address account, bool status) external onlySigner {
        bytes32 txHash = keccak256(abi.encodePacked(
            "setBlacklist",
            account,
            status,
            actionNonce["setBlacklist"]
        ));
        
        if (_confirmAction(txHash, "setBlacklist")) {
            isBlacklisted[account] = status;
            emit AddressBlacklisted(account, status);
        }
    }
    
    /**
     * @notice Configura los límites diarios de operación
     */
    function setDailyLimits(
        uint256 _transferLimit,
        uint256 _mintLimit,
        uint256 _burnLimit
    ) external onlySigner {
        bytes32 txHash = keccak256(abi.encodePacked(
            "setDailyLimits",
            _transferLimit,
            _mintLimit,
            _burnLimit,
            actionNonce["setDailyLimits"]
        ));
        
        if (_confirmAction(txHash, "setDailyLimits")) {
            dailyTransferLimit = _transferLimit;
            dailyMintLimit = _mintLimit;
            dailyBurnLimit = _burnLimit;
            emit DailyLimitsUpdated(_transferLimit, _mintLimit, _burnLimit);
        }
    }
    
    // === RESERVE BANK MANAGEMENT ===
    
    /**
     * @notice Asigna la dirección del ReserveBank. Solo se puede hacer una vez.
     */
    function setReserveBank(address _reserveBank) external onlySigner {
        require(reserveBank == address(0), "CLP: Reserve bank already set");
        require(_reserveBank != address(0), "CLP: Invalid reserve bank address");
        
        bytes32 txHash = keccak256(abi.encodePacked(
            "setReserveBank",
            _reserveBank,
            actionNonce["setReserveBank"]
        ));
        
        if (_confirmAction(txHash, "setReserveBank")) {
            reserveBank = _reserveBank;
            // Auto-whitelist del ReserveBank
            isWhitelisted[_reserveBank] = true;
            emit ReserveBankSet(_reserveBank);
        }
    }
    
    // === MINT & BURN (BACKED BY FIAT) ===
    
    /**
     * @notice Acuña nuevos tokens CLP cuando se deposita dinero fiat verificado.
     * Requiere: MultiSig Post-Cuántico + ROLE_SETTLEMENT + Límites diarios
     */
    function mint(
        address to,
        uint256 amount,
        bytes32 depositReference
    ) external onlySigner whenNotPaused onlyWhitelisted(to) notBlacklisted(to) {
        require(to != address(0), "CLP: Invalid recipient");
        require(amount > 0, "CLP: Amount must be > 0");
        
        // Verificar límite diario
        uint256 today = block.timestamp / 1 days;
        DailyVolume storage volume = dailyVolumes[today];
        if (volume.date != today) {
            volume.date = today;
            volume.minted = 0;
        }
        require(volume.minted + amount <= dailyMintLimit, "CLP: Daily mint limit exceeded");
        
        bytes32 txHash = keccak256(abi.encodePacked(
            "mint",
            to,
            amount,
            depositReference,
            actionNonce["mint"]
        ));
        
        if (_confirmAction(txHash, "mint")) {
            // Actualizar volumen diario
            volume.minted += amount;
            
            // Registrar en audit trail
            mintHistory.push(MintRecord({
                to: to,
                amount: amount,
                depositReference: depositReference,
                timestamp: block.timestamp,
                authorizedBy: msg.sender
            }));
            
            _mint(to, amount);
            emit Minted(to, amount, depositReference, msg.sender, block.timestamp);
        }
    }
    
    /**
     * @notice Quema tokens CLP cuando se retira dinero fiat verificado.
     * Requiere: MultiSig Post-Cuántico + ROLE_SETTLEMENT + Límites diarios
     */
    function burn(
        address from,
        uint256 amount,
        bytes32 withdrawalReference
    ) external onlySigner whenNotPaused notBlacklisted(from) {
        require(from != address(0), "CLP: Invalid address");
        require(amount > 0, "CLP: Amount must be > 0");
        require(balanceOf(from) >= amount, "CLP: Insufficient balance");
        
        // Verificar límite diario
        uint256 today = block.timestamp / 1 days;
        DailyVolume storage volume = dailyVolumes[today];
        if (volume.date != today) {
            volume.date = today;
            volume.burned = 0;
        }
        require(volume.burned + amount <= dailyBurnLimit, "CLP: Daily burn limit exceeded");
        
        bytes32 txHash = keccak256(abi.encodePacked(
            "burn",
            from,
            amount,
            withdrawalReference,
            actionNonce["burn"]
        ));
        
        if (_confirmAction(txHash, "burn")) {
            // Actualizar volumen diario
            volume.burned += amount;
            
            // Registrar en audit trail
            burnHistory.push(BurnRecord({
                from: from,
                amount: amount,
                withdrawalReference: withdrawalReference,
                timestamp: block.timestamp,
                authorizedBy: msg.sender
            }));
            
            _burn(from, amount);
            emit Burned(from, amount, withdrawalReference, msg.sender, block.timestamp);
        }
    }
    
    // === FRAUD RECOVERY ===
    
    /**
     * @notice Recupera fondos de una dirección en caso de fraude comprobado.
     * Requiere MultiSig Post-Cuántico y documentación legal.
     */
    function recoverFunds(
        address from,
        address to,
        uint256 amount,
        string memory reason
    ) external onlySigner whenNotPaused {
        require(from != address(0) && to != address(0), "CLP: Invalid addresses");
        require(amount > 0 && balanceOf(from) >= amount, "CLP: Invalid amount");
        require(isWhitelisted[to], "CLP: Recipient must be whitelisted");
        
        bytes32 txHash = keccak256(abi.encodePacked(
            "recoverFunds",
            from,
            to,
            amount,
            reason,
            actionNonce["recoverFunds"]
        ));
        
        if (_confirmAction(txHash, "recoverFunds")) {
            _transfer(from, to, amount);
            emit FundsRecovered(from, to, amount, reason);
        }
    }
    
    // === OVERRIDES FOR COMPLIANCE ===
    
    /**
     * @notice Override de transfer para aplicar whitelist, blacklist y límites
     */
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
        _checkDailyTransferLimit(msg.sender, amount);
        return super.transfer(to, amount);
    }
    
    /**
     * @notice Override de transferFrom para aplicar whitelist, blacklist y límites
     */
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
        _checkDailyTransferLimit(from, amount);
        return super.transferFrom(from, to, amount);
    }
    
    /**
     * @notice Verifica límite diario de transferencias
     */
    function _checkDailyTransferLimit(address from, uint256 amount) internal {
        uint256 today = block.timestamp / 1 days;
        DailyVolume storage volume = dailyVolumes[today];
        
        if (volume.date != today) {
            volume.date = today;
        }
        
        require(
            volume.transferred[from] + amount <= dailyTransferLimit,
            "CLP: Daily transfer limit exceeded"
        );
        
        volume.transferred[from] += amount;
    }
    
    // === ADMIN FUNCTIONS ===
    
    /**
     * @notice Configura el número de firmas requeridas.
     */
    function setRequiredSignatures(uint256 _required) external onlySigner {
        require(_required > 0 && _required <= signers.length, "CLP: Invalid threshold");
        
        bytes32 txHash = keccak256(abi.encodePacked(
            "setRequiredSignatures",
            _required,
            actionNonce["setRequiredSignatures"]
        ));
        
        if (_confirmAction(txHash, "setRequiredSignatures")) {
            requiredSignatures = _required;
        }
    }
    
    // === VIEW FUNCTIONS ===
    
    /**
     * @notice Retorna el supply total en circulación.
     */
    function getCirculatingSupply() external view returns (uint256) {
        return totalSupply();
    }
    
    /**
     * @notice Retorna el número total de operaciones de mint.
     */
    function getMintHistoryLength() external view returns (uint256) {
        return mintHistory.length;
    }
    
    /**
     * @notice Retorna el número total de operaciones de burn.
     */
    function getBurnHistoryLength() external view returns (uint256) {
        return burnHistory.length;
    }
    
    /**
     * @notice Retorna el volumen transferido hoy por una dirección.
     */
    function getDailyTransferVolume(address account) external view returns (uint256) {
        uint256 today = block.timestamp / 1 days;
        DailyVolume storage volume = dailyVolumes[today];
        return volume.date == today ? volume.transferred[account] : 0;
    }
    
    /**
     * @notice Retorna el volumen de mint y burn del día actual.
     */
    function getDailyMintBurnVolume() external view returns (uint256 minted, uint256 burned) {
        uint256 today = block.timestamp / 1 days;
        DailyVolume storage volume = dailyVolumes[today];
        if (volume.date == today) {
            return (volume.minted, volume.burned);
        }
        return (0, 0);
    }
}
