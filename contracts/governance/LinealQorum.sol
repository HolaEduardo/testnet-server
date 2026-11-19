// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

/**
 * @title LinealQorum
 * @author NeoQuor - Lineal Qorum Fundation
 * @notice Sistema multi-firma tripartito (máquinas, instituciones y humanos).
 *
 * @dev Cambios respecto a la versión anterior:
 *  1. La recuperación de firmantes exige las TRES capas (igual que `confirm`), más un mínimo
 *     total de confirmaciones (`recoveryQuorum`). Antes bastaba con `recoveryQuorum` firmantes
 *     de cualquier capa.
 *  2. `signerEpoch`: se incrementa en cada rotación y entra en el hash de las acciones y de las
 *     propuestas. Las confirmaciones reunidas antes de una rotación dejan de ser válidas.
 *  3. Las propuestas de recuperación caducan (`RECOVERY_WINDOW`) y se pueden cancelar
 *     (`cancelRecovery`, rol guardian) durante la demora.
 *  4. `setGuardian` requiere quórum de las tres capas.
 *  5. Validaciones: umbral mínimo de mayoría estricta, máximo de firmantes por capa, sin
 *     duplicados entre capas, `recoveryQuorum` acotado, capa humana opcional y coherente.
 *
 * @dev IMPORTANTE: el contrato verifica direcciones, no independencia. Que una misma entidad no
 *      controle firmantes de varias capas es un requisito operativo, no algo que el código imponga.
 */
