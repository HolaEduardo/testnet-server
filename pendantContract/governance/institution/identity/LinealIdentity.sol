// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "../governance/LinealQorum.sol";

contract LinealIdentity is ERC721, LinealQorum, Pausable, ReentrancyGuard {

    uint256 private _tokenCounter;

    mapping(address => uint256) public walletToToken;
    mapping(uint256 => address) public tokenToWallet;
    mapping(uint256 => string)  public username;
    mapping(string => bool)     public usernameTaken;
    mapping(address => bool)    public hasProfile;

    bytes32[] public dimensionIds;
    mapping(bytes32 => string)  public dimensionName;
    mapping(bytes32 => bool)    public dimensionExists;

    mapping(uint256 => mapping(bytes32 => uint256)) public score;
    mapping(uint256 => uint256) public scoreSum;
    mapping(uint256 => uint256) public totalViolations;
    mapping(uint256 => uint256) public lastFault;
    mapping(uint256 => uint256) public overallScore;

    // ✅ Tu struct Profile (mantenido)
    struct Profile {
        string username;
        bytes32[] dimensionIds;
        string[] dimensionNames;
        uint256[] scores;
        uint256 overall;
        uint256 lastViolation;
        uint256 totalViolations;
    }
    mapping(uint256 => Profile) public profiles;

    // ✅ Eventos con parámetros primitivos (Solidity no permite emitir struct con dynamic arrays)
    event ProfileMinted(uint256 indexed tokenId, address indexed wallet, string username);
    event DimensionAdded(bytes32 indexed dimensionId, string name);
    event ScoreUpdated(uint256 indexed tokenId, bytes32 indexed dimensionId, uint256 newScore, bool positive);
    event ViolationRecorded(uint256 indexed tokenId, bytes32 indexed dimensionId, uint256 penaltyApplied);
    event OverallScoreRecalculated(uint256 indexed tokenId, uint256 newOverall);

    constructor(
        address[] memory _machines,
        uint256 _requiredMachines,
        address[] memory _institutions,
        uint256 _requiredInstitutions,
        address[] memory _humans,
        uint256 _requiredHumans,
        address _zkVerifier,
        uint256 _recoveryQuorum
    )   
        ERC721("Lineal Identity", "QREP")
        LinealQorum(
            _machines, _requiredMachines,
            _institutions, _requiredInstitutions,
            _humans, _requiredHumans,
            address(this),
            _zkVerifier,
            _recoveryQuorum 
        )
        ReentrancyGuard()
    {}

    function _update(address to, uint256 tokenId, address auth) 
        internal 
        onlyMachines 
        override(ERC721) 
        returns (address) 
    {
        address from = _ownerOf(tokenId);
        require(from == address(0) || to == address(0), "nontransferable");
        return super._update(to, tokenId, auth);
    }

    // ✅ Tu función _saveProfile (mantenida)
    function _saveProfile(
        uint256 tokenId,
        string memory _username,
        bytes32[] memory _dimensionIds,
        string[] memory _dimensionNames,
        uint256[] memory _scores,
        uint256 overall,
        uint256 lastViolation,
        uint256 _totalViolations
    ) internal {
        require(
            _dimensionIds.length == _dimensionNames.length && _dimensionIds.length == _scores.length,
            "Arrays length mismatch"
        );

        Profile memory newProfile = Profile({
            username: _username,
            dimensionIds: _dimensionIds,
            dimensionNames: _dimensionNames,
            scores: _scores,
            overall: overall,
            lastViolation: lastViolation,
            totalViolations: _totalViolations
        });

        profiles[tokenId] = newProfile;
        emit ProfileMinted(tokenId, tokenToWallet[tokenId], _username);
    }

    function mintProfile(
        address wallet,
        string calldata _username,
        ZKProof calldata proof
    ) external onlyMachines whenNotPaused nonReentrant {
        require(wallet != address(0), "QREP: invalid wallet");
        require(!hasProfile[wallet], "QREP: profile already exists");
        require(bytes(_username).length > 0, "QREP: empty username");
        require(!usernameTaken[_username], "QREP: username already taken");

        bytes32 txHash = _computeActionHash(
            "mintProfile",
            abi.encodePacked(wallet, keccak256(bytes(_username)), block.chainid, address(this))
        );

        require(confirmWithZK(txHash, "mintProfile", proof), "QREP: invalid ZK proof");

        _tokenCounter++;
        uint256 tokenId = _tokenCounter;

        walletToToken[wallet] = tokenId;
        tokenToWallet[tokenId] = wallet;
        username[tokenId] = _username;
        usernameTaken[_username] = true;
        hasProfile[wallet] = true;

        _safeMint(wallet, tokenId);

        // ✅ Preparar arrays para la dimensión inicial
        bytes32[] memory initDimIds   = new bytes32[](1);
        string[]  memory initDimNames = new string[](1);
        uint256[] memory initScores   = new uint256[](1);
        initDimIds[0]   = bytes32(uint256(1));
        initDimNames[0] = "Usuario";
        initScores[0]   = 0;

        // ✅ Usar tu _saveProfile con struct
        _saveProfile(
            tokenId, _username, initDimIds, initDimNames, initScores,
            0, block.timestamp, 0
        );
    }

    function addDimension(
        bytes32 dimensionId,
        string calldata _name,
        ZKProof calldata proof
    ) external onlyMachines whenNotPaused nonReentrant {
        require(!dimensionExists[dimensionId], "QREP: dimension already exists");
        require(bytes(_name).length > 0, "QREP: empty dimension name");

        bytes32 txHash = _computeActionHash(
            "addDimension",
            abi.encodePacked(dimensionId, keccak256(bytes(_name)), block.chainid, address(this))
        );

        require(confirmWithZK(txHash, "addDimension", proof), "QREP: invalid ZK proof");
        require(!dimensionExists[dimensionId], "QREP: dimension already exists");
        
        dimensionIds.push(dimensionId);
        dimensionName[dimensionId] = _name;
        dimensionExists[dimensionId] = true;

        emit DimensionAdded(dimensionId, _name);
    }

    function updateScore(
        uint256 tokenId,
        bytes32 dimensionId,
        uint256 delta,
        bool positive,
        ZKProof calldata proof
    ) external onlyMachines whenNotPaused nonReentrant {
        require(_ownerOf(tokenId) != address(0), "QREP: token does not exist");
        require(dimensionExists[dimensionId], "QREP: unknown dimension");
        require(delta > 0 && delta <= 10_000, "QREP: invalid delta");

        bytes32 txHash = _computeActionHash(
            "updateScore",
            abi.encodePacked(tokenId, dimensionId, delta, positive, block.chainid, address(this))
        );

        require(confirmWithZK(txHash, "updateScore", proof), "QREP: invalid ZK proof");

        uint256 current = score[tokenId][dimensionId];
        uint256 prev = current;

        if (positive) {
            uint256 next = current + delta;
            score[tokenId][dimensionId] = next > 10_000 ? 10_000 : next;
            scoreSum[tokenId] += score[tokenId][dimensionId] - prev;
        } else {
            lastFault[tokenId] = block.timestamp;
            totalViolations[tokenId]++;
            score[tokenId][dimensionId] = current >= delta ? current - delta : 0;
            scoreSum[tokenId] -= prev - score[tokenId][dimensionId];
            emit ViolationRecorded(tokenId, dimensionId, delta);
        }

        emit ScoreUpdated(tokenId, dimensionId, score[tokenId][dimensionId], positive);

        if (dimensionIds.length > 0) {
            overallScore[tokenId] = scoreSum[tokenId] / dimensionIds.length;
            emit OverallScoreRecalculated(tokenId, overallScore[tokenId]);
        }
    }

    function pause(ZKProof calldata proof) external onlyMachines nonReentrant {
        bytes32 txHash = _computeActionHash("pause", abi.encodePacked(block.chainid, address(this)));
        require(confirmWithZK(txHash, "pause", proof), "QREP: invalid ZK proof");
        _pause();
    }

    function unpause(ZKProof calldata proof) external onlyMachines nonReentrant {
        bytes32 txHash = _computeActionHash("unpause", abi.encodePacked(block.chainid, address(this)));
        require(confirmWithZK(txHash, "unpause", proof), "QREP: invalid ZK proof");
        _unpause();
    }

    // ✅ FIX STACK TOO DEEP: Usamos el struct Profile para agrupar datos
    // En lugar de declarar 7 variables locales + arrays, leemos directo del struct en storage
    function getFullProfile(uint256 tokenId) external view returns (
        string memory _username,
        bytes32[] memory _dimensionIds,
        string[] memory _dimensionNames,
        uint256[] memory _scores,
        uint256 _overall,
        uint256 _lastViolation,
        uint256 _totalViolations
    ) {
        require(_ownerOf(tokenId) != address(0), "QREP: token does not exist");
        
        // ✅ Leer el struct de storage en una sola referencia (ocupa 1 slot de stack)
        Profile storage p = profiles[tokenId];
        
        // ✅ Retornar campos del struct directamente (sin variables intermedias)
        return (
            p.username,
            p.dimensionIds,
            p.dimensionNames,
            p.scores,
            p.overall,
            p.lastViolation,
            p.totalViolations
        );
    }

    // ✅ Getter adicional para acceder al struct completo (útil para off-chain)
    function getProfileStruct(uint256 tokenId) external view returns (Profile memory) {
        require(_ownerOf(tokenId) != address(0), "QREP: token does not exist");
        return profiles[tokenId];
    }

    function getTokenByWallet(address wallet) external view returns (uint256) {
        return walletToToken[wallet];
    }

    function getDimensions() external view returns (bytes32[] memory) {
        return dimensionIds;
    }

    function dimensionCount() external view returns (uint256) {
        return dimensionIds.length;
    }
    
    function hasProfileByWallet(address wallet) external view returns (bool) {
        return hasProfile[wallet];
    }
    
    function isUsernameAvailable(string calldata _username) external view returns (bool) {
        return !usernameTaken[_username];
    }
}