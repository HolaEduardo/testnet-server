// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../governance/LinealQorum.sol";
import "../economy/banks/LinealQorumBank.sol";
import "contracts/economy/token/LinealToken.sol";
import "contracts/identity/LinealCitizens.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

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
contract LinealInstitution is LinealQorum, Ownable {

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
        address[] memory _machines,
        uint256 _requiredMachines,
        address[] memory _institutions,
        uint256 _requiredInstitutions,
        address[] memory _humans,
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
    ) Ownable(msg.sender) {
        institutionName = _institutionName;
    }

    function setLinealContracts(address _linealIdentity, address _linealToken, address _institutionBank, address _stableCoinAddress)
    external onlyOwner {
        if (address(linealIdentity) != address(0)) revert IdentityAlreadyLinked();
        if (_linealIdentity == address(0)) revert InvalidIdentityAddress();
        linealIdentity = _linealIdentity;
        linealCoin = _linealToken;
        institutionBank = _institutionBank;
        stableCoin = _stableCoinAddress;   // ← faltaba
        emit IdentityLinked(_linealIdentity);
        emit BankLinked(_institutionBank);
    }

    function issueIdentity(address wallet, string calldata username, string calldata imageURI) external onlyServers {
        if (address(linealIdentity) == address(0)) revert IdentityNotLinked();
        bytes32 txHash = _computeActionHash("issueIdentity", abi.encode(wallet, username, imageURI));
        if (!confirm(txHash, "issueIdentity")) return; 
        LinealCitizens(linealIdentity).mintProfile(wallet, username, imageURI, institutionName);
            emit ProfileIssued(msg.sender, username, imageURI);
    }
    /**
     * @notice Crea una nueva subcuenta asociada a esta Institución. Requiere quorum de signers.
     * @param accountName Nombre de la subcuenta.
     */
    function createSubAccount(string calldata accountName) external onlyServers {
        bytes32 txHash = _computeActionHash("createSubAccount", abi.encode(accountName));
        if (confirmMachines(txHash, "createSubAccount")) {
            LinealQorumBank(address(institutionBank)).createSubAccount(accountName);
        }
    }

    /**
     * @notice Mueve fondos entre dos subcuentas de esta Institución dentro de su Banco vinculado.
     * Requiere quorum de signers. No mueve tokens fuera del banco, solo contabilidad interna.
     */
    function moveFundsToSubAccount(
        bytes32 fromAccount,
        bytes32 toAccount,
        address tokenAddress,
        uint256 amount
    ) external onlyQorum {
        if (!activeSubAccounts[fromAccount]) revert InvalidSubAccount();
        if (!activeSubAccounts[toAccount]) revert InvalidSubAccount();

        bytes32 txHash = _computeActionHash(
            "moveFundsToSubAccount",
            abi.encode(fromAccount, toAccount, tokenAddress, amount)
        );
        if (confirm(txHash, "moveFundsToSubAccount")) {
            LinealQorumBank(address(institutionBank)).internalTransfer(fromAccount, toAccount, tokenAddress, amount);
            emit FundsMovedToSubAccount(fromAccount, toAccount, amount);
        }

        LinealQorumBank(address(institutionBank)).internalTransfer(fromAccount, toAccount, tokenAddress, amount);
        emit FundsMovedToSubAccount(fromAccount, toAccount, amount);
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