abstract contract LinealQorum {
    // 1 = Machine, 2 = Institution, 3 = Human
    mapping(address => uint8) public signerType;

    address[] public machines;
    address[] public institutions;
    address[] public humans;

    uint256 public requiredMachines;
    uint256 public requiredInstitutions;
    uint256 public requiredHumans;

    address public guardian;
    address public identityContract;

    mapping(bytes32 => mapping(address => bool)) public isConfirmed;
    mapping(bytes32 => uint256) public confirmationCount;
    mapping(bytes32 => bool) public isExecuted;

    mapping(bytes32 => uint256) public machineConfirmations;
    mapping(bytes32 => uint256) public institutionConfirmations;
    mapping(bytes32 => uint256) public humanConfirmations;

    mapping(string => uint256) public actionNonce;

    /// @notice Mínimo de confirmaciones totales (sumadas las tres capas) para ejecutar una recuperación.
    uint256 public recoveryQuorum;

    /// @notice Se incrementa en cada rotación de firmantes. Invalida acciones y propuestas anteriores.
    uint256 public signerEpoch;

    /// @notice Contador de propuestas de recuperación; hace único cada `recoveryHash`.
    uint256 public recoveryCount;

    uint256 public constant RECOVERY_DELAY = 2 hours;
    uint256 public constant RECOVERY_WINDOW = 7 days;
    uint256 public constant MAX_SIGNERS_PER_LAYER = 50;

    struct RecoveryProposal {
        address[] newMachines;
        address[] newInstitutions;
        address[] newHumans;
        uint256 newRequiredMachines;
        uint256 newRequiredInstitutions;
        uint256 newRequiredHumans;
        uint256 proposedAt;
        uint256 epoch;
        uint256 confirmations;
        uint256 machineVotes;
        uint256 institutionVotes;
        uint256 humanVotes;
        bool executed;
        bool cancelled;
        mapping(address => bool) confirmedBy;
    }

    struct RecoveryInfo {
        uint256 proposedAt;
        uint256 epoch;
        uint256 confirmations;
        uint256 machineVotes;
        uint256 institutionVotes;
        uint256 humanVotes;
        uint256 newRequiredMachines;
        uint256 newRequiredInstitutions;
        uint256 newRequiredHumans;
        bool executed;
        bool cancelled;
    }

    mapping(bytes32 => RecoveryProposal) private _recoveryProposals;

    event ActionProposed(bytes32 indexed txHash, address indexed proposer, string actionType);
    event ActionConfirmed(bytes32 indexed txHash, address indexed signer);
    event ActionExecuted(bytes32 indexed txHash);
    event GuardianUpdated(address indexed newGuardian);
    event QuantumCommitmentUpdated(address indexed signer, bytes32 commitment);
    event RecoveryProposed(bytes32 indexed recoveryHash, address indexed proposer);
    event RecoveryConfirmed(bytes32 indexed recoveryHash, address indexed confirmer, uint256 confirmations);
    event RecoveryExecuted(bytes32 indexed recoveryHash, uint256 newEpoch);
    event RecoveryCancelled(bytes32 indexed recoveryHash, address indexed by);

    modifier onlyQorum() {
        require(signerType[msg.sender] != 0, "LQ: not signer");
        _;
    }

    modifier onlyServers() {
        uint8 sType = signerType[msg.sender];
        require(sType == 1 || sType == 2, "LQ: not a server layer");
        _;
    }

    modifier onlyGuardian() {
        require(msg.sender == guardian, "LQ: only guardian");
        _;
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
        _validateLayer(_qorumServers, _requiredQorumServers, false);
        _validateLayer(_institutionsServers, _requiredInstitutionsServers, false);
        _validateLayer(_operators, _requiredOperators, true);

        uint256 total = _qorumServers.length + _institutionsServers.length + _operators.length;
        require(_recoveryQuorum > 0 && _recoveryQuorum <= total, "LQ: invalid recovery quorum");

        requiredMachines = _requiredQorumServers;
        requiredInstitutions = _requiredInstitutionsServers;
        requiredHumans = _requiredOperators;
        recoveryQuorum = _recoveryQuorum;

        _addSigners(_qorumServers, 1, machines);
        _addSigners(_institutionsServers, 2, institutions);
        _addSigners(_operators, 3, humans);
    }

    // ═════════════ RECUPERACIÓN DE FIRMANTES ═════════════

    /**
     * @notice Propone un nuevo conjunto de firmantes. El proponente cuenta como primera confirmación.
     * @dev La capa humana es opcional: si `_newHumans` está vacío, `_newRequiredHumans` debe ser 0.
     */
    function proposeRecovery(
        address[] memory _newMachines,
        uint256 _newRequiredMachines,
        address[] memory _newInstitutions,
        uint256 _newRequiredInstitutions,
        address[] memory _newHumans,
        uint256 _newRequiredHumans
    ) external onlyQorum returns (bytes32 recoveryHash) {
        _validateLayer(_newMachines, _newRequiredMachines, false);
        _validateLayer(_newInstitutions, _newRequiredInstitutions, false);
        _validateLayer(_newHumans, _newRequiredHumans, true);
        _validateSigners(_newMachines, _newInstitutions, _newHumans);

        // El quórum de recuperación debe seguir siendo alcanzable con el nuevo conjunto
        require(
            recoveryQuorum <= _newMachines.length + _newInstitutions.length + _newHumans.length,
            "LQ: recovery quorum unreachable"
        );

        recoveryHash = keccak256(abi.encode(
            _newMachines,
            _newRequiredMachines,
            _newInstitutions,
            _newRequiredInstitutions,
            _newHumans,
            _newRequiredHumans,
            address(this),
            block.chainid,
            signerEpoch,
            recoveryCount++
        ));

        RecoveryProposal storage proposal = _recoveryProposals[recoveryHash];
        require(proposal.proposedAt == 0, "LQ: proposal exists");

        proposal.newMachines = _newMachines;
        proposal.newInstitutions = _newInstitutions;
        proposal.newHumans = _newHumans;
        proposal.newRequiredMachines = _newRequiredMachines;
        proposal.newRequiredInstitutions = _newRequiredInstitutions;
        proposal.newRequiredHumans = _newRequiredHumans;
        proposal.proposedAt = block.timestamp;
        proposal.epoch = signerEpoch;

        _registerRecoveryVote(proposal);

        emit RecoveryProposed(recoveryHash, msg.sender);
        emit RecoveryConfirmed(recoveryHash, msg.sender, proposal.confirmations);
    }

    function confirmRecovery(bytes32 recoveryHash) external onlyQorum {
        RecoveryProposal storage proposal = _recoveryProposals[recoveryHash];
        _requireActiveProposal(proposal);
        require(!proposal.confirmedBy[msg.sender], "LQ: already confirmed");

        _registerRecoveryVote(proposal);

        emit RecoveryConfirmed(recoveryHash, msg.sender, proposal.confirmations);
    }

    function executeRecovery(bytes32 recoveryHash) external onlyQorum {
        RecoveryProposal storage proposal = _recoveryProposals[recoveryHash];
        _requireActiveProposal(proposal);
        require(block.timestamp >= proposal.proposedAt + RECOVERY_DELAY, "LQ: delay not passed");

        // Las tres capas deben aprobar, además del mínimo total
        require(proposal.machineVotes >= requiredMachines, "LQ: machines quorum");
        require(proposal.institutionVotes >= requiredInstitutions, "LQ: institutions quorum");
        require(proposal.humanVotes >= requiredHumans, "LQ: humans quorum");
        require(proposal.confirmations >= recoveryQuorum, "LQ: insufficient confirmations");

        proposal.executed = true;

        _clearSigners(machines);
        _clearSigners(institutions);
        _clearSigners(humans);

        _addSigners(proposal.newMachines, 1, machines);
        _addSigners(proposal.newInstitutions, 2, institutions);
        _addSigners(proposal.newHumans, 3, humans);

        requiredMachines = proposal.newRequiredMachines;
        requiredInstitutions = proposal.newRequiredInstitutions;
        requiredHumans = proposal.newRequiredHumans;

        // Invalida acciones y propuestas pendientes de la época anterior
        signerEpoch++;

        emit RecoveryExecuted(recoveryHash, signerEpoch);
    }

    /**
     * @notice El guardian puede vetar una propuesta de recuperación pendiente.
     * @dev El guardian debería ser un contrato (multisig o timelock) o una dirección que el quórum
     *      pueda reemplazar con `setGuardian`, para que no sea un punto único de bloqueo.
     */
    function cancelRecovery(bytes32 recoveryHash) external onlyGuardian {
        RecoveryProposal storage proposal = _recoveryProposals[recoveryHash];
        require(proposal.proposedAt != 0, "LQ: proposal not found");
        require(!proposal.executed, "LQ: already executed");
        require(!proposal.cancelled, "LQ: already cancelled");

        proposal.cancelled = true;
        emit RecoveryCancelled(recoveryHash, msg.sender);
    }

    // ═════════════ GUARDIAN ═════════════

    /// @notice Cambia el guardian. Requiere quórum de las tres capas (como cualquier acción).
    function setGuardian(address _newGuardian) external virtual {
        require(_newGuardian != address(0), "LQ: invalid guardian");
        bytes32 txHash = _computeActionHash("setGuardian", abi.encode(_newGuardian));
        if (!confirm(txHash, "setGuardian")) return;
        guardian = _newGuardian;
        emit GuardianUpdated(_newGuardian);
    }

    // ═════════════ CONFIRMACIONES DE ACCIONES ═════════════

    function confirmServers(
        bytes32 txHash,
        string memory actionType
    ) internal returns (bool) {
        require(!isExecuted[txHash], "LQ: already executed");
        uint8 sType = signerType[msg.sender];
        require(sType == 1 || sType == 2, "LQ: not a server layer");
        require(!isConfirmed[txHash][msg.sender], "LQ: already confirmed");

        isConfirmed[txHash][msg.sender] = true;

        if (sType == 1) {
            machineConfirmations[txHash]++;
        } else {
            institutionConfirmations[txHash]++;
        }

        if (confirmationCount[txHash] == 0) {
            emit ActionProposed(txHash, msg.sender, actionType);
        }

        confirmationCount[txHash]++;
        emit ActionConfirmed(txHash, msg.sender);

        if (
            machineConfirmations[txHash] >= requiredMachines &&
            institutionConfirmations[txHash] >= requiredInstitutions
        ) {
            isExecuted[txHash] = true;
            actionNonce[actionType]++;
            emit ActionExecuted(txHash);
            return true;
        }

        return false;
    }

    function confirm(
        bytes32 txHash,
        string memory actionType
    ) internal returns (bool) {
        require(!isExecuted[txHash], "LQ: already executed");
        require(signerType[msg.sender] != 0, "LQ: invalid signer");
        require(!isConfirmed[txHash][msg.sender], "LQ: already confirmed");

        isConfirmed[txHash][msg.sender] = true;
        uint8 sType = signerType[msg.sender];

        if (sType == 1) {
            machineConfirmations[txHash]++;
        } else if (sType == 2) {
            institutionConfirmations[txHash]++;
        } else if (sType == 3) {
            humanConfirmations[txHash]++;
        }

        if (confirmationCount[txHash] == 0) {
            emit ActionProposed(txHash, msg.sender, actionType);
        }

        confirmationCount[txHash]++;
        emit ActionConfirmed(txHash, msg.sender);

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

    /// @dev Incluye `signerEpoch`: tras una rotación, las confirmaciones anteriores no cuentan.
    function _computeActionHash(
        string memory actionType,
        bytes memory params
    ) internal view returns (bytes32) {
        return keccak256(abi.encode(
            keccak256(bytes(actionType)),
            address(this),
            block.chainid,
            keccak256(params),
            actionNonce[actionType],
            signerEpoch
        ));
    }

    // ═════════════ VISTAS ═════════════

    function getRecoveryProposal(bytes32 recoveryHash) external view returns (RecoveryInfo memory info) {
        RecoveryProposal storage p = _recoveryProposals[recoveryHash];
        require(p.proposedAt != 0, "LQ: proposal not found");
        info = RecoveryInfo({
            proposedAt: p.proposedAt,
            epoch: p.epoch,
            confirmations: p.confirmations,
            machineVotes: p.machineVotes,
            institutionVotes: p.institutionVotes,
            humanVotes: p.humanVotes,
            newRequiredMachines: p.newRequiredMachines,
            newRequiredInstitutions: p.newRequiredInstitutions,
            newRequiredHumans: p.newRequiredHumans,
            executed: p.executed,
            cancelled: p.cancelled
        });
    }

    function getRecoverySigners(bytes32 recoveryHash)
    external
    view
    returns (address[] memory, address[] memory, address[] memory)
    {
        RecoveryProposal storage p = _recoveryProposals[recoveryHash];
        require(p.proposedAt != 0, "LQ: proposal not found");
        return (p.newMachines, p.newInstitutions, p.newHumans);
    }

    function hasConfirmedRecovery(bytes32 recoveryHash, address account) external view returns (bool) {
        return _recoveryProposals[recoveryHash].confirmedBy[account];
    }

    function _isSigner(address account) public view returns (bool) {
        return signerType[account] != 0;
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

    // ═════════════ INTERNAS ═════════════

    function _requireActiveProposal(RecoveryProposal storage proposal) private view {
        require(proposal.proposedAt != 0, "LQ: proposal not found");
        require(!proposal.executed, "LQ: already executed");
        require(!proposal.cancelled, "LQ: cancelled");
        require(proposal.epoch == signerEpoch, "LQ: stale proposal");
        require(block.timestamp <= proposal.proposedAt + RECOVERY_WINDOW, "LQ: proposal expired");
    }

    function _registerRecoveryVote(RecoveryProposal storage proposal) private {
        proposal.confirmedBy[msg.sender] = true;
        proposal.confirmations++;

        uint8 sType = signerType[msg.sender];
        if (sType == 1) {
            proposal.machineVotes++;
        } else if (sType == 2) {
            proposal.institutionVotes++;
        } else {
            proposal.humanVotes++;
        }
    }

    /// @dev Mayoría estricta, máximo de firmantes y coherencia de la capa opcional.
    function _validateLayer(address[] memory accounts, uint256 required, bool optional) private pure {
        if (accounts.length == 0) {
            require(optional && required == 0, "LQ: empty layer");
            return;
        }
        require(accounts.length <= MAX_SIGNERS_PER_LAYER, "LQ: too many signers");
        require(required > 0 && required <= accounts.length, "LQ: invalid required");
        require(required * 2 > accounts.length, "LQ: threshold below majority");
    }

    /// @dev Sin direcciones cero ni duplicados, dentro de cada capa y entre capas.
    function _validateSigners(
        address[] memory a,
        address[] memory b,
        address[] memory c
    ) private pure {
        uint256 total = a.length + b.length + c.length;
        address[] memory all = new address[](total);
        uint256 k;
        for (uint256 i = 0; i < a.length; i++) all[k++] = a[i];
        for (uint256 i = 0; i < b.length; i++) all[k++] = b[i];
        for (uint256 i = 0; i < c.length; i++) all[k++] = c[i];

        for (uint256 i = 0; i < total; i++) {
            require(all[i] != address(0), "LQ: zero address proposed");
            for (uint256 j = i + 1; j < total; j++) {
                require(all[i] != all[j], "LQ: duplicate proposed");
            }
        }
    }

    function _addSigners(address[] memory accounts, uint8 typeId, address[] storage storageArray) private {
        for (uint256 i = 0; i < accounts.length; i++) {
            address acc = accounts[i];
            require(acc != address(0), "LQ: zero address");
            require(signerType[acc] == 0, "LQ: duplicate signer");
            signerType[acc] = typeId;
            storageArray.push(acc);
        }
    }

    function _clearSigners(address[] storage storageArray) private {
        for (uint256 i = 0; i < storageArray.length; i++) {
            signerType[storageArray[i]] = 0;
        }
        while (storageArray.length > 0) {
            storageArray.pop();
        }
    }
}

/// @notice Low Life, High Tech - Todos los derechos reservados.
