// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

/**
 * @title ILinealIdentityFactory
 * @notice Interfaz para consultar los rangos de reputación.
 */
interface ILinealIdentityFactory {
    enum UserScale { USER, PLAYER, OPERATOR, NODE_FOUNDER, SOCIETY_ARCHITECT }
    function hasRequiredScale(address identityContract, address wallet, UserScale requiredScale) external view returns (bool);
}

/**
 * @title LinealRoles
 * @notice Implementa la Gobernanza Ejecutiva y Soberanía Institucional.
 * Gestiona la jerarquía de poder (Board, Presidente, RRHH, Maker, Checker)
 * y la arquitectura de contrapesos sin puntos únicos de fallo.
 * Exige reputación criptográfica para asignar roles.
 */
contract LinealRoles {
    bytes32 public constant BOARD_ROLE = keccak256("BOARD_ROLE");
    bytes32 public constant PRESIDENT_ROLE = keccak256("PRESIDENT_ROLE");
    bytes32 public constant HR_ROLE = keccak256("HR_ROLE");
    bytes32 public constant MAKER_ROLE = keccak256("MAKER_ROLE");
    bytes32 public constant CHECKER_ROLE = keccak256("CHECKER_ROLE");
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");

    address public currentPresident;
    address public currentHR;
    address public contingencyHR; // Billetera de contingencia asignada en el Génesis
    address public immutable networkAdmin; // Administrador de Red de Linear Qorum

    // Reputación
    ILinealIdentityFactory public immutable identityFactory;
    address public immutable identityContract;

    // Registro de roles operativos
    mapping(bytes32 => mapping(address => bool)) private _roles;
    
    // Miembros de la mesa directiva (pool de máxima jerarquía)
    address[] public boardMembers;
    mapping(address => bool) public isBoardMember;

    // --- Variables de Votación para Sustituir al Presidente ---
    mapping(uint256 => mapping(address => bool)) public boardVotes;
    uint256 public presidentVoteNonce;
    address public proposedPresident;
    uint256 public boardVotesCount;

    // --- Variables de Triple Consenso para Sustituir a RRHH ---
    uint256 public hrVoteNonce;
    address public proposedHR;
    // Máscara de bits: 1 (RRHH) | 2 (NetAdmin) | 4 (Presidente) = 7 (Consenso 3/3)
    mapping(uint256 => uint8) public hrVoteMask;

    event RoleGranted(bytes32 indexed role, address indexed account);
    event RoleRevoked(bytes32 indexed role, address indexed account);
    event PresidentChanged(address indexed oldPresident, address indexed newPresident);
    event HRChanged(address indexed oldHR, address indexed newHR);

    constructor(
        address _president,
        address _hr,
        address _contingencyHR,
        address _networkAdmin,
        address[] memory _initialBoard,
        address _identityFactory,
        address _identityContract
    ) {
        require(_president != address(0), "Invalid President");
        require(_hr != address(0), "Invalid HR");
        require(_contingencyHR != address(0), "Invalid Contingency HR");
        require(_networkAdmin != address(0), "Invalid Network Admin");
        require(_identityFactory != address(0), "Invalid Identity Factory");
        require(_identityContract != address(0), "Invalid Identity Contract");
        require(_initialBoard.length > 0, "Board cannot be empty");

        identityFactory = ILinealIdentityFactory(_identityFactory);
        identityContract = _identityContract;

        // Validamos que los 5 puestos ejecutivos de la institución tengan 
        // rango de FUNDADOR DE NODO (NODE_FOUNDER) en su reputación.
        _requireNodeFounder(_president);
        _requireNodeFounder(_hr);
        _requireNodeFounder(_contingencyHR);
        _requireNodeFounder(_networkAdmin);

        currentPresident = _president;
        currentHR = _hr;
        contingencyHR = _contingencyHR;
        networkAdmin = _networkAdmin;

        for (uint i = 0; i < _initialBoard.length; i++) {
            require(!isBoardMember[_initialBoard[i]], "Duplicate board member");
            _requireNodeFounder(_initialBoard[i]);
            boardMembers.push(_initialBoard[i]);
            isBoardMember[_initialBoard[i]] = true;
            _roles[BOARD_ROLE][_initialBoard[i]] = true;
        }

        _roles[PRESIDENT_ROLE][_president] = true;
        _roles[HR_ROLE][_hr] = true;
    }

    // ==========================================
    // VALIDADORES DE REPUTACIÓN (INTERNOS)
    // ==========================================

    function _requireNodeFounder(address account) internal view {
        require(
            identityFactory.hasRequiredScale(identityContract, account, ILinealIdentityFactory.UserScale.NODE_FOUNDER),
            "LinealRoles: Must possess NODE_FOUNDER reputation scale"
        );
    }

    function _requireOperatorScale(address account) internal view {
        require(
            identityFactory.hasRequiredScale(identityContract, account, ILinealIdentityFactory.UserScale.OPERATOR),
            "LinealRoles: Must possess OPERATOR reputation scale"
        );
    }

    // ==========================================
    // GESTIÓN OPERATIVA (RRHH)
    // ==========================================

    /**
     * @notice RRHH asigna un rol operativo (Maker, Checker u Operator).
     * @dev REGLA DE NO-COLUSIÓN: Una misma wallet no puede ser Maker y Checker.
     */
    function assignOperationalRole(address account, bytes32 role) external {
        require(msg.sender == currentHR, "LinealRoles: Only HR can assign roles");
        require(
            role == MAKER_ROLE || role == CHECKER_ROLE || role == OPERATOR_ROLE, 
            "LinealRoles: Can only assign operational roles"
        );
        
        // Validación de Reputación: Solo quienes alcancen escala OPERATOR pueden trabajar en la Institución.
        _requireOperatorScale(account);

        // Cierre de la Brecha de Colusión:
        if (role == MAKER_ROLE) {
            require(!_roles[CHECKER_ROLE][account], "LinealRoles: Checker cannot be Maker");
        } else if (role == CHECKER_ROLE) {
            require(!_roles[MAKER_ROLE][account], "LinealRoles: Maker cannot be Checker");
        }

        _roles[role][account] = true;
        emit RoleGranted(role, account);
    }

    /**
     * @notice RRHH o el Presidente pueden revocar roles operativos.
     */
    function revokeOperationalRole(address account, bytes32 role) external {
        require(msg.sender == currentHR || msg.sender == currentPresident, "LinealRoles: Only HR or President");
        require(
            role == MAKER_ROLE || role == CHECKER_ROLE || role == OPERATOR_ROLE, 
            "LinealRoles: Only operational roles"
        );
        
        _roles[role][account] = false;
        emit RoleRevoked(role, account);
    }

    function hasRole(bytes32 role, address account) external view returns (bool) {
        return _roles[role][account];
    }

    // ==========================================
    // SOBERANÍA EJECUTIVA: CAMBIO DE PRESIDENTE
    // ==========================================

    /**
     * @notice La Mesa Directiva emite su Votación Delegada para sustituir al Presidente.
     * Requiere mayoría absoluta de la junta.
     */
    function voteForNewPresident(address _newPresident) external {
        require(isBoardMember[msg.sender], "LinealRoles: Only Board can vote for President");
        require(_newPresident != address(0), "LinealRoles: Invalid address");

        // Reinicia la urna si es un candidato nuevo
        if (proposedPresident != _newPresident) {
            _requireNodeFounder(_newPresident); // Solo un FUNDADOR puede ser Presidente
            presidentVoteNonce++;
            proposedPresident = _newPresident;
            boardVotesCount = 0;
        }

        require(!boardVotes[presidentVoteNonce][msg.sender], "LinealRoles: Board member already voted");
        
        boardVotes[presidentVoteNonce][msg.sender] = true;
        boardVotesCount++;

        // Consenso: Más de la mitad del Board. 
        // Si son 7 miembros, se requieren 4 firmas. Si son 4, se requieren 3.
        uint256 requiredQuorum = (boardMembers.length / 2) + 1;

        if (boardVotesCount >= requiredQuorum) {
            address oldPresident = currentPresident;
            _roles[PRESIDENT_ROLE][oldPresident] = false;
            
            currentPresident = proposedPresident;
            _roles[PRESIDENT_ROLE][proposedPresident] = true;
            
            presidentVoteNonce++; // Reset de la votación
            emit PresidentChanged(oldPresident, currentPresident);
        }
    }

    // ==========================================
    // SOBERANÍA ADMINISTRATIVA: CAMBIO DE RRHH
    // ==========================================

    /**
     * @notice Triple Consenso (3/3) para sustituir la Wallet de RRHH.
     * Firmantes requeridos: [RRHH Actual o Contingencia] + [Network Admin] + [Presidente].
     */
    function voteForNewHR(address _newHR) external {
        require(_newHR != address(0), "LinealRoles: Invalid address");

        if (proposedHR != _newHR) {
            _requireNodeFounder(_newHR); // Solo un FUNDADOR puede ser RRHH
            hrVoteNonce++;
            proposedHR = _newHR;
            hrVoteMask[hrVoteNonce] = 0; // Reinicia la máscara de bits
        }

        uint8 voterMask = 0;
        
        // Identificamos desde qué posición de poder viene la firma
        if (msg.sender == currentHR || msg.sender == contingencyHR) {
            voterMask = 1; // Bit 001 (Representante RRHH)
        } else if (msg.sender == networkAdmin) {
            voterMask = 2; // Bit 010 (Representante Red)
        } else if (msg.sender == currentPresident) {
            voterMask = 4; // Bit 100 (Presidente)
        } else {
            revert("LinealRoles: Unauthorized voter for HR substitution");
        }

        // Evita que la misma categoría vote dos veces (ej. HR y Contingency HR no pueden sumar 2 votos)
        require((hrVoteMask[hrVoteNonce] & voterMask) == 0, "LinealRoles: Category already voted");
        
        // Sumamos el voto a la urna criptográfica
        hrVoteMask[hrVoteNonce] |= voterMask;

        // Verificamos si se alcanzó el Triple Consenso: 1 + 2 + 4 = 7
        if (hrVoteMask[hrVoteNonce] == 7) {
            address oldHR = currentHR;
            _roles[HR_ROLE][oldHR] = false;
            
            currentHR = proposedHR;
            _roles[HR_ROLE][proposedHR] = true;
            
            hrVoteNonce++; // Reset
            emit HRChanged(oldHR, currentHR);
        }
    }
}
