// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/Base64.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title LinealCitizens - NeoQuor
 * @notice Identidad soulbound. Cada emisión paga 5 QRM a la wallet que recibe el perfil.
 */
contract LinealCitizens is ERC721, Ownable, ReentrancyGuard {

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

    /// @param _owner Dueño del contrato (p. ej. la dirección de la Institución).
    constructor(
        string memory _identityCardName,
        string memory _identityCardSymbol,
        address _owner
    )
    ERC721(_identityCardName, _identityCardSymbol)
    Ownable(_owner)
    {}

    /// @notice Depositar QRM para fondear las recompensas.
    receive() external payable {
        emit Deposited(msg.sender, msg.value);
    }

    function deposit() external payable {
        emit Deposited(msg.sender, msg.value);
    }

    /**
     * @notice Mintea un perfil (solo owner) y paga 5 QRM a `wallet`.
     * @param wallet    Wallet que recibe el perfil y la recompensa.
     * @param _name     Username (máx. 32 bytes).
     * @param _imageURI URL completa al SVG.
     */
    function mintProfile(
        address wallet,
        string calldata _name,
        string calldata _imageURI
    ) external onlyOwner nonReentrant {
        if (wallet == address(0)) revert InvalidWallet();
        if (walletToToken[wallet] != 0) revert ProfileAlreadyExists();

        uint256 len = bytes(_name).length;
        if (len == 0) revert EmptyUsername();
        if (len > 32) revert UsernameTooLong();
        if (usernameTaken[_name]) revert UsernameTaken();
        if (bytes(_imageURI).length == 0) revert EmptyImageURI();

        if (address(this).balance < MINT_REWARD) revert InsufficientContractBalance();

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

    /// @notice Actualiza la imagen de un perfil existente (solo owner).
    function setImageURI(address wallet, string calldata _newImageURI) external onlyOwner {
        if (walletToToken[wallet] == 0) revert ProfileDoesNotExist();
        if (bytes(_newImageURI).length == 0) revert EmptyImageURI();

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
                    '"description":"Lineal Citizens - Identidad Onchain.",',
                    '"image":"', p.imageURI, '",',
                    '"attributes":[{"trait_type":"Institution"}]',
                    '}'
                )
            )
        );

        return string.concat("data:application/json;base64,", json);
    }
}