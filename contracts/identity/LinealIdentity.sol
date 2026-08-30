// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "../core/LinealQorum.sol";

contract LinealIdentity is ERC721, LinealQorum {

    uint256 private _tokenCounter;

    mapping(address => uint256) public walletToToken;
    mapping(uint256 => address) public tokenToWallet;
    mapping(string => bool)     public usernameTaken;
    mapping(address => bool)    public hasProfile;

    uint256 public totalGlobalScore;

    struct Profile {
        string username;
        uint256 overall;
    }

    mapping(address => Profile) public profiles;

    event ProfileMinted(uint256 indexed tokenId, address indexed wallet, string username);
    event ScoreUpdated(address indexed wallet, uint256 newScore, bool positive);

    error InvalidWallet();
    error ProfileAlreadyExists();
    error EmptyUsername();
    error UsernameTaken();
    error ProfileDoesNotExist();
    error InvalidDelta();
    error NonTransferable();

    constructor(
        address[] memory _machines,
        uint256 _requiredMachines,
        address[] memory _institutions,
        uint256 _requiredInstitutions,
        address[] memory _humans,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum
    )   
        ERC721("Lineal Identity", "LI")
        LinealQorum(
            _machines,
            _requiredMachines,
            _institutions,
            _requiredInstitutions,
            _humans,
            _requiredHumans,
            _recoveryQuorum
        )
    {}

    function _update(address to, uint256 tokenId, address auth) 
        internal override 
        returns (address) 
    {
        address from = _ownerOf(tokenId);
        if (from != address(0) && to != address(0)) revert NonTransferable();
        return super._update(to, tokenId, auth);
    }

    function mintProfile(
        address wallet,
        string calldata _username
    ) external onlyMachines {
        if (wallet == address(0)) revert InvalidWallet();
        if (hasProfile[wallet]) revert ProfileAlreadyExists();
        if (bytes(_username).length == 0) revert EmptyUsername();
        if (usernameTaken[_username]) revert UsernameTaken();

        _tokenCounter++;
        uint256 tokenId = _tokenCounter;

        walletToToken[wallet] = tokenId;
        tokenToWallet[tokenId] = wallet;
        usernameTaken[_username] = true;
        hasProfile[wallet] = true;

        _mint(wallet, tokenId);

        uint256 initialScore = (tokenId == 1) ? 10000 : 0;

        Profile storage p = profiles[wallet];
        p.username = _username;
        p.overall = initialScore;

        totalGlobalScore += initialScore;

        emit ProfileMinted(tokenId, wallet, _username);
    }

    function updateScore(
        address wallet,
        uint256 delta,
        bool positive
    ) external onlyMachines {
        if (!hasProfile[wallet]) revert ProfileDoesNotExist();
        if (delta == 0 || delta > 10_000) revert InvalidDelta();

        Profile storage p = profiles[wallet];
        uint256 oldOverall = p.overall;
        uint256 newOverall;

        if (positive) {
            newOverall = oldOverall + delta;
            if (newOverall > 10_000) newOverall = 10_000;
        } else {
            newOverall = oldOverall >= delta ? oldOverall - delta : 0;
        }

        p.overall = newOverall;

        totalGlobalScore = (totalGlobalScore - oldOverall) + newOverall;

        emit ScoreUpdated(wallet, newOverall, positive);
    }

    function getProfile(address wallet) external view returns (
        string memory _username,
        uint256 _overall,
        string memory _level
    ) {
        if (!hasProfile[wallet]) revert ProfileDoesNotExist();
        Profile storage p = profiles[wallet];
        return (p.username, p.overall, _levelOf(p.overall));
    }

    function _levelOf(uint256 _score) internal view returns (string memory) {
        if (_tokenCounter == 0) return "Ciudadano";
        
        uint256 average = totalGlobalScore / _tokenCounter;
        
        if (_score >= 9500 || (average > 0 && _score >= average * 5)) return "Anomalia";
        if (_score >= 8000) return "Principal";
        if (_score >= 6000) return "Agente";
        if (_score >= 4000) return "Operador";
        if (_score >= 2000) return "Jugador";
        return "Ciudadano";
    }
}
