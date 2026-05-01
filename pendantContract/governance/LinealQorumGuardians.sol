// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

/**
 * @title MultiSigBase
 * @author Akron
 * @notice "A technical wall against the single point of failure.
 *          Digital democracy forged in code,
 *          neutralizing centralized power
 *          through the math of many.
 *          Secure against the quantum collapse of time."
 *          - Genesis 0
 */
abstract contract LinealQorumGuardians {

    address[] public signers;
    uint256 public requiredSignatures;
    address public guardian; // The Recovery Council (Cold Storage/Internal Network)

    // mapping(txHash => signer => confirmed)
    mapping(bytes32 => mapping(address => bool)) public isConfirmed;
    // mapping(txHash => confirmationCount)
    mapping(bytes32 => uint256) public confirmationCount;
    // mapping(txHash => executed)
    mapping(bytes32 => bool) public isExecuted;

    // CAPA POST-CUÁNTICA: Compromisos de hash (Resistencia a computación cuántica)
    // El atacante puede romper la firma ECDSA, pero no puede obtener la pre-imagen del hash.
    mapping(address => bytes32) public quantumCommitments;

    event ActionProposed(bytes32 indexed txHash, address indexed proposer, string actionType);
    event ActionConfirmed(bytes32 indexed txHash, address indexed signer);
    event ActionExecuted(bytes32 indexed txHash);
    event SignersRotated(address[] newSigners, uint256 newRequired);
    event GuardianUpdated(address newGuardian);
    event QuantumCommitmentUpdated(address indexed signer, bytes32 commitment);

    modifier onlySigner() {
        require(_isSigner(msg.sender), "MultiSig: caller is not a signer");
        _;
    }

    modifier onlyGuardian() {
        require(msg.sender == guardian, "MultiSig: only guardian");
        _;
    }

    constructor(address[] memory _signers, uint256 _required) {
        require(_signers.length >= _required, "MultiSig: signers < required");
        require(_required > 3, "MultiSig: required must be > 3");

        for (uint256 i = 0; i < _signers.length; i++) {
            require(_signers[i] != address(0), "MultiSig: invalid signer");
            // Check for duplicates
            for (uint256 j = 0; j < i; j++) {
                require(_signers[i] != _signers[j], "MultiSig: duplicate signer");
            }
            signers.push(_signers[i]);
        }
        requiredSignatures = _required;
    }

    // --- RECOVERY MECHANISM ---
    function recoverSigners(address[] memory _newSigners, uint256 _newRequired) external onlyGuardian {
        require(_newSigners.length >= _newRequired, "MultiSig: signers < required");
        require(_newRequired > 0, "MultiSig: required > 0");

        for (uint256 i = 0; i < _newSigners.length; i++) {
            require(_newSigners[i] != address(0), "MultiSig: invalid signer");
            for (uint256 j = 0; j < i; j++) {
                require(_newSigners[i] != _newSigners[j], "MultiSig: duplicate signer");
            }
        }

        signers = _newSigners;
        requiredSignatures = _newRequired;
        emit SignersRotated(_newSigners, _newRequired);
    }

    function setGuardian(address _newGuardian) external onlyGuardian {
        require(_newGuardian != address(0), "MultiSig: invalid guardian");
        guardian = _newGuardian;
        emit GuardianUpdated(_newGuardian);
    }

    function _isSigner(address account) public view returns (bool) {
        for (uint256 i = 0; i < signers.length; i++) {
            if (signers[i] == account) return true;
        }
        return false;
    }

    /**
     * @notice Registra el compromiso cuántico del firmante.
     * @param _hash El hash del secreto (keccak256(secreto)) que se usará para confirmar acciones.
     */
    function setQuantumCommitment(bytes32 _hash) external onlySigner {
        require(_hash != bytes32(0), "MultiSig: invalid hash");
        quantumCommitments[msg.sender] = _hash;
        emit QuantumCommitmentUpdated(msg.sender, _hash);
    }

    // Nonce por tipo de acción para garantizar unicidad en transacciones repetidas
    mapping(string => uint256) public actionNonce;

    function getActionNonce(string memory actionType) public view returns (uint256) {
        return actionNonce[actionType];
    }

    /**
     * @dev Lógica genérica para confirmar una acción.
     * Retorna true si se alcanzó el umbral y puede ejecutarse.
     */
    function _confirmAction(bytes32 txHash, string memory actionType) internal returns (bool) {
        require(!isExecuted[txHash], "MultiSig: action already executed");
        require(!isConfirmed[txHash][msg.sender], "MultiSig: already confirmed");

        isConfirmed[txHash][msg.sender] = true;
        confirmationCount[txHash]++;

        if (confirmationCount[txHash] == 1) {
            emit ActionProposed(txHash, msg.sender, actionType);
        }

        emit ActionConfirmed(txHash, msg.sender);

        if (confirmationCount[txHash] >= requiredSignatures) {
            isExecuted[txHash] = true;
            actionNonce[actionType]++; // Incrementamos nonce para invalidar este hash futuro
            emit ActionExecuted(txHash);
            return true;
        }

        return false;
    }

    /**
     * @dev Lógica de confirmación con Factor de Resistencia Cuántica.
     * Verifica que el secreto (pre-imagen) coincida con el compromiso registrado.
     */
    function _confirmActionQuantum(
        bytes32 txHash,
        string memory actionType,
        string memory secret
    ) internal returns (bool) {
        bytes32 commitment = quantumCommitments[msg.sender];
        require(commitment != bytes32(0), "Quantum: No commitment registered");
        require(keccak256(abi.encodePacked(secret)) == commitment, "Quantum: Invalid Secret");

        return _confirmAction(txHash, actionType);
    }
}
