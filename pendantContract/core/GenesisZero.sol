// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../core/Groth16Verifier.sol";

abstract contract GenesisZero {

    address[] public signers;
    uint256 public requiredSignatures;

    mapping(bytes32 => mapping(address => bool)) public isConfirmed;
    mapping(bytes32 => uint256) public confirmationCount;
    mapping(bytes32 => bool) public isExecuted;

    mapping(address => bytes32) public quantumCommitments;
    mapping(bytes32 => bool) public usedNullifiers;

    struct ZKProof {
        uint[2] pA;
        uint[2][2] pB;
        uint[2] pC;
        // Orden exacto que produce snarkJS para SecretVerifierGenesis():
        // [0] nullifier      ← output
        // [1] commitment     ← public input (1º en component main)
        // [2] txHash         ← public input (2º)
        // [3] chainId        ← public input (3º)  ← CORREGIDO (era signerAddress)
        // [4] signerAddress  ← public input (4º)  ← CORREGIDO (era chainId)
        uint[5] pubSignals;
    }

    Groth16Verifier public zkVerifier;

    event ActionProposed(bytes32 indexed txHash, address indexed proposer, string actionType);
    event ActionConfirmed(bytes32 indexed txHash, address indexed signer);
    event ActionExecuted(bytes32 indexed txHash);
    event QuantumCommitmentUpdated(address indexed signer, bytes32 commitment);

    modifier onlySigner() {
        require(_isSigner(msg.sender), "MultiSig: caller is not a signer");
        _;
    }

    constructor(
        address[] memory _signers,
        uint256 _required,
        address _zkVerifier
    ) {
        require(_signers.length >= _required, "MultiSig: signers < required");
        require(_required > 0, "MultiSig: required must be > 0");
        require(_zkVerifier != address(0), "MultiSig: invalid zkVerifier");

        for (uint256 i = 0; i < _signers.length; i++) {
            require(_signers[i] != address(0), "MultiSig: invalid signer");
            for (uint256 j = 0; j < i; j++) {
                require(_signers[i] != _signers[j], "MultiSig: duplicate signer");
            }
            signers.push(_signers[i]);
        }
        requiredSignatures = _required;
        zkVerifier = Groth16Verifier(_zkVerifier);
    }

    function _isSigner(address account) public view returns (bool) {
        for (uint256 i = 0; i < signers.length; i++) {
            if (signers[i] == account) return true;
        }
        return false;
    }

    function setQuantumCommitment(bytes32 _hash) external onlySigner {
        require(_hash != bytes32(0), "MultiSig: invalid hash");
        quantumCommitments[msg.sender] = _hash;
        emit QuantumCommitmentUpdated(msg.sender, _hash);
    }

    function confirmWithZK(
        bytes32 txHash,
        string memory actionType,
        ZKProof calldata proof
    ) internal returns (bool) {
        // BLOQUE G: guard temprano
        require(!isExecuted[txHash], "ZK: action already executed");

        require(_isSigner(msg.sender), "ZK: not a signer");
        require(quantumCommitments[msg.sender] != bytes32(0), "ZK: commitment required");

        // [0] nullifier — anti-replay
        require(!usedNullifiers[bytes32(proof.pubSignals[0])], "ZK: nullifier already used");

        // [1] commitment — binding al secreto registrado on-chain
        require(
            quantumCommitments[msg.sender] == bytes32(proof.pubSignals[1]),
            "ZK: commitment mismatch"
        );

        // [2] txHash — binding a la acción concreta
        require(
            txHash == bytes32(proof.pubSignals[2]),
            "ZK: txHash mismatch"
        );

        // [3] chainId — domain separation anti-fork (CORREGIDO: era signerAddress)
        require(
            block.chainid == proof.pubSignals[3],
            "ZK: chainId mismatch"
        );

        // [4] signerAddress — identity binding (CORREGIDO: era chainId)
        require(
            msg.sender == address(uint160(proof.pubSignals[4])),
            "ZK: signer mismatch"
        );

        // Verificación ZK al final — operación más costosa
        require(
            zkVerifier.verifyProof(proof.pA, proof.pB, proof.pC, proof.pubSignals),
            "ZK: Invalid proof"
        );

        // Quemar nullifier después de verificación exitosa
        usedNullifiers[bytes32(proof.pubSignals[0])] = true;

        return _confirmAction(txHash, actionType);
    }

    mapping(string => uint256) public actionNonce;

    function getActionNonce(string memory actionType) public view returns (uint256) {
        return actionNonce[actionType];
    }

    function _confirmAction(bytes32 txHash, string memory actionType) internal returns (bool) {
        // BLOQUE G: segunda línea de defensa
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
            actionNonce[actionType]++;
            emit ActionExecuted(txHash);
            return true;
        }

        return false;
    }
}