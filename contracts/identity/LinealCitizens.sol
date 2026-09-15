// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/utils/Base64.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "../governance/LinealQorum.sol";

/**
 * @title LinealCitizens - NeoQuor
 * @notice Contrato estándar para emitir identidad encriptada.
 */
contract LinealCitizens is ERC721, LinealQorum, ReentrancyGuard {

    uint256 public tokenCounter;
    uint256 public mintReward = 50 ether;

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
    event MintRewardSkipped(address indexed wallet, uint256 amount);
    event MintRewardUpdated(uint256 newAmount);

    error InvalidWallet();
    error ProfileAlreadyExists();
    error EmptyUsername();
    error UsernameTooLong();
    error UsernameTaken();
    error ProfileDoesNotExist();
    error EmptyImageURI();
    error NonTransferable();
    error TokenDoesNotExist();
    error OwnershipLocked();
    error InsufficientContractBalance();
    error RewardTransferFailed();

    constructor(
        string  memory _identityCardName,
        string memory _identityCardSymbol,
        address[] memory _machines,
        address[] memory _institutions,
        address[] memory _humans,
        uint256 _requiredInstitutions,
        uint256 _requiredMachines,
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
    }

    /// @notice Permite depositar ETH al contrato para fondear las recompensas de minteo.
    receive() external payable {
        emit Deposited(msg.sender, msg.value);
    }

    /// @notice Igual que receive(), por si preferís llamarlo explícitamente en vez de un simple transfer.
    function deposit() external payable {
        emit Deposited(msg.sender, msg.value);
    }

    /// @notice Permite ajustar el monto de recompensa por minteo (multisig).
    function setMintReward(uint256 _newAmount) external onlyServers {
        bytes32 txHash = _computeActionHash("setMintReward", abi.encode(_newAmount));
        if (!confirmServers(txHash, "setMintReward")) return;
        mintReward = _newAmount;
        emit MintRewardUpdated(_newAmount);
    }

    /**
     * @notice Mintea un perfil, asignando su SVG (hosteado en tu servidor) en el momento.
     * @param wallet          Wallet a la que se le emite el perfil.
     * @param _name       Username del perfil.
     * @param _imageURI       URL completa al SVG en tu servidor (ej. "https://tuservidor.com/svg/abc123.svg").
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
        bytes32 txHash = _computeActionHash("mintProfile", abi.encode(_name, _imageURI));
        if (!confirmServers(txHash, "mintProfile")) return;

        // ── EFFECTS: todo el estado se actualiza antes de tocar ETH ──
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

        // ── INTERACTION: pago de la recompensa al final ──
        uint256 reward = mintReward;
        if (reward > 0) {
            if (address(this).balance < reward) revert InsufficientContractBalance();
            (bool ok, ) = wallet.call{value: reward}("");
            if (!ok) revert RewardTransferFailed();
            emit MintRewardPaid(wallet, reward);
        }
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
        uint256 _tokenId,
        string memory _name,
        string memory _imageURI
    ) {
        if (walletToToken[wallet] == 0) revert ProfileDoesNotExist();
        Profile storage p = profiles[wallet];
        return (p.tokenId, p.username, p.imageURI);
    }

    function getTokenCounter() external view returns (
        uint256 _tokenCounter
    ) {
        return tokenCounter;
    }

    function getContractBalance() external view returns (uint256) {
        return address(this).balance;
    }

    function _update(
        address to,
        uint256 tokenId,
        address auth
    ) internal override returns (address) {
        address from = _ownerOf(tokenId);

        // Permitir mint (from == address(0)) y burn (to == address(0))
        // Bloquear cualquier transferencia entre wallets
        if (from != address(0) && to != address(0)) {
            revert NonTransferable();
        }

        return super._update(to, tokenId, auth);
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
                    '"attributes":[{"trait_type":"Institution"}]',
                    '}'
                )
            )
        );

        return string.concat("data:application/json;base64,", json);
    }
}