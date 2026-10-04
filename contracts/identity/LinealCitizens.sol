// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/utils/Base64.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "../governance/LinealQorum.sol";

/**
 * @title LinealCitizens - NeoQuor
 * @notice Identidad soulbound. Cada emisión paga 5 QRM a la wallet que recibe el perfil.
 */
contract LinealCitizens is ERC721, LinealQorum, ReentrancyGuard {

    uint256 public constant MINT_REWARD = 5 ether; // 5 QRM por emisión

    uint256 public tokenCounter;

    mapping(address => uint256) public walletToToken;
    mapping(string => bool) public usernameTaken;

    struct Profile {
        uint256 tokenId;
        string username;
        string imageURI;
    }

    mapping(address => Profile) public profiles;

    event ProfileMinted(
        uint256 indexed tokenId,
        address indexed wallet,
        string username,
        string imageURI
    );
    event ImageURIUpdated(address indexed wallet, string newImageURI);
    event Deposited(address indexed from, uint256 amount);
    event MintRewardPaid(address indexed wallet, uint256 amount);

    error InvalidWallet();
    error ProfileAlreadyExists();
    error EmptyUsername();
    error UsernameTooLong();
    error UsernameTaken();
    error ProfileDoesNotExist();
    error EmptyImageURI();
    error NonTransferable();
    error TokenDoesNotExist();
    error InsufficientContractBalance();
    error RewardTransferFailed();

    constructor(
        string memory _identityCardName,
        string memory _identityCardSymbol,
        address[] memory _machines,
        address[] memory _institutions,
        address[] memory _humans,
        uint256 _requiredInstitutions,
        uint256 _requiredMachines,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum
    )
    LinealQorum(
    _machines,
    _requiredMachines,
    _institutions,
    _requiredInstitutions,
    _humans,
    _requiredHumans,
    _recoveryQuorum
    )
    ERC721(_identityCardName, _identityCardSymbol)
    {}

    /// @notice Depositar QRM para fondear las recompensas.
    receive() external payable {
        emit Deposited(msg.sender, msg.value);
    }

    function deposit() external payable {
        emit Deposited(msg.sender, msg.value);
    }

    /**
     * @notice Mintea un perfil (quórum de servers) y paga 5 QRM a `wallet`.
     * @param wallet    Wallet que recibe el perfil y la recompensa.
     * @param _name     Username (máx. 32 bytes).
     * @param _imageURI URL completa al SVG.
     */
    function mintProfile(
        address wallet,
        string calldata _name,
        string calldata _imageURI
    ) external nonReentrant onlyServers {
        if (wallet == address(0)) revert InvalidWallet();
        if (walletToToken[wallet] != 0) revert ProfileAlreadyExists();

        uint256 len = bytes(_name).length;
        if (len == 0) revert EmptyUsername();
        if (len > 32) revert UsernameTooLong();
        if (usernameTaken[_name]) revert UsernameTaken();
        if (bytes(_imageURI).length == 0) revert EmptyImageURI();

        // Falla desde la primera confirmación si la bóveda no cubre la recompensa
        if (address(this).balance < MINT_REWARD) revert InsufficientContractBalance();

        bytes32 txHash = _computeActionHash(
            "mintProfile",
            abi.encode(wallet, _name, _imageURI)
        );
        if (!confirmServers(txHash, "mintProfile")) return;

        // ── EFFECTS ──
        tokenCounter++;
        uint256 tokenId = tokenCounter;

        walletToToken[wallet] = tokenId;
        usernameTaken[_name] = true;

        _mint(wallet, tokenId);

        Profile storage p = profiles[wallet];
        p.tokenId = tokenId;
        p.username = _name;
        p.imageURI = _imageURI;

        emit ProfileMinted(tokenId, wallet, _name, _imageURI);

        // ── INTERACTION: pago de 5 QRM al final ──
        (bool ok, ) = wallet.call{value: MINT_REWARD}("");
        if (!ok) revert RewardTransferFailed();
        emit MintRewardPaid(wallet, MINT_REWARD);
    }

    /// @notice Actualiza la imagen de un perfil existente (quórum de servers).
    function setImageURI(address wallet, string calldata _newImageURI) external onlyServers {
        if (walletToToken[wallet] == 0) revert ProfileDoesNotExist();
        if (bytes(_newImageURI).length == 0) revert EmptyImageURI();

        bytes32 txHash = _computeActionHash("setImageURI", abi.encode(wallet, _newImageURI));
        if (!confirmServers(txHash, "setImageURI")) return;

        profiles[wallet].imageURI = _newImageURI;
        emit ImageURIUpdated(wallet, _newImageURI);
    }

    function getProfile(address wallet) external view returns (
        uint256 _tokenId,
        string memory _name,
        string memory _imageURI
    ) {
        if (walletToToken[wallet] == 0) revert ProfileDoesNotExist();
        Profile storage p = profiles[wallet];
        return (p.tokenId, p.username, p.imageURI);
    }

    function getTokenCounter() external view returns (uint256) {
        return tokenCounter;
    }

    function getContractBalance() external view returns (uint256) {
        return address(this).balance;
    }

    /// @notice Cuántas emisiones cubre el saldo actual.
    function remainingMints() external view returns (uint256) {
        return address(this).balance / MINT_REWARD;
    }

    function _update(
        address to,
        uint256 tokenId,
        address auth
    ) internal override returns (address) {
        address from = _ownerOf(tokenId);
        if (from != address(0) && to != address(0)) revert NonTransferable();
        return super._update(to, tokenId, auth);
    }

    function tokenURI(uint256 tokenId) public view override returns (string memory) {
        address wallet = _ownerOf(tokenId);
        if (wallet == address(0)) revert TokenDoesNotExist();

        Profile storage p = profiles[wallet];

        string memory json = Base64.encode(
            bytes(
                string.concat(
                    '{"name":"', p.username, '",',
                    '"description":"Lineal Identity - perfil soulbound no transferible.",',
                    '"image":"', p.imageURI, '",',
                    '"attributes":[{"trait_type":"Institution"}]',
                    '}'
                )
            )
        );

        return string.concat("data:application/json;base64,", json);
    }
}