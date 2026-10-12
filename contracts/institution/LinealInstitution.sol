// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../governance/LinealQorum.sol";
import "../economy/banks/LinealQorumBank.sol";
import "../economy/token/LinealToken.sol";
import "../institution/LinealTender.sol";
import "../institution/LinealCitizens.sol"; // ajusta la ruta a donde esté tu archivo
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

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
    bytes32 public rewardsAccountId;
    address public stableCoin;
    address public identityContract_;
    // Cuenta propia de la institución (distinta de Rewards, de ciudadanos y de licitaciones)
    bytes32 public institutionAccountId;
    uint256 public constant CREATION_FEE = 1_000_000;
    mapping(bytes32 => bool) public activeSubAccounts;
    bytes32[] public subAccountIds;
    uint256 public constant IDENTITY_FEE = 5_000_000; // 5 USDC (6 decimales)
    string public description;

    // Directiva = los humans definidos al desplegar
    address[] private _directiva;
    mapping(address => bool) public isDirectiva;
    event RewardsAccountCreated(bytes32 indexed accountId);
    event DescriptionUpdated(string newDescription);
    event SubAccountCreated(bytes32 indexed accountId, string accountName);
    event FundsMovedToSubAccount(bytes32 indexed fromAccount, bytes32 indexed toAccount, uint256 amount);
    event FundsMovedToBank(
        bytes32 indexed fromAccount,
        address indexed destBank,
        bytes32 indexed toAccount,
        uint256 amount
    );
    event BankLinked(address indexed bankAddress);
    event TendersLinked(address indexed tendersAddress);
    event IdentityLinked(address indexed identityAddress);
    event ProfileIssued(address indexed wallet, string username, string imageURI);
    event CitizenAccountCreated(address indexed wallet, bytes32 indexed accountId);
    event ProfileImageUpdated(address indexed wallet, string newImageURI);
    event TenderIssued(uint256 indexed tokenId, string title, string documentURL);
    event PaymentProcessed(address indexed wallet, uint256 amount);
    event TenderAccountCreated(uint256 indexed tokenId, bytes32 indexed accountId);
    event InstitutionAccountCreated(bytes32 indexed accountId, string accountName);
    error MintFailed();
    error PaymentFailed();
    error BankNotLinked();
    error TendersNotLinked();
    error InvalidSubAccount();
    error InvalidDestBank();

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
        rewardsAccountId = rewardsId;          // <- nuevo
        activeSubAccounts[rewardsId] = true;
        subAccountIds.push(rewardsId);
        // Cuenta propia de la institución
        bytes32 instId = bank.createSubAccount(_institutionName);
        institutionAccountId = instId;
        activeSubAccounts[instId] = true;
        subAccountIds.push(instId);
        emit InstitutionAccountCreated(instId, _institutionName);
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

        // Identidad (NFT soulbound): esta Institución es su owner
        linealIdentity = address(
            new LinealCitizens(
                string.concat(_institutionName, " Citizens"),
                "CITIZEN",
                address(this)
            )
        );
        emit IdentityLinked(linealIdentity);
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

    /**
     * @notice Envía fondos de una subcuenta del banco de esta Institución a una subcuenta
     *         del banco de OTRA institución. Requiere quórum de signers.
     * @dev El banco destino debe custodiar el mismo token (lo valida el banco).
     *      `toAccount` pertenece al banco destino, por eso no se valida contra `activeSubAccounts`.
     * @param fromAccount Subcuenta de origen en el banco de esta Institución.
     * @param destBank    Dirección del LinealQorumBank destino.
     * @param toAccount   Subcuenta de destino en `destBank`.
     * @param amount      Monto bruto a debitar (el banco descuenta el fee de rewards).
     */
    function moveFundsToBank(
        bytes32 fromAccount,
        address destBank,
        bytes32 toAccount,
        uint256 amount
    ) external onlyQorum {
        if (institutionBank == address(0)) revert BankNotLinked();
        if (!activeSubAccounts[fromAccount]) revert InvalidSubAccount();
        if (destBank == address(0) || destBank == institutionBank) revert InvalidDestBank();

        bytes32 txHash = _computeActionHash(
            "moveFundsToBank",
            abi.encode(fromAccount, destBank, toAccount, amount)
        );
        if (!confirm(txHash, "moveFundsToBank")) return;

        LinealQorumBank(institutionBank).transferToBank(fromAccount, destBank, toAccount, amount);
        emit FundsMovedToBank(fromAccount, destBank, toAccount, amount);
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
        if (institutionBank == address(0)) revert BankNotLinked();

        {
            bytes32 txHash = _computeActionHash(
                "mintTender",
                abi.encode(title, tenderDescription, imageURI, documentURL, amount)
            );
            if (!confirmServers(txHash, "mintTender")) return;
        }

        // 1. Crear la subcuenta de la licitación en el banco
        bytes32 id = LinealQorumBank(institutionBank).createSubAccount(title);
        activeSubAccounts[id] = true;
        subAccountIds.push(id);

        // 2. Mintear la licitación pasando la subcuenta como argumento
        uint256 tokenId = LinealTender(institutionTender).mintTender(
            title,
            tenderDescription,
            imageURI,
            documentURL,
            amount,
            id
        );

        emit TenderIssued(tokenId, title, documentURL);
        emit TenderAccountCreated(tokenId, id);
    }

    // ───────────── Identidad (LinealCitizens) ─────────────

    /**
     * @notice Emite un perfil soulbound en LinealCitizens. Requiere quórum de servers.
     *         Primero crea la subcuenta del ciudadano en el banco y luego mintea el perfil
     *         pasando el id de la subcuenta. La recompensa de 5 QRM sale del saldo de LinealCitizens.
     */
    function mintProfile(
        address wallet,
        string calldata username,
        string calldata imageURI
    ) external onlyServers {
        bytes32 txHash = _computeActionHash(
            "mintProfile",
            abi.encode(wallet, username, imageURI)
        );
        if (!confirmServers(txHash, "mintProfile")) return;

        // 1. Crear la subcuenta del ciudadano en el banco
// antes: createSubAccount(username)
        bytes32 id = LinealQorumBank(institutionBank).createCitizenAccount(username);
        activeSubAccounts[id] = true;
        subAccountIds.push(id);

        // 2. Mintear el perfil pasando la subcuenta como argumento
        LinealCitizens(payable(linealIdentity)).mintProfile(wallet, username, imageURI, id);

        emit ProfileIssued(wallet, username, imageURI);
        emit CitizenAccountCreated(wallet, id);
    }

    /**
     * @notice Actualiza la imagen de un perfil existente. Requiere quórum de servers.
     */
    function setProfileImageURI(address wallet, string calldata newImageURI) external onlyServers {
        bytes32 txHash = _computeActionHash(
            "setProfileImageURI",
            abi.encode(wallet, newImageURI)
        );
        if (!confirmServers(txHash, "setProfileImageURI")) return;

        LinealCitizens(payable(linealIdentity)).setImageURI(wallet, newImageURI);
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

    function getRewardsAccountId() external view returns (bytes32) {
        return LinealQorumBank(institutionBank).rewardsAccountId();
    }
}
