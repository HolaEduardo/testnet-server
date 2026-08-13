// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Base64.sol";
import "@openzeppelin/contracts/utils/Strings.sol";
import "../core/LinealQorum.sol";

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
    uint256 public totalGlobalScore;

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
        uint256 _recoveryQuorum
    )   
        ERC721("Lineal Citizen's Identity", "LCI")
        LinealQorum(
            _machines,
            _requiredMachines,
            _institutions,
            _requiredInstitutions,
            _humans,
            _requiredHumans,
            _recoveryQuorum
        )
        ReentrancyGuard()
    {}

    function _update(address to, uint256 tokenId, address auth) 
        internal 
        override(ERC721) 
        returns (address) 
    {
        address from = _ownerOf(tokenId);
        require(from == address(0) || to == address(0), "nontransferable");
        return super._update(to, tokenId, auth);
    }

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

        Profile storage p = profiles[tokenId];
        p.username = _username;
        p.dimensionIds = _dimensionIds;
        p.dimensionNames = _dimensionNames;
        p.scores = _scores;
        p.overall = overall;
        p.lastViolation = lastViolation;
        p.totalViolations = _totalViolations;
        
        totalGlobalScore += overall;

        emit ProfileMinted(tokenId, tokenToWallet[tokenId], _username);
    }

    function mintProfile(
        address wallet,
        string calldata _username
    ) external onlyMachines whenNotPaused nonReentrant {
        bytes32 txHash = _computeActionHash("mintProfile", abi.encode(wallet, _username));
        if (!confirmMachines(txHash, "mintProfile")) return;
        require(wallet != address(0), "LCI: invalid wallet");
        require(!hasProfile[wallet], "LCI: profile already exists");
        require(bytes(_username).length > 0, "LCI: empty username");
        require(!usernameTaken[_username], "LCI: username already taken");


        _tokenCounter++;
        uint256 tokenId = _tokenCounter;

        walletToToken[wallet] = tokenId;
        tokenToWallet[tokenId] = wallet;
        username[tokenId] = _username;
        usernameTaken[_username] = true;
        hasProfile[wallet] = true;

        _mint(wallet, tokenId);

        bytes32[] memory initDimIds   = new bytes32[](1);
        string[]  memory initDimNames = new string[](1);
        uint256[] memory initScores   = new uint256[](1);
        initDimIds[0]   = bytes32(uint256(1));
        initDimNames[0] = "Ciudadano";
        
        uint256 initialScore = (tokenId == 1) ? 10000 : 0;
        initScores[0] = initialScore;

        _saveProfile(
            tokenId, _username, initDimIds, initDimNames, initScores,
            initialScore, block.timestamp, 0
        );
    }

    function addDimension(
        bytes32 dimensionId,
        string calldata _name
    ) external onlyMachines whenNotPaused nonReentrant {
        bytes32 txHash = _computeActionHash("addDimension", abi.encode(dimensionId, _name));
        if (!confirmMachines(txHash, "addDimension")) return;
        require(!dimensionExists[dimensionId], "LCI: dimension already exists");
        require(bytes(_name).length > 0, "LCI: empty dimension name");
        
        dimensionIds.push(dimensionId);
        dimensionName[dimensionId] = _name;
        dimensionExists[dimensionId] = true;

        emit DimensionAdded(dimensionId, _name);
    }

    function updateScore(
        uint256 tokenId,
        bytes32 dimensionId,
        uint256 delta,
        bool positive
    ) external onlyMachines whenNotPaused nonReentrant {
        bytes32 txHash = _computeActionHash("updateScore", abi.encode(tokenId, dimensionId, delta, positive));
        if (!confirmMachines(txHash, "updateScore")) return;
        require(_ownerOf(tokenId) != address(0), "LCI: token does not exist");
        require(dimensionExists[dimensionId], "LCI: unknown dimension");
        require(delta > 0 && delta <= 10_000, "LCI: invalid delta");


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
            uint256 oldOverall = overallScore[tokenId];
            uint256 newOverall = scoreSum[tokenId] / dimensionIds.length;
            
            overallScore[tokenId] = newOverall;
            profiles[tokenId].overall = newOverall;
            
            // Actualizar totalGlobalScore: restar viejo, sumar nuevo
            totalGlobalScore = (totalGlobalScore - oldOverall) + newOverall;

            // Sincronizar el score de la dimensión en el array del struct (para getFullProfile)
            for (uint256 i = 0; i < profiles[tokenId].dimensionIds.length; i++) {
                if (profiles[tokenId].dimensionIds[i] == dimensionId) {
                    profiles[tokenId].scores[i] = score[tokenId][dimensionId];
                    break;
                }
            }

            emit OverallScoreRecalculated(tokenId, newOverall);
        }
    }

    function pause() external onlyMachines nonReentrant {
        bytes32 txHash = _computeActionHash("pause", "");
        if (!confirmMachines(txHash, "pause")) return;
        _pause();
    }

    function unpause() external onlyMachines nonReentrant {
        bytes32 txHash = _computeActionHash("unpause", "");
        if (!confirmMachines(txHash, "unpause")) return;
        _unpause();
    }

    function getFullProfile(uint256 tokenId) external view returns (
        string memory _username,
        bytes32[] memory _dimensionIds,
        string[] memory _dimensionNames,
        uint256[] memory _scores,
        uint256 _overall,
        uint256 _lastViolation,
        uint256 _totalViolations
    ) {
        require(_ownerOf(tokenId) != address(0), "LCI: token does not exist");

        Profile storage p = profiles[tokenId];
        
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

    function getProfileStruct(uint256 tokenId) external view returns (Profile memory) {
        require(_ownerOf(tokenId) != address(0), "LCI: token does not exist");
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

    function _levelOf(uint256 _score) internal view returns (string memory) {
        if (_tokenCounter == 0) return "Ciudadano";
        
        uint256 average = totalGlobalScore / _tokenCounter;
        
        // Anomalía: x5 el promedio o nivel máximo 9500
        if (_score >= 9500 || (average > 0 && _score >= average * 5)) return "Anomalia";
        if (_score >= 8000) return "Principal";
        if (_score >= 6000) return "Agente";
        if (_score >= 4000) return "Operador";
        if (_score >= 2000) return "Jugador";
        return "Ciudadano";
    }

    function getLevel(uint256 tokenId) external view returns (string memory) {
        require(_ownerOf(tokenId) != address(0), "LCI: token does not exist");
        return _levelOf(profiles[tokenId].overall);
    }

    // Permisos por nivel
    uint8 public constant PERM_VOTE    = 1; // Jugador+   (≥ 2000)
    uint8 public constant PERM_PROPOSE = 2; // Operador+  (≥ 4000)
    uint8 public constant PERM_CONFIRM = 3; // Agente+    (≥ 6000)
    uint8 public constant PERM_DEPLOY  = 4; // Anomalia   (≥ 9500)

    function hasPermission(address wallet, uint8 permission) external view returns (bool) {
        if (!hasProfile[wallet]) return false;
        uint256 _score = profiles[walletToToken[wallet]].overall;
        if (permission == PERM_VOTE)    return _score >= 2000;
        if (permission == PERM_PROPOSE) return _score >= 4000;
        if (permission == PERM_CONFIRM) return _score >= 6000;
        if (permission == PERM_DEPLOY)  return _score >= 9500;
        return false;
    }

    function tokenURI(uint256 tokenId) public view override returns (string memory) {
        require(_ownerOf(tokenId) != address(0), "LCI: token does not exist");

        Profile storage p = profiles[tokenId];

        string memory imageUrl = string(abi.encodePacked(
            "https://diggitaly.cl/identity/",
            Strings.toHexString(uint160(address(this)), 20),
            "/",
            Strings.toString(tokenId)
        ));

        string memory attrs = string(abi.encodePacked(
            '{"trait_type":"Level","value":"', _levelOf(p.overall), '"},',
            '{"trait_type":"Overall Score","value":', Strings.toString(p.overall), '},',
            '{"trait_type":"Total Violations","value":', Strings.toString(p.totalViolations), '}'
        ));

        for (uint256 i = 0; i < p.dimensionIds.length; i++) {
            attrs = string(abi.encodePacked(
                attrs, ',',
                '{"trait_type":"', p.dimensionNames[i], '","value":', Strings.toString(p.scores[i]), '}'
            ));
        }

        string memory json = Base64.encode(bytes(string(abi.encodePacked(
            '{',
                '"name":"Lineal Citizen\'s Identity #', Strings.toString(tokenId), ' - ', p.username, '",',
                '"description":"Lineal Citizen Identity Profile. Username: ', p.username, '. Governed by 3/3 multisig consensus on Base.",',
                '"image":"', imageUrl, '",',
                '"attributes":[', attrs, ']',
            '}'
        ))));

        return string(abi.encodePacked('data:application/json;base64,', json));
    }
}