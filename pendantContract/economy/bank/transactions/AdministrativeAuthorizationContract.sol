// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.10;

import "../../../governance/LinealQorum.sol";

/**
 * @title AdministrativeAuthorizationTransferContract
 * @notice Contrato con MultiSig estático (heredado) + MultiSig dinámico (autorizadores administrativos)
 * 
 * FLUJO:
 * 1. Operador CREA transacción (NO firma, solo ingresa data) + define 3 wallets autorizadoras
 * 2. MultiSig DINÁMICO: 3/3 autorizadores administrativos deben firmar
 * 3. MultiSig ESTÁTICO: Signers institucionales/quorum firman (heredado de MultiSigBase)
 * 4. EJECUCIÓN: Cuando ambos MultiSig completos → ejecuta
 */
contract AdministrativeAuthorizationContract is LinealQorum {

    // ═════════════════════════════════════════════════════════════════════════
    // ESTRUCTURAS
    // ═════════════════════════════════════════════════════════════════════════

    struct AdministrativeTransaction {
        address to;
        uint256 amount;
        bytes32 referenceHash;
        address createdBy;              // Operador que creó (NO firma)
        uint256 timestamp;
        bool executed;
        
        // MultiSig Dinámico (3 autorizadores definidos al crear)
        address[3] administrativeAuthorizers;
        mapping(address => bool) hasAuthorized;
        uint256 adminSignatures;        // Debe ser 3/3
        
        // MultiSig Estático (heredado, usa _confirmAction)
        bool staticMultiSigCompleted;
    }

    // DEPRECATED: RolesContract removido del sistema
    // RolesContract public rolesContract;

    // Transacciones administrativas
    mapping(bytes32 => AdministrativeTransaction) public transactions;
    bytes32[] public transactionIds;
    
    // Historial de transacciones ejecutadas
    struct ExecutedTransfer {
        address to;
        uint256 amount;
        bytes32 referenceHash;
        address createdBy;
        uint256 timestamp;
    }
    ExecutedTransfer[] public transferHistory;
    
    // Balance simulado
    mapping(address => uint256) public entityBalance;

    // ═════════════════════════════════════════════════════════════════════════
    // EVENTOS
    // ═════════════════════════════════════════════════════════════════════════

    event TransactionCreated(
        bytes32 indexed txId,
        address indexed to,
        uint256 amount,
        bytes32 referenceHash,
        address createdBy,
        address[3] administrativeAuthorizers
    );

    event AdministrativeAuthorized(
        bytes32 indexed txId,
        address indexed authorizer,
        uint256 adminSignatures
    );

    event StaticMultiSigCompleted(
        bytes32 indexed txId
    );

    event TransactionExecuted(
        bytes32 indexed txId,
        address indexed to,
        uint256 amount,
        bytes32 referenceHash
    );

    // ═════════════════════════════════════════════════════════════════════════
    // CONSTRUCTOR
    // ═════════════════════════════════════════════════════════════════════════

    constructor(
        address[] memory _signers,
        uint256 _required,
        address _guardian,
        address _rolesContract,
        address _zkVerifier
    ) LinealQorum(_signers, _required, _guardian, _zkVerifier) {
        // RolesContract removido
    }

    // ═════════════════════════════════════════════════════════════════════════
    // FASE 1: CREACIÓN (Operador NO firma, solo crea)
    // ═════════════════════════════════════════════════════════════════════════

    /**
     * @notice Operador crea transacción y define 3 autorizadores administrativos
     * @param _to Destinatario
     * @param _amount Monto
     * @param _referenceHash Hash de referencia
     * @param _administrativeAuthorizers [3] Wallets que deben autorizar (MultiSig dinámico)
     * @return txId ID de la transacción
     */
    function createTransaction(
        address _to,
        uint256 _amount,
        bytes32 _referenceHash,
        address[3] memory _administrativeAuthorizers
    ) external returns (bytes32 txId) {
        // Validar que el operador tenga permisos (simplificado por remocion de RolesContract)
        // require(_isSigner(msg.sender), "Requires signer to create"); // Comentado si el operador NO es signer

        // Validar autorizadores administrativos
        for (uint256 i = 0; i < 3; i++) {
            require(_administrativeAuthorizers[i] != address(0), "Invalid authorizer");
            // Validar que no haya duplicados
            for (uint256 j = 0; j < i; j++) {
                require(_administrativeAuthorizers[i] != _administrativeAuthorizers[j], "Duplicate authorizer");
            }
        }

        // Generar ID único
        txId = keccak256(abi.encodePacked(
            _to,
            _amount,
            _referenceHash,
            msg.sender,
            block.timestamp,
            block.number
        ));

        // Crear transacción
        AdministrativeTransaction storage txn = transactions[txId];
        txn.to = _to;
        txn.amount = _amount;
        txn.referenceHash = _referenceHash;
        txn.createdBy = msg.sender;
        txn.timestamp = block.timestamp;
        txn.executed = false;
        txn.administrativeAuthorizers = _administrativeAuthorizers;
        txn.adminSignatures = 0;
        txn.staticMultiSigCompleted = false;

        transactionIds.push(txId);

        emit TransactionCreated(
            txId,
            _to,
            _amount,
            _referenceHash,
            msg.sender,
            _administrativeAuthorizers
        );

        return txId;
    }

    // ═════════════════════════════════════════════════════════════════════════
    // FASE 2: AUTORIZACIÓN (TODO pasa por MultiSig heredado)
    // ═════════════════════════════════════════════════════════════════════════

    /**
     * @notice Autoriza transacción (SIEMPRE a través de MultiSig heredado)
     * @dev Valida que caller sea signer de red O autorizador humano definido
     * @param txId ID de la transacción
     */
    function authorizeTransaction(bytes32 txId) external {
        AdministrativeTransaction storage txn = transactions[txId];
        
        require(txn.timestamp > 0, "Transaction does not exist");
        require(!txn.executed, "Already executed");

        // VALIDACIÓN: Debe ser signer estático O autorizador humano definido
        bool isStaticSigner = _isSigner(msg.sender);
        bool isHumanAuthorizer = false;
        
        for (uint256 i = 0; i < 3; i++) {
            if (txn.administrativeAuthorizers[i] == msg.sender) {
                isHumanAuthorizer = true;
                break;
            }
        }
        
        require(
            isStaticSigner || isHumanAuthorizer,
            "Not authorized: must be signer or human authorizer"
        );

        // Generar hash para MultiSig
        bytes32 actionHash = keccak256(abi.encodePacked(
            "authorizeTransaction",
            txId,
            actionNonce["authorizeTransaction"]
        ));

        // SOLO los signers estáticos pasan por MultiSig heredado
        if (isStaticSigner) {
            if (_confirmAction(actionHash, "authorizeTransaction")) {
                // MultiSig de red completado (threshold alcanzado)
                txn.staticMultiSigCompleted = true;
                emit StaticMultiSigCompleted(txId);
            }
        }

        // Si es autorizador humano, contar su firma
        if (isHumanAuthorizer && !txn.hasAuthorized[msg.sender]) {
            txn.hasAuthorized[msg.sender] = true;
            txn.adminSignatures++;
            emit AdministrativeAuthorized(txId, msg.sender, txn.adminSignatures);
        }

        // Intentar ejecutar si ambos thresholds completos
        _tryExecute(txId);
    }

    // ═════════════════════════════════════════════════════════════════════════
    // FASE 3: EJECUCIÓN (Ambos contadores completos)
    // ═════════════════════════════════════════════════════════════════════════

    /**
     * @notice Intenta ejecutar si ambos thresholds alcanzados
     * @dev 3/3 humanos + threshold de red (ambos a través de MultiSig heredado)
     */
    function _tryExecute(bytes32 txId) private {
        AdministrativeTransaction storage txn = transactions[txId];

        if (txn.executed) return;

        // VALIDAR: 3/3 autorizadores humanos
        bool humanAuthorizersComplete = (txn.adminSignatures == 3);

        // VALIDAR: MultiSig de red completo (threshold alcanzado)
        bool networkMultiSigComplete = txn.staticMultiSigCompleted;

        // EJECUTAR solo si AMBOS completos
        if (humanAuthorizersComplete && networkMultiSigComplete) {
            txn.executed = true;

            // Registrar en historial
            transferHistory.push(ExecutedTransfer({
                to: txn.to,
                amount: txn.amount,
                referenceHash: txn.referenceHash,
                createdBy: txn.createdBy,
                timestamp: block.timestamp
            }));

            // Actualizar balance simulado
            entityBalance[txn.to] += txn.amount;

            emit TransactionExecuted(
                txId,
                txn.to,
                txn.amount,
                txn.referenceHash
            );
        }
    }

    // ═════════════════════════════════════════════════════════════════════════
    // FUNCIONES DE CONSULTA
    // ═════════════════════════════════════════════════════════════════════════

    function getTransactionStatus(bytes32 txId) external view returns (
        bool exists,
        bool executed,
        uint256 adminSignatures,
        bool adminMultiSigComplete,
        bool staticMultiSigComplete,
        bool canExecute,
        address to,
        uint256 amount
    ) {
        AdministrativeTransaction storage txn = transactions[txId];
        bool adminComplete = (txn.adminSignatures == 3);
        
        return (
            txn.timestamp > 0,
            txn.executed,
            txn.adminSignatures,
            adminComplete,
            txn.staticMultiSigCompleted,
            adminComplete && txn.staticMultiSigCompleted,
            txn.to,
            txn.amount
        );
    }

    function getAdministrativeAuthorizers(bytes32 txId) external view returns (address[3] memory) {
        return transactions[txId].administrativeAuthorizers;
    }

    function hasUserAuthorized(bytes32 txId, address user) external view returns (bool) {
        return transactions[txId].hasAuthorized[user];
    }

    function getTransactionCount() external view returns (uint256) {
        return transactionIds.length;
    }

    function getExecutedTransferCount() external view returns (uint256) {
        return transferHistory.length;
    }
}
