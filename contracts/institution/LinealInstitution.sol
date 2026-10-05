// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../governance/LinealQorum.sol";
import "../economy/banks/LinealQorumBank.sol";
import "../economy/token/LinealToken.sol";
import "../identity/LinealCitizens.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/**
 * @notice Interfaz mínima para invocar mint en la identidad vinculada.
 *         Renombrada para no chocar con ILinealIdentity, ya declarada en LinealQorum.sol.
 */
interface ILinealIdentityMinter {
    function mintProfile(address wallet, string calldata username, string calldata imageURI) external;
}

/**
 * @title LinealInstitution - NeoQuor
 * @notice Contrato estándar que representa a una Institución/Corporación en el ecosistema.
 */
contract LinealInstitution is LinealQorum {

    string public institutionName;
    address public linealIdentity;
    address public linealCoin;
    address public institutionBank;
    address public stableCoin;
    address public identityContract_;
    uint256 public constant CREATION_FEE = 1_000_000;
    mapping(bytes32 => bool) public activeSubAccounts;
    bytes32[] public subAccountIds;
    uint256 public constant IDENTITY_FEE = 5_000_000; // 5 USDC (6 decimales)
    string public description;

    // Directiva = los humans definidos al desplegar
    address[] private _directiva;
    mapping(address => bool) public isDirectiva;

    event DescriptionUpdated(string newDescription);
    event SubAccountCreated(bytes32 indexed accountId, string accountName);
    event FundsMovedToSubAccount(bytes32 indexed fromAccount, bytes32 indexed toAccount, uint256 amount);
    event BankLinked(address indexed bankAddress);
    event IdentityLinked(address indexed identityAddress);
    event ProfileIssued(address indexed wallet, string username, string imageURI);
    event PaymentProcessed(address indexed wallet, uint256 amount);

    error IdentityAlreadyLinked();
    error InvalidIdentityAddress();
    error IdentityNotLinked();
    error MintFailed();
    error PaymentFailed();
    error BankNotLinked();
    error InvalidSubAccount();

    constructor(
        string memory _institutionName,
        string memory _description,
        address[] memory _machines,
        address[] memory _institutions,
        address[] memory _humans,
        uint256 _requiredMachines,
        uint256 _requiredInstitutions,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum
    ) LinealQorum(
    _machines,
    _requiredMachines,
    _institutions,
    _requiredInstitutions,
    _humans,
    _requiredHumans,
    _recoveryQuorum
    ) {
        institutionName = _institutionName;
        description = _description;

        // La directiva son los humans definidos
        for (uint256 i; i < _humans.length; i++) {
            address h = _humans[i];
            if (h != address(0) && !isDirectiva[h]) {
                isDirectiva[h] = true;
                _directiva.push(h);
            }
        }

        institutionBank = address(new LinealQorumBank(address(this)));
        emit BankLinked(institutionBank);
    }

    function setLinealContracts(address _linealIdentity, address _linealToken, address _institutionBank, address _stableCoinAddress)
    external onlyServers {
        if (address(linealIdentity) != address(0)) revert IdentityAlreadyLinked();
        if (_linealIdentity == address(0)) revert InvalidIdentityAddress();
        linealIdentity = _linealIdentity;
        linealCoin = _linealToken;
        institutionBank = _institutionBank;
        stableCoin = _stableCoinAddress;   // ← faltaba
        emit IdentityLinked(_linealIdentity);
        emit BankLinked(_institutionBank);
    }

    /**
     * @notice Crea una nueva subcuenta asociada a esta Institución. Requiere quorum de signers.
     * @param accountName Nombre de la subcuenta.
     */
    function createSubAccount(string calldata accountName) external onlyQorum {
        if (institutionBank == address(0)) revert BankNotLinked();

        bytes32 txHash = _computeActionHash("createSubAccount", abi.encode(accountName));
        if (!confirm(txHash, "createSubAccount")) return;

        bytes32 id = LinealQorumBank(institutionBank).createSubAccount(accountName);
        activeSubAccounts[id] = true;
        subAccountIds.push(id);
        emit SubAccountCreated(id, accountName);
    }

    function moveFundsToSubAccount(
        bytes32 fromAccount,
        bytes32 toAccount,
        uint256 amount
    ) external onlyQorum {
        if (institutionBank == address(0)) revert BankNotLinked();
        if (!activeSubAccounts[fromAccount]) revert InvalidSubAccount();
        if (!activeSubAccounts[toAccount]) revert InvalidSubAccount();

        bytes32 txHash = _computeActionHash(
            "moveFundsToSubAccount",
            abi.encode(fromAccount, toAccount, amount)
        );
        if (!confirm(txHash, "moveFundsToSubAccount")) return;

        LinealQorumBank(institutionBank).internalTransfer(fromAccount, toAccount, amount);
        emit FundsMovedToSubAccount(fromAccount, toAccount, amount);
    }

    function releaseFromBank(
        bytes32 accountId,
        address payable to,
        uint256 amount,
        bytes32 reason
    ) external onlyQorum {
        if (institutionBank == address(0)) revert BankNotLinked();
        if (!activeSubAccounts[accountId]) revert InvalidSubAccount();

        bytes32 txHash = _computeActionHash(
            "releaseFromBank",
            abi.encode(accountId, to, amount, reason)
        );
        if (!confirm(txHash, "releaseFromBank")) return;

        LinealQorumBank(institutionBank).release(accountId, to, amount, reason);
    }

    function getDirectiva() external view returns (address[] memory) {
        return _directiva;
    }

    function setDescription(string calldata newDescription) external onlyQorum {
        bytes32 txHash = _computeActionHash("setDescription", abi.encode(newDescription));
        if (!confirm(txHash, "setDescription")) return;

        description = newDescription;
        emit DescriptionUpdated(newDescription);
    }

    /**
     * @notice Devuelve todas las subcuentas creadas por esta Institución.
     */
    function getSubAccounts() external view returns (bytes32[] memory) {
        return subAccountIds;
    }

    /**
     * @notice Devuelve la dirección del banco vinculado a esta institución.
     */
    function getInstitutionBank() external view returns (address) {
        return address(institutionBank);
    }
}