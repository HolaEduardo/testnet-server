// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../../governance/LinealQorum.sol";
import "../economy/bank/LinealQorumBank.sol";

/**
 * @title LinealInstitution
 * @notice Contrato estándar que representa a una Institución/Corporación en el ecosistema.
 * Actúa como la entidad central que gobierna su propio Banco, maneja sus subfondos
 * y opera bajo la junta de guardianes MultiSig.
 */
contract LinealInstitution is LinealQorum {
    
    string public institutionName;
    
    // El Banco Central de esta Institución (Se liga después de la creación)
    LinealQorumBank public institutionBank;

    // Registro de Subcuentas (Subfondos) de la Institución
    // accountId => está activa
    mapping(bytes32 => bool) public activeSubAccounts;
    bytes32[] public subAccountIds;
    uint256 public totalSigners;

    event SubAccountCreated(bytes32 indexed accountId, string accountName);
    event FundsMovedToSubAccount(bytes32 indexed fromAccount, bytes32 indexed toAccount, uint256 amount);
    event BankLinked(address indexed bankAddress);

    constructor(
    string memory _name,
    address[] memory _machines,
    uint256 _requiredMachines,
    address[] memory _institutions,
    uint256 _requiredInstitutions,
    address[] memory _humans,
    uint256 _requiredHumans,
    uint256 _recoveryQuorum,
    address _zkVerifier
    ) LinealQorum(
    _machines,
    _requiredMachines,
    _institutions,
    _requiredInstitutions,
    _humans,
    _requiredHumans,
    _recoveryQuorum
    )  {
        totalSigners = _machines.length + _institutions.length + _humans.length;
        require(totalSigners >= 11, "Institution: Minimum 11 signers required for distributed consensus");
        institutionName = _name;
    }

    /**
     * @notice Vincula el Banco Central a esta Institución una vez que el banco es desplegado.
     * Requiere autorización de la junta directiva (MultiSig).
     */
    function linkBank(address _bankAddress) external onlySigner {
        require(address(institutionBank) == address(0), "Institution: Bank already linked");
        require(_bankAddress != address(0), "Institution: Invalid bank address");

        bytes32 txHash = keccak256(abi.encodePacked(
            "linkBank",
            _bankAddress,
            actionNonce["linkBank"]
        ));

        if (_confirmAction(txHash, "linkBank")) {
            institutionBank = LinealQorumBank(_bankAddress);
            emit BankLinked(_bankAddress);
        }
    }

    /**
     * @notice La junta directiva (MultiSig) crea un nuevo Subfondo (Cuenta).
     * @param accountName Nombre legible de la cuenta (ej. "Tesorería Operativa")
     */
    function createSubAccount(string memory accountName) external onlySigner {
        // Generamos un ID único para la subcuenta
        bytes32 accountId = keccak256(abi.encodePacked(accountName, address(this), block.timestamp));
        
        bytes32 txHash = keccak256(abi.encodePacked(
            "createSubAccount",
            accountId,
            actionNonce["createSubAccount"]
        ));

        if (_confirmAction(txHash, "createSubAccount")) {
            require(!activeSubAccounts[accountId], "Account ID collision");
            
            activeSubAccounts[accountId] = true;
            subAccountIds.push(accountId);
            
            emit SubAccountCreated(accountId, accountName);
        }
    }

    /**
     * @notice Devuelve todas las subcuentas creadas por esta Institución.
     */
    function getSubAccounts() external view returns (bytes32[] memory) {
        return subAccountIds;
    }
}
