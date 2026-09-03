// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../core/LinealQorum.sol";
import "../economy/banks/LinealQorumBank.sol";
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

    LinealQorumBank public immutable institutionBank;
    IERC20 public immutable usdc;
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

    error IdentityAlreadyLinked();
    error InvalidIdentityAddress();
    error IdentityNotLinked();
    error MintFailed();
    error PaymentFailed();
    error BankNotLinked();
    error InvalidSubAccount();

    constructor(
        string memory _name,
        address[] memory _machines,
        uint256 _requiredMachines,
        address[] memory _institutions,
        uint256 _requiredInstitutions,
        address[] memory _humans,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum,
        address _usdc
    ) LinealQorum(
    _machines,
    _requiredMachines,
    _institutions,
    _requiredInstitutions,
    _humans,
    _requiredHumans,
    _recoveryQuorum
    ) {
        require(_usdc != address(0), "Factory: invalid USDC address");


        institutionName = _name;

        // Despliega el Banco directamente, reusando el mismo quorum de la Institución.
        // institutionAddress del Banco queda seteado a address(this) (esta Institución).
        LinealQorumBank bank = new LinealQorumBank(
            _machines,
            _requiredMachines,
            _institutions,
            _requiredInstitutions,
            _humans,
            _requiredHumans,
            _recoveryQuorum,
            address(this)
        );
        institutionBank = bank;
        emit BankLinked(address(bank));
        usdc = IERC20(_usdc);
    }

    function linkIdentity(address _identityAddress) external onlyMachines {
        if (identityContract_ != address(0)) revert IdentityAlreadyLinked();
        if (_identityAddress == address(0)) revert InvalidIdentityAddress();

        bytes32 txHash = _computeActionHash("linkIdentity", abi.encode(_identityAddress));
        if (!confirmMachines(txHash, "linkIdentity")) return;

        identityContract_ = _identityAddress;
        emit IdentityLinked(_identityAddress);
    }

    function issueIdentity(string calldata username, string calldata imageURI) external {
        if (identityContract_ == address(0)) revert IdentityNotLinked();
        uint256 allowance = usdc.allowance(msg.sender, address(this));
        require(allowance >= IDENTITY_FEE, "ERC20: insufficient allowance");
        bool paid = usdc.transferFrom(msg.sender, address(institutionBank), IDENTITY_FEE);
        if (!paid) revert PaymentFailed();
        try ILinealIdentityMinter(identityContract_).mintProfile(msg.sender, username, imageURI) {
            emit ProfileIssued(msg.sender, username, imageURI);
        } catch {
            revert MintFailed();
        }
    }

    /**
     * @notice Crea una nueva subcuenta asociada a esta Institución. Requiere quorum de signers.
     * @param accountName Nombre de la subcuenta.
     */
    function createSubAccount(string calldata accountName) external onlyMachines {
        bytes32 txHash = _computeActionHash("createSubAccount", abi.encode(accountName));
        if (confirmMachines(txHash, "createSubAccount")) {
            bytes32 accountId = keccak256(
                abi.encodePacked(accountName, address(this), block.timestamp, subAccountIds.length)
            );
            require(!activeSubAccounts[accountId], "Account ID collision");
            activeSubAccounts[accountId] = true;
            subAccountIds.push(accountId);
            emit SubAccountCreated(accountId, accountName);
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
    ) external onlySigner {
        if (!activeSubAccounts[fromAccount]) revert InvalidSubAccount();
        if (!activeSubAccounts[toAccount]) revert InvalidSubAccount();

        bytes32 txHash = _computeActionHash(
            "moveFundsToSubAccount",
            abi.encode(fromAccount, toAccount, tokenAddress, amount)
        );
        if (confirm(txHash, "moveFundsToSubAccount")) {
            institutionBank.internalTransfer(fromAccount, toAccount, tokenAddress, amount);
            emit FundsMovedToSubAccount(fromAccount, toAccount, amount);
        }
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