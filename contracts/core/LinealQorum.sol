// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

interface ILinealIdentity {
    function hasPermission(address wallet, uint8 permission) external view returns (bool);
    function getTokenByWallet(address wallet) external view returns (uint256);
    function overallScore(uint256 tokenId) external view returns (uint256);
    function balanceOf(address owner) external view returns (uint256);
}

abstract contract LinealQorum {
    uint256 public requiredMachines;
    uint256 public requiredInstitutions;
    uint256 public requiredHumans;
    address public guardian;
    address[] public machines;
    address[] public institutions;
    address[] public humans;
    mapping(bytes32 => mapping(address => bool)) public isConfirmed;
    mapping(bytes32 => uint256) public confirmationCount;
    mapping(bytes32 => bool) public isExecuted;
    mapping(address => bytes32) public quantumCommitments;
    mapping(address => uint8) public signerType;
    mapping(bytes32 => bool) public usedNullifiers;
    mapping(bytes32 => uint256) public machineConfirmations;
    mapping(bytes32 => uint256) public institutionConfirmations;
    mapping(bytes32 => uint256) public humanConfirmations;
    mapping(bytes32 => RecoveryProposal) private _recoveryProposals;
    uint256 public recoveryQuorum;
    uint256 public constant RECOVERY_DELAY = 2 hours;
    mapping(string => uint256) public actionNonce;
    address public identityContract;

    struct RecoveryProposal {
        address[] newMachines;
        address[] newInstitutions;
        address[] newHumans;

        uint256 newRequiredMachines;
        uint256 newRequiredInstitutions;
        uint256 newRequiredHumans;

        uint256 proposedAt;
        uint256 confirmations;
        bool executed;

        mapping(address => bool) confirmedBy;
    }

    event ActionProposed(bytes32 indexed txHash, address indexed proposer, string actionType);
    event ActionConfirmed(bytes32 indexed txHash, address indexed signer);
    event ActionExecuted(bytes32 indexed txHash);
    event SignersRotated(address[] newSigners, uint256 newRequired);
    event GuardianUpdated(address newGuardian);
    event QuantumCommitmentUpdated(address indexed signer, bytes32 commitment);
    event RecoveryProposed(bytes32 indexed recoveryHash, address indexed proposer);
    event RecoveryConfirmed(bytes32 indexed recoveryHash, address indexed confirmer, uint256 confirmations);
    event RecoveryExecuted(bytes32 indexed recoveryHash);
    
    modifier onlySigner() {
        require(signerType[msg.sender] != 0, "not signer");
        _;
    }

    modifier onlyMachines() {
        require(signerType[msg.sender] == 1, "not machine");
        _;
    }

    modifier onlyInstitutions() {
        require(signerType[msg.sender] == 2, "not institution");
        _;
    }

    modifier onlyOperators() {
        require(signerType[msg.sender] == 3, "not human");
        _;
    }

    modifier onlyGuardian() {
        require(msg.sender == guardian, "MultiSig: only guardian");
        _;
    }

    function _isMachine(address account) internal view returns (bool) {
        return signerType[account] == 1;
    }

    function _isInstitution(address account) internal view returns (bool) {
        return signerType[account] == 2;
    }

    function _isHuman(address account) internal view returns (bool) {
        return signerType[account] == 3;
    }
        
    function _canParticipate(address signer) internal view returns (bool) {
        uint8 t = signerType[signer];
        return (t == 1 || t == 2 || t == 3); // machine, institution o human
    }

    constructor(
        address[] memory _qorumServers,
        uint256 _requiredQorumServers,
        address[] memory _institutionsServers,
        uint256 _requiredInstitutionsServers,
        address[] memory _operators,
        uint256 _requiredOperators,
        uint256 _recoveryQuorum
    ) {
        require(_qorumServers.length >= _requiredQorumServers, "machines < required");
        require(_institutionsServers.length >= _requiredInstitutionsServers, "institutions < required");
        require(_operators.length >= _requiredOperators, "humans < required");
        require(_requiredQorumServers > 0, "machines req = 0");
        require(_requiredInstitutionsServers > 0, "inst req = 0");
        require(_requiredOperators >= 0, "humans req < 0");
        require(_recoveryQuorum > 0, "invalid recovery quorum");

        requiredMachines = _requiredQorumServers;
        requiredInstitutions = _requiredInstitutionsServers;
        recoveryQuorum = _recoveryQuorum;

        if (_operators.length > 0) {
            requiredHumans = _requiredOperators;
        }

        // ── MACHINES SERVERS
        for (uint256 i = 0; i < _qorumServers.length; i++) {
            address m = _qorumServers[i];
            require(m != address(0), "invalid machine");
            signerType[m] = 1;
            machines.push(m);
        }

        // ── INSTITUTIONS SERVERS
        for (uint256 i = 0; i < _institutionsServers.length; i++) {
            address inst = _institutionsServers[i];
            require(inst != address(0), "invalid institution");
            signerType[inst] = 2;
            institutions.push(inst);
        }

        // ── OPERATORS
        if (_operators.length > 0) {
            for (uint256 i = 0; i < _operators.length; i++) {
                address h = _operators[i];
                require(h != address(0), "invalid human");
                signerType[h] = 3;
                humans.push(h);
            }
        }

    }

    function proposeRecovery(
        address[] memory _newMachines,
        uint256 _newRequiredMachines,
        address[] memory _newInstitutions,
        uint256 _newRequiredInstitutions,
        address[] memory _newHumans,
        uint256 _newRequiredHumans
    ) external onlySigner returns (bytes32 recoveryHash) {
        // VALIDACIONES
        require(_newMachines.length >= _newRequiredMachines, "machines < required");
        require(_newInstitutions.length >= _newRequiredInstitutions, "inst < required");
        require(_newHumans.length >= _newRequiredHumans, "humans < required");

        require(_newRequiredMachines > 0, "machines req = 0");
        require(_newRequiredInstitutions > 0, "inst req = 0");
        require(_newRequiredHumans > 0, "humans req = 0");

        // HASH CORRECTO
        recoveryHash = keccak256(abi.encode(
            _newMachines,
            _newRequiredMachines,
            _newInstitutions,
            _newRequiredInstitutions,
            _newHumans,
            _newRequiredHumans,
            address(this),
            block.chainid
        ));

        RecoveryProposal storage proposal = _recoveryProposals[recoveryHash];
        require(proposal.proposedAt == 0, "proposal exists");

        // SOLO GUARDAR (NO mutar mappings aquí)
        proposal.newMachines = _newMachines;
        proposal.newInstitutions = _newInstitutions;
        proposal.newHumans = _newHumans;

        proposal.newRequiredMachines = _newRequiredMachines;
        proposal.newRequiredInstitutions = _newRequiredInstitutions;
        proposal.newRequiredHumans = _newRequiredHumans;

        proposal.proposedAt = block.timestamp;
        proposal.confirmations = 1;
        proposal.confirmedBy[msg.sender] = true;

        emit RecoveryProposed(recoveryHash, msg.sender);
        emit RecoveryConfirmed(recoveryHash, msg.sender, 1);
    }

    function confirmRecovery(bytes32 recoveryHash) external onlySigner {
        RecoveryProposal storage proposal = _recoveryProposals[recoveryHash];
        require(proposal.proposedAt != 0, "MultiSig: proposal not found");
        require(!proposal.executed, "MultiSig: already executed");
        require(!proposal.confirmedBy[msg.sender], "MultiSig: already confirmed");

        proposal.confirmedBy[msg.sender] = true;
        proposal.confirmations++;

        emit RecoveryConfirmed(recoveryHash, msg.sender, proposal.confirmations);
    }

    function executeRecovery(bytes32 recoveryHash) external onlySigner {
        RecoveryProposal storage proposal = _recoveryProposals[recoveryHash];
        require(proposal.proposedAt != 0, "not found");
        require(!proposal.executed, "already executed");
        require(proposal.confirmations >= recoveryQuorum, "not enough confirmations");
        require(block.timestamp >= proposal.proposedAt + RECOVERY_DELAY, "delay not passed");

        proposal.executed = true;

        // ① PRIMERO — limpiar estado viejo
        for (uint i = 0; i < machines.length; i++) {
            address m = machines[i];
            signerType[m] = 0;
        }
        for (uint i = 0; i < institutions.length; i++) {
            address inst = institutions[i];
            signerType[inst] = 0;
        }
        for (uint i = 0; i < humans.length; i++) {
            address h = humans[i];
            signerType[h] = 0;
        }

        // ② DESPUÉS — escribir nuevo estado
        for (uint i = 0; i < proposal.newMachines.length; i++) {
            address m = proposal.newMachines[i];
            signerType[m] = 1;
        }
        for (uint i = 0; i < proposal.newInstitutions.length; i++) {
            address inst = proposal.newInstitutions[i];
            signerType[inst] = 2;
        }
        for (uint i = 0; i < proposal.newHumans.length; i++) {
            address h = proposal.newHumans[i];
            signerType[h] = 3;
        }

        // ③ Reemplazar arrays
        machines     = proposal.newMachines;
        institutions = proposal.newInstitutions;
        humans       = proposal.newHumans;

        requiredMachines     = proposal.newRequiredMachines;
        requiredInstitutions = proposal.newRequiredInstitutions;
        requiredHumans       = proposal.newRequiredHumans;

        emit RecoveryExecuted(recoveryHash);
    }

    function getSignerType(address account) public view returns (uint8) {
        return signerType[account]; // 0 = none, 1 = machine, 2 = inst, 3 = human
    }

    function canExecute(bytes32 txHash) public view returns (bool) {
        return (
            machineConfirmations[txHash] >= 2 &&
            humanConfirmations[txHash] >= 1
        );
    }

    function _isFullyConfirmed(bytes32 txHash) internal view returns (bool) {
        return (
            machineConfirmations[txHash] >= requiredMachines &&
            institutionConfirmations[txHash] >= requiredInstitutions &&
            humanConfirmations[txHash] >= requiredHumans
        );
    }

    function setGuardian(address _newGuardian) external virtual onlySigner {
        require(_newGuardian != address(0), "MultiSig: invalid guardian");
        guardian = _newGuardian;
        emit GuardianUpdated(_newGuardian);
    }

    function setIdentityContract(address _identityContract) external {
        bytes32 txHash = _computeActionHash("setIdentityContract", abi.encode(_identityContract));
        if (!confirmMachines(txHash, "setIdentityContract")) return;
        identityContract = _identityContract;
    }

    // ═══════════════════════════════════════════════
    // CORE ZK
    // ═══════════════════════════════════════════════
    function _isSigner(address account) public view returns (bool) {
        return signerType[account] != 0;
    }

    function setCommitment(bytes32 _hash) external onlySigner {
        require(_hash != bytes32(0), "MultiSig: invalid hash");
        quantumCommitments[msg.sender] = _hash;
        emit QuantumCommitmentUpdated(msg.sender, _hash);
    }

    function confirm(
        bytes32 txHash,
        string memory actionType
    ) internal returns (bool) {
        return _confirmFor(txHash, msg.sender, actionType);
    }

    function confirmMachines(
        bytes32 txHash,
        string memory actionType
    ) internal returns (bool) {
        require(!isExecuted[txHash], "already executed");
        require(signerType[msg.sender] == 1, "not machine");
        require(!isConfirmed[txHash][msg.sender], "already confirmed");

        isConfirmed[txHash][msg.sender] = true;

        if (confirmationCount[txHash] == 0) {
            emit ActionProposed(txHash, msg.sender, actionType);
        }

        machineConfirmations[txHash]++;
        confirmationCount[txHash]++;
        emit ActionConfirmed(txHash, msg.sender);

        if (machineConfirmations[txHash] >= requiredMachines) {
            isExecuted[txHash] = true;
            actionNonce[actionType]++;
            emit ActionExecuted(txHash);
            return true;
        }

        return false;
    }

    function _confirmFor(
        bytes32 txHash,
        address signer,
        string memory actionType
    ) internal returns (bool) {
        require(!isExecuted[txHash], "ZK: action already executed");
        require(_canParticipate(signer), "ZK: signer type cannot confirm");
        return _confirmActionFor(txHash, signer, actionType);
    }


    function getActionNonce(string memory actionType) public view returns (uint256) {
        return actionNonce[actionType];
    }

    function _computeActionHash(
        string memory actionType,
        bytes memory params
    ) internal view returns (bytes32) {
        return keccak256(abi.encode(
            keccak256(bytes(actionType)),
            address(this),
            block.chainid,
            keccak256(params),
            actionNonce[actionType]
        ));
    }

    function _confirmActionFor(
        bytes32 txHash,
        address signer,
        string memory actionType
    ) internal returns (bool) {
        require(!isExecuted[txHash], "already executed");
        require(!isConfirmed[txHash][signer], "already confirmed");

        isConfirmed[txHash][signer] = true;

        uint8 sType = signerType[signer];

        if (sType == 1) {
            machineConfirmations[txHash]++;
        } else if (sType == 2) {
            institutionConfirmations[txHash]++;
        } else if (sType == 3) {
            // Validación de identidad para humanos
            if (identityContract != address(0)) {
                uint8 requiredPerm;
                if (confirmationCount[txHash] == 0) {
                    // Es una PROPUESTA (Proposer)
                    requiredPerm = 2; // PERM_PROPOSE (Operador+)
                } else {
                    // Es una CONFIRMACIÓN
                    requiredPerm = 3; // PERM_CONFIRM (Agente+)
                }

                require(
                    ILinealIdentity(identityContract).hasPermission(signer, requiredPerm),
                    "LQ: insufficient identity level"
                );
            }
            humanConfirmations[txHash]++;
        }

        if (confirmationCount[txHash] == 0) {
            emit ActionProposed(txHash, signer, actionType);
        }

        confirmationCount[txHash]++;
        emit ActionConfirmed(txHash, signer);

        if (
            machineConfirmations[txHash] >= requiredMachines &&
            institutionConfirmations[txHash] >= requiredInstitutions &&
            humanConfirmations[txHash] >= requiredHumans
        ) {
            isExecuted[txHash] = true;
            actionNonce[actionType]++;
            emit ActionExecuted(txHash);
            return true;
        }

        return false;
    }
}
