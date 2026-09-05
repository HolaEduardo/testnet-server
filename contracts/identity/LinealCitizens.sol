// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/utils/Base64.sol";
import "../governance/LinealQorum.sol";

contract LinealCitizens is ERC721, LinealQorum {

    /// @notice La Institución dueña de este contrato de identidades. Fija de por vida.
    address public immutable institution;
    uint256 public tokenCounter;

    mapping(address => uint256) public walletToToken;
    mapping(string => bool) public usernameTaken;

    struct Profile {
        string username;
        string imageURI;
        string institutionName; // Nombre de la Institución que emitió este perfil
    }

    mapping(address => Profile) public profiles;

    event ProfileMinted(
        uint256 indexed tokenId,
        address indexed wallet,
        string username,
        string imageURI,
        string institutionName
    );
    event ImageURIUpdated(address indexed wallet, string newImageURI);

    error InvalidWallet();
    error ProfileAlreadyExists();
    error EmptyUsername();
    error UsernameTooLong();
    error UsernameTaken();
    error ProfileDoesNotExist();
    error EmptyImageURI();
    error EmptyInstitutionName();
    error NonTransferable();
    error TokenDoesNotExist();
    error OwnershipLocked();
    constructor(
        address _institution,
        string  memory _identityCardName,
        string memory _identityCardSymbol,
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
    ) 
        ERC721(_identityCardName, _identityCardSymbol)
    {
        require(_institution != address(0), "Institution: invalid address");
        institution = _institution;
    }


    /**
     * @notice Mintea un perfil, asignando su SVG (hosteado en tu servidor) en el momento.
     * @param wallet          Wallet a la que se le emite el perfil.
     * @param _name       Username del perfil.
     * @param _imageURI       URL completa al SVG en tu servidor (ej. "https://tuservidor.com/svg/abc123.svg").
     * @param _institutionName Nombre de la Institución que emite este perfil (queda grabado en el NFT).
     */
    function mintProfile(
        address wallet,
        string calldata _name,
        string calldata _imageURI,
        string calldata _institutionName
    ) external onlyServers {
        if (wallet == address(0)) revert InvalidWallet();
        if (walletToToken[wallet] != 0) revert ProfileAlreadyExists();

        uint256 len = bytes(_name).length;
        if (len == 0) revert EmptyUsername();
        if (len > 32) revert UsernameTooLong();
        if (usernameTaken[_name]) revert UsernameTaken();
        if (bytes(_imageURI).length == 0) revert EmptyImageURI();
        if (bytes(_institutionName).length == 0) revert EmptyInstitutionName();
        bytes32 txHash = _computeActionHash("mintProfile", abi.encode(_name, _imageURI, _institutionName));
        if (!confirm(txHash, "mintProfile")) return; 
        tokenCounter++;
        uint256 tokenId = tokenCounter;

        walletToToken[wallet] = tokenId;
        usernameTaken[_name] = true;

        _mint(wallet, tokenId);

        Profile storage p = profiles[wallet];
        p.username = _name;
        p.imageURI = _imageURI;
        p.institutionName = _institutionName;

        emit ProfileMinted(tokenId, wallet, _name, _imageURI, _institutionName);
    }

    /// @notice Permite actualizar la imagen de un perfil ya existente (ej. si migrás de servidor).
    function setImageURI(address wallet, string calldata _newImageURI) external onlyServers {
        bytes32 txHash = _computeActionHash("setImageURI", abi.encode(wallet, _newImageURI));
        if (!confirm(txHash, "setImageURI")) return; 
        if (walletToToken[wallet] == 0) revert ProfileDoesNotExist();
        if (bytes(_newImageURI).length == 0) revert EmptyImageURI();

        profiles[wallet].imageURI = _newImageURI;
        emit ImageURIUpdated(wallet, _newImageURI);
    }

    function getProfile(address wallet) external view returns (
        string memory _name,
        string memory _imageURI,
        string memory _institutionName
    ) {
        if (walletToToken[wallet] == 0) revert ProfileDoesNotExist();
        Profile storage p = profiles[wallet];
        return (p.username, p.imageURI, p.institutionName);
    }

    // ── METADATA ─────────────────────────────────────────────────────────────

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
                    '"attributes":[{"trait_type":"Institution","value":"', p.institutionName, '"}]',
                    '}'
                )
            )
        );

        return string.concat("data:application/json;base64,", json);
    }
}