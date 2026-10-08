// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/Base64.sol";
import "@openzeppelin/contracts/utils/Strings.sol";

/**
 * @title LinealCitizens - NeoQuor
 * @notice Identidad soulbound. Vincula la subcuenta bancaria del ciudadano a su perfil.
 *         El owner es la Institución, que valida el quórum antes de llamar.
 */
contract LinealCitizens is ERC721, Ownable {

    uint256 public tokenCounter;

    mapping(address => uint256) public walletToToken;
    mapping(string => bool) public usernameTaken;

    // wallet => subcuenta del banco de la Institución asociada a su perfil
    mapping(address => bytes32) public subAccountOf;

    struct Profile {
        uint256 tokenId;
        string username;
        string imageURI;
        bytes32 subAccountId;
    }

    mapping(address => Profile) public profiles;

    event ProfileMinted(
        uint256 indexed tokenId,
        address indexed wallet,
        string username,
        string imageURI,
        bytes32 subAccountId
    );
    event ImageURIUpdated(address indexed wallet, string newImageURI);

    error InvalidWallet();
    error ProfileAlreadyExists();
    error EmptyUsername();
    error UsernameTooLong();
    error InvalidUsername();
    error UsernameTaken();
    error ProfileDoesNotExist();
    error EmptyImageURI();
    error InvalidImageURI();
    error InvalidSubAccount();
    error NonTransferable();
    error TokenDoesNotExist();

    /// @param _owner Dirección de la Institución (dueña del contrato).
    constructor(
        string memory _identityCardName,
        string memory _identityCardSymbol,
        address _owner
    )
    ERC721(_identityCardName, _identityCardSymbol)
    Ownable(_owner)
    {}

    /**
     * @notice Mintea un perfil (solo owner) y guarda su subcuenta.
     * @param wallet         Wallet que recibe el perfil.
     * @param _name          Username (máx. 32 bytes; solo a-z A-Z 0-9 _ - .).
     * @param _imageURI      URL completa al SVG (sin comillas, backslash ni caracteres de control).
     * @param _subAccountId  Subcuenta del banco creada previamente por la Institución.
     */
    function mintProfile(
        address wallet,
        string calldata _name,
        string calldata _imageURI,
        bytes32 _subAccountId
    ) external onlyOwner {
        if (wallet == address(0)) revert InvalidWallet();
        if (walletToToken[wallet] != 0) revert ProfileAlreadyExists();

        uint256 len = bytes(_name).length;
        if (len == 0) revert EmptyUsername();
        if (len > 32) revert UsernameTooLong();
        if (!_validUsername(bytes(_name))) revert InvalidUsername();
        if (usernameTaken[_name]) revert UsernameTaken();

        if (bytes(_imageURI).length == 0) revert EmptyImageURI();
        if (!_jsonSafe(bytes(_imageURI))) revert InvalidImageURI();

        if (_subAccountId == bytes32(0)) revert InvalidSubAccount();

        uint256 tokenId = ++tokenCounter;

        walletToToken[wallet] = tokenId;
        usernameTaken[_name] = true;
        subAccountOf[wallet] = _subAccountId;

        _mint(wallet, tokenId);

        Profile storage p = profiles[wallet];
        p.tokenId = tokenId;
        p.username = _name;
        p.imageURI = _imageURI;
        p.subAccountId = _subAccountId;

        emit ProfileMinted(tokenId, wallet, _name, _imageURI, _subAccountId);
    }

    /// @notice Actualiza la imagen de un perfil existente (solo owner).
    function setImageURI(address wallet, string calldata _newImageURI) external onlyOwner {
        if (walletToToken[wallet] == 0) revert ProfileDoesNotExist();
        if (bytes(_newImageURI).length == 0) revert EmptyImageURI();
        if (!_jsonSafe(bytes(_newImageURI))) revert InvalidImageURI();

        profiles[wallet].imageURI = _newImageURI;
        emit ImageURIUpdated(wallet, _newImageURI);
    }

    function getProfile(address wallet) external view returns (
        uint256 _tokenId,
        string memory _name,
        string memory _imageURI,
        bytes32 _subAccountId
    ) {
        if (walletToToken[wallet] == 0) revert ProfileDoesNotExist();
        Profile storage p = profiles[wallet];
        return (p.tokenId, p.username, p.imageURI, p.subAccountId);
    }

    function getTokenCounter() external view returns (uint256) {
        return tokenCounter;
    }

    // ───────────── Validaciones ─────────────

    /// @dev Permite solo [A-Za-z0-9_.-].
    function _validUsername(bytes memory b) internal pure returns (bool) {
        for (uint256 i; i < b.length; i++) {
            bytes1 c = b[i];
            bool ok =
                (c >= 0x30 && c <= 0x39) || // 0-9
                (c >= 0x41 && c <= 0x5A) || // A-Z
                (c >= 0x61 && c <= 0x7A) || // a-z
                c == 0x5F ||                // _
                c == 0x2D ||                // -
                c == 0x2E;                  // .
            if (!ok) return false;
        }
        return true;
    }

    /// @dev Rechaza comillas, backslash y caracteres de control (rompen el JSON del tokenURI).
    function _jsonSafe(bytes memory b) internal pure returns (bool) {
        for (uint256 i; i < b.length; i++) {
            bytes1 c = b[i];
            if (c == 0x22 || c == 0x5C || c < 0x20) return false;
        }
        return true;
    }

    // ───────────── Soulbound ─────────────

    function _update(
        address to,
        uint256 tokenId,
        address auth
    ) internal override returns (address) {
        address from = _ownerOf(tokenId);
        if (from != address(0) && to != address(0)) revert NonTransferable();
        return super._update(to, tokenId, auth);
    }

    // ───────────── Metadata ─────────────

    function tokenURI(uint256 tokenId) public view override returns (string memory) {
        address wallet = _ownerOf(tokenId);
        if (wallet == address(0)) revert TokenDoesNotExist();

        Profile storage p = profiles[wallet];

        string memory attributes = string.concat(
            '"attributes":[',
            '{"trait_type":"Institution","value":"',
            Strings.toHexString(owner()),
            '"},',
            '{"trait_type":"Account","value":"',
            Strings.toHexString(uint256(subAccountOf[wallet]), 32),
            '"}]'
        );

        string memory json = Base64.encode(
            bytes(
                string.concat(
                    '{"name":"', p.username, '",',
                    '"description":"Lineal Citizens - Identidad Onchain.",',
                    '"image":"', p.imageURI, '",',
                    attributes,
                    '}'
                )
            )
        );

        return string.concat("data:application/json;base64,", json);
    }
}