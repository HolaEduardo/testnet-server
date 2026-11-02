// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/utils/Base64.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "../../LinealQorum.sol";

/**
 * @title LinealCitizens - NeoQuor
 * @notice Identidad soulbound. Las acciones sensibles requieren prueba ZK de un signer.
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
    error InsufficientContractBalance();
    error RewardTransferFailed();

    constructor(
        string memory _identityCardName,
        string memory _identityCardSymbol,
        address[] memory _signers,
        uint256 _required,
        address _guardian,
        address _zkVerifier,
        uint256 _recoveryQuorum
    )
        LinealQorum(_signers, _required, _guardian, _zkVerifier, _recoveryQuorum)
        ERC721(_identityCardName, _identityCardSymbol)
    {}

    receive() external payable {
        emit Deposited(msg.sender, msg.value);
    }

    function deposit() external payable {
        emit Deposited(msg.sender, msg.value);
    }

    // ── ACCIONES CON ZK ──────────────────────────────────────────────────────

    function setMintReward(uint256 _newAmount, ZKProof calldata proof) external onlyServers {
        bytes32 txHash = _computeActionHash("setMintReward", abi.encode(_newAmount));
        if (!confirmServers(txHash, "setMintReward", proof)) return;

        mintReward = _newAmount;
        emit MintRewardUpdated(_newAmount);
    }

    /**
     * @param wallet    Wallet que recibe el perfil.
     * @param _name     Username (máx. 32 bytes).
     * @param _imageURI URL completa del SVG.
     * @param proof     Prueba ZK del signer que llama (msg.sender).
     */



    function mintProfile(
        address wallet,
        string calldata _name,
        string calldata _imageURI,
        ZKProof calldata proof
    ) external nonReentrant onlySigner {
        _validateMint(wallet, _name, _imageURI);

        // wallet incluido en el hash: la prueba queda ligada al destinatario
        bytes32 txHash = _computeActionHash(
            "mintProfile",
            abi.encode(wallet, _name, _imageURI)
        );
        if (!confirmWithZK(txHash, "mintProfile", proof)) return;

        _executeMint(wallet, _name, _imageURI);
    }

    function setImageURI(
        address wallet,
        string calldata _newImageURI,
        ZKProof calldata proof
    ) external onlySigner {
        if (walletToToken[wallet] == 0) revert ProfileDoesNotExist();
        if (bytes(_newImageURI).length == 0) revert EmptyImageURI();

        bytes32 txHash = _computeActionHash("setImageURI", abi.encode(wallet, _newImageURI));
        if (!confirmWithZK(txHash, "setImageURI", proof)) return;

        profiles[wallet].imageURI = _newImageURI;
        emit ImageURIUpdated(wallet, _newImageURI);
    }

    // ── INTERNAS ─────────────────────────────────────────────────────────────

    function _validateMint(
        address wallet,
        string calldata _name,
        string calldata _imageURI
    ) internal view {
        if (wallet == address(0)) revert InvalidWallet();
        if (walletToToken[wallet] != 0) revert ProfileAlreadyExists();

        uint256 len = bytes(_name).length;
        if (len == 0) revert EmptyUsername();
        if (len > 32) revert UsernameTooLong();
        if (usernameTaken[_name]) revert UsernameTaken();
        if (bytes(_imageURI).length == 0) revert EmptyImageURI();
    }

    function _executeMint(
        address wallet,
        string calldata _name,
        string calldata _imageURI
    ) internal {
        // EFFECTS
        tokenCounter++;
        uint256 tokenId = tokenCounter;

        walletToToken[wallet] = tokenId;
        usernameTaken[_name] = true;

        _mint(wallet, tokenId);

        profiles[wallet] = Profile(tokenId, _name, _imageURI);

        emit ProfileMinted(tokenId, wallet, _name, _imageURI);

        // INTERACTION
        uint256 reward = mintReward;
        if (reward > 0) {
            if (address(this).balance < reward) revert InsufficientContractBalance();
            (bool ok, ) = wallet.call{value: reward}("");
            if (!ok) revert RewardTransferFailed();
            emit MintRewardPaid(wallet, reward);
        }
    }

    // ── VISTAS ───────────────────────────────────────────────────────────────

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

    // ── SOULBOUND ────────────────────────────────────────────────────────────

    function _update(
        address to,
        uint256 tokenId,
        address auth
    ) internal override returns (address) {
        address from = _ownerOf(tokenId);
        if (from != address(0) && to != address(0)) revert NonTransferable();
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