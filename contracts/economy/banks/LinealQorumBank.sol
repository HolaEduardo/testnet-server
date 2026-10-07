// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../governance/LinealQorum.sol";
import "../economy/banks/LinealQorumBank.sol";
import "../economy/token/LinealToken.sol";
import "../institution/LinealTender.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/// @notice Interfaz mínima de LinealCitizens (no embebe su bytecode).
interface ILinealCitizens {
    function owner() external view returns (address);
    function mintProfile(address wallet, string calldata username, string calldata imageURI) external;
    function setImageURI(address wallet, string calldata newImageURI) external;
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
    address public institutionTender;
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
    event TendersLinked(address indexed tendersAddress);
    event IdentityLinked(address indexed identityAddress);
    event ProfileIssued(address indexed wallet, string username, string imageURI);
    event ProfileImageUpdated(address indexed wallet, string newImageURI);
    event TenderIssued(uint256 indexed tokenId, string title, string documentURL);
    event PaymentProcessed(address indexed wallet, uint256 amount);

    error IdentityAlreadyLinked();
    error InvalidIdentityAddress();
    error IdentityOwnerMismatch();
    error IdentityNotLinked();
    error MintFailed();
    error PaymentFailed();
    error BankNotLinked();
    error TendersNotLinked();
    error InvalidSubAccount();

    constructor(
        address _tokenAddress,
        uint256 _bps,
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
        linealCoin = _tokenAddress;
        // La directiva son los humans definidos
        for (uint256 i; i < _humans.length; i++) {
            address h = _humans[i];
            if (h != address(0) && !isDirectiva[h]) {
                isDirectiva[h] = true;
                _directiva.push(h);
            }
        }

        // Banco: esta Institución es su owner. _bps = fee de rewards por transferencia interna.
        LinealQorumBank bank = new LinealQorumBank(address(this), _tokenAddress, _bps);
        institutionBank = address(bank);

        // La subcuenta "Rewards" la crea el banco en su constructor: se registra aquí también.
        bytes32 rewardsId = bank.rewardsAccountId();
        activeSubAccounts[rewardsId] = true;
        subAccountIds.push(rewardsId);

        emit BankLinked(institutionBank);

        // Licitaciones (NFT): esta Institución es su owner
        institutionTender = address(
            new LinealTender(
                string.concat(_institutionName, " Tenders"),
                "TENDER",
                address(this)
            )
        );
        emit TendersLinked(institutionTender);
    }

    // ───────────── Vinculación de identidad (desplegada aparte) ─────────────

    /**
     * @notice Vincula el contrato LinealCitizens desplegado aparte. Requiere quórum de servers.
     *         Solo se puede vincular una vez, y esta Institución debe ser su owner.
     */
    function setLinealIdentity(address _linealIdentity) external onlyServers {
        if (linealIdentity != address(0)) revert IdentityAlreadyLinked();
        if (_linealIdentity == address(0)) revert InvalidIdentityAddress();
        if (ILinealCitizens(_linealIdentity).owner() != address(this)) revert IdentityOwnerMismatch();
        linealIdentity = _linealIdentity;
        emit IdentityLinked(_linealIdentity);
    }

    /**
     * @notice Crea una nueva subcuenta asociada a esta Institución. Requiere quorum de signers.
     * @param accountName Nombre de la subcuenta.
     */
    function createSubAccount(string calldata accountName) external onlyServers {
        if (institutionBank == address(0)) revert BankNotLinked();

        bytes32 txHash = _computeActionHash("createSubAccount", abi.encode(accountName));
        if (!confirmServers(txHash, "createSubAccount")) return;

        bytes32 id = LinealQorumBank(institutionBank).createSubAccount(accountName);
        activeSubAccounts[id] = true;
        subAccountIds.push(id);
        emit SubAccountCreated(id, accountName);
    }

    function moveFundsToSubAccount(
        bytes32 fromAccount,
        bytes32 toAccount,
        uint256 amount
    ) external onlyServers {
        if (institutionBank == address(0)) revert BankNotLinked();
        if (!activeSubAccounts[fromAccount]) revert InvalidSubAccount();
        if (!activeSubAccounts[toAccount]) revert InvalidSubAccount();

        bytes32 txHash = _computeActionHash(
            "moveFundsToSubAccount",
            abi.encode(fromAccount, toAccount, amount)
        );
        if (!confirmServers(txHash, "moveFundsToSubAccount")) return;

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

    // ───────────── Licitaciones (LinealTenders) ─────────────

    function mintTender(
        string calldata title,
        string calldata tenderDescription,
        string calldata imageURI,
        string calldata documentURL,
        uint256 amount
    ) external onlyServers {
        if (institutionTender == address(0)) revert TendersNotLinked();

        bytes32 txHash = _computeActionHash(
            "mintTender",
            abi.encode(title, tenderDescription, imageURI, documentURL)
        );

        if (!confirmServers(txHash, "mintTender")) return;

        uint256 tokenId = LinealTender(institutionTender).mintTender(
            title,
            tenderDescription,
            imageURI,
            documentURL,
            amount
        );

        emit TenderIssued(tokenId, title, documentURL);
    }
    // ───────────── Identidad (LinealCitizens) ─────────────

    /**
     * @notice Emite un perfil soulbound en LinealCitizens. Requiere quórum de servers.
     *         La recompensa de 5 QRM sale del saldo del contrato LinealCitizens.
     */
    function mintProfile(
        address wallet,
        string calldata username,
        string calldata imageURI
    ) external onlyServers {
        if (linealIdentity == address(0)) revert IdentityNotLinked();

        bytes32 txHash = _computeActionHash(
            "mintProfile",
            abi.encode(wallet, username, imageURI)
        );
        if (!confirmServers(txHash, "mintProfile")) return;

        ILinealCitizens(linealIdentity).mintProfile(wallet, username, imageURI);
        emit ProfileIssued(wallet, username, imageURI);
    }

    /**
     * @notice Actualiza la imagen de un perfil existente. Requiere quórum de servers.
     */
    function setProfileImageURI(address wallet, string calldata newImageURI) external onlyServers {
        if (linealIdentity == address(0)) revert IdentityNotLinked();

        bytes32 txHash = _computeActionHash(
            "setProfileImageURI",
            abi.encode(wallet, newImageURI)
        );
        if (!confirmServers(txHash, "setProfileImageURI")) return;

        ILinealCitizens(linealIdentity).setImageURI(wallet, newImageURI);
        emit ProfileImageUpdated(wallet, newImageURI);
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

    /**
     * @notice Devuelve la dirección del contrato de licitaciones (LinealTenders).
     */
    function getInstitutionTender() external view returns (address) {
        return institutionTender;
    }

    /**
     * @notice Devuelve la dirección del contrato de identidad (LinealCitizens).
     */
    function getIdentity() external view returns (address) {
        return linealIdentity;
    }
}
